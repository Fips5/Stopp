import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

class JourneyApp extends TransitApp {
    var journeyStatus = "";
    var journeyBusy = false;
    private var _planner;
    private var _activeJourney = null;

    function initialize() {
        TransitApp.initialize();
        _planner = new JourneyPlanner(self);
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        var home = new JourneyHome(self);
        return [home, new JourneyHomeInput(home)];
    }

    function onStop(state as Dictionary?) as Void {
        _planner.stop();
        TransitApp.onStop(state);
    }

    function homeActions() {
        var items = [[:demo, "Try a demo trip"], [:plan, "Plan a bus trip"], [:stops, "Find stops"]];
        if (_activeJourney != null && _activeJourney.phase != :arrived) { items.add([:resume, "Resume trip"]); }
        return items;
    }

    function chooseJourneyAction(action) {
        if (journeyBusy) { return; }
        setJourneyStatus("", false);
        switch (action) {
            case :demo: showJourney(JourneySample.create()); break;
            case :plan: _planner.begin(); break;
            case :resume: showJourney(_activeJourney); break;
            case :stops:
                var view = new JourneyStopBrowser(self);
                WatchUi.pushView(view, new BoardInput(self, view), WatchUi.SLIDE_IMMEDIATE);
                break;
        }
    }

    function setJourneyStatus(status, working) {
        journeyStatus = status;
        journeyBusy = working;
        WatchUi.requestUpdate();
    }

    function acceptJourney(state) {
        _activeJourney = state;
        showJourney(state);
    }

    function showJourney(state) {
        var view = new JourneyView(state);
        WatchUi.pushView(view, new JourneyInput(view), WatchUi.SLIDE_IMMEDIATE);
    }
}

class JourneyStopBrowser extends TransitView {
    private var _journeyApp;

    function initialize(app) {
        TransitView.initialize(app);
        _journeyApp = app;
    }

    function back() {
        if (TransitView.back()) { return true; }
        if (!_journeyApp.busy) { WatchUi.popView(WatchUi.SLIDE_IMMEDIATE); }
        return true;
    }
}

class JourneyHome extends WatchUi.View {
    private const TOP = 0.333;
    private const STEP = 0.117;
    private const HEIGHT = 0.100;
    private const LEFT = 0.167;
    private const WIDTH = 0.666;
    private var _width = 0;
    private var _height = 0;
    private var _focus = 0;
    private var _app;
    private var _reported = false;

    function initialize(app) {
        View.initialize();
        _app = app;
    }

    function onUpdate(dc as Dc) as Void {
        TransitStyle.clear(dc);
        _width = dc.getWidth();
        _height = dc.getHeight();
        TransitStyle.heading(dc, _width, _height, "STOPP NORGE", "Journey");
        if (_app.journeyBusy) {
            TransitStyle.center(dc, _width / 2, _height * 0.49, Graphics.FONT_XTINY,
                _app.journeyStatus, TransitStyle.GREEN, _width * 0.80);
            return;
        }
        var items = _app.homeActions();
        if (_focus >= items.size()) { _focus = 0; }
        for (var index = 0; index < items.size(); index += 1) {
            TransitStyle.button(dc, _width * LEFT, _height * (TOP + STEP * index), _width * WIDTH,
                _height * HEIGHT, items[index][1], index == _focus ? :active : :normal);
        }
        if (_app.journeyStatus.length() > 0) {
            TransitStyle.center(dc, _width / 2, _height * 0.84, Graphics.FONT_SYSTEM_XTINY,
                _app.journeyStatus, TransitStyle.SOFT, _width * 0.66);
        }
        if (!_reported) {
            _reported = true;
            System.println("Stopp Journey: home screen drawn");
        }
    }

    function move(delta) {
        if (_app.journeyBusy) { return; }
        var count = _app.homeActions().size();
        _focus = (_focus + delta + count) % count;
        WatchUi.requestUpdate();
    }

    function select() {
        if (_app.journeyBusy) { return; }
        var items = _app.homeActions();
        if (_focus < items.size()) { _app.chooseJourneyAction(items[_focus][0]); }
    }

    function tap(x, y) {
        if (_app.journeyBusy || _height == 0) { return false; }
        var items = _app.homeActions();
        for (var index = 0; index < items.size(); index += 1) {
            if (TransitStyle.inside(x, y, _width * LEFT, _height * (TOP + STEP * index), _width * WIDTH,
                _height * HEIGHT)) {
                _focus = index;
                select();
                return true;
            }
        }
        return false;
    }
}

class JourneyHomeInput extends WatchUi.BehaviorDelegate {
    private var _home;

    function initialize(home) {
        BehaviorDelegate.initialize();
        _home = home;
    }

    function onSelect() as Boolean { return false; }

    function onKey(event as WatchUi.KeyEvent) as Boolean {
        switch (event.getKey()) {
            case WatchUi.KEY_ENTER: _home.select(); return true;
            case WatchUi.KEY_UP: return onPreviousPage();
            case WatchUi.KEY_DOWN: return onNextPage();
        }
        return false;
    }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var point = event.getCoordinates();
        return _home.tap(point[0], point[1]);
    }

    function onSwipe(event as WatchUi.SwipeEvent) as Boolean {
        switch (event.getDirection()) {
            case WatchUi.SWIPE_UP: return onNextPage();
            case WatchUi.SWIPE_DOWN: return onPreviousPage();
        }
        return false;
    }

    function onNextPage() as Boolean { _home.move(1); return true; }

    function onPreviousPage() as Boolean { _home.move(-1); return true; }
}
