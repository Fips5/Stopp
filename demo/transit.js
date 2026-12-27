"use strict";

const Transit = (() => {
  const base = "https://api.entur.io";
  const slPlanner = "https://journeyplanner.integration.sl.se";
  const sl = "https://transport.integration.sl.se";
  const bvg = "https://v6.bvg.transport.rest";
  const client = "stoppnorge-garmin-demo";
  const planner = "/journey-planner/v3/graphql";
  const vehicles = "/realtime/v2/vehicles/graphql";
  const boardQuery = "query Board($id: String!) { stopPlace(id: $id) { estimatedCalls(numberOfDepartures: 10, timeRange: 7200) { expectedDepartureTime aimedDepartureTime cancellation forBoarding realtime date stopPositionInPattern destinationDisplay { frontText } quay { publicCode } serviceJourney { id line { publicCode transportMode } } } } }";
  const routeQuery = "query Route($id: String!, $day: Date!) { serviceJourney(id: $id) { estimatedCalls(date: $day) { p:stopPositionInPattern q:quay { n:name x:longitude y:latitude } e:expectedDepartureTime a:actualDepartureTime r:realtime c:cancellation } } }";
  const positionQuery = "query Position($id: String!, $day: String!) { vehicles(serviceJourneyId: $id, date: $day, maxDataAge: \"PT90S\") { lastUpdated location { latitude longitude } } }";
  const cities = [
    { name: "Trondheim", lat: 63.4305, lon: 10.3951, locality: "KVE:TopographicPlace:5001" },
    { name: "Oslo", lat: 59.9138, lon: 10.7522, locality: "KVE:TopographicPlace:0301" },
    { name: "Bergen", lat: 60.3929, lon: 5.3242, locality: "KVE:TopographicPlace:4601" },
    { name: "Tromsø", lat: 69.6491, lon: 18.9551, locality: "KVE:TopographicPlace:5501" },
    { name: "Stockholm", lat: 59.3293, lon: 18.0686, provider: "stockholm" },
    { name: "Berlin", lat: 52.5205, lon: 13.4125, provider: "berlin" }
  ];
  const sampleData = [
    ["prinsens", "Prinsens gate", "Trondheim", 63.431034, 10.392007, "bus", [["3", "Lohove", "P2", 4, true], ["12", "Marienborg", "P1", 8, true], ["2", "Strindheim", "P2", 13, false]]],
    ["dronningens", "Dronningens gate", "Trondheim", 63.431972, 10.393004, "bus", [["70", "Stjørdal", "", 6, true], ["15", "Havstad", "", 12, false], ["25", "Vikåsen", "", 18, false]]],
    ["solsiden", "Solsiden", "Trondheim", 63.4336, 10.4144, "bus", [["1", "Kattem", "", 5, true], ["2", "Strindheim", "", 9, false], ["20", "Grillstad", "", 16, true]]],
    ["vaernes", "Trondheim lufthavn", "Trondheim", 63.4577, 10.9239, "airport", [["70", "Trondheim", "", 9, true], ["R70", "Steinkjer", "", 16, false]]],
    ["jernbanetorget", "Jernbanetorget", "Oslo", 59.9110, 10.7517, "bus", [["37", "Nydalen", "", 3, true], ["31", "Snarøya", "", 7, true], ["54", "Kjelsås", "", 14, false]]],
    ["stortorvet", "Stortorvet", "Oslo", 59.9126, 10.7452, "bus", [["37", "Helsfyr", "", 5, true], ["34", "Tåsen", "", 11, false]]],
    ["oslos", "Oslo S", "Oslo", 59.9109, 10.7530, "rail", [["FLY1", "Oslo lufthavn", "13", 6, true], ["L1", "Lillestrøm", "9", 12, false]]],
    ["gardermoen", "Oslo lufthavn", "Oslo", 60.1935, 11.0986, "airport", [["FLY1", "Oslo S", "", 9, true], ["RE11", "Skien", "", 19, false]]],
    ["festplassen", "Festplassen", "Bergen", 60.3907, 5.3269, "bus", [["12", "Lønborg", "", 4, true], ["13", "Solheimslien", "", 10, false]]],
    ["bergen-airport", "Bergen lufthavn", "Bergen", 60.2891, 5.2251, "airport", [["1", "Byparken", "", 7, true]]],
    ["prostneset", "Prostneset", "Tromsø", 69.6482, 18.9588, "bus", [["42", "Stakkevollan", "", 4, true], ["26", "Tromsdalen", "", 11, false]]],
    ["tromso-airport", "Tromsø lufthavn", "Tromsø", 69.6833, 18.9162, "airport", [["40", "Sentrum", "", 8, true]]],
    ["odenplan", "Odenplan", "Stockholm", 59.342906, 18.049103, "bus", [["4", "Radiohuset", "B", 5, true], ["6", "Ropsten", "A", 12, false]]],
    ["slussen", "Slussen", "Stockholm", 59.31967, 18.07202, "bus", [["2", "Sofia", "", 8, true]]],
    ["centralen", "Centralen", "Stockholm", 59.33038, 18.05826, "bus", [["1", "Frihamnen", "", 6, true]]],
    ["hauptbahnhof", "Hauptbahnhof", "Berlin", 52.5251, 13.3694, "bus", [["245", "Zoologischer Garten", "", 6, true]]],
    ["alexanderplatz", "Alexanderplatz", "Berlin", 52.5215, 13.4122, "bus", [["100", "Zoologischer Garten", "", 4, true], ["200", "Michelangelostraße", "", 10, false]]]
  ];
  const samples = sampleData.map(([id, name, city, lat, lon, mode, departures]) => ({ id, name, city, lat, lon, mode, departures }));
  const samplePatterns = {
    "prinsens:3": ["Hallset", "Munkvoll", "Byåsen skole", "Ila", "Skansen", "Hospitalskirka", "Prinsens gate", "Nidarosdomen", "Samfundet", "Gløshaugen", "Berg studentby", "Moholt", "Lohove"],
    "prinsens:12": ["Dragvoll", "Voll studentby", "Berg studentby", "Gløshaugen", "Samfundet", "Prinsens gate", "Hospitalskirka", "Skansen", "Ila", "Marienborg"],
    "prinsens:2": ["Kattem", "Heimdal", "City Syd", "Sluppen", "Lerkendal", "Samfundet", "Prinsens gate", "Søndre gate", "Solsiden", "Buran", "Strindheim"],
    "jernbanetorget:37": ["Helsfyr", "Vålerenga", "Galgeberg", "Jernbanetorget", "Stortorvet", "Akersgata", "St. Hanshaugen", "Lovisenberg", "Tåsen", "Nydalen"],
    "alexanderplatz:100": ["Alexanderplatz", "Spandauer Straße", "Lustgarten", "Unter den Linden", "Reichstag", "Schloss Bellevue", "Großer Stern", "Zoologischer Garten"]
  };
  const normalize = text => text.trim().toLocaleLowerCase("nb-NO");
  const isAirport = text => ["airport", "airports", "lufthavn", "flyplass"].includes(normalize(text));
  const supports = (feature, origin) => feature !== "airport" || !origin.provider;
  const distance = (a, b) => {
    const radians = Math.PI / 180;
    const dLat = (b.lat - a.lat) * radians;
    const dLon = (b.lon - a.lon) * radians;
    const h = Math.sin(dLat / 2) ** 2 + Math.cos(a.lat * radians) * Math.cos(b.lat * radians) * Math.sin(dLon / 2) ** 2;
    return 12742 * Math.asin(Math.min(1, Math.sqrt(h)));
  };

  async function request(path, options, signal, host = base) {
    const source = host === base ? "Entur" : host === bvg ? "Berlin’s BVG feed" : "SL";
    const controller = new AbortController();
    const cancel = () => controller.abort();
    const timer = setTimeout(cancel, 12000);
    signal.addEventListener("abort", cancel, { once: true });
    if (signal.aborted) cancel();
    try {
      const response = await fetch(host + path, {
        ...options,
        headers: host === base ? { "ET-Client-Name": client, ...options.headers } : options.headers,
        signal: controller.signal
      });
      if (!response.ok) throw new Error(source + " returned HTTP " + response.status + ".");
      const body = await response.json();
      if (body.errors?.length) throw new Error(source + " could not load this data.");
      return body;
    } catch (error) {
      if (signal.aborted) throw error;
      if (controller.signal.aborted) throw new Error(source + " did not respond in time.");
      if (error instanceof TypeError) throw new Error("Could not reach " + source + ". Check your connection or switch to sample data.");
      throw error;
    } finally {
      signal.removeEventListener("abort", cancel);
      clearTimeout(timer);
    }
  }

  async function graph(path, query, variables, signal) {
    const body = await request(path, {
      method: "POST", headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ query, variables })
    }, signal);
    return body.data;
  }

  async function places(endpoint, parameters, signal) {
    const search = new URLSearchParams({ countries: "no", limit: "5", ...parameters });
    const body = await request("/geocoder/v3/" + endpoint + "?" + search, {}, signal);
    return body.features.flatMap(({ properties: p, geometry }) => {
      if (geometry?.type !== "Point" || !p?.id || !p.names?.default) return [];
      const [lon, lat] = geometry.coordinates;
      return [{
        id: p.id, name: p.names.default, city: p.address?.locality, locality: p.address?.localityId,
        lat, lon,
        mode: p.stopPlaceTypes?.includes("airport") ? "airport" : p.transportModes?.[0]?.mode
      }];
    });
  }

  async function findCity(name, live, signal) {
    const preset = cities.find(city => normalize(city.name) === normalize(name));
    if (preset) return preset;
    if (!live) throw new Error("Choose one of the sample cities or switch on live data to search Norway.");
    const placesFound = await places("autocomplete", { q: name, layers: "place" }, signal);
    const city = placesFound.find(place => normalize(place.name) === normalize(name)) ?? placesFound[0];
    if (!city) throw new Error("City or area not found. Try another spelling.");
    return city;
  }

  function get(host, path, params, signal) {
    return request(path + "?" + new URLSearchParams(params), {}, signal, host);
  }

  let slNearbyCache;
  async function stockholmStops(origin, kind, text, signal) {
    if (kind === "search") {
      const body = await get(slPlanner, "/v2/stop-finder", {
        name_sf: text, any_obj_filter_sf: 2, type_sf: "any", maxAnyItems: 8
      }, signal);
      return (body.locations ?? []).flatMap(entry => {
        if (entry.type !== "stop" || !/^9091001\d{9}$/.test(entry.id) || !entry.productClasses?.includes(5)
            || !entry.coord || !entry.disassembledName) return [];
        const [lat, lon] = entry.coord;
        return [{ id: "SL:" + Number(entry.id.slice(-7)), name: entry.disassembledName, city: entry.parent?.name || "Stockholm", lat, lon }];
      });
    }
    if (!slNearbyCache || slNearbyCache.expires < Date.now()) {
      const [sites, points] = await Promise.all([
        get(sl, "/v1/sites", { expand: true }, signal),
        get(sl, "/v1/stop-points", {}, signal)
      ]);
      const now = Date.now();
      const current = item => (!item.valid?.from || stockholmTime(item.valid.from, now) <= now) &&
        (!item.valid?.to || stockholmTime(item.valid.to, now) >= now);
      const busAreas = new Set(points.filter(item => item.type === "BUSSTOP" && current(item)).map(item => item.stop_area?.id));
      const stops = sites.filter(item => item.stop_areas?.some(id => busAreas.has(id)) && current(item) &&
        Number.isFinite(item.lat) && Number.isFinite(item.lon))
        .map(item => ({ id: "SL:" + item.id, name: item.name, city: "Stockholm", lat: item.lat, lon: item.lon }));
      slNearbyCache = { expires: now + 30 * 60000, stops };
    }
    return slNearbyCache.stops.filter(stop => distance(origin, stop) <= 2);
  }

  async function berlinStops(origin, kind, text, signal) {
    const nearby = kind === "nearby";
    const results = await get(bvg, nearby ? "/locations/nearby" : "/locations", nearby
      ? { latitude: origin.lat, longitude: origin.lon, distance: 1500, results: 18, stops: true, poi: false }
      : { query: text, results: 6, stops: true, poi: false, addresses: false }, signal);
    return results.flatMap(entry => {
      if (!entry.id || !entry.name || !entry.location || !entry.products?.bus) return [];
      return [{ id: "BVG:" + entry.id, name: entry.name, city: "Berlin",
        lat: entry.location.latitude, lon: entry.location.longitude }];
    });
  }

  function stockholmTime(stamp, near = Date.now()) {
    if (!stamp) return NaN;
    if (/Z$|[+-]\d\d:\d\d$/.test(stamp)) return Date.parse(stamp);
    const wall = Date.parse(stamp + "Z");
    const year = new Date(wall).getUTCFullYear();
    const transition = month => {
      const last = new Date(Date.UTC(year, month, 31, 1));
      return +last - last.getUTCDay() * 86400000;
    };
    const start = transition(2);
    const end = transition(9);
    const standard = wall - 3600000;
    const summer = wall - 7200000;
    const candidates = [standard, summer].filter((time, index) =>
      index === 0 ? time < start || time >= end : time >= start && time < end);
    return candidates.sort((a, b) => Math.abs(a - near) - Math.abs(b - near))[0] ?? NaN;
  }

  async function stops(origin, kind, text, live, signal) {
    if (!supports(kind, origin)) throw new Error("Airport lookup is available in Norway.");
    let results;
    if (!live) {
      results = samples.filter(stop => stop.city === (origin.city || origin.name) && (
        kind === "airport" ? stop.mode === "airport" :
        kind === "nearby" ? stop.mode === "bus" : normalize(stop.name).includes(normalize(text))
      ));
    } else if (origin.provider === "stockholm") {
      results = await stockholmStops(origin, kind, text, signal);
    } else if (origin.provider === "berlin") {
      results = await berlinStops(origin, kind, text, signal);
    } else {
      const point = { lat: origin.lat, lon: origin.lon };
      if (kind === "search") {
        const filter = origin.locality ? { localities: origin.locality } : {};
        results = await places("autocomplete", { q: text, layers: "stopPlace", ...point, ...filter }, signal);
      } else {
        const airport = kind === "airport";
        results = await places("reverse", {
          ...point, radius: airport ? "200" : "2", distanceSort: "true", limit: "8",
          stopPlaceTypes: airport ? "airport" : "onstreetBus,busStation"
        }, signal);
      }
    }
    results = results.map(stop => ({ ...stop, distance: distance(origin, stop) }));
    return kind === "search" ? results.slice(0, 5) : results.sort((a, b) => a.distance - b.distance).slice(0, 5);
  }

  const upcoming = entries => entries.filter(entry => Number.isFinite(entry.time) && entry.time >= Date.now() - 30000)
    .sort((a, b) => a.time - b.time).slice(0, 10);

  async function stockholmDepartures(stop, signal) {
    const body = await get(sl, "/v1/sites/" + encodeURIComponent(stop.id.slice(3)) + "/departures",
      { forecast: 15, transport: "BUS" }, signal);
    return upcoming(body.departures.flatMap((entry, index) => {
      if (["CANCELLED", "PASSED"].includes(entry.state) || entry.journey?.state === "CANCELLED" || !entry.line?.designation) return [];
      const realtime = Boolean(entry.expected && (entry.state === "ATSTOP" ||
        entry.journey?.prediction_state === "NORMAL" || entry.expected !== entry.scheduled));
      return [{
        id: [stop.id, index, entry.journey?.id].join("/"), provider: "stockholm", routeAvailable: false,
        line: entry.line.designation, destination: entry.destination || "Departure", platform: entry.stop_point?.designation,
        time: stockholmTime(realtime ? entry.expected : entry.scheduled), realtime
      }];
    }));
  }

  async function berlinDepartures(stop, signal) {
    const body = await get(bvg, "/stops/" + encodeURIComponent(stop.id.slice(4)) + "/departures", {
      results: 10, duration: 60, remarks: false, suburban: false, subway: false, tram: false,
      ferry: false, express: false, regional: false
    }, signal);
    return upcoming(body.departures.flatMap((entry, index) => {
      if (entry.cancelled || entry.line?.product !== "bus") return [];
      return [{
        id: [stop.id, index, entry.tripId].join("/"), provider: "berlin", journey: entry.tripId,
        boarding: entry.stop?.id, routeAvailable: Boolean(entry.tripId), line: entry.line.name,
        destination: entry.direction || entry.destination?.name || "Departure",
        platform: entry.platform || entry.plannedPlatform, time: Date.parse(entry.when || entry.plannedWhen),
        realtime: Boolean(entry.when && (entry.delay != null || entry.prognosisType != null))
      }];
    }));
  }

  async function departures(stop, live, signal) {
    if (!live) {
      return stop.departures.map(([line, destination, platform, wait, realtime], index) => ({
        id: stop.id + ":" + index, line, destination, platform, time: Date.now() + wait * 60000 - 800, realtime
      }));
    }
    if (stop.id.startsWith("SL:")) return stockholmDepartures(stop, signal);
    if (stop.id.startsWith("BVG:")) return berlinDepartures(stop, signal);
    const data = await graph(planner, boardQuery, { id: stop.id }, signal);
    if (!data?.stopPlace) throw new Error("Entur has no departure board for this stop.");
    return data.stopPlace.estimatedCalls
      .filter(call => call.forBoarding && !call.cancellation)
      .map(call => ({
        id: [call.serviceJourney.id, call.date, call.stopPositionInPattern].join("/"),
        journey: call.serviceJourney.id, day: call.date, boarding: call.stopPositionInPattern,
        line: call.serviceJourney.line.publicCode || call.serviceJourney.line.transportMode,
        destination: call.destinationDisplay?.frontText || "Departure",
        platform: call.quay.publicCode,
        time: Date.parse(call.realtime ? call.expectedDepartureTime : call.aimedDepartureTime),
        realtime: call.realtime
      }))
      .filter(departure => Number.isFinite(departure.time))
      .sort((a, b) => a.time - b.time);
  }

  async function route(stop, trip, live, signal) {
    if (!live) {
      const names = samplePatterns[stop.id + ":" + trip.line] ?? [stop.name, trip.destination];
      const boarding = names.indexOf(stop.name);
      return names.map((name, index) => ({
        name, boarding: index === boarding, time: trip.time + (index - boarding) * 125000
      }));
    }
    if (trip.provider === "stockholm") return [];
    if (trip.provider === "berlin") {
      const body = await get(bvg, "/trips/" + encodeURIComponent(trip.journey), { stopovers: true, remarks: false }, signal);
      return (body.trip?.stopovers ?? []).flatMap(entry => {
        if (entry.passBy || !entry.stop?.name) return [];
        const stamp = entry.departure || entry.arrival || entry.plannedDeparture || entry.plannedArrival;
        const realtime = entry.departure
          ? entry.departureDelay != null || entry.departurePrognosisType != null
          : Boolean(entry.arrival && (entry.arrivalDelay != null || entry.arrivalPrognosisType != null));
        return [{
          name: entry.stop.name, lat: entry.stop.location?.latitude, lon: entry.stop.location?.longitude,
          time: Date.parse(stamp), realtime, cancelled: entry.cancelled || body.trip.cancelled,
          boarding: entry.stop.id === trip.boarding
        }];
      });
    }
    const data = await graph(planner, routeQuery, { id: trip.journey, day: trip.day }, signal);
    const calls = data?.serviceJourney?.estimatedCalls ?? [];
    return calls.map(({ p, q, e, a, r, c }) => ({
      name: q.n, lat: q.y, lon: q.x, time: Date.parse(e), departed: Boolean(a),
      realtime: r, cancelled: c, boarding: p === trip.boarding
    }));
  }

  async function vehicle(trip, signal) {
    if (trip.provider === "berlin" || trip.provider === "stockholm") return null;
    const data = await graph(vehicles, positionQuery, { id: trip.journey, day: trip.day }, signal);
    const recent = (data?.vehicles ?? [])
      .filter(entry => entry.location && Date.now() - Date.parse(entry.lastUpdated) <= 90000)
      .sort((a, b) => Date.parse(b.lastUpdated) - Date.parse(a.lastUpdated))[0];
    return recent ? { lat: recent.location.latitude, lon: recent.location.longitude, updated: Date.parse(recent.lastUpdated) } : null;
  }

  function progress(calls, position, now = Date.now()) {
    if (position && now - position.updated <= 90000) {
      let nearest = { index: -1, km: 1.2 };
      calls.forEach((call, index) => {
        if (call.cancelled || !Number.isFinite(call.lat) || !Number.isFinite(call.lon)) return;
        const km = distance(position, call);
        if (km < nearest.km) nearest = { index, km };
      });
      if (nearest.index >= 0) return { index: nearest.index, text: "Nearest by GPS" };
    }
    const index = calls.findIndex(call => !call.cancelled && !call.departed && call.time >= now);
    if (index < 0) return { index, text: "Route ended" };
    const text = calls[index].realtime ? "Next by live ETA" : "Next by timetable";
    return { index, text };
  }

  return { cities, isAirport, supports, findCity, stops, departures, route, vehicle, progress, distance };
})();
