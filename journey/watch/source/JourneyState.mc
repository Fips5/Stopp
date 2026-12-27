import Toybox.Time;

class JourneyStop {
    var name;
    var time;
    var realtime;
    var patternPosition = null;
    var cancelled = false;

    function initialize(stopName, at, live) {
        name = stopName;
        time = at;
        realtime = live;
    }
}

class JourneyWalkStep {
    var action;
    var street;
    var meters;

    function initialize(instruction, road, distance) {
        action = instruction;
        street = road;
        meters = distance;
    }
}

class JourneyState {
    var line;
    var direction;
    var destination;
    var departureAt;
    var arrivalAt;
    var stops;
    var walkTo;
    var walkFrom;
    var isSample;
    var phase;
    var stopIndex = 0;
    var walkIndex = 0;
    var legId = null;
    var egressSeconds = 0;
    var updatedAt = null;
    var cancelled = false;
    var alightingUnavailable = false;
    private var _demoStart;

    function initialize(busLine, headsign, finalPlace, departure, arrival, calls, before, after, sample) {
        line = busLine;
        direction = headsign;
        destination = finalPlace;
        departureAt = departure;
        arrivalAt = arrival;
        stops = calls;
        walkTo = before;
        walkFrom = after;
        isSample = sample;
        _demoStart = Time.now().value();
        resetProgress();
    }

    function resetProgress() {
        stopIndex = 0;
        walkIndex = 0;
        phase = walkTo.size() > 0 ? :walkTo : :waiting;
    }

    function stopsRemaining() {
        var count = 0;
        for (var i = stopIndex + 1; i < stops.size(); i += 1) {
            if (!stops[i].cancelled) { count += 1; }
        }
        return count;
    }

    function walkingSteps() {
        return phase == :walkTo ? walkTo : walkFrom;
    }

    function beforeBoarding() {
        return phase == :walkTo || phase == :waiting || phase == :boarding;
    }

    function checksBus() {
        return beforeBoarding() || phase == :riding;
    }

    function boardingCancelled() {
        return beforeBoarding() && (cancelled || stops[0].cancelled);
    }

    function alightingSkipped() {
        return (checksBus() || phase == :alighting) &&
            (alightingUnavailable || stops[stops.size() - 1].cancelled);
    }

    function advance() {
        if (boardingCancelled() || alightingSkipped()) { return; }
        switch (phase) {
            case :walkTo:
            case :walkFrom:
                walkIndex += 1;
                if (walkIndex >= walkingSteps().size()) {
                    phase = phase == :walkTo ? :waiting : :arrived;
                    walkIndex = 0;
                }
                break;
            case :waiting:
                phase = :boarding;
                break;
            case :boarding:
                phase = :riding;
                break;
            case :riding:
                var last = stops.size() - 1;
                while (stopIndex < last) {
                    stopIndex += 1;
                    if (!stops[stopIndex].cancelled) { break; }
                }
                if (stopIndex == last) { phase = :alighting; }
                break;
            case :alighting:
                phase = walkFrom.size() > 0 ? :walkFrom : :arrived;
                break;
        }
    }

    function restartSample() {
        if (!isSample) { return; }
        var now = Time.now().value();
        var shift = now - _demoStart;
        departureAt += shift;
        arrivalAt += shift;
        for (var i = 0; i < stops.size(); i += 1) {
            if (stops[i].time != null) { stops[i].time += shift; }
        }
        _demoStart = now;
        resetProgress();
    }
}

module JourneySample {
    function create() {
        var departure = Time.now().value() + 240;
        var arrival = departure + 14 * 60;
        var names = ["Prinsens gate", "Nidarosdomen", "Samfundet", "Gløshaugen", "Berg studentby", "Moholt"];
        var minutes = [0, 2, 4, 6, 8, 11];
        var stops = [];
        for (var i = 0; i < names.size(); i += 1) {
            stops.add(new JourneyStop(names[i], departure + minutes[i] * 60, false));
        }
        var walking = [
            new JourneyWalkStep("Turn left", "Jonsvannsveien", 120),
            new JourneyWalkStep("Turn right", "Moholt studentby", 180)
        ];
        return new JourneyState("3", "Lohove", "Moholt studentby", departure, arrival, stops, [], walking, true);
    }
}
