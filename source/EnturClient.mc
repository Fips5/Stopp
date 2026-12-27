import Toybox.Communications;
import Toybox.Lang;
import Toybox.Math;
import Toybox.PersistedContent;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Timer;

class TransitRequest {
    private var _callback;
    private var _timer;

    function initialize(callback) {
        _callback = callback;
        _timer = new Timer.Timer();
    }

    function send(url, parameters, post) {
        var headers = {};
        if (url.find("https://api.entur.io/") == 0) {
            headers["ET-Client-Name"] = "stoppnorge-garmin-demo";
        }
        var verb = Communications.HTTP_REQUEST_METHOD_GET;
        if (post) {
            verb = Communications.HTTP_REQUEST_METHOD_POST;
            headers["Content-Type"] = Communications.REQUEST_CONTENT_TYPE_JSON;
        }
        try {
            _timer.start(method(:onTimeout), 20000, false);
            Communications.makeWebRequest(url, parameters, {
                :method => verb,
                :headers => headers,
                :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
            }, method(:onResponse));
        } catch (error) {
            onResponse(-1, null);
        }
    }

    function onTimeout() as Void {
        onResponse(-1, null);
    }

    function onResponse(code as Number, data as Dictionary or String or ByteArray or PersistedContent.Iterator or Null) as Void {
        if (_callback == null) {
            return;
        }
        _timer.stop();
        var callback = _callback;
        _callback = null;
        callback.invoke(code, data);
    }
}

module Entur {
    const GEO = "https://api.entur.io/geocoder/v3/";
    const BOARD = "https://api.entur.io/journey-planner/v3/graphql";
    const VEHICLES = "https://api.entur.io/realtime/v2/vehicles/graphql";
    const BOARD_QUERY = "query Board($id: String!) { stopPlace(id: $id) { estimatedCalls(numberOfDepartures: 10, timeRange: 7200) { expectedDepartureTime aimedDepartureTime cancellation forBoarding realtime date stopPositionInPattern destinationDisplay { frontText } quay { publicCode } serviceJourney { id line { publicCode transportMode } } } } }";
    const ROUTE_QUERY = "query Route($id: String!, $day: Date!) { serviceJourney(id: $id) { estimatedCalls(date: $day) { p:stopPositionInPattern q:quay { n:name x:longitude y:latitude } e:expectedDepartureTime a:actualDepartureTime r:realtime c:cancellation } } }";
    const VEHICLE_QUERY = "query Position($id: String!, $day: String!) { vehicles(serviceJourneyId: $id, date: $day, maxDataAge: \"PT90S\") { lastUpdated location { latitude longitude } } }";

    function cities(text, callback) {
        geocode("autocomplete", { "q" => text, "layers" => "place" }, callback);
    }

    function nearby(origin, airport, callback) {
        geocode("reverse", {
            "lat" => origin.lat.format("%.6f"), "lon" => origin.lon.format("%.6f"),
            "radius" => airport ? "200" : "2",
            "distanceSort" => "true", "limit" => "8",
            "stopPlaceTypes" => airport ? "airport" : "onstreetBus,busStation"
        }, callback);
    }

    function search(origin, text, callback) {
        var parameters = {
            "lat" => origin.lat.format("%.6f"), "lon" => origin.lon.format("%.6f"),
            "q" => text, "layers" => "stopPlace"
        };
        if (origin.locality != null) {
            parameters["localities"] = origin.locality;
        }
        geocode("autocomplete", parameters, callback);
    }

    function geocode(endpoint, parameters, callback) {
        parameters["countries"] = "no";
        if (parameters["limit"] == null) { parameters["limit"] = "4"; }
        new TransitRequest(callback).send(GEO + endpoint, parameters, false);
    }

    function departures(stop, callback) {
        new TransitRequest(callback).send(BOARD, {
            "query" => BOARD_QUERY, "variables" => { "id" => stop.id }
        }, true);
    }

    function route(trip, callback) {
        new TransitRequest(callback).send(BOARD, {
            "query" => ROUTE_QUERY, "variables" => { "id" => trip.journey, "day" => trip.day }
        }, true);
    }

    function vehicle(trip, callback) {
        new TransitRequest(callback).send(VEHICLES, {
            "query" => VEHICLE_QUERY, "variables" => { "id" => trip.journey, "day" => trip.day }
        }, true);
    }

    function routeStops(body, boardingPosition) {
        var stops = [];
        var data = body["data"];
        var journey = data != null ? data["serviceJourney"] : null;
        if (journey == null) {
            return stops;
        }
        var calls = journey["estimatedCalls"];
        for (var index = 0; index < calls.size(); index += 1) {
            var call = calls[index];
            var quay = call["q"];
            var stamp = call["e"];
            stops.add(new RouteStop(quay["n"], quay["y"], quay["x"], epoch(stamp),
                stamp != null ? stamp.substring(11, 16) : "", call["p"] == boardingPosition,
                call["a"] != null, call["r"], call["c"]));
        }
        return stops;
    }

    function latestPosition(body) {
        var data = body["data"];
        var updates = data != null ? data["vehicles"] : null;
        if (updates == null) {
            return null;
        }
        var newest = Time.now().value() - 90;
        var position = null;
        for (var index = 0; index < updates.size(); index += 1) {
            var update = updates[index];
            var timestamp = epoch(update["lastUpdated"]);
            var point = update["location"];
            if (point != null && timestamp != null && timestamp >= newest &&
                point["latitude"] != null && point["longitude"] != null) {
                newest = timestamp;
                position = [point["latitude"], point["longitude"], timestamp];
            }
        }
        return position;
    }

    function places(body) {
        var places = [];
        var features = body["features"];
        if (features == null) {
            return places;
        }
        for (var index = 0; index < features.size(); index += 1) {
            var feature = features[index];
            var shape = feature["geometry"];
            if (shape == null || !shape["type"].equals("Point")) {
                continue;
            }
            var coordinates = shape["coordinates"];
            var properties = feature["properties"];
            var address = properties["address"];
            var place = new TransitPlace(properties["id"], properties["names"]["default"], coordinates[1], coordinates[0]);
            if (address != null) {
                place.city = address["locality"];
                place.locality = address["localityId"];
            }
            places.add(place);
        }
        return places;
    }

    function trips(board) {
        var trips = [];
        var calls = board["estimatedCalls"];
        for (var index = 0; index < calls.size(); index += 1) {
            var call = calls[index];
            if (call["cancellation"] || !call["forBoarding"]) {
                continue;
            }
            var line = call["serviceJourney"]["line"];
            var code = line["publicCode"];
            var destination = call["destinationDisplay"];
            var realtime = call["realtime"];
            var stamp = realtime ? call["expectedDepartureTime"] : call["aimedDepartureTime"];
            var time = epoch(stamp);
            if (time == null) {
                continue;
            }
            var trip = new Departure(code != null ? code : line["transportMode"],
                destination != null ? destination["frontText"] : "Departure", call["quay"]["publicCode"],
                time, stamp.substring(11, 16), realtime);
            trip.journey = call["serviceJourney"]["id"];
            trip.day = call["date"];
            trip.boarding = call["stopPositionInPattern"];
            insertDeparture(trips, trip);
        }
        return trips;
    }

    // The date fields are local to the stop. Subtract the ISO offset to compare with Time.now().
    function epoch(stamp) {
        if (stamp == null || stamp.length() < 20) {
            return null;
        }
        var length = stamp.length();
        var offset = 0;
        if (!stamp.substring(length - 1, length).equals("Z")) {
            var sign = stamp.substring(length - 6, length - 5);
            if (!sign.equals("+") && !sign.equals("-")) {
                return null;
            }
            offset = stamp.substring(length - 5, length - 3).toNumber() * 3600
                + stamp.substring(length - 2, length).toNumber() * 60;
            if (sign.equals("-")) {
                offset = -offset;
            }
        }
        return Gregorian.moment({
            :year => stamp.substring(0, 4).toNumber(),
            :month => stamp.substring(5, 7).toNumber(),
            :day => stamp.substring(8, 10).toNumber(),
            :hour => stamp.substring(11, 13).toNumber(),
            :minute => stamp.substring(14, 16).toNumber(),
            :second => stamp.substring(17, 19).toNumber()
        }).value() - offset;
    }
}

class TransitPlace {
    var id;
    var name;
    var lat;
    var lon;
    var city = null;
    var locality = null;

    function initialize(idValue, label, latitude, longitude) {
        id = idValue;
        name = label;
        lat = latitude;
        lon = longitude;
    }

    function distanceFrom(origin) {
        var radians = Math.PI / 180;
        var x = Math.sin((lat - origin.lat) * radians / 2);
        var y = Math.sin((lon - origin.lon) * radians / 2);
        var square = x * x + Math.cos(origin.lat * radians) * Math.cos(lat * radians) * y * y;
        return 12742 * Math.asin(Math.sqrt(square > 1 ? 1 : square));
    }
}

class Departure {
    var line;
    var destination;
    var platform;
    var time;
    var clock;
    var realtime;
    var journey = null;
    var day = null;
    var boarding = null;
    var provider = :norway;

    function initialize(route, headsign, platformCode, epochTime, localTime, live) {
        line = route;
        destination = headsign;
        platform = platformCode;
        time = epochTime;
        clock = localTime;
        realtime = live;
    }

    function routeAvailable() {
        return journey != null && (provider == :berlin || (provider == :norway && day != null));
    }
}

class RouteStop {
    var name;
    var lat;
    var lon;
    var time;
    var clock;
    var boarding;
    var departed;
    var realtime;
    var cancelled;

    function initialize(title, latitude, longitude, stamp, timeText, ownStop, left, live, skipped) {
        name = title;
        lat = latitude;
        lon = longitude;
        time = stamp;
        clock = timeText;
        boarding = ownStop;
        departed = left;
        realtime = live;
        cancelled = skipped;
    }
}

function formatDistance(kilometers) {
    if (kilometers < 1) {
        return Math.round(kilometers * 1000).toNumber().format("%d") + " m";
    }
    return kilometers.format("%.1f") + " km";
}

function insertDeparture(trips, trip) {
    var row = trips.size();
    trips.add(trip);
    while (row > 0 && trips[row - 1].time > trip.time) {
        trips[row] = trips[row - 1];
        row -= 1;
    }
    trips[row] = trip;
}

function rankNearby(places, origin, limit) {
    var ranked = [];
    var distances = [];
    for (var index = 0; index < places.size(); index += 1) {
        var place = places[index];
        var distance = place.distanceFrom(origin);
        if (ranked.size() == limit && distance >= distances[limit - 1]) { continue; }
        var end = ranked.size();
        if (end < limit) {
            ranked.add(place);
            distances.add(distance);
        } else {
            end -= 1;
        }
        while (end > 0 && distance < distances[end - 1]) {
            ranked[end] = ranked[end - 1];
            distances[end] = distances[end - 1];
            end -= 1;
        }
        ranked[end] = place;
        distances[end] = distance;
    }
    return ranked;
}
