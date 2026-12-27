import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class StyledMenu extends WatchUi.View {
    private const TOP = 0.317;
    private const STEP = 0.155;
    private const ROW_HEIGHT = 0.139;
    private const ROWS = 3;
    private var _title;
    private var _caption;
    private var _items = [];
    private var _first = 0;
    private var _selected = 0;
    private var _width = 0;
    private var _height = 0;

    function initialize(title, caption) {
        View.initialize();
        _title = title;
        _caption = caption;
    }

    function add(title, subtitle, value) {
        _items.add([title, subtitle, value]);
    }

    function addStayOpen(title, subtitle, value) {
        _items.add([title, subtitle, value, true]);
    }

    function updateSubtitle(value, subtitle) {
        for (var index = 0; index < _items.size(); index += 1) {
            if (_items[index][2] == value) {
                _items[index][1] = subtitle;
                WatchUi.requestUpdate();
                return;
            }
        }
    }

    function onUpdate(dc as Dc) as Void {
        TransitStyle.clear(dc);
        _width = dc.getWidth();
        _height = dc.getHeight();
        TransitStyle.heading(dc, _width, _height, _caption, _title);
        for (var row = 0; row < ROWS && _first + row < _items.size(); row += 1) {
            var index = _first + row;
            var item = _items[index];
            var y = _height * (TOP + STEP * row);
            var focused = index == _selected;
            var color = focused ? TransitStyle.BACKGROUND : TransitStyle.WHITE;
            TransitStyle.fill(dc, _width * 0.124, y, _width * 0.752, _height * ROW_HEIGHT,
                7, focused ? TransitStyle.GREEN : TransitStyle.PANEL);
            var main = item[1] == null ? 0.070 : 0.038;
            TransitStyle.center(dc, _width / 2, y + _height * main, Graphics.FONT_XTINY,
                item[0], color, _width * 0.71);
            if (item[1] != null) {
                TransitStyle.center(dc, _width / 2, y + _height * 0.103, Graphics.FONT_SYSTEM_XTINY,
                    item[1], focused ? color : TransitStyle.SOFT, _width * 0.71);
            }
        }
        TransitStyle.scrollMarker(dc, _width, _height, TOP, STEP * (ROWS - 1) + ROW_HEIGHT,
            _first, _items.size(), ROWS);
        TransitStyle.footer(dc, 0.50, TransitStyle.ACTION_WIDTH, "Back", :normal);
    }

    function move(delta) {
        var index = _selected + delta;
        if (index < 0 || index >= _items.size()) { return; }
        _selected = index;
        if (_selected < _first) { _first = _selected; }
        else if (_selected >= _first + ROWS) { _first = _selected - ROWS + 1; }
        WatchUi.requestUpdate();
    }

    function activate(callback, action) {
        if (_items.size() == 0 || _items[_selected][2] == :none) { return; }
        var item = _items[_selected];
        var value = item[2];
        var stayOpen = item.size() > 3 && item[3];
        if (!stayOpen) { close(); }
        callback.invoke(action, value);
    }

    function tap(x, y, callback, action) {
        if (_height == 0) { return false; }
        if (TransitStyle.actionHit(x, y, _width, _height, 0.50, TransitStyle.ACTION_WIDTH)) {
            close();
            return true;
        }
        for (var row = 0; row < ROWS && _first + row < _items.size(); row += 1) {
            if (TransitStyle.inside(x, y, _width * 0.124, _height * (TOP + STEP * row),
                _width * 0.752, _height * ROW_HEIGHT)) {
                _selected = _first + row;
                activate(callback, action);
                WatchUi.requestUpdate();
                return true;
            }
        }
        return false;
    }

    function close() {
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    }
}

class StyledMenuInput extends WatchUi.InputDelegate {
    private var _menu;
    private var _callback;
    private var _action;

    function initialize(menu, callback, action) {
        InputDelegate.initialize();
        _menu = menu;
        _callback = callback;
        _action = action;
    }

    function onKey(event as WatchUi.KeyEvent) as Boolean {
        switch (event.getKey()) {
            case WatchUi.KEY_ENTER: _menu.activate(_callback, _action); return true;
            case WatchUi.KEY_UP: _menu.move(-1); return true;
            case WatchUi.KEY_DOWN: _menu.move(1); return true;
            case WatchUi.KEY_ESC: _menu.close(); return true;
        }
        return false;
    }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var point = event.getCoordinates();
        return _menu.tap(point[0], point[1], _callback, _action);
    }

    function onSwipe(event as WatchUi.SwipeEvent) as Boolean {
        switch (event.getDirection()) {
            case WatchUi.SWIPE_UP: _menu.move(1); return true;
            case WatchUi.SWIPE_DOWN: _menu.move(-1); return true;
            case WatchUi.SWIPE_RIGHT: _menu.close(); return true;
        }
        return false;
    }
}
