import Toybox.Communications;
import Toybox.Lang;

module Berlin {
    const BASE = "https://v6.bvg.transport.rest";

    function nearby(origin, callback) {
        new TransitRequest(callback).send(BASE + "/locations/nearby", {
            "latitude" => origin.lat.format("%.6f"),
            "longitude" => origin.lon.format("%.6f"),
            "distance" => "1500", "results" => "18", "stops" => "true",
            "poi" => "false", "pretty" => "false"
        }, false);
    }

    function search(text, callback) {
        new TransitRequest(callback).send(BASE + "/locations", {
            "query" => text, "results" => "4", "stops" => "true",
            "poi" => "false", "addresses" => "false", "pretty" => "false"
        }, false);
    }

    function departures(stop, callback) {
        var id = stop.id.substring(4, stop.id.length());
        new TransitRequest(callback).send(BASE + "/stops/" + Communications.encodeURL(id) + "/departures", {
            "results" => "8", "duration" => "60", "remarks" => "false", "pretty" => "false",
            "suburban" => "false", "subway" => "false", "tram" => "false",
            "ferry" => "false", "express" => "false", "regional" => "false"
        }, false);
    }

    function route(trip, callback) {
        new TransitRequest(callback).send(BASE + "/trips/" + Communications.encodeURL(trip.journey), {
            "stopovers" => "true", "remarks" => "false", "pretty" => "false"
        }, false);
    }

    function places(body) {
        var result = [];
        if (!(body instanceof Array)) { return result; }
        for (var i = 0; i < body.size(); i += 1) {
            var entry = body[i];
            var id = entry["id"];
            var name = entry["name"];
            var point = entry["location"];
            if (id == null || name == null || point == null ||
                point["latitude"] == null || point["longitude"] == null) { continue; }
            var products = entry["products"];
            if (products == null || products["bus"] != true) { continue; }
            var place = new TransitPlace("BVG:" + id, name, point["latitude"], point["longitude"]);
            place.city = "Berlin";
            result.add(place);
        }
        return result;
    }

    function trips(body) {
        var result = [];
        var entries = body["departures"];
        if (entries == null) { return result; }
        for (var i = 0; i < entries.size(); i += 1) {
            var entry = entries[i];
            var line = entry["line"];
            if (entry["cancelled"] == true || line == null || line["name"] == null || !"bus".equals(line["product"])) { continue; }
            var stamp = entry["when"];
            if (stamp == null) { stamp = entry["plannedWhen"]; }
            var time = Entur.epoch(stamp);
            if (time == null) { continue; }
            var remoteStop = entry["stop"];
            var destination = entry["direction"];
            if (destination == null && entry["destination"] != null) { destination = entry["destination"]["name"]; }
            var platform = entry["platform"];
            if (platform == null) { platform = entry["plannedPlatform"]; }
            // A zero-second delay still means a live time was supplied.
            var live = entry["when"] != null && (entry["prognosisType"] != null || entry["delay"] != null);
            var trip = new Departure(line["name"], destination == null ? "Departure" : destination,
                platform, time, stamp.substring(11, 16), live);
            trip.provider = :berlin;
            trip.journey = entry["tripId"];
            if (remoteStop != null) { trip.boarding = remoteStop["id"]; }
            insertDeparture(result, trip);
        }
        return result;
    }

    function routeStops(body, boarding) {
        var result = [];
        var trip = body["trip"];
        if (trip == null || trip["stopovers"] == null) { return result; }
        var entries = trip["stopovers"];
        for (var i = 0; i < entries.size(); i += 1) {
            var entry = entries[i];
            var stop = entry["stop"];
            if (stop == null || stop["name"] == null || entry["passBy"] == true) { continue; }
            var stamp = entry["departure"];
            var live = stamp != null && (entry["departureDelay"] != null || entry["departurePrognosisType"] != null);
            if (stamp == null) {
                stamp = entry["arrival"];
                live = stamp != null && (entry["arrivalDelay"] != null || entry["arrivalPrognosisType"] != null);
            }
            if (stamp == null) { stamp = entry["plannedDeparture"]; }
            if (stamp == null) { stamp = entry["plannedArrival"]; }
            var time = Entur.epoch(stamp);
            var point = stop["location"];
            var id = stop["id"];
            result.add(new RouteStop(stop["name"],
                point != null ? point["latitude"] : null, point != null ? point["longitude"] : null,
                time, time != null ? stamp.substring(11, 16) : "",
                id != null && id.equals(boarding), false, live,
                entry["cancelled"] == true || trip["cancelled"] == true));
        }
        return result;
    }
}
