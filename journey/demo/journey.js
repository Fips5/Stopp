"use strict";

const trip = {
  line: "3",
  headsign: "Lohove",
  destination: "Moholt studentby",
  startTime: 17 * 60 + 30,
  departure: 4,
  stops: [
    { name: "Prinsens gate", afterDeparture: 0 },
    { name: "Nidarosdomen", afterDeparture: 2 },
    { name: "Samfundet", afterDeparture: 4 },
    { name: "Gløshaugen", afterDeparture: 6 },
    { name: "Berg studentby", afterDeparture: 8 },
    { name: "Moholt", afterDeparture: 11 }
  ],
  walk: [
    { turn: "Turn left", arrow: "↰", street: "Jonsvannsveien", distance: 120, duration: 1 },
    { turn: "Turn right", arrow: "↱", street: "Moholt studentby", distance: 180, duration: 2 }
  ]
};

const $ = id => document.getElementById(id);
const stageButtons = document.querySelectorAll("[data-stage]");
const boardAt = trip.stops[0].name;
const alightAt = trip.stops.at(-1).name;
const busArrival = trip.departure + trip.stops.at(-1).afterDeparture;
const tripArrival = busArrival + trip.walk.reduce((total, step) => total + step.duration, 0);
let state;

function time(offset) {
  const minute = (trip.startTime + offset) % (24 * 60);
  return [Math.floor(minute / 60), minute % 60].map(value => String(value).padStart(2, "0")).join(":");
}

function showTime(element, offset) {
  element.textContent = time(offset);
  element.dateTime = time(offset);
}

function stopsLeft(count) {
  return count === 1 ? "1 stop left" : `${count} stops left`;
}

function reset(stage = "waiting") {
  state = { stage, stopIndex: 0, walkIndex: 0, wait: 0 };
  render();
}

function advance() {
  switch (state.stage) {
    case "waiting":
      if (state.wait === trip.departure) state.stage = "riding";
      else state.wait += 1;
      break;
    case "riding":
      if (state.stopIndex === trip.stops.length - 1) state.stage = "walking";
      else state.stopIndex += 1;
      break;
    case "walking":
      if (state.walkIndex === trip.walk.length - 1) state.stage = "arrived";
      else state.walkIndex += 1;
      break;
    case "arrived":
      reset();
      return;
  }
  render();
}

function view() {
  if (state.stage === "waiting") {
    const ready = state.wait === trip.departure;
    const minutes = trip.departure - state.wait;
    return {
      stage: ready ? "Ready to board" : "Waiting for bus",
      symbol: trip.line,
      main: ready ? "Board now" : `${minutes} min`,
      detail: boardAt,
      footer: `Bus ${trip.line} to ${trip.headsign} · ${time(trip.departure)}`,
      title: ready ? `Board bus ${trip.line} toward ${trip.headsign}` : `Wait at ${boardAt}`,
      instruction: ready ? `Tap “I’m on board” to follow the stops to ${alightAt}.` : `Bus ${trip.line} departs at ${time(trip.departure)}.`,
      elapsed: state.wait,
      action: ready ? "I’m on board" : "Advance 1 minute"
    };
  }
  if (state.stage === "riding") {
    const current = trip.stops[state.stopIndex];
    const next = trip.stops[state.stopIndex + 1];
    const remaining = trip.stops.length - state.stopIndex - 1;
    return {
      stage: next ? "On the bus" : "Get off here",
      symbol: trip.line,
      main: next ? `${remaining}` : "Get off",
      detail: current.name,
      footer: next ? `${stopsLeft(remaining)} · Get off ${time(busArrival)}` : `Arrive ${time(tripArrival)}`,
      title: next ? `Current stop · ${current.name}` : `Get off at ${current.name}`,
      instruction: next ? `Next stop ${next.name} · ${stopsLeft(remaining)} · Get off at ${time(busArrival)}.` : `Walk to ${trip.destination} from this stop.`,
      elapsed: trip.departure + current.afterDeparture,
      action: next ? "Next stop" : "Start walking",
      markerCount: trip.stops.length,
      markerIndex: state.stopIndex
    };
  }
  if (state.stage === "walking") {
    const step = trip.walk[state.walkIndex];
    const walked = trip.walk.slice(0, state.walkIndex).reduce((total, part) => total + part.duration, 0);
    return {
      stage: "Walking",
      symbol: step.arrow,
      main: `${step.distance} m`,
      detail: step.street,
      footer: `${step.turn} · Arrive ${time(tripArrival)}`,
      title: `${step.turn} in ${step.distance} m`,
      instruction: `Onto ${step.street}`,
      elapsed: busArrival + walked,
      action: state.walkIndex === trip.walk.length - 1 ? "Mark arrived" : "Next turn",
      markerCount: trip.walk.length,
      markerIndex: state.walkIndex
    };
  }
  return {
    stage: "Journey complete",
    symbol: "✓",
    main: "Arrived",
    detail: trip.destination,
    footer: time(tripArrival),
    title: `You’ve arrived at ${trip.destination}`,
    instruction: `Sample journey finished at ${time(tripArrival)}.`,
    elapsed: tripArrival,
    action: "Replay journey"
  };
}

function renderMarkers({ markerCount = 0, markerIndex = 0 }) {
  const markers = Array.from({ length: markerCount }, (_, index) => {
    const marker = document.createElement("i");
    if (index < markerIndex) marker.dataset.complete = "";
    if (index === markerIndex) marker.dataset.current = "";
    return marker;
  });
  $("watch-markers").replaceChildren(...markers);
}

function renderPlan() {
  const walking = state.stage === "walking" || state.stage === "arrived";
  const current = walking ? state.walkIndex : state.stopIndex;
  const started = state.stage !== "waiting";
  const items = walking
    ? trip.walk.map(step => ({ name: step.street, value: `${step.distance} m` }))
    : trip.stops.map(stop => ({ name: stop.name, value: time(trip.departure + stop.afterDeparture) }));

  $("plan-title").textContent = walking ? "Walking directions" : "Bus stops";
  $("plan-detail").textContent = walking ? `${items.length} turns` : `${items.length - 1} stops to ${alightAt}`;
  $("route-steps").replaceChildren(...items.map((item, index) => {
    const row = document.createElement("li");
    const label = document.createElement("span");
    const value = document.createElement("small");
    label.textContent = item.name;
    value.textContent = item.value;
    row.append(label, value);
    if (index < current || state.stage === "arrived") row.dataset.passed = "";
    if (started && state.stage !== "arrived" && index === current) row.setAttribute("aria-current", "step");
    return row;
  }));
}

function render() {
  const shown = view();
  $("watch-stage").textContent = shown.stage;
  $("watch-symbol").textContent = shown.symbol;
  $("watch-main").textContent = shown.main;
  $("watch-main").toggleAttribute("data-compact", shown.main.length > 6);
  $("watch-detail").textContent = shown.detail;
  $("watch-footer").textContent = shown.footer;
  $("step-symbol").textContent = shown.symbol;
  $("step-title").textContent = shown.title;
  $("step-detail").textContent = shown.instruction;
  $("advance").textContent = shown.action;
  showTime($("clock-value"), shown.elapsed);
  stageButtons.forEach(button => {
    if (button.dataset.stage === state.stage) button.setAttribute("aria-current", "step");
    else button.removeAttribute("aria-current");
  });
  renderMarkers(shown);
  renderPlan();
}

$("route-line").textContent = trip.line;
$("journey-direction").textContent = `Toward ${trip.headsign}`;
$("journey-destination").textContent = `${boardAt} → ${trip.destination}`;
showTime($("summary-eta"), tripArrival);
stageButtons.forEach(button => button.addEventListener("click", () => reset(button.dataset.stage)));
$("advance").addEventListener("click", advance);
$("reset").addEventListener("click", () => reset());
reset();
