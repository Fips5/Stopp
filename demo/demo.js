"use strict";

const ui = Object.fromEntries([
  "city-form", "city", "change-city", "city-options", "current-area", "coverage-note", "search-form", "query", "nearby", "airport", "gps", "live",
  "results-title", "results-count", "status", "results", "data-mode", "watch-clock",
  "watch-content", "screen-label", "board-tab", "map-tab", "refresh",
  "keyboard-toggle", "keyboard", "keys-stop", "keys-city", "keys", "key-hint", "key-mode", "key-search",
  "save-stop", "save-dialog", "save-close", "save-name", "save-actions", "saved-section", "saved-stops", "saved-status", "watch-note"
].map(id => [id, document.getElementById(id)]));

const clock = new Intl.DateTimeFormat("en-GB", { hour: "2-digit", minute: "2-digit", timeZone: "Europe/Oslo" });
const distanceText = km => km < 1 ? Math.round(km * 1000) + " m" : km.toFixed(1) + " km";
const waitMinutes = time => Math.max(0, Math.ceil((time - Date.now()) / 60000));
const waitText = time => waitMinutes(time) === 0 ? "Due" : waitMinutes(time) + " min";
const node = (tag, className, text) => {
  const element = document.createElement(tag);
  if (className) element.className = className;
  if (text) element.textContent = text;
  return element;
};

let city = Transit.cities[0];
let origin = city;
let results = [];
let selected = null;
let trips = [];
let view = "board";
let activeRequest = null;
let boardStatus = "";
let watchKey = "";
let routeRequest;
let selectedTrip;
let routeStops = [];
let routePosition;
let routeStatus = "";
let followRoute = true;

function begin() {
  activeRequest?.abort();
  activeRequest = new AbortController();
  return activeRequest.signal;
}

function renderResults() {
  ui["results-count"].textContent = results.length ? results.length + (results.length === 1 ? " stop" : " stops") : "";
  ui.results.replaceChildren(...results.map(stop => {
    const item = node("li");
    const button = node("button", "result");
    button.type = "button";
    if (selected?.id === stop.id) button.setAttribute("aria-current", "true");
    const symbol = node("span", "symbol", stop.mode === "airport" ? "✈" : stop.mode === "rail" ? "↔" : "○");
    symbol.setAttribute("aria-hidden", "true");
    button.append(symbol, node("b", "", stop.name), node("small", "", stop.city || city.name), node("span", "distance", distanceText(stop.distance)));
    button.addEventListener("click", () => {
      openStop(stop, begin());
      ui.results.querySelector('[aria-current="true"]')?.focus();
    });
    item.append(button);
    return item;
  }));
}

function renderFinder() {
  ui["current-area"].textContent = origin === city ? city.name : "Your location";
  const airport = Transit.supports?.("airport", origin) ?? true;
  const gps = Transit.supports?.("gps", origin) ?? true;
  ui.airport.disabled = !airport;
  ui.airport.title = airport ? "Find the closest airports" : "Airports are unavailable in this area";
  ui.gps.disabled = !gps;
  ui.gps.title = gps ? "Send your location once to the selected live source" : "Location search is unavailable in this area";
  const notice = [!airport && "Airport lookup is available in Norway.",
    !gps && "Choose a city or search by stop name."].filter(Boolean).join(" ");
  ui["coverage-note"].hidden = !notice;
  ui["coverage-note"].textContent = notice;
  for (const button of ui["city-options"].children) {
    button.setAttribute("aria-pressed", button.textContent === city.name);
  }
}

function showCityPicker(show) {
  ui["city-form"].hidden = !show;
  ui["change-city"].setAttribute("aria-expanded", show);
}

function renderWatch() {
  ui["watch-clock"].textContent = clock.format(new Date());
  ui["screen-label"].textContent = view === "route" ? "TRIP STOPS" : view === "map" ? "STOP MAP" : "DEPARTURES";
  ui["board-tab"].setAttribute("aria-pressed", view === "board");
  ui["board-tab"].textContent = view === "route" ? "Back to departures" : "Departures";
  ui["map-tab"].setAttribute("aria-pressed", view === "map");
  ui["map-tab"].disabled = !selected;
  ui.refresh.disabled = !selected || boardStatus === "Loading departures…" || (view === "route" && routeStatus === "Loading route…");
  ui.refresh.title = view === "route" ? "Refresh trip stops" : "Refresh departures";
  ui.refresh.setAttribute("aria-label", ui.refresh.title);
  renderSaveButton();
  const content = ui["watch-content"];
  const upcoming = trips.filter(trip => trip.time >= Date.now() - 30000);
  const noRoutes = view === "board" && upcoming.length > 0 && upcoming.every(trip => trip.routeAvailable === false);
  ui["watch-note"].hidden = !noRoutes;
  ui["watch-note"].textContent = noRoutes ? "Trip stop lists are unavailable from this source." : "";
  const key = JSON.stringify([view, selected?.id, boardStatus, selectedTrip?.id, routeStatus,
    routeStops.map(call => [call.name, call.time, call.cancelled]), upcoming.map(trip => [trip.id, trip.time])]);
  if (watchKey === key) {
    if (view === "route") markRoute();
    else content.querySelectorAll("time[data-countdown]").forEach(time => {
      const remaining = waitText(Number(time.dataset.countdown));
      if (time.textContent !== remaining) time.textContent = remaining;
    });
    return;
  }
  watchKey = key;
  const scroll = content.querySelector(".watch-scroll");
  const previousScroll = scroll?.dataset.view === view ? scroll.scrollTop : 0;
  content.replaceChildren();
  if (!selected) {
    content.append(node("p", "watch-message", "Select a stop to see departures."));
    return;
  }
  content.append(node("h3", "", view === "route" ? selectedTrip.line + " · " + selectedTrip.destination : selected.name));
  if (view === "route") {
    paintRoute(content, previousScroll);
    return;
  }
  if (view === "map") {
    paintMap(content);
    return;
  }
  if (!upcoming.length) {
    const empty = selected.id.startsWith("SL:") ? "No buses in the next 15 minutes." : "No upcoming departures.";
    content.append(node("p", "watch-message", boardStatus || empty));
    return;
  }
  const viewport = node("div", "watch-scroll");
  viewport.dataset.view = "board";
  viewport.tabIndex = 0;
  viewport.setAttribute("aria-label", "Scroll departures");
  const table = node("table", "departure-table");
  table.setAttribute("aria-label", "Departures from " + selected.name);
  const headings = table.createTHead().insertRow();
  for (const heading of ["Line", "Destination", "Due"]) {
    const cell = node("th", "", heading);
    cell.scope = "col";
    headings.append(cell);
  }
  const rows = table.createTBody();
  for (const trip of upcoming) {
    const row = rows.insertRow();
    if (trip.routeAvailable === false) {
      row.insertCell().append(node("span", "line-number line-static", trip.line));
    } else {
      const route = node("button", "line-number", trip.line);
      route.type = "button";
      route.setAttribute("aria-label", "View line " + trip.line + " to " + trip.destination);
      route.addEventListener("click", () => openRoute(trip));
      row.insertCell().append(route);
    }
    const journey = row.insertCell();
    journey.append(node("span", "destination-name", trip.destination),
      node("small", "table-note", [trip.platform, trip.realtime ? (ui.live.checked ? "Live ETA" : "Example ETA") : "Scheduled"].filter(Boolean).join(" · ")));
    const time = node("time", "due", waitText(trip.time));
    time.dateTime = new Date(trip.time).toISOString();
    time.dataset.countdown = trip.time;
    row.insertCell().append(time, node("small", "table-note", clock.format(trip.time)));
  }
  viewport.append(table);
  content.append(viewport);
  viewport.scrollTop = previousScroll;
}

function paintRoute(content, previousScroll) {
  if (!routeStops.length) {
    content.append(node("p", "watch-message", routeStatus || "No stop sequence is available."));
    return;
  }
  const overview = node("p", "route-overview");
  const viewport = node("div", "watch-scroll");
  viewport.dataset.view = "route";
  viewport.tabIndex = 0;
  viewport.setAttribute("aria-label", "Scroll trip stops");
  for (const input of ["wheel", "pointerdown", "keydown"]) {
    viewport.addEventListener(input, () => { followRoute = false; }, { passive: true });
  }
  const list = node("ol", "route-list");
  for (const stop of routeStops) {
    const row = node("li", "route-stop");
    const label = node("span", "route-stop-name", stop.name);
    if (stop.boarding || stop.cancelled) {
      label.append(node("small", "table-note", stop.cancelled ? "Cancelled" : "Your stop"));
    }
    row.append(label, node("span", "route-time", Number.isFinite(stop.time) ? clock.format(stop.time) : ""));
    list.append(row);
  }
  viewport.append(list);
  content.append(overview, viewport);
  viewport.scrollTop = previousScroll;
  markRoute();
}

function markRoute() {
  if (!routeStops.length) return;
  const current = Transit.progress(routeStops, routePosition);
  const overview = ui["watch-content"].querySelector(".route-overview");
  if (!overview) return;
  const summary = (ui.live.checked ? current.text : "Sample route") + " · " + routeStops.length + " stops";
  if (overview.textContent !== summary) overview.textContent = summary;
  const list = ui["watch-content"].querySelector(".route-list");
  const previous = list.querySelector('[aria-current="step"]');
  const row = list.children[current.index];
  if (previous !== row) {
    previous?.removeAttribute("aria-current");
    row?.setAttribute("aria-current", "step");
    if (followRoute && row) {
      const viewport = list.parentElement;
      viewport.scrollTop += row.getBoundingClientRect().top - viewport.getBoundingClientRect().top - 22;
    }
  }
}

function closeRoute() {
  routeRequest?.abort();
  selectedTrip = null;
  routeStops = [];
  routePosition = null;
  routeStatus = "";
  followRoute = true;
}

async function openRoute(trip, refresh = false) {
  if (trip.routeAvailable === false) return;
  if (!refresh) closeRoute();
  else routeRequest?.abort();
  const signal = (routeRequest = new AbortController()).signal;
  const stop = selected;
  const live = ui.live.checked;
  selectedTrip = trip;
  view = "route";
  routeStatus = "Loading route…";
  renderWatch();
  if (live) {
    Transit.vehicle(trip, signal).catch(() => null).then(position => {
      if (!signal.aborted) {
        routePosition = position;
        renderWatch();
      }
    });
  }
  try {
    const calls = await Transit.route(stop, trip, live, signal);
    if (signal.aborted) return;
    routeStops = calls;
    routeStatus = "";
  } catch (error) {
    if (signal.aborted) return;
    routeStatus = error.message;
  }
  renderWatch();
}

function paintMap(content) {
  const canvas = node("canvas", "stop-map");
  canvas.width = 360;
  canvas.height = 240;
  canvas.setAttribute("role", "img");
  canvas.setAttribute("aria-label", selected.name + " relative to " + origin.name + ", north is up.");
  const context = canvas.getContext("2d");
  const x = (selected.lon - origin.lon) * Math.cos(origin.lat * Math.PI / 180);
  const y = selected.lat - origin.lat;
  const scale = 124 / (Math.max(Math.abs(x), Math.abs(y) * 1.4) || 1);
  const dx = x * scale / 2;
  const dy = -y * scale / 2;
  const points = [[180 - dx, 120 - dy], [180 + dx, 120 + dy]];
  context.strokeStyle = "#324d3f";
  context.lineWidth = 2;
  for (const radius of [35, 69, 103]) {
    context.beginPath();
    context.arc(180, 120, radius, 0, Math.PI * 2);
    context.stroke();
  }
  context.strokeStyle = "#bff086";
  context.setLineDash([8, 7]);
  context.beginPath();
  context.moveTo(...points[0]);
  context.lineTo(...points[1]);
  context.stroke();
  for (const [index, [px, py]] of points.entries()) {
    context.fillStyle = index ? "#bff086" : "#98b2a2";
    context.beginPath();
    context.arc(px, py, index ? 11 : 8, 0, Math.PI * 2);
    context.fill();
  }
  context.fillStyle = "#a6c2ad";
  context.font = "bold 23px system-ui";
  context.fillText("N ↑", 12, 34);
  content.append(canvas, node("p", "trip-detail", distanceText(Transit.distance(origin, selected)) + " straight-line · " + origin.name));
}

async function openStop(stop, signal, nextView = "board") {
  closeRoute();
  view = nextView;
  selected = stop;
  trips = [];
  boardStatus = "Loading departures…";
  renderResults();
  renderWatch();
  try {
    const departures = await Transit.departures(stop, ui.live.checked, signal);
    if (signal.aborted) return;
    trips = departures;
    boardStatus = "";
  } catch (error) {
    if (signal.aborted) return;
    boardStatus = error.message;
  }
  renderWatch();
}

async function findStops(kind, { text = "", cityName, newOrigin } = {}) {
  if (!cityName && !newOrigin && Transit.supports?.(kind, origin) === false) {
    ui.status.textContent = "Airport lookup is available in Norway.";
    return;
  }
  const signal = begin();
  closeRoute();
  view = "board";
  ui["results-title"].textContent = kind === "airport" ? "Closest airports" : kind === "search" ? "Search results" : "Nearby stops";
  ui.status.textContent = cityName ? "Looking up " + cityName + "…" : "Finding stops…";
  results = [];
  selected = null;
  trips = [];
  renderResults();
  renderWatch();
  try {
    if (cityName) {
      const found = await Transit.findCity(cityName, ui.live.checked, signal);
      if (signal.aborted) return;
      if (city.name !== found.name) ui.query.value = "";
      city = found;
      origin = city;
      ui.city.value = city.name;
      if (keyTarget === ui.city) chooseKeyTarget(ui.query);
      if (!ui["city-form"].hidden) {
        showCityPicker(false);
        ui["change-city"].focus({ preventScroll: true });
      }
    }
    if (newOrigin) origin = newOrigin;
    renderFinder();
    const found = await Transit.stops(origin, kind, text, ui.live.checked, signal);
    if (signal.aborted) return;
    results = found;
    ui.status.textContent = results.length
      ? (kind === "search" ? city.name : origin === city ? "From " + city.name + " city centre" : "From your location")
      : "No matching stops near " + origin.name + ".";
    renderResults();
    if (results.length) openStop(results[0], signal);
  } catch (error) {
    if (!signal.aborted) ui.status.textContent = error.message;
  }
}

ui["change-city"].addEventListener("click", () => showCityPicker(ui["city-form"].hidden));
ui["city-options"].replaceChildren(...Transit.cities.map(preset => {
  const button = node("button", "control", preset.name);
  button.type = "button";
  button.addEventListener("click", () => findStops("nearby", { cityName: preset.name }));
  return button;
}));

ui["city-form"].addEventListener("submit", event => {
  event.preventDefault();
  clearTap();
  const name = ui.city.value.trim();
  if (name) findStops("nearby", { cityName: name });
});
ui["search-form"].addEventListener("submit", event => {
  event.preventDefault();
  clearTap();
  const text = ui.query.value.trim();
  if (text) findStops(Transit.isAirport(text) ? "airport" : "search", { text });
});
ui.nearby.addEventListener("click", () => findStops("nearby"));
ui.airport.addEventListener("click", () => findStops("airport"));
ui.live.addEventListener("change", () => {
  ui["data-mode"].textContent = ui.live.checked ? "LIVE DATA" : "SAMPLE DATA";
  ui["saved-status"].textContent = "";
  renderSavedStops();
  findStops("nearby", { cityName: ui.live.checked ? city.name : Transit.cities.find(item => item.name === city.name)?.name || "Trondheim" });
});
ui.gps.addEventListener("click", () => {
  if (!ui.live.checked) {
    ui.status.textContent = "Switch on live data to look up stops near your location.";
    return;
  }
  if (!navigator.geolocation) {
    ui.status.textContent = "Location is unavailable. You can still set a city.";
    return;
  }
  const signal = begin();
  ui.status.textContent = "Getting your location…";
  navigator.geolocation.getCurrentPosition(({ coords }) => {
    if (!signal.aborted) findStops("nearby", { newOrigin: { ...city, city: city.name, name: "your location", lat: coords.latitude, lon: coords.longitude } });
  }, () => {
    if (!signal.aborted) ui.status.textContent = "Could not get your location. Set a city to continue.";
  }, { timeout: 15000, maximumAge: 30000 });
});
ui["board-tab"].addEventListener("click", () => { closeRoute(); view = "board"; renderWatch(); });
ui["map-tab"].addEventListener("click", () => { closeRoute(); view = "map"; renderWatch(); });
ui.refresh.addEventListener("click", () => {
  if (view === "route" && selectedTrip) openRoute(selectedTrip, true);
  else if (selected) openStop(selected, begin(), view);
});

let keyTarget = ui.query;
let numbers = false;
let multiTap = null;
let tapTimer;
const cycleDelay = 850;
const textKeys = [
  ["123"], ["2", "abc"], ["3", "def"],
  ["4", "ghi"], ["5", "jkl"], ["6", "mno"],
  ["7", "pqrs"], ["8", "tuv"], ["9", "wxyz"],
  ["ÆØÅ", "æøåäöüß"], ["Space", " "], ["Del"]
];
const digitKeys = [
  ["1", "1"], ["2", "2"], ["3", "3"], ["4", "4"], ["5", "5"], ["6", "6"],
  ["7", "7"], ["8", "8"], ["9", "9"], ["- .", "-."], ["0", "0"], ["Del"]
];

function paintKeyboard() {
  ui["keys-stop"].setAttribute("aria-pressed", keyTarget === ui.query);
  ui["keys-city"].setAttribute("aria-pressed", keyTarget === ui.city);
  ui["key-mode"].hidden = !numbers;
  ui["key-hint"].textContent = numbers
    ? "Tap a digit to add it. Tap − . again for a period."
    : "Tap a key repeatedly to cycle letters. Pause before typing another letter on the same key.";
  ui.keys.replaceChildren(...(numbers ? digitKeys : textKeys).map(([label, characters]) => {
    const key = node("button");
    key.type = "button";
    const letters = characters?.split("").map(letter => letter === "ß" ? "ß" : letter.toUpperCase()).join(" ");
    key.setAttribute("aria-label", label === "Del" ? "Delete" : characters?.length > 1 ? letters : label);
    key.append(node("b", "", label));
    if (characters?.length > 1 && label.length === 1) key.append(node("small", "", characters.toUpperCase()));
    if (label === "ÆØÅ") key.append(node("small", "", "Ä Ö Ü ß"));
    key.addEventListener("click", () => {
      if (label === "123") {
        setKeyMode(true);
        ui.keys.firstElementChild.focus();
      }
      else if (label === "Del") deleteKey();
      else tapKey(key, characters);
    });
    return key;
  }));
}

function clearTap() {
  clearTimeout(tapTimer);
  if (multiTap) delete multiTap.key.dataset.cycling;
  multiTap = null;
}

function tapKey(key, characters) {
  let start = keyTarget.selectionStart;
  let end = keyTarget.selectionEnd;
  let index = 0;
  if (multiTap?.key === key && end === multiTap.offset + 1 && start === end) {
    start = multiTap.offset;
    index = (multiTap.index + 1) % characters.length;
  }
  clearTap();
  if (keyTarget.value.length - (end - start) >= keyTarget.maxLength) return;
  keyTarget.setRangeText(characters[index], start, end, "end");
  if (characters.length > 1) {
    multiTap = { key, index, offset: start };
    key.dataset.cycling = "true";
    tapTimer = setTimeout(clearTap, cycleDelay);
  }
}

function deleteKey() {
  clearTap();
  const start = keyTarget.selectionStart;
  const end = keyTarget.selectionEnd;
  keyTarget.setRangeText("", start === end ? Math.max(0, start - 1) : start, end, "end");
}

function setKeyMode(numeric) {
  clearTap();
  numbers = numeric;
  paintKeyboard();
}

function chooseKeyTarget(input) {
  keyTarget = input;
  if (input === ui.city) showCityPicker(true);
  ui["key-search"].textContent = input === ui.city ? "Use city" : "Search";
  setKeyMode(false);
}

ui["keyboard-toggle"].addEventListener("click", () => {
  clearTap();
  ui.keyboard.hidden = !ui.keyboard.hidden;
  ui["keyboard-toggle"].setAttribute("aria-expanded", !ui.keyboard.hidden);
});
ui["keys-stop"].addEventListener("click", () => chooseKeyTarget(ui.query));
ui["keys-city"].addEventListener("click", () => chooseKeyTarget(ui.city));
ui["key-mode"].addEventListener("click", () => {
  setKeyMode(false);
  ui.keys.firstElementChild.focus();
});
ui["key-search"].addEventListener("click", () => { clearTap(); keyTarget.form.requestSubmit(); });
ui.query.addEventListener("input", clearTap);
ui.city.addEventListener("input", clearTap);

const savedKey = "stopp-norge/saved-stops/v1";
const emptySaved = () => ({ favorites: [], home: null, work: null });
const savedStops = loadSavedStops();

function loadSavedStops() {
  const loaded = { sample: emptySaved(), live: emptySaved() };
  try {
    const stored = JSON.parse(localStorage.getItem(savedKey));
    for (const mode of ["sample", "live"]) {
      if (Array.isArray(stored?.[mode]?.favorites)) loaded[mode] = stored[mode];
    }
  } catch {
    // Retain usable session state when storage is unavailable.
  }
  return loaded;
}

function savedForMode() {
  return savedStops[ui.live.checked ? "live" : "sample"];
}

function renderSaveButton() {
  const button = ui["save-stop"];
  button.hidden = !selected;
  if (!selected) return;
  const { favorites, home, work } = savedForMode();
  const saved = favorites.some(stop => stop.id === selected.id) || home?.id === selected.id || work?.id === selected.id;
  const icon = saved ? "★" : "☆";
  const description = (saved ? "Manage saved stop " : "Save stop ") + selected.name;
  if (button.textContent !== icon) button.textContent = icon;
  if (button.title !== description) {
    button.setAttribute("aria-label", description);
    button.title = description;
  }
}

function renderSavedStops() {
  const { favorites, home, work } = savedForMode();
  const entries = [["Home", home], ["Work", work], ...favorites.map(stop => ["Favorite", stop])].filter(([, stop]) => stop);
  ui["saved-section"].hidden = !entries.length;
  ui["saved-stops"].replaceChildren(...entries.map(([label, stop]) => {
    const button = node("button");
    button.type = "button";
    button.append(node("b", "", label), node("span", "", stop.name));
    button.addEventListener("click", () => {
      ui["saved-status"].textContent = "";
      const preset = Transit.cities.find(item => item.name === stop.city);
      if (preset && preset.name !== city.name) {
        city = origin = preset;
        ui.city.value = city.name;
        ui.query.value = "";
        ui["results-title"].textContent = "Saved stop";
        ui.status.textContent = city.name;
        results = [];
        renderFinder();
      }
      openStop(stop, begin());
    });
    return button;
  }));
}

function saveOptions() {
  const stop = selected;
  if (!stop) return;
  const saved = savedForMode();
  const entry = { ...stop };
  delete entry.distance;
  const { id, name } = entry;
  const favorite = saved.favorites.some(item => item.id === id);
  const option = (label, action, detail) => {
    const button = node("button");
    button.type = "button";
    button.append(node("span", "", label));
    if (detail) button.append(node("small", "", detail));
    button.addEventListener("click", () => {
      const feedback = action();
      let suffix = "";
      try {
        localStorage.setItem(savedKey, JSON.stringify(savedStops));
      } catch {
        suffix = " for this session";
      }
      ui["saved-status"].textContent = feedback + suffix + ".";
      renderSaveButton();
      renderSavedStops();
      ui["save-dialog"].close();
    });
    return button;
  };
  ui["save-name"].textContent = name;
  ui["save-actions"].replaceChildren(
    option(favorite ? "Remove from favorites" : "Add to favorites", () => {
      if (favorite) {
        saved.favorites = saved.favorites.filter(item => item.id !== id);
        return "Removed " + name + " from favorites";
      }
      saved.favorites.push(entry);
      return "Added " + name + " to favorites";
    }),
    ...["home", "work"].map(slot => {
      const current = saved[slot];
      if (current?.id === id) return option("Remove " + slot, () => {
        saved[slot] = null;
        return "Removed " + slot + " stop";
      });
      return option(current ? "Replace " + slot : "Set as " + slot, () => {
        saved[slot] = entry;
        return "Set " + name + " as " + slot;
      }, current ? "Currently " + current.name : null);
    })
  );
  ui["save-dialog"].showModal();
}

ui["save-stop"].addEventListener("click", saveOptions);
ui["save-close"].addEventListener("click", () => ui["save-dialog"].close());
renderSavedStops();
paintKeyboard();
setInterval(() => {
  if (view === "route" && selectedTrip && ui.live.checked && !document.hidden) openRoute(selectedTrip, true);
}, 45000);
setInterval(renderWatch, 4000);
findStops("nearby");
