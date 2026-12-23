// Replays recordings of the real RTL (traces.js) on the panel.
// Nothing is simulated here. Every signal, route and train position comes from the recording.
// The only thing added is smooth movement between one clock cycle and the next.

const BITS = {   // which bit is which, same numbers as rtl/interlock_pkg.sv
  blocks: ["BLK_A1", "BLK_A2", "BLK_M1", "BLK_M2", "BLK_B1", "BLK_B2"],
  signals: ["SIG_A1", "SIG_A2", "SIG_B1", "SIG_B2"],
  routes: ["RT_A1_B1", "RT_A1_B2", "RT_A2_B2", "RT_B1_A1", "RT_B2_A2", "RT_B2_A1"],
};
const POINTS = ["NORMAL", "REVERSE", "MOVING"];
const has = (bits, i) => (bits >> i & 1) === 1;
const namesOf = (bits, names) => names.filter((_, i) => has(bits, i));

const FRAMES = new Map(TRACES.map(t => [t.id, t.frames.map(
  ([reset, request, set, green, points, command, trains, east]) =>
    ({ reset, request, set, green, points, command, trains, east }))]));

// ---- Where a train is drawn ----
// Three ways through the station, and where each block lies along them, in drawing units.
const LINES = [
  { d: "M30 130H870", blocks: { BLK_A1: [0, 250], BLK_M1: [266, 574], BLK_B1: [590, 840] } },
  { d: "M30 270H870", blocks: { BLK_A2: [0, 250], BLK_M2: [266, 574], BLK_B2: [590, 840] } },
  { d: "M30 130H370L530 270H870", blocks: { BLK_A1: [0, 250], BLK_M1: [266, 446], BLK_M2: [446, 627], BLK_B2: [643, 893] } },
];
const HALF = 45;   // half a train. The recording says which blocks it is on, not its length.

function lineFor(blocks, points) {
  const fits = LINES.filter(l => blocks.every(b => l.blocks[b]));
  return points === 1 && fits.includes(LINES[2]) ? LINES[2] : fits[0];
}
function stretch(line, blocks) {   // [rear, front] along the line, west end first
  const spans = Object.keys(line.blocks).filter(b => blocks.includes(b)).map(b => line.blocks[b]);
  if (spans.length === 1) {
    const middle = (spans[0][0] + spans[0][1]) / 2;
    return [middle - HALF, middle + HALF];
  }
  return [spans[0][1] - HALF, spans.at(-1)[0] + HALF];
}

const trainParts = [0, 1, 2, 3].map(i => {
  const g = el("g", { id: `T${i + 1}` }, $("trains"));
  return { g, edge: el("path", { class: "train-edge" }, g), body: el("path", { class: "train-body" }, g),
    name: el("text", { class: "train-name" }, g) };
});

const play = { trace: null, frames: [], at: 0, running: false, last: 0 };   // at: cycle, with a fraction

function drawTrains() {
  const k = Math.floor(play.at), part = play.at - k;
  const now = play.frames[k], then = play.frames[Math.min(k + 1, play.frames.length - 1)];
  trainParts.forEach(({ g, edge, body, name }, i) => {
    g.style.display = now.trains[i] ? "" : "none";
    if (!now.trains[i]) return;
    const a = namesOf(now.trains[i], BITS.blocks), b = namesOf(then.trains[i], BITS.blocks);
    const line = lineFor([...a, ...b], now.points === 2 ? then.points : now.points) ?? lineFor(a, now.points);
    const from = stretch(line, a), to = b.every(x => line.blocks[x]) ? stretch(line, b) : from;
    const [rear, front] = [0, 1].map(e => from[e] + (to[e] - from[e]) * part);
    for (const p of [edge, body]) p.setAttribute("d", line.d);
    body.setAttribute("stroke-dasharray", `0 ${rear} ${front - rear} 2000`);
    edge.setAttribute("stroke-dasharray", `0 ${rear - 2} ${front - rear + 4} 2000`);
    const mid = body.getPointAtLength((rear + front) / 2);
    name.setAttribute("x", mid.x);
    name.setAttribute("y", mid.y + 6);
    name.textContent = has(now.east, i) ? `T${i + 1} ▸` : `◂ T${i + 1}`;
  });
}

function drawCycle() {
  const k = Math.floor(play.at), f = play.frames[k];
  const set = namesOf(f.set, BITS.routes).map(route);
  const busy = f.trains.reduce((all, t) => all | t, 0);

  $("gaps").replaceChildren();
  if (f.points !== 2) el("path", { d: GAPS[POINTS[f.points]] }, $("gaps"));
  else for (const d of Object.values(GAPS)) el("path", { d }, $("gaps"));
  $("ptLabel").textContent = `PT_M: ${POINTS[f.points]}`;

  $("paths").replaceChildren();
  set.forEach((r, i) => el("path", { d: PATHS[r.id] }, el("g", { class: `route ${i ? "two" : "one"}` }, $("paths"))));
  $("keyTwo").hidden = set.length < 2;

  BITS.blocks.forEach((id, b) => {
    const g = $(id);
    g.classList.remove("occupied");       // moving trains are drawn instead of the block marker
    g.classList.toggle("claimed", set.some(r => r.blocks.includes(id)));
    g.classList.toggle("both", f.trains.filter(t => has(t, b)).length > 1);
    g.setAttribute("aria-label", `${id}, ${has(busy, b) ? "occupied" : "clear"}`);
  });
  BITS.signals.forEach((id, s) => {
    $(id).classList.toggle("go", has(f.green, s));
    $(id).querySelector(".lamp").textContent = has(f.green, s) ? "G" : "R";
    $(id).setAttribute("aria-label", `${id}, ${has(f.green, s) ? "green" : "red"}`);
  });

  $("cycleNo").textContent = k + 1;
  $("seek").value = k;
  $("events").replaceChildren();
  for (const [text, bad] of events(k)) el("li", bad ? { class: "broken" } : {}, $("events"), text);
  moveCursor(k);
  drawTrains();
}

// What changed since the cycle before.
function events(k) {
  const f = play.frames[k], p = play.frames[k - 1], out = [];
  if (play.trace.problemAt === k + 1) out.push([`Rule broken. ${play.trace.problem}`, true]);
  if (f.reset) out.push(["Reset is on."]);
  if (p) {
    BITS.routes.forEach((r, i) => {
      if (has(f.set, i) && !has(p.set, i)) out.push([`${r} is set.`]);
      if (!has(f.set, i) && has(p.set, i)) out.push([p.reset ? `${r} is dropped by the reset.` : `${r} is released.`]);
    });
    if (f.points !== p.points) out.push([f.points === 2 ? "The points start to move." : `The points arrive at ${POINTS[f.points]}.`]);
    BITS.signals.forEach((s, i) => {
      if (has(f.green, i) !== has(p.green, i)) out.push([`${s} turns ${has(f.green, i) ? "green" : "red"}.`]);
    });
    f.trains.forEach((t, i) => {
      const enters = namesOf(t & ~p.trains[i], BITS.blocks), leaves = namesOf(p.trains[i] & ~t, BITS.blocks);
      if (enters.length) out.push([`T${i + 1} enters ${list(enters)}.`]);
      if (leaves.length) out.push([`T${i + 1} leaves ${list(leaves)}.`]);
      if (has(f.east, i) !== has(p.east, i)) out.push([`T${i + 1} turns to face ${has(f.east, i) ? "east" : "west"}.`]);
    });
  }
  const waiting = namesOf(f.request & ~f.set, BITS.routes);
  if (waiting.length) out.push([`Asked for but not set: ${list(waiting)}.`]);
  return out.length ? out : [["Nothing changes."]];
}

// ---- Waveform ----
const ROW = 19;
let cell = 13;   // width of one clock cycle. Wider for short recordings
const WAVES = [
  ["reset"], ["rst", f => f.reset],
  ["request"], ...BITS.routes.map((r, i) => [r, f => has(f.request, i)]),
  ["route_set"], ...BITS.routes.map((r, i) => [r, f => has(f.set, i)]),
  ["signal_green"], ...BITS.signals.map((s, i) => [s, f => has(f.green, i)]),
  ["points"], ["command_reverse", f => f.command], ["at_normal", f => f.points === 0], ["at_reverse", f => f.points === 1],
  ["occupied"], ...BITS.blocks.map((b, i) => [b, f => f.trains.some(t => has(t, i))]),
  ["check"], ["two_in_one_block", f => f.trains.some((t, i) => f.trains.some((u, j) => j > i && (t & u)))],
];
let cursor;
function drawWave() {
  const names = $("waveNames"), wave = $("wave"), n = play.frames.length;
  cell = Math.max(13, Math.min(44, Math.floor(480 / n)));
  const width = n * cell + 4, height = WAVES.length * ROW + 6;
  for (const [svg, w] of [[names, 132], [wave, width]]) {
    svg.replaceChildren();
    svg.setAttribute("width", w); svg.setAttribute("height", height); svg.setAttribute("viewBox", `0 0 ${w} ${height}`);
  }
  if (play.trace.problemAt) el("rect", { class: "wave-bad", x: (play.trace.problemAt - 1) * cell, y: 0, width: cell, height }, wave);
  for (let c = 0; c < n; c += cell > 20 ? 1 : 10) el("path", { class: "wave-grid", d: `M${c * cell} 0V${height}` }, wave);
  WAVES.forEach(([name, value], i) => {
    const y = i * ROW + 16;
    el("text", value ? { x: 14, y } : { x: 6, y, class: "wave-group" }, names, name);
    if (!value) return;
    let d = "";
    play.frames.forEach((f, c) => { const h = y - (value(f) ? 12 : 0); d += `${c ? "V" : "M0 "}${h}H${(c + 1) * cell}`; });
    el("path", { class: "wave-line", d }, wave);
  });
  cursor = el("rect", { class: "wave-now", y: 0, width: cell, height }, wave);
}
function moveCursor(k) {
  cursor.setAttribute("x", k * cell);
  const box = $("waveScroll"), x = k * cell;
  if (x < box.scrollLeft + 20 || x > box.scrollLeft + box.clientWidth - 40) box.scrollLeft = x - box.clientWidth / 3;
}

// ---- Controls ----
function load(id) {
  play.trace = TRACES.find(t => t.id === id);
  play.frames = FRAMES.get(id);
  play.at = 0;
  $("trace").value = id;
  $("traceTitle").textContent = play.trace.title;
  $("traceAbout").textContent = play.trace.about;
  $("traceDiff").textContent = play.trace.diff;
  $("seek").max = play.frames.length - 1;
  drawWave();
  drawCycle();
}
function seek(k) {
  play.at = Math.max(0, Math.min(play.frames.length - 1, k));
  drawCycle();
}
function run(on) {
  play.running = on;
  $("play").textContent = on ? "Pause" : "Play";
  if (on) {
    if (play.at >= play.frames.length - 1) seek(0);
    play.last = performance.now();
    requestAnimationFrame(tick);
  }
}
const calm = matchMedia("(prefers-reduced-motion: reduce)");
function tick(time) {
  if (!play.running) return;
  const before = Math.floor(play.at);
  play.at = Math.min(play.frames.length - 1, play.at + Math.max(0, time - play.last) / 1000 * Number($("speed").value));
  play.last = time;
  if (Math.floor(play.at) !== before) drawCycle();
  else if (!calm.matches) drawTrains();
  if (play.at >= play.frames.length - 1) run(false);
  else requestAnimationFrame(tick);
}

for (const [label, wanted] of [["The real design", t => !t.problem], ["Broken on purpose", t => t.problem]]) {
  const group = el("optgroup", { label }, $("trace"));
  for (const t of TRACES.filter(wanted)) el("option", { value: t.id }, group, t.title);
}
$("trace").addEventListener("change", e => { run(false); load(e.target.value); });
$("play").addEventListener("click", () => run(!play.running));
$("back").addEventListener("click", () => { run(false); seek(Math.ceil(play.at) - 1); });
$("next").addEventListener("click", () => { run(false); seek(Math.floor(play.at) + 1); });
$("seek").addEventListener("input", e => { run(false); seek(Number(e.target.value)); });
$("wave").addEventListener("click", e => { run(false); seek(Math.floor((e.clientX - $("wave").getBoundingClientRect().left) / cell)); });

function setMode(mode) {
  state.mode = mode;
  run(false);
  document.body.dataset.mode = mode;
  document.querySelectorAll("nav button").forEach(b => b.setAttribute("aria-pressed", b.dataset.mode === mode));
  document.querySelectorAll("[data-in]").forEach(s => { s.hidden = s.dataset.in !== mode; });
  // In a replay the blocks and signals only show the recording, so they are not buttons.
  document.querySelectorAll(".block, .signal").forEach(g => {
    g.setAttribute("tabindex", mode === "tables" ? 0 : -1);
    g.setAttribute("role", mode === "tables" ? "button" : "img");
    if (mode === "replay") g.removeAttribute("aria-pressed");
  });
  $("trains").style.display = mode === "replay" ? "" : "none";
  if (mode === "replay") load(play.trace?.id ?? TRACES[0].id); else draw();
}
document.querySelectorAll("nav button").forEach(b => b.addEventListener("click", () => setMode(b.dataset.mode)));

// ---- Proof results next to the rules ----
{
  const result = task => RESULTS.find(r => r.task === task);
  const proof = result("prove"), cover = result("cover");
  if (proof?.status === "PASS") $("proofNote").textContent =
    `All of these are proved for any number of clock cycles, for the RTL and the train model together (${proof.detail}).`
    + (cover?.status === "PASS" ? " The solver also found a run for every goal, so trains can still move." : "");
}
setMode("tables");
