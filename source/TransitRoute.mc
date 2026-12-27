import Toybox.Communications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

class TransitRoute extends WatchUi.View {
    private var _trip;
    private var _stops = [];
    private var _position = null;
    private var _ticker;
    private var _sample;
    private var _waiting = false;
    private var _closed = false;
    private var _responseTooLarge = false;
    private var _follow = true;
    private var _lastRequest = 0;
    private var _offset = 0;
    private var _active = -1;
    private var _summary = "";
    private var _error = "";
    private var _width = 0;
    private var _height = 0;
    private const ROWS = 3;
    private const ROW_TOP = 0.354;
    private const ROW_STEP = 0.122;
    private const ROW_HEIGHT = 0.111;
    private const UP_ACTION = 0.275;
    private const DOWN_ACTION = 0.725;
    private const ARROW_WIDTH = 0.133;

    function initialize(trip, stops) {
        View.initialize();
        _trip = trip;
        _ticker = new Timer.Timer();
        _sample = stops != null;
        if (_sample) { _stops = stops; }
    }

    function onShow() as Void {
        refresh();
        _ticker.start(method(:tick), 4000, true);
    }

    function onHide() as Void {
        _ticker.stop();
    }

    function tick() as Void {
        var interval = _trip.provider == :berlin ? 90 : 45;
        if (!_sample && Time.now().value() - _lastRequest >= interval) { refresh(); }
        WatchUi.requestUpdate();
    }

    function refresh() {
        if (_sample || _waiting || _closed || _responseTooLarge) { return; }
        if (!_trip.routeAvailable()) {
            _error = "Route unavailable";
            return;
        }
        _waiting = true;
        _lastRequest = Time.now().value();
        if (_trip.provider == :berlin) { Berlin.route(_trip, method(:onRoute)); }
        else { Entur.route(_trip, method(:onRoute)); }
    }

    function onRoute(code, body) {
        if (_closed) { return; }
        if (code == 200 && body instanceof Dictionary && body["errors"] == null) {
            _stops = _trip.provider == :berlin
                ? Berlin.routeStops(body, _trip.boarding)
                : Entur.routeStops(body, _trip.boarding);
            _offset = bounded(_offset);
            _error = "No stop sequence available";
            if (_trip.provider == :norway && _stops.size() > 0) {
                Entur.vehicle(_trip, method(:onVehicle));
                WatchUi.requestUpdate();
                return;
            }
        } else if (code == Communications.NETWORK_RESPONSE_TOO_LARGE) {
            _responseTooLarge = true;
            _error = "Trip too large for watch";
        } else {
            _error = "Could not load route";
        }
        _waiting = false;
        WatchUi.requestUpdate();
    }

    function onVehicle(code, body) {
        if (_closed) { return; }
        _waiting = false;
        _position = code == 200 && body instanceof Dictionary ? Entur.latestPosition(body) : null;
        WatchUi.requestUpdate();
    }

    function progress(now) {
        _active = -1;
        if (_position != null && now - _position[2] <= 90) {
            var cosine = Math.cos(_position[0] * Math.PI / 180);
            var maxDegrees = 1.2 / 111;
            var best = maxDegrees * maxDegrees;
            for (var index = 0; index < _stops.size(); index += 1) {
                var stop = _stops[index];
                if (stop.lat == null || stop.lon == null || stop.cancelled) { continue; }
                var dy = stop.lat - _position[0];
                var dx = (stop.lon - _position[1]) * cosine;
                var squared = dx * dx + dy * dy;
                if (squared < best) {
                    best = squared;
                    _active = index;
                }
            }
            if (_active >= 0) {
                _summary = "Nearest by GPS";
                return;
            }
        }
        for (var index = 0; index < _stops.size(); index += 1) {
            var stop = _stops[index];
            if (!stop.cancelled && !stop.departed && stop.time != null && stop.time >= now) {
                _active = index;
                _summary = _sample ? "Sample route" : (stop.realtime ? "Next by live ETA" : "Next by timetable");
                return;
            }
        }
        _summary = _sample ? "Sample route" : "Route ended";
    }

    function onUpdate(dc as Dc) as Void {
        TransitStyle.clear(dc);
        _width = dc.getWidth();
        _height = dc.getHeight();
        var center = _width / 2;
        TransitStyle.heading(dc, _width, _height, "TRIP STOPS", _trip.line + " " + _trip.destination);
        if (_stops.size() == 0) {
            TransitStyle.center(dc, center, _height * 0.49, Graphics.FONT_TINY, _waiting ? "Loading route" : _error,
                TransitStyle.SOFT, _width * 0.76);
        } else {
            progress(Time.now().value());
            if (_follow) { _offset = bounded(_active - 1); }
            TransitStyle.center(dc, center, _height * 0.311, Graphics.FONT_XTINY, _summary,
                TransitStyle.GREEN, _width * 0.65);
            drawStops(dc);
        }
        if (_offset > 0) { scrollAction(dc, UP_ACTION, -1); }
        TransitStyle.footer(dc, 0.50, TransitStyle.ACTION_WIDTH, "Back", :normal);
        if (_offset + ROWS < _stops.size()) { scrollAction(dc, DOWN_ACTION, 1); }
    }

    function drawStops(dc) {
        var boardingVisible = false;
        for (var row = 0; row < ROWS && _offset + row < _stops.size(); row += 1) {
            var index = _offset + row;
            var stop = _stops[index];
            var top = _height * (ROW_TOP + row * ROW_STEP);
            var y = top + _height * ROW_HEIGHT / 2;
            var current = index == _active;
            if (current) {
                TransitStyle.fill(dc, _width * 0.127, top, _width * 0.746, _height * ROW_HEIGHT, 7, TransitStyle.PANEL);
            }
            dc.setColor(current ? TransitStyle.GREEN : TransitStyle.SOFT, Graphics.COLOR_TRANSPARENT);
            if (row < ROWS - 1 && index + 1 < _stops.size()) {
                dc.drawLine(_width * 0.169, y, _width * 0.169, y + _height * ROW_STEP);
            }
            dc.fillCircle(_width * 0.169, y, _width * (current ? 0.012 : 0.008));
            if (stop.boarding) {
                boardingVisible = true;
                dc.drawCircle(_width * 0.169, y, _width * 0.018);
            }
            var color = current ? TransitStyle.GREEN : TransitStyle.WHITE;
            TransitStyle.text(dc, _width * 0.213, y, Graphics.FONT_XTINY, stop.name, color,
                _width * 0.49, Graphics.TEXT_JUSTIFY_LEFT);
            TransitStyle.center(dc, _width * 0.779, y, Graphics.FONT_XTINY,
                stop.cancelled ? "Skip" : stop.clock, color, _width * 0.155);
        }
        TransitStyle.scrollMarker(dc, _width, _height, ROW_TOP, ROW_STEP * (ROWS - 1) + ROW_HEIGHT,
            _offset, _stops.size(), ROWS);
        if (boardingVisible) {
            TransitStyle.center(dc, _width / 2, _height * 0.753, Graphics.FONT_XTINY,
                "Ring = your stop", TransitStyle.SOFT, _width * 0.67);
        }
    }

    function scrollAction(dc, centerX, direction) {
        TransitStyle.footer(dc, centerX, ARROW_WIDTH, "", :normal);
        var x = _width * centerX;
        var y = _height * (TransitStyle.FOOTER_TOP + TransitStyle.FOOTER_HEIGHT / 2);
        var dx = _width * 0.022;
        var dy = _height * 0.012 * direction;
        dc.setColor(TransitStyle.WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(x - dx, y - dy, x, y + dy);
        dc.drawLine(x, y + dy, x + dx, y - dy);
    }

    function bounded(offset) {
        var limit = _stops.size() - ROWS;
        if (offset < 0 || limit < 0) { return 0; }
        return offset < limit ? offset : limit;
    }

    function scroll(delta) {
        var next = bounded(_offset + delta);
        if (next != _offset) {
            _follow = false;
            _offset = next;
            WatchUi.requestUpdate();
        }
    }

    function tap(x, y) {
        if (_offset > 0 && TransitStyle.actionHit(x, y, _width, _height, UP_ACTION, ARROW_WIDTH)) {
            scroll(-1);
            return true;
        }
        if (_offset + ROWS < _stops.size() && TransitStyle.actionHit(x, y, _width, _height, DOWN_ACTION, ARROW_WIDTH)) {
            scroll(1);
            return true;
        }
        if (TransitStyle.actionHit(x, y, _width, _height, 0.50, TransitStyle.ACTION_WIDTH)) {
            close();
            return true;
        }
        return false;
    }

    function close() {
        _closed = true;
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    }
}

class RouteInput extends WatchUi.BehaviorDelegate {
    private var _route;

    function initialize(route) {
        BehaviorDelegate.initialize();
        _route = route;
    }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var point = event.getCoordinates();
        return _route.tap(point[0], point[1]);
    }

    function onSwipe(event as WatchUi.SwipeEvent) as Boolean {
        if (event.getDirection() == WatchUi.SWIPE_UP) { return onNextPage(); }
        if (event.getDirection() == WatchUi.SWIPE_DOWN) { return onPreviousPage(); }
        return false;
    }

    function onNextPage() as Boolean {
        _route.scroll(1);
        return true;
    }

    function onPreviousPage() as Boolean {
        _route.scroll(-1);
        return true;
    }

    function onBack() as Boolean {
        _route.close();
        return true;
    }
}
