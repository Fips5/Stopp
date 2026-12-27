import Toybox.Lang;
import Toybox.Time;

module JourneyEntur {
    const PLAN_QUERY = "query Journey($from:Location!,$to:Location!,$date:DateTime){trip(from:$from,to:$to,dateTime:$date,timetableView:false,numTripPatterns:2,modes:{accessMode:foot,egressMode:foot,transportModes:[{transportMode:bus}]}){tripPatterns{end:expectedEndTime legs{id mode ride realtime m:distance start:expectedStartTime end:expectedEndTime from:fromPlace{n:name} to:toPlace{n:name} line{publicCode} b:fromEstimatedCall{p:stopPositionInPattern r:realtime c:cancellation destinationDisplay{frontText}} f:toEstimatedCall{p:stopPositionInPattern r:realtime c:cancellation} calls:intermediateEstimatedCalls{q:quay{n:name} p:stopPositionInPattern r:realtime t:expectedArrivalTime c:cancellation} steps{m:distance d:relativeDirection n:streetName area bogusName exit}}}}}";
    const REFRESH_QUERY = "query Refresh($id:ID!){leg(id:$id){s:expectedStartTime e:expectedEndTime b:fromEstimatedCall{r:realtime c:cancellation t:expectedDepartureTime} f:toEstimatedCall{r:realtime c:cancellation t:expectedArrivalTime} i:intermediateEstimatedCalls{p:stopPositionInPattern r:realtime c:cancellation t:expectedArrivalTime}}}";

    function location(place) {
        return { "coordinates" => { "latitude" => place.lat, "longitude" => place.lon } };
    }

    function plan(start, destination, callback) {
        new TransitRequest(callback).send(Entur.BOARD, {
            "query" => PLAN_QUERY, "variables" => { "from" => location(start), "to" => location(destination) }
        }, true);
    }

    function refresh(state, callback) {
        new TransitRequest(callback).send(Entur.BOARD, {
            "query" => REFRESH_QUERY, "variables" => { "id" => state.legId }
        }, true);
    }

    function data(body, field) {
        if (!(body instanceof Dictionary) || body["errors"] != null || !(body["data"] instanceof Dictionary)) {
            return null;
        }
        return body["data"][field];
    }

    function journeyOptions(body, destination) {
        var trip = data(body, "trip");
        if (trip == null) { return null; }
        var options = [];
        var patterns = trip["tripPatterns"];
        if (patterns != null) {
            for (var index = 0; index < patterns.size(); index += 1) {
                var plan = journey(patterns[index], destination);
                if (plan != null) { options.add(plan); }
            }
        }
        return options;
    }

    function journey(pattern, destination) {
        var legs = pattern["legs"];
        if (!(legs instanceof Array)) { return null; }
        var bus = null;
        var before = [];
        var after = [];
        for (var index = 0; index < legs.size(); index += 1) {
            var leg = legs[index];
            if (leg["ride"] == true) {
                if (bus != null || !"bus".equals(leg["mode"])) { return null; }
                bus = leg;
            } else if ("foot".equals(leg["mode"])) {
                addWalk(leg, bus == null ? before : after);
            }
        }
        if (bus == null || bus["line"] == null || bus["line"]["publicCode"] == null ||
            bus["from"] == null || bus["from"]["n"] == null || bus["to"] == null || bus["to"]["n"] == null) {
            return null;
        }
        var board = bus["b"];
        var finalCall = bus["f"];
        if ((board != null && board["c"] == true) || (finalCall != null && finalCall["c"] == true)) { return null; }
        var displayed = board != null ? board["destinationDisplay"] : null;
        var endName = bus["to"]["n"];
        var headsign = displayed != null && displayed["frontText"] != null ? displayed["frontText"] : endName;
        var start = Entur.epoch(bus["start"]);
        var end = Entur.epoch(bus["end"]);
        var arrival = Entur.epoch(pattern["end"]);
        if (start == null || end == null) { return null; }
        if (arrival == null) { arrival = end; }
        var first = new JourneyStop(bus["from"]["n"], start, board != null && board["r"] == true);
        if (board != null) { first.patternPosition = board["p"]; }
        var stops = [first];
        var calls = bus["calls"];
        if (calls != null) {
            for (var index = 0; index < calls.size(); index += 1) {
                var row = calls[index];
                if (row["q"] == null || row["q"]["n"] == null) { continue; }
                var call = new JourneyStop(row["q"]["n"], Entur.epoch(row["t"]), row["r"] == true);
                call.patternPosition = row["p"];
                call.cancelled = row["c"] == true;
                stops.add(call);
            }
        }
        var last = new JourneyStop(endName, end, finalCall != null && finalCall["r"] == true);
        if (finalCall != null) { last.patternPosition = finalCall["p"]; }
        stops.add(last);
        var state = new JourneyState(bus["line"]["publicCode"], headsign, destination, start, arrival, stops, before, after, false);
        state.legId = bus["id"];
        state.egressSeconds = arrival > end ? arrival - end : 0;
        state.updatedAt = Time.now().value();
        return state;
    }

    function addWalk(leg, steps) {
        var raw = leg["steps"];
        if (raw == null || raw.size() == 0) {
            if (leg["m"] != null && leg["m"] > 15) {
                var destination = leg["to"];
                steps.add(new JourneyWalkStep("Walk to", destination != null ? destination["n"] : null, leg["m"]));
            }
            return;
        }
        for (var index = 0; index < raw.size(); index += 1) {
            var step = raw[index];
            var street = step["bogusName"] == true ? null : step["n"];
            steps.add(new JourneyWalkStep(walkAction(step), street, step["m"]));
        }
    }

    function walkAction(step) {
        var direction = step["d"];
        if ("left".equals(direction) || "slightlyLeft".equals(direction) || "hardLeft".equals(direction)) { return "Turn left"; }
        if ("right".equals(direction) || "slightlyRight".equals(direction) || "hardRight".equals(direction)) { return "Turn right"; }
        if ("keepLeft".equals(direction)) { return "Keep left"; }
        if ("keepRight".equals(direction)) { return "Keep right"; }
        if ("uturnLeft".equals(direction) || "uturnRight".equals(direction)) { return "Turn around"; }
        if ("circleClockwise".equals(direction) || "circleCounterclockwise".equals(direction)) {
            return step["exit"] == null ? "At roundabout" : "Take exit " + step["exit"];
        }
        return step["area"] == true ? "Cross the area" : "Continue";
    }

    function applyRefresh(state, code, body) {
        var leg = code == 200 ? data(body, "leg") : null;
        if (leg == null) { return false; }
        var first = state.stops[0];
        var last = state.stops[state.stops.size() - 1];
        var board = leg["b"];
        var destination = leg["f"];
        if (board != null) {
            state.cancelled = board["c"] == true;
            updateStop(first, board, leg["s"]);
        }
        if (destination != null) {
            state.alightingUnavailable = destination["c"] == true;
            updateStop(last, destination, leg["e"]);
        }
        state.departureAt = first.time;
        if (last.time != null) { state.arrivalAt = last.time + state.egressSeconds; }
        var returned = leg["i"];
        if (returned != null) {
            for (var i = 1; i < state.stops.size() - 1; i += 1) {
                var stop = state.stops[i];
                if (stop.patternPosition == null) { continue; }
                for (var j = 0; j < returned.size(); j += 1) {
                    var call = returned[j];
                    if (stop.patternPosition == call["p"]) {
                        stop.cancelled = call["c"] == true;
                        updateStop(stop, call, null);
                        break;
                    }
                }
            }
        }
        state.updatedAt = Time.now().value();
        return true;
    }

    function updateStop(stop, call, fallback) {
        var stamp = call["t"] != null ? call["t"] : fallback;
        var time = Entur.epoch(stamp);
        if (time != null) { stop.time = time; }
        stop.realtime = call["r"] == true;
    }
}
