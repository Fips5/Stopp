import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

class SearchKeyboard extends WatchUi.View {
    private const SEARCH = 12;
    private const BACK = 13;
    private const DELETE = 11;
    private const CYCLE_MS = 1050;
    private const MAX_LENGTH = 60;
    private const KEY_WIDTH = 0.216;
    private const KEY_HEIGHT = 0.099;
    private const FIRST_KEY = 0.16;
    private const FIRST_ROW = 0.305;
    private const COLUMN_STEP = 0.232;
    private const ROW_STEP = 0.113;
    private var _letters = ["123", "ABC", "DEF", "GHI", "JKL", "MNO", "PQRS", "TUV", "WXYZ", "ÆØÅ", "Space", "Del"];
    private var _groups = ["", "abc", "def", "ghi", "jkl", "mno", "pqrs", "tuv", "wxyz", "æøåäöüß"];
    private var _numbers = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "ABC", "0", "Del"];
    private var _text;
    private var _city;
    private var _submit;
    private var _numeric = false;
    private var _focus = 1;
    private var _showFocus;
    private var _lastKey = -1;
    private var _lastTap = 0;
    private var _letter = 0;
    private var _width = 0;
    private var _height = 0;

    function initialize(city, initial, submit) {
        View.initialize();
        _city = city;
        _text = initial.length() > MAX_LENGTH ? initial.substring(0, MAX_LENGTH) : initial;
        _submit = submit;
        _showFocus = !System.getDeviceSettings().isTouchScreen;
    }

    function onLayout(dc as Dc) as Void {
        _width = dc.getWidth();
        _height = dc.getHeight();
    }

    function keyX(index) {
        return _width * (FIRST_KEY + (index % 3) * COLUMN_STEP);
    }

    function keyY(index) {
        return _height * (FIRST_ROW + (index / 3) * ROW_STEP);
    }

    function onUpdate(dc as Dc) as Void {
        TransitStyle.clear(dc);
        var center = _width / 2;
        var font = Graphics.FONT_XTINY;
        TransitStyle.caption(dc, _width, _height, _city ? "CHOOSE CITY" : "FIND A STOP");
        TransitStyle.fill(dc, _width * 0.15, _height * 0.175, _width * 0.70, _height * 0.104, 9, TransitStyle.PANEL);
        var display = _text;
        var color = TransitStyle.WHITE;
        if (display.length() == 0) {
            display = _city ? "Enter city" : "Enter stop";
            color = TransitStyle.SOFT;
        }
        if (display.length() > 20) {
            display = display.substring(display.length() - 20, display.length());
        }
        while (display.length() > 1 && dc.getTextWidthInPixels(display, font) > _width * 0.63) {
            display = display.substring(1, display.length());
        }
        TransitStyle.center(dc, center, _height * 0.227, font, display, color, _width * 0.65);

        var labels = _numeric ? _numbers : _letters;
        var width = _width * KEY_WIDTH;
        var height = _height * KEY_HEIGHT;
        for (var index = 0; index < SEARCH; index += 1) {
            var x = keyX(index);
            var y = keyY(index);
            var focused = _showFocus && _focus == index;
            TransitStyle.button(dc, x, y, width, height, labels[index], focused ? :active : :normal);
        }

        var enabled = _text.length() > 0;
        var searchMode = enabled ? :accent : :disabled;
        if (_showFocus && _focus == SEARCH) {
            searchMode = enabled ? :active : :focusDisabled;
        } else if (enabled && !_showFocus) {
            searchMode = :active;
        }
        TransitStyle.footer(dc, TransitStyle.LEFT_ACTION, TransitStyle.ACTION_WIDTH, "Back",
            _showFocus && _focus == BACK ? :active : :normal);
        TransitStyle.footer(dc, TransitStyle.RIGHT_ACTION, TransitStyle.ACTION_WIDTH, "Search", searchMode);
    }

    function tap(x, y) {
        var width = _width * KEY_WIDTH;
        var height = _height * KEY_HEIGHT;
        for (var index = 0; index < SEARCH; index += 1) {
            if (TransitStyle.inside(x, y, keyX(index), keyY(index), width, height)) {
                _showFocus = false;
                _focus = index;
                press(index);
                return true;
            }
        }
        if (TransitStyle.actionHit(x, y, _width, _height, TransitStyle.LEFT_ACTION, TransitStyle.ACTION_WIDTH)) {
            press(BACK);
            return true;
        }
        if (TransitStyle.actionHit(x, y, _width, _height, TransitStyle.RIGHT_ACTION, TransitStyle.ACTION_WIDTH)) {
            press(SEARCH);
            return true;
        }
        return false;
    }

    function move(step) {
        _showFocus = true;
        _focus = (_focus + step + BACK + 1) % (BACK + 1);
        _lastKey = -1;
        WatchUi.requestUpdate();
    }

    function enter() {
        press(_showFocus ? _focus : SEARCH);
    }

    function press(index) {
        if (index == BACK) {
            close();
            return;
        }
        if (index == SEARCH) {
            _lastKey = -1;
            if (_text.length() > 0) {
                close();
                _submit.invoke(_text, _city);
            }
            return;
        }
        if (index == DELETE) {
            _lastKey = -1;
            removeLast();
        } else if ((!_numeric && index == 0) || (_numeric && index == 9)) {
            _lastKey = -1;
            _numeric = !_numeric;
        } else if (_numeric || index == 10) {
            _lastKey = -1;
            if (_text.length() < MAX_LENGTH) {
                _text += _numeric ? _numbers[index] : " ";
            }
        } else {
            cycle(index);
        }
        WatchUi.requestUpdate();
    }

    function close() {
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    }

    function removeLast() {
        var length = _text.length();
        _text = length <= 1 ? "" : _text.substring(0, length - 1);
    }

    function cycle(index) {
        var letters = _groups[index];
        var now = System.getTimer();
        var elapsed = now - _lastTap;
        if (_lastKey == index && elapsed >= 0 && elapsed <= CYCLE_MS) {
            _letter = (_letter + 1) % letters.length();
            removeLast();
        } else {
            _lastKey = -1;
            _letter = 0;
            if (_text.length() >= MAX_LENGTH) { return; }
        }
        _text += letters.substring(_letter, _letter + 1);
        _lastKey = index;
        _lastTap = now;
    }
}

class SearchKeys extends WatchUi.InputDelegate {
    private var _keyboard;

    function initialize(keyboard) {
        InputDelegate.initialize();
        _keyboard = keyboard;
    }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var point = event.getCoordinates();
        return _keyboard.tap(point[0], point[1]);
    }

    function onKey(event as WatchUi.KeyEvent) as Boolean {
        var key = event.getKey();
        if (key == WatchUi.KEY_UP) {
            _keyboard.move(-1);
        } else if (key == WatchUi.KEY_DOWN) {
            _keyboard.move(1);
        } else if (key == WatchUi.KEY_ENTER) {
            _keyboard.enter();
        } else if (key == WatchUi.KEY_ESC) {
            _keyboard.close();
        } else {
            return false;
        }
        return true;
    }

    function onSwipe(event as WatchUi.SwipeEvent) as Boolean {
        if (event.getDirection() == WatchUi.SWIPE_RIGHT) {
            _keyboard.close();
            return true;
        }
        return false;
    }
}
