import Toybox.Application;
import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Timer;
import Toybox.WatchUi;

class TransitApp extends Application.AppBase {
    var origin;
    var stop = null;
    var trips = [];
    var message = "";
    var busy = false;
    var sample = false;
    var showMap = false;
    var tripIndex = 0;
    var notice = "";
    private var _city;
    private var _gpsTimer;
    private var _waitingForGps = false;
    private var _liveSaved;
    private var _demoSaved;
    private var _nearbyLookup = false;
    private var _airportLookup = false;

    function initialize() {
        AppBase.initialize();
        _gpsTimer = new Timer.Timer();
        _liveSaved = new SavedStops("saved-stops");
        _demoSaved = new SavedStops("demo-saved-stops");
        _city = trondheim();
        var saved = Storage.getValue("city");
        if (saved instanceof Array && saved.size() == 5) {
            _city = new TransitPlace(saved[0], saved[1], saved[2], saved[3]);
            _city.locality = saved[4];
        }
        origin = _city;
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        var board = new TransitView(self);
        return [board, new BoardInput(self, board)];
    }

    function onStop(state as Dictionary?) as Void {
        if (_waitingForGps) {
            endGps();
        }
    }

    function menu() {
        if (busy) {
            return;
        }
        var menu = new StyledMenu("More", _city.name);
        if (stop != null) {
            if (!showMap && tripIndex < trips.size() && (sample || trips[tripIndex].routeAvailable())) {
                addItem(menu, "View route", trips[tripIndex].line + " " + trips[tripIndex].destination, :selectedRoute);
            }
            addItem(menu, "Save stop", stop.name, :save);
            addItem(menu, "Refresh departures", null, :refresh);
            addItem(menu, showMap ? "Show departures" : "Show stop map", null, :map);
        }
        addItem(menu, "Saved stops", "Favorites, Home and Work", :saved);
        addItem(menu, "Nearby stops", originLabel(), :nearby);
        addItem(menu, "Search stops", "Stop or station name", :search);
        addItem(menu, "Change city", _city.name, :cities);
        if (provider(_city) == :norway) {
            addItem(menu, "Closest airport", originLabel(), :airport);
        }
        if (provider(_city) != :stockholm) {
            addItem(menu, "Use GPS", "Find stops from your location", :gps);
        }
        addItem(menu, "Sample departures", "Offline preview", :sample);
        addItem(menu, "Data sources", null, :sources);
        showMenu(menu, :actions);
    }

    function actions(action) {
        switch (action) {
            case :nearby: lookup(false); break;
            case :airport: lookup(true); break;
            case :search: textInput(false); break;
            case :cities: citiesMenu(); break;
            case :gps: gpsMenu(); break;
            case :saved: savedMenu(false); break;
            case :demoSaved: savedMenu(true); break;
            case :save: saveMenu(); break;
            case :selectedRoute: openRoute(tripIndex); break;
            case :refresh:
                if (sample) { showSample(stop); }
                else { openStop(stop); }
                break;
            case :map:
                showMap = !showMap;
                WatchUi.requestUpdate();
                break;
            case :sample: sampleMenu(); break;
            case :sources: sources(); break;
        }
    }

    function groups() {
        return sample ? _demoSaved : _liveSaved;
    }

    function stopIsSaved() {
        return stop != null && groups().contains(stop);
    }

    function saveMenu() {
        if (busy || stop == null) { return; }
        var saved = groups();
        var menu = new StyledMenu(sample ? "Save demo stop" : "Save stop", "SHORTCUTS");
        addItem(menu, saved.hasFavorite(stop) ? "Remove favorite" : "Add to favorites", stop.name, :favorite);
        addRole(menu, saved, saved.home, "Home", :home);
        addRole(menu, saved, saved.work, "Work", :work);
        showMenu(menu, :save);
    }

    function addRole(menu, saved, previous, role, action) {
        var title = "Set as " + role;
        if (saved.matches(previous, stop)) {
            title = "Remove " + role;
        } else if (previous != null) {
            title = "Replace " + role;
        }
        addItem(menu, title, previous == null ? stop.name : previous.name, action);
    }

    function changeShortcut(action) {
        if (stop == null || busy) { return; }
        try {
            notice = groups().change(stop, action);
        } catch (error) {
            notice = "Could not save stop";
        }
        WatchUi.requestUpdate();
    }

    function savedMenu(demo) {
        var group = demo ? _demoSaved : _liveSaved;
        var menu = new StyledMenu(demo ? "Demo saved stops" : "Saved stops", "SHORTCUTS");
        if (group.home != null) { addItem(menu, "Home", group.home.name, [group.home, demo]); }
        if (group.work != null) { addItem(menu, "Work", group.work.name, [group.work, demo]); }
        for (var i = 0; i < group.favorites.size(); i += 1) {
            var place = group.favorites[i];
            addItem(menu, place.name, place.city == null ? "Favorite" : "Favorite · " + place.city, [place, demo]);
        }
        if (!group.hasAny()) {
            addItem(menu, "No saved stops yet", "Open a stop, then press top right", :none);
        }
        if (!demo && _demoSaved.hasAny()) {
            addItem(menu, "Demo saved stops", "Offline examples", :demoSaved);
        }
        showMenu(menu, :saved);
    }

    function openSaved(value) {
        if (value == :demoSaved) { savedMenu(true); }
        else if (value instanceof Array) {
            if (value[1]) { showSample(value[0]); }
            else { openStop(value[0]); }
        }
    }

    function citiesMenu() {
        var menu = new StyledMenu("Change city", _city.name);
        var oslo = new TransitPlace("", "Oslo", 59.9138, 10.7522);
        oslo.locality = "KVE:TopographicPlace:0301";
        addItem(menu, "Trondheim", null, trondheim());
        addItem(menu, "Oslo", null, oslo);
        var bergen = new TransitPlace("", "Bergen", 60.3929, 5.3242);
        bergen.locality = "KVE:TopographicPlace:4601";
        var tromso = new TransitPlace("", "Tromsø", 69.6491, 18.9551);
        tromso.locality = "KVE:TopographicPlace:5501";
        addItem(menu, "Bergen", null, bergen);
        addItem(menu, "Tromsø", null, tromso);
        if (internationalCitiesEnabled()) {
            addItem(menu, "Stockholm", "Bus search and departures", stockholm());
            addItem(menu, "Berlin", "Bus stops and routes", berlin());
        }
        addItem(menu, "Search Norway", "Find another town or city", :other);
        showMenu(menu, :city);
    }

    function setCity(city) {
        if (city == :other) {
            textInput(true);
            return;
        }
        _city = city;
        origin = city;
        try {
            Storage.setValue("city", [city.id, city.name, city.lat, city.lon, city.locality]);
        } catch (error) {
            loading("");
            finish("City could not be saved");
            return;
        }
        loading("");
        finish("");
    }

    function textInput(citySearch) {
        var keyboard = new SearchKeyboard(citySearch, "", method(:submitText));
        WatchUi.pushView(keyboard, new SearchKeys(keyboard), WatchUi.SLIDE_IMMEDIATE);
    }

    function submitText(text, citySearch) {
        var length = text.length();
        var start = 0;
        while (start < length && text.substring(start, start + 1).equals(" ")) {
            start += 1;
        }
        while (length > start && text.substring(length - 1, length).equals(" ")) {
            length -= 1;
        }
        if (start == length) {
            return;
        }
        text = text.substring(start, length);
        if (citySearch) {
            loading("Finding cities");
            Entur.cities(text, method(:onCities));
            return;
        }
        var normalized = text.toLower();
        if (provider(_city) == :norway && (normalized.equals("airport") || normalized.equals("airports")
            || normalized.equals("lufthavn") || normalized.equals("flyplass"))) {
            lookup(true);
            return;
        }
        _nearbyLookup = false;
        _airportLookup = false;
        loading("Searching " + _city.name);
        switch (provider(_city)) {
            case :stockholm: Stockholm.search(text, method(:onStops)); break;
            case :berlin: Berlin.search(text, method(:onStops)); break;
            default: Entur.search(origin, text, method(:onStops)); break;
        }
    }

    function lookup(airport) {
        var source = provider(_city);
        if (source == :stockholm) {
            loading("");
            finish("Use Search stops in Stockholm");
            return;
        }
        if (airport && source != :norway) { return; }
        _nearbyLookup = true;
        _airportLookup = airport;
        loading(airport ? "Finding airports" : "Finding bus stops");
        if (source == :berlin) { Berlin.nearby(origin, method(:onStops)); }
        else { Entur.nearby(origin, airport, method(:onStops)); }
    }

    function onCities(code, body) {
        if (!validResponse(code, body, "Entur", false)) { return; }
        placeMenu(Entur.places(body), :city, "Change city", "NORWAY", "No matching cities");
    }

    function onStops(code, body) {
        var source = provider(_city);
        if (!validResponse(code, body, sourceName(source), source == :berlin)) { return; }
        var places;
        switch (source) {
            case :stockholm: places = Stockholm.places(body); break;
            case :berlin: places = Berlin.places(body); break;
            default: places = Entur.places(body); break;
        }
        if (_nearbyLookup) { places = rankNearby(places, origin, 5); }
        var title = _airportLookup ? "Closest airports" : (_nearbyLookup ? "Nearby stops" : "Search results");
        var empty = _nearbyLookup ? "No nearby stops found" : "No matching bus stops";
        placeMenu(places, :stop, title, _nearbyLookup ? originLabel() : _city.name, empty);
    }

    function placeMenu(places, action, title, caption, emptyMessage) {
        if (places.size() == 0) {
            finish(emptyMessage);
            return;
        }
        finish("");
        var menu = new StyledMenu(title, caption);
        for (var index = 0; index < places.size(); index += 1) {
            var place = places[index];
            var subtitle = action == :city || !_nearbyLookup ? place.city : formatDistance(place.distanceFrom(origin));
            addItem(menu, place.name, subtitle, place);
        }
        showMenu(menu, action);
    }

    function startGps() {
        loading("Waiting for GPS");
        _waitingForGps = true;
        try {
            _gpsTimer.start(method(:onGpsTimeout), 30000, false);
            Position.enableLocationEvents(Position.LOCATION_ONE_SHOT, method(:onPosition));
        } catch (error) {
            onGpsTimeout();
        }
    }

    function gpsMenu() {
        var source = provider(_city);
        var menu = new StyledMenu("Use your location?", "NEARBY STOPS");
        addItem(menu, "Share my location", "With " + sourceName(source), :share);
        addItem(menu, "Location use", source == :norway ? "Stop and airport lookup" : "Nearby stops", :none);
        addItem(menu, "Session only", "Change city or exit to clear", :none);
        showMenu(menu, :gps);
    }

    function onPosition(info as Position.Info) as Void {
        if (!_waitingForGps) {
            return;
        }
        var position = info.position;
        endGps();
        if (position == null || info.accuracy == Position.QUALITY_LAST_KNOWN) {
            finish("No fresh GPS fix. Try a city.");
            return;
        }
        var degrees = position.toDegrees();
        origin = new TransitPlace("", "GPS location", degrees[0], degrees[1]);
        lookup(false);
    }

    function onGpsTimeout() as Void {
        endGps();
        finish("No GPS fix. Try a city.");
    }

    function endGps() {
        _waitingForGps = false;
        _gpsTimer.stop();
        Position.enableLocationEvents(Position.LOCATION_DISABLE, null);
    }

    function openStop(selected) {
        loading("Loading departures");
        stop = selected;
        switch (provider(selected)) {
            case :stockholm: Stockholm.departures(selected, method(:onBoard)); break;
            case :berlin: Berlin.departures(selected, method(:onBoard)); break;
            default: Entur.departures(selected, method(:onBoard)); break;
        }
    }

    function onBoard(code, body) {
        var source = provider(stop);
        if (!validResponse(code, body, sourceName(source), false)) { return; }
        if (source != :norway) {
            if (!(body["departures"] instanceof Array)) {
                finish("Departure board unavailable");
                return;
            }
            trips = source == :stockholm ? Stockholm.trips(body) : Berlin.trips(body);
            finish(source == :stockholm ? "No buses in next 15 min" : "No upcoming buses");
            return;
        }
        var data = body["data"];
        var board = data != null ? data["stopPlace"] : null;
        if (board == null || body["errors"] != null) {
            finish("Departure board unavailable");
            return;
        }
        trips = Entur.trips(board);
        finish("No upcoming departures");
    }

    function openRoute(index) {
        if (busy || index < 0 || index >= trips.size()) {
            return;
        }
        var trip = trips[index];
        if (!sample && !trip.routeAvailable()) {
            notice = trip.provider == :stockholm ? "SL has no route details" : "Route details unavailable";
            WatchUi.requestUpdate();
            return;
        }
        var route = new TransitRoute(trip, sample ? sampleRoute(trip) : null);
        WatchUi.pushView(route, new RouteInput(route), WatchUi.SLIDE_IMMEDIATE);
    }

    function sampleRoute(trip) {
        var names;
        if (stop.id.equals("demo:solsiden")) {
            names = ["Prinsens gate", "Søndre gate", "Solsiden", "Buran", "Strindheim"];
        } else if (stop.id.equals("demo:trondheim-s")) {
            names = ["Ila", "Trondheim S", "Solsiden", "Strindheim", "Ranheim"];
        } else if (trip.line.equals("3")) {
            names = ["Hallset", "Munkvoll", "Byåsen skole", "Ila", "Skansen", "Hospitalskirka",
                     "Prinsens gate", "Nidarosdomen", "Samfundet", "Gløshaugen", "Berg studentby", "Moholt", "Lohove"];
        } else if (trip.line.equals("12")) {
            names = ["Dragvoll", "Voll studentby", "Berg studentby", "Gløshaugen", "Samfundet",
                     "Prinsens gate", "Hospitalskirka", "Skansen", "Ila", "Marienborg"];
        } else {
            names = ["Kattem", "Heimdal", "City Syd", "Sluppen", "Lerkendal", "Samfundet",
                     "Prinsens gate", "Søndre gate", "Solsiden", "Buran", "Strindheim"];
        }
        var stops = [];
        var boarding = 0;
        while (boarding < names.size() - 1 && !names[boarding].equals(stop.name)) { boarding += 1; }
        for (var index = 0; index < names.size(); index += 1) {
            var time = trip.time + (index - boarding) * 125;
            var local = Gregorian.info(new Time.Moment(time), Time.FORMAT_SHORT);
            var clock = local.hour.format("%02d") + ":" + local.min.format("%02d");
            stops.add(new RouteStop(names[index], null, null, time, clock, index == boarding, false, false, false));
        }
        return stops;
    }

    function validResponse(code, body, source, list) {
        if (code == 200 && (list ? body instanceof Array : body instanceof Dictionary)) {
            return true;
        }
        finish(code < 0 ? "Check phone and connection" : (code == 200 ? "Invalid data from " + source :
            source + " error " + code.format("%d")));
        return false;
    }

    function loading(status) {
        busy = true;
        sample = false;
        showMap = false;
        stop = null;
        trips = [];
        tripIndex = 0;
        notice = "";
        message = status;
        WatchUi.requestUpdate();
    }

    function finish(status) {
        busy = false;
        message = status;
        WatchUi.requestUpdate();
    }

    function sampleMenu() {
        var menu = new StyledMenu("Sample departures", "OFFLINE DEMO");
        addItem(menu, "Prinsens gate", "Trondheim", samplePlace("demo:prinsens", "Prinsens gate", 63.431034, 10.392007));
        addItem(menu, "Solsiden", "Trondheim", samplePlace("demo:solsiden", "Solsiden", 63.43405, 10.41163));
        addItem(menu, "Trondheim S", "Trondheim", samplePlace("demo:trondheim-s", "Trondheim S", 63.43672, 10.39968));
        showMenu(menu, :sample);
    }

    function samplePlace(id, name, lat, lon) {
        var place = new TransitPlace(id, name, lat, lon);
        place.city = "Trondheim";
        return place;
    }

    function showSample(selected) {
        loading("");
        sample = true;
        stop = selected;
        if (selected.id.equals("demo:solsiden")) {
            trips = [sampleTrip("2", "Strindheim", "", 5, true)];
        } else if (selected.id.equals("demo:trondheim-s")) {
            trips = [sampleTrip("1", "Ranheim", "", 7, false)];
        } else {
            trips = [sampleTrip("3", "Lohove", "P2", 4, true),
                     sampleTrip("12", "Marienborg", "P1", 8, true),
                     sampleTrip("2", "Strindheim", "P2", 13, false)];
        }
        finish("Sample has ended");
    }

    function closeStop() {
        loading("");
        finish("");
    }

    function sampleTrip(line, destination, platform, minutes, realtime) {
        var moment = Time.now().add(new Time.Duration(minutes * 60 - 1));
        var local = Gregorian.info(moment, Time.FORMAT_SHORT);
        var timeText = local.hour.format("%02d") + ":" + local.min.format("%02d");
        return new Departure(line, destination, platform, moment.value(), timeText, realtime);
    }

    function mapOrigin() {
        if (sample) { return trondheim(); }
        if (provider(stop) == provider(_city)) { return origin; }
        if (provider(stop) == :stockholm) { return stockholm(); }
        if (provider(stop) == :berlin) { return berlin(); }
        return null;
    }

    function trondheim() {
        var city = new TransitPlace("", "Trondheim", 63.4305, 10.3951);
        city.locality = "KVE:TopographicPlace:5001";
        return city;
    }

    function addItem(menu, title, subtitle, item) {
        menu.add(title, subtitle, item);
    }

    function stockholm() {
        return new TransitPlace("SL:city", "Stockholm", 59.3293, 18.0686);
    }

    function berlin() {
        return new TransitPlace("BVG:city", "Berlin", 52.5205, 13.4125);
    }

    function provider(place) {
        var id = place.id;
        if (id.length() >= 3 && id.substring(0, 3).equals("SL:")) { return :stockholm; }
        if (id.length() >= 4 && id.substring(0, 4).equals("BVG:")) { return :berlin; }
        return :norway;
    }

    function sourceName(source) {
        if (source == :stockholm) { return "SL"; }
        if (source == :berlin) { return "Berlin feed"; }
        return "Entur";
    }

    function originLabel() {
        return origin == _city ? "From city centre" : "From GPS location";
    }

    function sources() {
        var menu = new StyledMenu("Data sources", "STOPP NORGE");
        addItem(menu, "Norway", "Entur AS · NLOD 2.0", :none);
        if (internationalCitiesEnabled()) {
            addItem(menu, "Stockholm", "SL via Trafiklab.se", :none);
            addItem(menu, "Berlin", "Community BVG REST", :none);
        }
        showMenu(menu, :info);
    }

    function internationalCitiesEnabled() {
        return true;
    }

    function showMenu(menu, action) {
        WatchUi.pushView(menu, new StyledMenuInput(menu, method(:onMenuChoice), action), WatchUi.SLIDE_IMMEDIATE);
    }

    function onMenuChoice(action, value) {
        switch (action) {
            case :city: setCity(value); break;
            case :stop: openStop(value); break;
            case :actions: actions(value); break;
            case :saved: openSaved(value); break;
            case :save: changeShortcut(value); break;
            case :sample: showSample(value); break;
            case :gps: startGps(); break;
        }
    }
}
