// Draws LAYOUT (from layout.js) and lets you explore it.
// Conflicts are looked up in LAYOUT.pairs. Nothing here works them out.

const $ = id => document.getElementById(id);
const short = id => id.replace("RT_", "").replace("_", "→");   // RT_A1_B2 -> A1→B2
const list = ids => ids.join(", ");
const SVG = "http://www.w3.org/2000/svg";

// ---- Where things sit on the drawing (viewBox 900 x 400) ----
const BLOCK_BOX = {   // x, y, width, label y
  BLK_A1: [30, 104, 250, 90], BLK_M1: [296, 104, 308, 90], BLK_B1: [620, 104, 250, 90],
  BLK_A2: [30, 244, 250, 326], BLK_M2: [296, 244, 308, 326], BLK_B2: [620, 244, 250, 326],
};
const TRAIN_AT = { BLK_A1: 120, BLK_M1: 346, BLK_B1: 780, BLK_A2: 120, BLK_M2: 554, BLK_B2: 780 };
const SIGNAL_AT = {   // post path, lamp x, lamp y, label x, label y
  SIG_A1: ["M236 114V48H254", 270, 48, 170, 42], SIG_B1: ["M664 114V48H646", 630, 48, 730, 42],
  SIG_A2: ["M236 286V364H254", 270, 364, 170, 382], SIG_B2: ["M664 286V364H646", 630, 364, 730, 382],
};
const PATHS = {
  RT_A1_B1: "M50 130H850", RT_B1_A1: "M50 130H850",
  RT_A2_B2: "M50 270H850", RT_B2_A2: "M50 270H850",
  RT_A1_B2: "M50 130H370L530 270H850", RT_B2_A1: "M50 130H370L530 270H850",
};
// The break in the rails shows which way the points are NOT set.
const GAPS = { NORMAL: "M393 128L371 153M507 272L529 247", REVERSE: "M415 113V147M485 253V287" };

// ---- What the user has set ----
const state = { one: null, two: null, occupied: new Set(), quiz: null, note: "", mode: "tables" };  // quiz: null, "asking", "yes", "no"

const route = id => LAYOUT.routes.find(r => r.id === id);
const pair = (a, b) => LAYOUT.pairs.find(p => (p.a === a && p.b === b) || (p.a === b && p.b === a));
const trainsIn = r => r.blocks.filter(b => state.occupied.has(b));

// A train on the points stops them moving, even if this route does not use that block.
function pointsWarning(r) {
  const stuck = LAYOUT.points.inBlocks.filter(b => state.occupied.has(b) && !r.blocks.includes(b));
  return stuck.length && !trainsIn(r).length
    ? `Only if ${LAYOUT.points.id} is already at ${r.points}. It cannot move with a train in ${list(stuck)}.` : "";
}

// ---- Build the page once ----
function el(tag, attrs, parent, text) {
  const svgTags = ["g", "path", "rect", "circle", "text"];
  const node = svgTags.includes(tag) ? document.createElementNS(SVG, tag) : document.createElement(tag);
  for (const k in attrs) node.setAttribute(k, attrs[k]);
  if (text !== undefined) node.textContent = text;
  if (parent) parent.append(node);
  return node;
}
function clickable(node, action) {   // blocks and signals. Only live while exploring the tables
  node.addEventListener("click", () => { if (state.mode === "tables") action(); });
  node.addEventListener("keydown", e => {
    if (state.mode !== "tables") return;
    if (e.key === "Enter" || e.key === " ") { e.preventDefault(); action(); }
  });
}

for (const b of LAYOUT.blocks) {
  const [x, y, w, labelY] = BLOCK_BOX[b.id];
  const g = el("g", { id: b.id, class: "block", tabindex: 0, role: "button" }, $("blocks"));
  el("rect", { class: "hit", x, y: y - 34, width: w, height: 120 }, g);
  el("rect", { class: "claim", x: x + 1, y: y + 3, width: w - 2, height: 46 }, g);
  el("text", { x: x + w / 2, y: labelY }, g, b.id);
  const t = el("g", { class: "train" }, g);
  el("rect", { x: TRAIN_AT[b.id] - 45, y: y + 11, width: 90, height: 30, rx: 5 }, t);
  el("text", { x: TRAIN_AT[b.id], y: y + 34 }, t, "TRAIN");
  const c = el("g", { class: "clash" }, g);
  const cy = b.track === 1 ? y + 58 : y - 32;
  const cx = b.id.startsWith("BLK_M") ? 350 : x + w / 2;   // keep clear of the crossover
  el("rect", { x: cx - 50, y: cy, width: 100, height: 28 }, c);
  el("text", { x: cx, y: cy + 21 }, c, "CLASH");
  clickable(g, () => toggleTrain(b.id));
}

for (const s of LAYOUT.signals) {
  const [post, lx, ly, tx, ty] = SIGNAL_AT[s.id];
  const g = el("g", { id: s.id, class: "signal", tabindex: 0, role: "button" }, $("signals"));
  el("rect", { class: "hit", x: Math.min(lx, tx) - 60, y: ly - 26, width: 180, height: 50 }, g);
  el("path", { class: "post", d: post }, g);
  el("circle", { class: "ring", cx: lx, cy: ly, r: 22 }, g).style.fill = "none";
  el("circle", { cx: lx, cy: ly, r: 16 }, g);
  el("text", { class: "lamp", x: lx, y: ly + 7 }, g, "R");
  el("text", { x: tx, y: ty }, g, s.faces === "eastbound" ? `${s.id} →` : `← ${s.id}`);
  clickable(g, () => nextRouteFrom(s.id));
}

for (const r of LAYOUT.routes) {
  const row = el("tr", {}, $("routeTable").tBodies[0]);
  const b = el("button", { type: "button", id: `pick_${r.id}` }, el("td", {}, row), r.id);
  b.addEventListener("click", () => choose(state.one === r.id && !state.two ? null : r.id));
  el("td", { "data-label": "Signal" }, row, r.signal);
  el("td", { "data-label": "Blocks" }, row, list(r.blocks));
  el("td", { "data-label": "PT_M" }, row, r.points);
  el("td", { id: `now_${r.id}` }, row);
}

{
  const m = $("matrix"), head = el("tr", {}, el("thead", {}, m)), body = el("tbody", {}, m);
  el("td", {}, head);
  for (const r of LAYOUT.routes) el("th", { scope: "col" }, head, short(r.id)).append(document.createElement("wbr"));
  for (const a of LAYOUT.routes) {
    const row = el("tr", {}, body);
    el("th", { scope: "row" }, row, short(a.id));
    for (const b of LAYOUT.routes) {
      const cell = el("td", {}, row);
      if (a === b) { cell.className = "same"; cell.textContent = "–"; continue; }
      const bad = pair(a.id, b.id).conflict;
      const btn = el("button", { type: "button", class: bad ? "x" : "ok", "data-a": a.id, "data-b": b.id, tabindex: -1,
        "aria-label": `${a.id} and ${b.id}: ${bad ? "conflict" : "can run together"}` }, cell, bad ? "✕" : "ok");
      btn.addEventListener("click", () => compare(a.id, b.id));
    }
  }
  m.querySelector("button").tabIndex = 0;   // one Tab stop, then arrow keys
  m.addEventListener("keydown", e => {
    const step = { ArrowRight: [0, 1], ArrowLeft: [0, -1], ArrowDown: [1, 0], ArrowUp: [-1, 0] }[e.key];
    if (!step) return;
    e.preventDefault();
    let td = e.target.closest("td"), y = td.parentNode.rowIndex, x = td.cellIndex, next;
    do {
      y += step[0]; x += step[1];
      next = m.rows[y]?.cells[x];
    } while (next && next.className === "same");   // hop over the diagonal
    next?.querySelector("button")?.focus();
  });
  m.addEventListener("focusin", e => {
    m.querySelectorAll("button").forEach(b => { b.tabIndex = b === e.target ? 0 : -1; });
  });
}

for (const a of LAYOUT.assumptions) el("li", {}, $("assumptions"), a);

for (const r of RULES) {
  const li = el("li", { id: `rule_${r.id}` }, $("rules"));
  el("strong", {}, li, r.id);
  el("p", {}, li, r.text);
  el("button", { type: "button", "aria-label": `Show ${r.id} on the panel` }, li, "Show me").addEventListener("click", () => {
    Object.assign(state, { one: r.show.one, two: r.show.two, quiz: null, note: `${r.id}: ${r.note}`, occupied: new Set(r.show.trains) });
    draw();
    document.querySelector(".panel").scrollIntoView({ block: "start" });
  });
}

// ---- Actions ----
function choose(id) { state.one = id; state.two = null; state.quiz = null; state.note = ""; draw(); }
function compare(a, b) { state.one = a; state.two = b; state.quiz = null; state.note = ""; draw(); }
function toggleTrain(id) {
  if (!state.occupied.delete(id)) state.occupied.add(id);
  draw();
}
function nextRouteFrom(signal) {   // each click moves to the signal's next route, then to none
  const ids = LAYOUT.routes.filter(r => r.signal === signal).map(r => r.id);
  const now = state.two ? -1 : ids.indexOf(state.one);
  choose(ids[now + 1] ?? null);
}
$("clear").addEventListener("click", () => { state.occupied.clear(); choose(null); });
$("quiz").addEventListener("click", () => {
  const others = LAYOUT.pairs.filter(p => !(p.a === state.one && p.b === state.two));
  const p = others[Math.floor(Math.random() * others.length)];
  state.occupied.clear();
  compare(p.a, p.b);
  state.quiz = "asking";
  draw();
});
$("quizButtons").addEventListener("click", e => {
  if (!e.target.dataset.guess) return;
  state.quiz = e.target.dataset.guess;
  draw();
  $("quiz").focus();
});

// ---- Redraw everything from state ----
function draw() {
  $("answerNote").textContent = state.note;
  const one = state.one && route(state.one), two = state.two && route(state.two);
  const asking = state.quiz === "asking";
  const both = one && two ? pair(one.id, two.id) : null;
  const couldGo = r => r && !trainsIn(r).length && (!both || (!asking && !both.conflict));

  // Points: shown where the chosen route needs them. Two routes can disagree.
  const disagree = both && one.points !== two.points;
  const position = one && !disagree ? one.points : "NORMAL";
  $("gaps").replaceChildren();
  if (!disagree) el("path", { d: GAPS[position] }, $("gaps"));
  $("ptLabel").textContent = disagree ? "PT_M: needs both!" : `PT_M: ${position}`;

  $("paths").replaceChildren();
  [[one, "one", two ? -6 : 0], [two, "two", 6]].forEach(([r, cls, shift]) => {
    if (r) el("path", { d: PATHS[r.id] }, el("g", { class: `route ${cls}`, transform: `translate(0 ${shift})` }, $("paths")));
  });
  $("keyTwo").hidden = !two;

  for (const b of LAYOUT.blocks) {
    const g = $(b.id), busy = state.occupied.has(b.id);
    const claimed = [one, two].some(r => r && r.blocks.includes(b.id));
    g.classList.toggle("occupied", busy);
    g.classList.toggle("claimed", claimed);
    g.classList.toggle("both", !!both && !asking && both.shared.includes(b.id));
    g.setAttribute("aria-pressed", busy);
    g.setAttribute("aria-label", `${b.id}, ${b.what}. ${busy ? "Occupied" : "Clear"}${claimed ? ", needed by the chosen route" : ""}`);
  }
  for (const s of LAYOUT.signals) {
    const go = [one, two].some(r => r && r.signal === s.id && couldGo(r));
    $(s.id).classList.toggle("go", go);
    $(s.id).querySelector(".lamp").textContent = go ? "G" : "R";
    $(s.id).setAttribute("aria-label", `${s.id}, ${s.faces}, ${go ? "could be green" : "red"}. Press to step through its routes`);
  }

  for (const r of LAYOUT.routes) {
    const chosen = r === one || r === two, cell = $(`now_${r.id}`);
    $(`pick_${r.id}`).setAttribute("aria-pressed", chosen);
    const reasons = trainsIn(r).map(b => `train in ${b}`);
    // Alone: the chosen route shuts others out, but only if it could be granted itself.
    // Comparing two: each one shuts out the other.
    const rival = two ? (r === one ? two : r === two ? one : null) : (!chosen && couldGo(one) ? one : null);
    if (rival && pair(rival.id, r.id).conflict) reasons.push(`conflicts with ${rival.id}`);
    const warn = pointsWarning(r);
    cell.className = asking ? "" : reasons.length ? "no" : "yes";
    cell.textContent = asking ? "hidden during the quiz"
      : reasons.length ? `Refused: ${reasons.join(", ")}`
      : (two && !chosen ? "Available on its own" : "Available") + (warn ? `. ${warn}` : "");
  }
  document.querySelectorAll("#matrix td button").forEach(b => {
    const { a, b: c } = b.dataset;
    b.classList.toggle("shown", !!two && !asking && ((a === one.id && c === two.id) || (a === two.id && c === one.id)));
  });

  explain(one, two, both, asking);
}

function explain(one, two, both, asking) {
  const body = $("answerBody");
  body.replaceChildren();
  $("quizButtons").hidden = !asking;
  const say = text => el("p", {}, body, text);

  if (!one) {
    $("answerTitle").textContent = "No route chosen";
    say("Click a signal, or a route in the list below. Each signal steps through the routes that start there.");
    if (state.occupied.size) say(`Trains in ${list([...state.occupied])}. The route list shows what that rules out.`);
    return;
  }
  if (asking) {
    $("answerTitle").textContent = `Can ${one.id} and ${two.id} be granted together?`;
    say("Look at the panel. Do the two paths share a block? Do they want PT_M in the same position?");
    return;
  }
  if (both) {
    const verdict = both.conflict ? "They conflict" : "They can run together";
    const right = (state.quiz === "no") === both.conflict;
    $("answerTitle").textContent = state.quiz ? `${right ? "Right." : "Not quite."} ${verdict}.` : `${verdict}: ${one.id} and ${two.id}`;
    say(both.why);
    const ul = el("ul", {}, body);
    el("li", {}, ul, both.shared.length ? `Shared blocks: ${list(both.shared)}` : "No shared blocks");
    el("li", {}, ul, one.points === two.points ? `PT_M: both need ${one.points}` : `PT_M: ${one.id} needs ${one.points}, ${two.id} needs ${two.points}`);
    const busy = [...new Set([...trainsIn(one), ...trainsIn(two)])];
    if (busy.length) say(`Separately from that, there is a train in ${list(busy)}, so a route that needs it is refused for now.`);
    return;
  }

  const busy = trainsIn(one), warn = pointsWarning(one);
  $("answerTitle").textContent = busy.length ? `${one.id} would be refused` : `${one.id} could be granted`;
  say(busy.length ? `There is a train in ${list(busy)}, so ${one.signal} stays red.`
    : `${list(one.blocks)} are clear. With PT_M locked at ${one.points}, ${one.signal} could go green.`);
  if (warn) say(warn);
  const against = LAYOUT.pairs.filter(p => p.conflict && (p.a === one.id || p.b === one.id));
  say(`${busy.length ? "If it were set, it would shut" : "While it is set, it shuts"} out ${against.length} of the other ${LAYOUT.routes.length - 1} routes:`);
  const ul = el("ul", {}, body);
  for (const p of against) {
    const li = el("li", {}, ul);
    el("strong", {}, li, p.a === one.id ? p.b : p.a);
    li.append(`. ${p.why}`);
  }
}

