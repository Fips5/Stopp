import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Lang;

module Stockholm {
    const BASE = "https://transport.integration.sl.se/v1";

    function search(text, callback) {
        new TransitRequest(callback).send("https://journeyplanner.integration.sl.se/v2/stop-finder", {
            "name_sf" => text, "any_obj_filter_sf" => "2", "type_sf" => "any",
            "maxAnyItems" => "8"
        }, false);
    }

    function departures(stop, callback) {
        var id = stop.id.substring(3, stop.id.length());
        new TransitRequest(callback).send(BASE + "/sites/" + id + "/departures", {
            "forecast" => "15", "transport" => "BUS"
        }, false);
    }

    function places(body) {
        var result = [];
        var entries = body["locations"];
        if (!(entries instanceof Array)) { return result; }
        for (var index = 0; index < entries.size() && result.size() < 5; index += 1) {
            var entry = entries[index];
            var id = entry["id"];
            var point = entry["coord"];
            var name = entry["disassembledName"];
            var modes = entry["productClasses"];
            if (!"stop".equals(entry["type"]) || name == null || !(point instanceof Array) || point.size() < 2 ||
                !(id instanceof String) || id.length() != 16 || !id.substring(0, 7).equals("9091001") ||
                !(modes instanceof Array) || modes.indexOf(5) < 0) { continue; }
            var siteId = id.substring(9, 16).toNumber();
            if (siteId == null) { continue; }
            var place = new TransitPlace("SL:" + siteId.format("%d"), name, point[0], point[1]);
            var parent = entry["parent"];
            place.city = parent != null ? parent["name"] : "Stockholm";
            result.add(place);
        }
        return result;
    }

    function trips(body) {
        var result = [];
        var entries = body["departures"];
        if (!(entries instanceof Array)) { return result; }
        var now = Time.now().value();
        for (var index = 0; index < entries.size(); index += 1) {
            var entry = entries[index];
            var line = entry["line"];
            var state = entry["state"];
            var journey = entry["journey"];
            if (line == null || line["designation"] == null || "CANCELLED".equals(state) || "PASSED".equals(state) ||
                (journey != null && "CANCELLED".equals(journey["state"]))) { continue; }
            var scheduled = entry["scheduled"];
            var expected = entry["expected"];
            var live = expected != null && ("ATSTOP".equals(state) ||
                (journey != null && "NORMAL".equals(journey["prediction_state"])) || !expected.equals(scheduled));
            var stamp = live ? expected : scheduled;
            var time = localEpoch(stamp, now);
            if (time == null || time < now - 30) { continue; }
            var point = entry["stop_point"];
            var destination = entry["destination"];
            var trip = new Departure(line["designation"], destination != null ? destination : "Departure",
                point != null ? point["designation"] : null, time, stamp.substring(11, 16), live);
            trip.provider = :stockholm;
            insertDeparture(result, trip);
            if (result.size() > 8) { result.remove(result[result.size() - 1]); }
        }
        return result;
    }

    // SL sends local Stockholm times without an offset.
    function localEpoch(stamp, reference) {
        if (stamp == null || stamp.length() < 19) { return null; }
        if (stamp.length() != 19) { return Entur.epoch(stamp); }
        var wall = Entur.epoch(stamp + "Z");
        var year = stamp.substring(0, 4).toNumber();
        var start = transition(year, 3);
        var end = transition(year, 10);
        var standard = wall - 3600;
        var summer = wall - 7200;
        var validStandard = standard < start || standard >= end;
        var validSummer = summer >= start && summer < end;
        if (validStandard && validSummer) {
            return (reference - standard).abs() < (reference - summer).abs() ? standard : summer;
        }
        if (validSummer) { return summer; }
        return validStandard ? standard : null;
    }

    function transition(year, month) {
        var lastDay = Gregorian.moment({
            :year => year, :month => month, :day => 31, :hour => 1, :minute => 0, :second => 0
        });
        var weekday = Gregorian.utcInfo(lastDay, Time.FORMAT_SHORT).day_of_week;
        return lastDay.value() - (weekday - 1) * 86400;
    }
}
