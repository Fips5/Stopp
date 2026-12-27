import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

module TransitStyle {
    const GREEN = 0xbff086;
    const SOFT = 0xa6c2ad;
    const WHITE = 0xf2f8ee;
    const BACKGROUND = 0x101c17;
    const PANEL = 0x20392c;
    const ROW = 0x172b22;
    const TRACK = 0x355344;
    const FOOTER_TOP = 0.805;
    const FOOTER_HEIGHT = 0.089;
    const ACTION_WIDTH = 0.255;
    const LEFT_ACTION = 0.34;
    const RIGHT_ACTION = 0.66;

    function clear(dc) {
        dc.setColor(WHITE, BACKGROUND);
        dc.clear();
    }

    function fill(dc, x, y, width, height, radius, color) {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x, y, width, height, radius);
    }

    function center(dc, x, y, font, value, color, maxWidth) {
        text(dc, x, y, font, value, color, maxWidth, Graphics.TEXT_JUSTIFY_CENTER);
    }

    function caption(dc, layoutWidth, layoutHeight, value) {
        center(dc, layoutWidth / 2, layoutHeight * 0.128, Graphics.FONT_XTINY, value, SOFT, layoutWidth * 0.67);
    }

    function heading(dc, layoutWidth, layoutHeight, section, title) {
        caption(dc, layoutWidth, layoutHeight, section);
        center(dc, layoutWidth / 2, layoutHeight * 0.224, Graphics.FONT_TINY, title, WHITE, layoutWidth * 0.76);
    }

    function button(dc, left, top, width, height, value, mode) {
        var selected = mode == :active;
        var foreground = selected ? BACKGROUND : WHITE;
        if (mode == :accent) { foreground = GREEN; }
        else if (mode == :disabled || mode == :focusDisabled) { foreground = SOFT; }
        fill(dc, left, top, width, height, 7, selected ? GREEN : PANEL);
        if (mode == :focusDisabled) {
            dc.setColor(GREEN, Graphics.COLOR_TRANSPARENT);
            dc.drawRoundedRectangle(left, top, width, height, 7);
        }
        center(dc, left + width / 2, top + height / 2, Graphics.FONT_XTINY, value, foreground, width * 0.96);
    }

    function footer(dc, centerX, width, value, mode) {
        var w = dc.getWidth();
        var h = dc.getHeight();
        button(dc, w * (centerX - width / 2), h * FOOTER_TOP, w * width, h * FOOTER_HEIGHT, value, mode);
    }

    function actionHit(x, y, layoutWidth, layoutHeight, centerX, width) {
        return inside(x, y, layoutWidth * (centerX - width / 2), layoutHeight * FOOTER_TOP,
            layoutWidth * width, layoutHeight * FOOTER_HEIGHT);
    }

    function inside(x, y, left, top, width, height) {
        return x >= left && x < left + width && y >= top && y < top + height;
    }

    function scrollMarker(dc, layoutWidth, layoutHeight, top, height, offset, count, visible) {
        if (count <= visible) { return; }
        var y = layoutHeight * top;
        var x = layoutWidth * 0.91;
        var track = layoutHeight * height;
        var part = track / count;
        fill(dc, x, y, 3, track, 1, TRACK);
        fill(dc, x, y + part * offset, 3, part * visible, 1, SOFT);
    }

    function text(dc, x, y, font, value, color, maxWidth, justify) {
        var clipped = value;
        var limit = value.length();
        while (limit > 1 && dc.getTextWidthInPixels(clipped, font) > maxWidth) {
            limit -= 1;
            clipped = value.substring(0, limit) + "…";
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, clipped, justify | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

class TransitView extends WatchUi.View {
    private const GREEN = 0xbff086;
    private const SOFT = 0xa6c2ad;
    private const WHITE = 0xf2f8ee;
    private const BACKGROUND = 0x101c17;
    private var _app;
    private var _ticker;
    private var _first = 0;
    private var _visible = 0;
    private var _width = 0;
    private var _height = 0;
    private var _reportedReady = false;
    private var _homeFocus = 0;
    private const ROWS = 3;
    private const TOP = 0.343;
    private const STEP = 0.122;
    private const ROW_HEIGHT = 0.111;
    private const HOME_TOP = 0.31;
    private const HOME_STEP = 0.118;
    private const HOME_HEIGHT = 0.103;
    private const HOME_LEFT = 0.167;
    private const HOME_WIDTH = 0.666;
    private const BOARD_LEFT = 0.109;
    private const BOARD_WIDTH = 0.782;
    private var _homeTitles = ["Nearby stops", "Search stops", "Saved stops", "Change city"];

    function initialize(app) {
        View.initialize();
        _app = app;
        _ticker = new Timer.Timer();
    }

    function onShow() as Void {
        _ticker.start(method(:tick), 4000, true);
    }

    function onHide() as Void {
        _ticker.stop();
    }

    function tick() as Void {
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Dc) as Void {
        TransitStyle.clear(dc);
        var width = dc.getWidth();
        var height = dc.getHeight();
        _width = width;
        _height = height;
        if (_app.busy) {
            TransitStyle.caption(dc, width, height, "STOPP NORGE");
            label(dc, width / 2, height * 0.49, Graphics.FONT_TINY, _app.message, WHITE, width * 0.82);
            return;
        }
        if (_app.stop == null) {
            drawHome(dc, width, height);
            if (!_reportedReady) {
                _reportedReady = true;
                System.println("Stopp Norge: home screen drawn");
            }
            return;
        }
        var caption = _app.showMap ? "STOP MAP" : "DEPARTURES";
        if (_app.sample) {
            caption = _app.showMap ? "SAMPLE MAP" : "SAMPLE DATA";
        }
        TransitStyle.heading(dc, width, height, caption, _app.stop.name);
        if (_app.showMap) {
            map(dc, width, height);
        } else {
            board(dc, width, height);
        }
        var saved = _app.stopIsSaved();
        TransitStyle.footer(dc, TransitStyle.LEFT_ACTION, TransitStyle.ACTION_WIDTH,
            saved ? "Saved" : "Save", saved ? :active : :accent);
        TransitStyle.footer(dc, TransitStyle.RIGHT_ACTION, TransitStyle.ACTION_WIDTH,
            _app.showMap ? "Back" : "More", :normal);
    }

    function drawHome(dc, width, height) {
        TransitStyle.heading(dc, width, height, "STOPP NORGE",
            _app.message.length() == 0 ? _app.origin.name : _app.message);
        for (var i = 0; i < _homeTitles.size(); i += 1) {
            var top = height * (HOME_TOP + i * HOME_STEP);
            TransitStyle.button(dc, width * HOME_LEFT, top, width * HOME_WIDTH, height * HOME_HEIGHT,
                _homeTitles[i], i == _homeFocus ? :active : :normal);
        }
        TransitStyle.footer(dc, 0.50, TransitStyle.ACTION_WIDTH, "More", _homeFocus == _homeTitles.size() ? :active : :normal);
    }

    function board(dc, width, height) {
        var mid = width / 2;
        var now = Time.now().value();
        var first = firstUpcoming(now);
        var count = _app.trips.size();
        var index = _app.tripIndex < first ? first : _app.tripIndex;
        _app.tripIndex = index;
        if (index >= count) {
            _visible = 0;
            label(dc, mid, height * 0.50, Graphics.FONT_XTINY, _app.message, SOFT, width * 0.82);
            if (_app.notice.length() > 0) {
                label(dc, mid, height * 0.745, Graphics.FONT_XTINY, _app.notice, GREEN, width * 0.72);
            }
            return;
        }
        var lastStart = count - ROWS > first ? count - ROWS : first;
        if (_first < first) { _first = first; }
        else if (_first > lastStart) { _first = lastStart; }
        if (index < _first) { _first = index; }
        else if (index >= _first + ROWS) { _first = index - ROWS + 1; }
        _visible = count - _first < ROWS ? count - _first : ROWS;
        label(dc, width * 0.22, height * 0.307, Graphics.FONT_XTINY, "Route", SOFT, width * 0.20);
        label(dc, width * 0.51, height * 0.307, Graphics.FONT_XTINY, "Destination", SOFT, width * 0.37);
        label(dc, width * 0.79, height * 0.307, Graphics.FONT_XTINY, "Due", SOFT, width * 0.17);
        for (var row = 0; row < _visible; row += 1) {
            var trip = _app.trips[_first + row];
            var y = height * (TOP + row * STEP);
            var active = _first + row == index;
            var centerY = y + height * ROW_HEIGHT / 2;
            TransitStyle.fill(dc, width * BOARD_LEFT, y, width * BOARD_WIDTH, height * ROW_HEIGHT,
                7, active ? TransitStyle.PANEL : TransitStyle.ROW);
            TransitStyle.button(dc, width * 0.139, centerY - height * 0.040, width * 0.153, height * 0.080,
                trip.line, _app.sample || trip.routeAvailable() ? :active : :normal);
            TransitStyle.text(dc, width * 0.325, centerY, Graphics.FONT_XTINY, trip.destination,
                WHITE, width * 0.397, Graphics.TEXT_JUSTIFY_LEFT);
            var seconds = trip.time - now;
            var wait = seconds > 0 ? ((seconds + 59) / 60).format("%d") + "m" : "Due";
            label(dc, width * 0.796, centerY, Graphics.FONT_XTINY, wait, GREEN, width * 0.155);
        }
        TransitStyle.scrollMarker(dc, width, height, TOP, STEP * (ROWS - 1) + ROW_HEIGHT,
            _first - first, count - first, ROWS);
        var focused = _app.trips[index];
        var status = focused.realtime ? (_app.sample ? "Sample" : "Live ETA") : "Scheduled";
        var details = focused.clock + " · " + status;
        if (focused.platform != null && focused.platform.length() > 0) { details += " · " + focused.platform; }
        var notice = _app.notice;
        label(dc, mid, height * 0.748, Graphics.FONT_XTINY, notice.length() > 0 ? notice : details,
            notice.length() > 0 ? GREEN : SOFT, width * 0.70);
    }

    function firstUpcoming(now) {
        var first = 0;
        while (first < _app.trips.size() && _app.trips[first].time < now - 30) {
            first += 1;
        }
        return first;
    }

    function move(delta) {
        if (_app.busy) { return; }
        if (_app.stop == null) {
            var actions = _homeTitles.size() + 1;
            _homeFocus = (_homeFocus + delta + actions) % actions;
            WatchUi.requestUpdate();
            return;
        }
        var first = firstUpcoming(Time.now().value());
        var next = (_app.tripIndex < first ? first : _app.tripIndex) + delta;
        if (!_app.showMap && next >= first && next < _app.trips.size()) {
            _app.tripIndex = next;
            _app.notice = "";
            WatchUi.requestUpdate();
        }
    }

    function select() {
        if (_app.busy) { return; }
        if (_app.stop != null) {
            _app.saveMenu();
            return;
        }
        switch (_homeFocus) {
            case 0: _app.actions(:nearby); break;
            case 1: _app.actions(:search); break;
            case 2: _app.actions(:saved); break;
            case 3: _app.actions(:cities); break;
            default: _app.menu(); break;
        }
    }

    function tap(x, y) {
        if (_app.busy || _height == 0) { return false; }
        if (_app.stop == null) {
            for (var index = 0; index < _homeTitles.size(); index += 1) {
                if (TransitStyle.inside(x, y, _width * HOME_LEFT, _height * (HOME_TOP + index * HOME_STEP),
                    _width * HOME_WIDTH, _height * HOME_HEIGHT)) {
                    _homeFocus = index;
                    select();
                    return true;
                }
            }
            if (TransitStyle.actionHit(x, y, _width, _height, 0.50, TransitStyle.ACTION_WIDTH)) {
                _homeFocus = _homeTitles.size();
                _app.menu();
                return true;
            }
            return false;
        }
        if (TransitStyle.actionHit(x, y, _width, _height, TransitStyle.LEFT_ACTION, TransitStyle.ACTION_WIDTH)) {
            _app.saveMenu();
            return true;
        }
        if (TransitStyle.actionHit(x, y, _width, _height, TransitStyle.RIGHT_ACTION, TransitStyle.ACTION_WIDTH)) {
            if (_app.showMap) { back(); } else { _app.menu(); }
            return true;
        }
        if (!_app.showMap) {
            for (var row = 0; row < _visible; row += 1) {
                if (TransitStyle.inside(x, y, _width * BOARD_LEFT, _height * (TOP + row * STEP),
                    _width * BOARD_WIDTH, _height * ROW_HEIGHT)) {
                    _app.tripIndex = _first + row;
                    _app.notice = "";
                    _app.openRoute(_app.tripIndex);
                    return true;
                }
            }
        }
        return false;
    }

    function back() {
        if (_app.showMap) {
            _app.showMap = false;
            _app.notice = "";
            WatchUi.requestUpdate();
            return true;
        }
        if (_app.stop != null && !_app.busy) {
            _app.closeStop();
            return true;
        }
        return false;
    }

    function map(dc, width, height) {
        var origin = _app.mapOrigin();
        var stop = _app.stop;
        var lon = origin == null ? 0 : (stop.lon - origin.lon) * Math.cos(origin.lat * Math.PI / 180);
        var lat = origin == null ? 0 : stop.lat - origin.lat;
        var max = lon.abs() > lat.abs() ? lon.abs() : lat.abs();
        var scale = max > 0 ? height * 0.10 / max : 0;
        var x = width / 2;
        var y = height * 0.51;
        var dx = lon * scale;
        var dy = -lat * scale;
        dc.setColor(0x355344, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(x, y, height * 0.13);
        dc.drawCircle(x, y, height * 0.17);
        dc.setColor(GREEN, Graphics.COLOR_TRANSPARENT);
        if (origin != null) { dc.drawLine(x - dx, y - dy, x + dx, y + dy); }
        dc.fillCircle(x + dx, y + dy, 5);
        dc.setColor(SOFT, Graphics.COLOR_TRANSPARENT);
        if (max > 0) { dc.fillCircle(x - dx, y - dy, 3); }
        label(dc, width * 0.25, height * 0.43, Graphics.FONT_XTINY, "N", SOFT, width * 0.12);
        var footer = origin == null ? "No local reference" : formatDistance(stop.distanceFrom(origin)) + " straight-line";
        if (_app.notice.length() > 0) { footer = _app.notice; }
        label(dc, x, height * 0.745, Graphics.FONT_XTINY, footer, SOFT, width * 0.76);
    }

    function label(dc, x, y, font, value, color, maxWidth) {
        TransitStyle.center(dc, x, y, font, value, color, maxWidth);
    }
}

class BoardInput extends WatchUi.BehaviorDelegate {
    private var _app;
    private var _view;

    function initialize(app, view) {
        BehaviorDelegate.initialize();
        _app = app;
        _view = view;
    }

    function onSelect() as Boolean {
        // Leave physical Enter and coordinate taps available to their own handlers.
        return false;
    }

    function onKey(event as WatchUi.KeyEvent) as Boolean {
        if (event.getKey() == WatchUi.KEY_ENTER) {
            _view.select();
            return true;
        }
        return false;
    }

    function onMenu() as Boolean {
        _app.menu();
        return true;
    }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var point = event.getCoordinates();
        return _view.tap(point[0], point[1]);
    }

    function onSwipe(event as WatchUi.SwipeEvent) as Boolean {
        if (event.getDirection() == WatchUi.SWIPE_UP) { return onNextPage(); }
        if (event.getDirection() == WatchUi.SWIPE_DOWN) { return onPreviousPage(); }
        return false;
    }

    function onNextPage() as Boolean {
        _view.move(1);
        return true;
    }

    function onPreviousPage() as Boolean {
        _view.move(-1);
        return true;
    }

    function onBack() as Boolean {
        return _view.back();
    }
}
