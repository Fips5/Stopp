import Toybox.Communications;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Timer;
import Toybox.WatchUi;

class JourneyPlanner {
    private var _app;
    private var _start;
    private var _destination;
    private var _findingStart = false;
    private var _waitingGps = false;
    private var _gpsTimer;
    private var _resultsMenu;

    function initialize(app) {
        _app = app;
        _gpsTimer = new Timer.Timer();
    }

    function begin() {
        _start = null;
        _destination = null;
        var menu = new StyledMenu("Where from?", "ENTUR · NORWAY");
        if (_app.provider(_app.origin) == :norway && _app.origin.locality != null) {
            menu.add("City centre", _app.origin.name, _app.origin);
        }
        menu.add("Use watch GPS", "Share with Entur for this trip", :gps);
        menu.add("Search start", "Address, place or stop", :search);
        showMenu(menu, :start);
    }

    function showMenu(menu, action) {
        WatchUi.pushView(menu, new StyledMenuInput(menu, method(:choose), action), WatchUi.SLIDE_IMMEDIATE);
    }

    function choose(action, value) {
        if (action == :start) {
            if (value == :gps) { startGps(); }
            else if (value == :search) { search(true); }
            else { useStart(value); }
        } else if (action == :destination) {
            _destination = value;
            _app.setJourneyStatus("Finding direct buses", true);
            JourneyEntur.plan(_start, _destination, method(:onPlan));
        } else if (action == :trip) {
            if (value == :maps) { openMaps(); }
            else if (value == :atb) { openAtbTickets(); }
            else { _app.acceptJourney(value); }
        }
    }

    function useStart(place) {
        _start = place;
        search(false);
    }

    function search(findingStart) {
        _findingStart = findingStart;
        var keyboard = new SearchKeyboard(false, "", method(:submit));
        WatchUi.pushView(keyboard, new SearchKeys(keyboard), WatchUi.SLIDE_IMMEDIATE);
    }

    function submit(text, citySearch) {
        var anchor = _findingStart ? _app.origin : _start;
        _app.setJourneyStatus(_findingStart ? "Finding a start" : "Finding destination", true);
        var query = { "q" => text, "layers" => "address,venue,stopPlace", "limit" => "4" };
        if (anchor != null && (!_findingStart || anchor.locality != null) && _app.provider(anchor) == :norway) {
            query["lat"] = anchor.lat.format("%.6f");
            query["lon"] = anchor.lon.format("%.6f");
        }
        Entur.geocode("autocomplete", query, method(:onSearch));
    }

    function onSearch(code, body) {
        if (code != 200 || !(body instanceof Dictionary)) {
            _app.setJourneyStatus("Place search unavailable", false);
            return;
        }
        var matches = Entur.places(body);
        if (matches.size() == 0) {
            _app.setJourneyStatus("No matching places", false);
            return;
        }
        _app.setJourneyStatus("", false);
        var menu = new StyledMenu(_findingStart ? "Choose start" : "Choose destination", "SEARCH RESULTS");
        for (var i = 0; i < matches.size(); i += 1) {
            var place = matches[i];
            menu.add(place.name, place.city, place);
        }
        showMenu(menu, _findingStart ? :start : :destination);
    }

    function onPlan(code, body) {
        var options = code == 200 ? JourneyEntur.journeyOptions(body, _destination.name) : null;
        _app.setJourneyStatus("", false);
        var title = options == null ? "Planner unavailable" : (options.size() == 0 ? "No direct bus found" : "Choose a bus");
        var menu = new StyledMenu(title, _destination.name);
        if (options != null) {
            for (var i = 0; i < options.size(); i += 1) {
                var trip = options[i];
                menu.add("Bus " + trip.line + " · " + trip.direction,
                    clock(trip.departureAt) + " → " + clock(trip.arrivalAt), trip);
            }
        }
        menu.addStayOpen("Open in Google Maps", "Same start and destination", :maps);
        menu.addStayOpen("AtB ticket options", "Continue purchase on your phone", :atb);
        _resultsMenu = menu;
        showMenu(menu, :trip);
    }

    function clock(seconds) {
        var info = Gregorian.info(new Time.Moment(seconds), Time.FORMAT_SHORT);
        return info.hour.format("%02d") + ":" + info.min.format("%02d");
    }

    function openMaps() {
        if (_start == null || _destination == null) {
            _resultsMenu.updateSubtitle(:maps, "Choose a start and destination first");
            return;
        }
        try {
            Communications.openWebPage("https://www.google.com/maps/dir/", {
                "api" => "1",
                "origin" => _start.lat.format("%.6f") + "," + _start.lon.format("%.6f"),
                "destination" => _destination.lat.format("%.6f") + "," + _destination.lon.format("%.6f"),
                "travelmode" => "transit"
            }, null);
            _resultsMenu.updateSubtitle(:maps, "Tap the phone prompt to open Maps");
        } catch (error) {
            _resultsMenu.updateSubtitle(:maps, "Connect Garmin Connect on your phone");
        }
    }

    function openAtbTickets() {
        try {
            Communications.openWebPage("https://www.atb.no/en/ticket/", null, null);
            _resultsMenu.updateSubtitle(:atb, "Tap the phone prompt to open AtB");
        } catch (error) {
            _resultsMenu.updateSubtitle(:atb, "Connect Garmin Connect on your phone");
        }
    }

    function startGps() {
        _app.setJourneyStatus("Finding your position", true);
        _waitingGps = true;
        try {
            _gpsTimer.start(method(:onGpsTimeout), 30000, false);
            Position.enableLocationEvents(Position.LOCATION_ONE_SHOT, method(:onPosition));
        } catch (error) {
            onGpsTimeout();
        }
    }

    function onPosition(info as Position.Info) as Void {
        if (!_waitingGps) { return; }
        stop();
        if (info.position == null || info.accuracy == Position.QUALITY_LAST_KNOWN ||
            info.accuracy == Position.QUALITY_NOT_AVAILABLE) {
            _app.setJourneyStatus("No GPS fix. Search start.", false);
            return;
        }
        var point = info.position.toDegrees();
        _app.setJourneyStatus("", false);
        useStart(new TransitPlace("", "GPS location", point[0], point[1]));
    }

    function onGpsTimeout() as Void {
        stop();
        _app.setJourneyStatus("No GPS fix. Search start.", false);
    }

    function stop() {
        if (!_waitingGps) { return; }
        _waitingGps = false;
        _gpsTimer.stop();
        Position.enableLocationEvents(Position.LOCATION_DISABLE, null);
    }
}
