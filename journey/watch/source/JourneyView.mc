import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Timer;
import Toybox.WatchUi;

class JourneyView extends WatchUi.View {
    private const BACK_X = 0.329;
    private const BACK_W = 0.230;
    private const NEXT_X = 0.645;
    private const NEXT_W = 0.300;
    private const ROWS = 3;
    private const LIST_TOP = 0.528;
    private const ROW_STEP = 0.078;
    private const ROW_HEIGHT = 0.070;

    private var _trip;
    private var _timer;
    private var _width = 0;
    private var _height = 0;
    private var _offset = 0;
    private var _follow = true;
    private var _lastRequestAt = null;
    private var _refreshing = false;
    private var _visible = false;

    function initialize(trip) {
        View.initialize();
        _trip = trip;
        _timer = new Timer.Timer();
    }

    function onShow() as Void {
        _visible = true;
        refresh();
        _timer.start(method(:refresh), 4000, true);
    }

    function onHide() as Void {
        _visible = false;
        _timer.stop();
    }

    function refresh() as Void {
        if (!_visible) { return; }
        if (_trip.phase == :waiting || (!_trip.isSample && _trip.checksBus())) { WatchUi.requestUpdate(); }
        if (_trip.isSample || !_trip.checksBus() || _trip.legId == null || _refreshing) { return; }
        var now = Time.now().value();
        var last = _lastRequestAt != null ? _lastRequestAt : _trip.updatedAt;
        if (last != null && now >= last && now - last < 60) { return; }
        _lastRequestAt = now;
        _refreshing = true;
        JourneyEntur.refresh(_trip, method(:onBusRefresh));
    }

    function onBusRefresh(code, body) {
        _refreshing = false;
        if (_visible && _trip.checksBus()) {
            JourneyEntur.applyRefresh(_trip, code, body);
            WatchUi.requestUpdate();
        }
    }

    function onUpdate(dc as Dc) as Void {
        TransitStyle.clear(dc);
        _width = dc.getWidth();
        _height = dc.getHeight();

        TransitStyle.footer(dc, BACK_X, BACK_W, "Back", :normal);
        if (_trip.boardingCancelled() || _trip.alightingSkipped()) {
            drawAlert(dc);
            return;
        }
        var action = "Next step";
        switch (_trip.phase) {
            case :walkTo:
            case :walkFrom:
                drawWalk(dc);
                break;
            case :waiting:
                drawWaiting(dc);
                action = "Board bus";
                break;
            case :boarding:
                heading(dc, "Board bus " + _trip.line);
                card(dc, _trip.stops[0].name, "Toward " + _trip.direction);
                center(dc, 0.590, arrival(), TransitStyle.SOFT);
                action = "On board";
                break;
            case :riding:
                drawRide(dc, false);
                action = "Next stop";
                break;
            case :alighting:
                drawRide(dc, true);
                action = "Got off";
                break;
            case :arrived:
                heading(dc, "Arrived");
                card(dc, _trip.destination, null);
                action = _trip.isSample ? "Restart" : "Done";
                break;
        }

        TransitStyle.footer(dc, NEXT_X, NEXT_W, action, :active);
    }

    function drawAlert(dc) {
        heading(dc, "Trip changed");
        if (_trip.boardingCancelled()) {
            card(dc, "Bus cancelled", "Line " + _trip.line + " to " + _trip.direction);
        } else {
            card(dc, "Stop skipped", _trip.stops[_trip.stops.size() - 1].name);
        }
        var advice = _trip.beforeBoarding() ? "Plan a new trip" : "Check with the driver";
        center(dc, 0.587, advice, TransitStyle.WHITE);
        TransitStyle.footer(dc, NEXT_X, NEXT_W, "Paused", :disabled);
    }

    function heading(dc, title) {
        var label = _trip.isSample ? "SAMPLE JOURNEY" : "TRIP PLAN";
        TransitStyle.heading(dc, _width, _height, label, title);
    }

    function center(dc, y, value, color) {
        TransitStyle.center(dc, _width / 2, y * _height, Graphics.FONT_XTINY, value, color, _width * 0.76);
    }

    function card(dc, main, detail) {
        TransitStyle.fill(dc, _width * 0.154, _height * 0.290, _width * 0.692, _height * 0.166, 9, TransitStyle.PANEL);
        var y = detail == null ? 0.374 : 0.343;
        TransitStyle.center(dc, _width / 2, y * _height, Graphics.FONT_TINY, main, TransitStyle.GREEN, _width * 0.635);
        if (detail != null) {
            TransitStyle.center(dc, _width / 2, _height * 0.415, Graphics.FONT_XTINY, detail,
                TransitStyle.WHITE, _width * 0.635);
        }
    }

    function drawWaiting(dc) {
        heading(dc, "Bus " + _trip.line + " to " + _trip.direction);
        var time = _trip.departureAt;
        var main = time == null ? "Check departures" : due(time - Time.now().value());
        card(dc, main, _trip.stops[0].name);
        if (time != null) {
            center(dc, 0.535, timeKind(_trip.stops[0]) + " " + clock(time), TransitStyle.SOFT);
        }
        center(dc, 0.638, arrival(), TransitStyle.WHITE);
    }

    function drawRide(dc, alighting) {
        var stop = _trip.stops[_trip.stopIndex];
        var remaining = _trip.stopsRemaining();
        heading(dc, alighting ? "Get off here" : stop.name);
        var main = alighting ? stop.name : remaining.format("%d") + (remaining == 1 ? " stop left" : " stops left");
        card(dc, main, arrival());
        var label = "Bus " + _trip.line;
        if (stop.time != null) { label += " · " + clock(stop.time) + (_trip.isSample ? "" : " " + timeKind(stop)); }
        center(dc, 0.493, label, TransitStyle.SOFT);
        drawStops(dc);
    }

    function drawStops(dc) {
        if (_follow) { _offset = bounded(_trip.stopIndex - 1); }
        var count = _trip.stops.size();
        var last = _offset + ROWS < count ? _offset + ROWS : count;
        for (var i = _offset; i < last; i += 1) {
            var top = _height * (LIST_TOP + (i - _offset) * ROW_STEP);
            var y = top + _height * ROW_HEIGHT / 2;
            var active = i == _trip.stopIndex;
            var color = active ? TransitStyle.GREEN : TransitStyle.SOFT;
            if (active) {
                TransitStyle.fill(dc, _width * 0.135, top, _width * 0.73, _height * ROW_HEIGHT, 6, TransitStyle.ROW);
            }
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(_width * 0.170, y, active ? 4 : 2);
            var stop = _trip.stops[i];
            var timing = stop.cancelled ? "Skipped" : (stop.time == null ? null : clock(stop.time));
            var width = timing == null ? 0.63 : 0.47;
            TransitStyle.text(dc, _width * 0.205, y, Graphics.FONT_XTINY, stop.name, color,
                width * _width, Graphics.TEXT_JUSTIFY_LEFT);
            if (timing != null) {
                TransitStyle.text(dc, _width * 0.84, y, Graphics.FONT_XTINY, timing,
                    color, _width * 0.16, Graphics.TEXT_JUSTIFY_RIGHT);
            }
        }
        TransitStyle.scrollMarker(dc, _width, _height, LIST_TOP, ROW_STEP * ROWS,
            _offset, _trip.stops.size(), ROWS);
    }

    function drawWalk(dc) {
        var steps = _trip.walkingSteps();
        var step = steps[_trip.walkIndex];
        var target = _trip.phase == :walkTo ? _trip.stops[0].name : _trip.destination;
        heading(dc, step.action);
        var distance = step.meters == null ? null : formatMeters(step.meters);
        var nextIndex = _trip.walkIndex + 1;
        if (!_trip.isSample && nextIndex < steps.size() && step.meters != null && step.meters > 0) {
            var next = steps[nextIndex];
            card(dc, step.street != null ? step.street : "Follow the route", null);
            center(dc, 0.521, "In " + distance + ", " + next.action.toLower(), TransitStyle.GREEN);
            if (next.street != null) { center(dc, 0.604, next.street, TransitStyle.SOFT); }
        } else {
            if (distance == null) { card(dc, step.street != null ? step.street : "Follow the route", null); }
            else { card(dc, (_trip.isSample ? "In " : "Walk ") + distance, step.street); }
            center(dc, 0.516, target, TransitStyle.WHITE);
            var which = nextIndex.format("%d") + "/" + steps.size().format("%d");
            center(dc, 0.610, "Walking step " + which, TransitStyle.SOFT);
        }
        center(dc, 0.694, arrival(), TransitStyle.SOFT);
    }

    function arrival() {
        return _trip.arrivalAt == null ? "Arrival unavailable" : "Arrive " + clock(_trip.arrivalAt);
    }

    function timeKind(stop) {
        if (_trip.isSample) { return "Sample"; }
        if (!stop.realtime) { return "Scheduled"; }
        var age = _trip.updatedAt == null ? -1 : Time.now().value() - _trip.updatedAt;
        return age >= 0 && age <= 120 ? "Live ETA" : "Last ETA";
    }

    function due(seconds) {
        if (seconds < -60) { return "Check departures"; }
        if (seconds <= 0) { return "Due now"; }
        return Math.ceil(seconds / 60.0).toNumber().format("%d") + " min";
    }

    function formatMeters(meters) {
        return meters >= 1000 ? (meters / 1000.0).format("%.1f") + " km" : meters.toNumber().format("%d") + " m";
    }

    function clock(seconds) {
        var local = Gregorian.info(new Time.Moment(seconds), Time.FORMAT_SHORT);
        return local.hour.format("%02d") + ":" + local.min.format("%02d");
    }

    function bounded(offset) {
        var limit = _trip.stops.size() - ROWS;
        if (offset < 0 || limit < 0) { return 0; }
        return offset < limit ? offset : limit;
    }

    function scroll(delta) {
        if (_trip.phase != :riding && _trip.phase != :alighting) { return false; }
        var offset = bounded(_offset + delta);
        if (_offset != offset) {
            _offset = offset;
            _follow = false;
            WatchUi.requestUpdate();
        }
        return true;
    }

    function select() {
        if (_trip.boardingCancelled() || _trip.alightingSkipped()) { return; }
        if (_trip.phase == :arrived) {
            if (!_trip.isSample) { close(); return; }
            _trip.restartSample();
        } else {
            _trip.advance();
        }
        _follow = true;
        WatchUi.requestUpdate();
    }

    function tap(x, y) {
        if (TransitStyle.actionHit(x, y, _width, _height, BACK_X, BACK_W)) {
            close();
            return true;
        }
        if (TransitStyle.actionHit(x, y, _width, _height, NEXT_X, NEXT_W)) {
            select();
            return true;
        }
        return false;
    }

    function close() {
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    }
}

class JourneyInput extends WatchUi.InputDelegate {
    private var _view;

    function initialize(view) {
        InputDelegate.initialize();
        _view = view;
    }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var point = event.getCoordinates();
        return _view.tap(point[0], point[1]);
    }

    function onKey(event as WatchUi.KeyEvent) as Boolean {
        switch (event.getKey()) {
            case WatchUi.KEY_ENTER: _view.select(); return true;
            case WatchUi.KEY_ESC: _view.close(); return true;
            case WatchUi.KEY_UP: return _view.scroll(-1);
            case WatchUi.KEY_DOWN: return _view.scroll(1);
        }
        return false;
    }

    function onSwipe(event as WatchUi.SwipeEvent) as Boolean {
        switch (event.getDirection()) {
            case WatchUi.SWIPE_UP: return _view.scroll(1);
            case WatchUi.SWIPE_DOWN: return _view.scroll(-1);
            case WatchUi.SWIPE_RIGHT: _view.close(); return true;
        }
        return false;
    }
}
