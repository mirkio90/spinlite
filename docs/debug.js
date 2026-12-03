import { DEBUG_SERVICE, DEBUG_CHAR, PHASE_MEASURING, parseStatus, parseText, CaptureAssembler, analyze, rpmFromInterval, captureCsv } from "./debugproto.js";

const BBP_SERVICE = "55c40000-f8eb-11ec-b939-0242ac120002";
const $ = (id) => document.getElementById(id);
const css = (n) => getComputedStyle(document.documentElement).getPropertyValue(n).trim();

let device = null, chr = null, assembler = new CaptureAssembler();
let status = null, captures = [], current = null, receiving = null;

if (!navigator.bluetooth) { $("nosupport").hidden = false; $("connect").disabled = true; }

const setState = (t) => ($("state").textContent = t);

// ---------------------------------------------------------------- console
function term(text) {
  const el = $("term");
  const atEnd = el.scrollTop + el.clientHeight >= el.scrollHeight - 4;
  el.textContent = (el.textContent + text).slice(-20000);
  if (atEnd) el.scrollTop = el.scrollHeight;
}

async function sendCmd(c) {
  if (!chr || !c.trim()) return;
  try {
    const data = new TextEncoder().encode(c.trim().slice(0, 63));
    if (chr.properties.writeWithoutResponse) await chr.writeValueWithoutResponse(data);
    else await chr.writeValue(data);
  } catch (e) { term(`\n[errore di scrittura: ${e.message}]\n`); }
}

$("send").onclick = () => { sendCmd($("cmd").value); $("cmd").value = ""; };
$("cmd").addEventListener("keydown", (e) => { if (e.key === "Enter") $("send").click(); });
document.querySelectorAll("button.q").forEach((b) => (b.onclick = () => sendCmd(b.dataset.c)));

// ---------------------------------------------------------------- stato
function showStatus(s) {
  status = s;
  const cells = [
    ["fase", s.fault ? "GUASTO" : s.phaseName],
    ["livello", s.level],
    ["rumore", s.noise],
    ["ampiezza segni", s.swing],
    ["isteresi", s.hysteresis],
    ["RPM live", s.liveRpm],
    ["fronti", s.edges],
    ["anomalie", `${s.anomalies}${s.edges ? ` (${Math.round((100 * s.anomalies) / s.edges)}%)` : ""}`],
    ["lanci", s.launches],
    ["tasto presenza", s.present ? "PREMUTO" : "libero"],
    ["armato", s.armed ? "sì" : "no"],
    ["cattura", s.capturing ? "in corso…" : s.captureReady ? "da spedire" : "pronta"],
    ["frequenza", `${s.rateHz.toFixed(0)} Hz`],
    ["overflow DMA", s.overflows],
  ];
  $("live").innerHTML = cells.map(([k, v]) => `<div><span>${k}</span><b>${v}</b></div>`).join("");
  $("cfg").textContent = `Soglie: marks ${s.marks} · minmark ${s.minMark} · minrpm ${s.minRpm} · maxrpm ${s.maxRpm} · endpct ${s.endPercent} · endgap ${s.endGapMs} ms · quiet ${s.quietMs} ms · ${s.single ? "giro singolo" : "picco su 3 giri"}`;
}

// ---------------------------------------------------------------- notifiche
function onNotify(ev) {
  const v = ev.target.value;
  const p = new Uint8Array(v.buffer.slice(v.byteOffset, v.byteOffset + v.byteLength));
  const t = String.fromCharCode(p[0]);
  if (t === "S") { const s = parseStatus(p); if (s) showStatus(s); return; }
  if (t === "T") { term(parseText(p)); return; }
  if (t === "C") { receiving = { got: 0 }; $("prog").hidden = false; $("prog").value = 0; $("capinfo").textContent = "Ricevo la cattura…"; }
  if (t === "W" && receiving) { receiving.got += (p.length - 4) / 2; $("prog").value = receiving.got / 20000; }
  const cap = assembler.push(p);
  if (cap) {
    receiving = null;
    $("prog").hidden = true;
    captures.unshift(cap);
    captures = captures.slice(0, 10);
    refreshList();
    select(cap);
  }
}

function refreshList() {
  $("caps").innerHTML = captures
    .map((c, i) => `<option value="${i}">${new Date(c.receivedAt).toLocaleTimeString()} · ${c.edges.length} fronti${c.resultRpm ? ` · ${c.resultRpm} RPM` : ""}</option>`)
    .join("");
}
$("caps").onchange = () => select(captures[+$("caps").value]);

function select(cap) {
  current = cap;
  $("json").disabled = $("csv").disabled = !cap;
  if (!cap) return;
  const cfg = status ? { marks: status.marks, minMark: status.minMark, minRpm: status.minRpm, maxRpm: status.maxRpm } : {};
  const { stats, notes } = analyze(cap, cfg);
  cap.analysis = { stats, notes };
  $("capinfo").textContent =
    `${stats.edges} fronti (${stats.valid} validi) · segnale ${stats.min.toFixed(0)}–${stats.max.toFixed(0)} · ` +
    `ampiezza tipica ${stats.ampMedian} · RPM apparenti max ${Math.round(stats.peakRpm)}`;
  $("notes").innerHTML = notes.map((n) => `<li class="${n.level}">${n.text}</li>`).join("");
  draw();
}

// ---------------------------------------------------------------- grafici
function setup(cv) {
  const r = devicePixelRatio || 1, w = cv.clientWidth, h = cv.clientHeight;
  cv.width = w * r; cv.height = h * r;
  const g = cv.getContext("2d");
  g.scale(r, r); g.clearRect(0, 0, w, h);
  g.font = "11px system-ui"; g.fillStyle = css("--mut"); g.strokeStyle = css("--bd"); g.lineWidth = 1;
  return { g, w, h };
}

function windowRange(cap) {
  const n = cap.counts.length, len = Math.min(+$("zoom").value, n);
  const a = Math.round(((n - len) * +$("pan").value) / 1000);
  return [a, a + len];
}

function axisX(g, w, h, L, B, a, b, cap) {
  const us = cap.tickNs / 1000, ms = (i) => ((i - cap.pre) * us) / 1000;
  for (let k = 0; k <= 4; k++) {
    const i = a + ((b - a) * k) / 4, x = L + ((w - L) * k) / 4;
    g.fillText(`${ms(i).toFixed(b - a > 3000 ? 0 : 1)} ms`, Math.min(x, w - 50), h - 2);
  }
}

function measuringSpans(cap) {
  const spans = [];
  cap.phases.forEach((p, i) => {
    if (p.phase !== PHASE_MEASURING) return;
    const end = cap.phases.slice(i + 1).find((q) => q.phase !== PHASE_MEASURING);
    spans.push([p.index, end ? end.index : cap.counts.length]);
  });
  return spans;
}

function drawWave() {
  const { g, w, h } = setup($("wave"));
  if (!current) { g.fillText("Nessuna cattura", 8, 20); return; }
  const cap = current, [a, b] = windowRange(cap), L = 40, B = 16, H = h - B;
  let lo = Infinity, hi = -Infinity;
  for (let i = a; i < b; i++) { const v = cap.counts[i]; if (v < lo) lo = v; if (v > hi) hi = v; }
  lo = Math.max(0, lo - 50); hi = Math.min(4095, hi + 50);
  if (hi - lo < 100) { const m = (hi + lo) / 2; lo = m - 50; hi = m + 50; }
  const X = (i) => L + ((i - a) * (w - L)) / (b - a), Y = (v) => H - ((v - lo) * (H - 4)) / (hi - lo) - 2;

  g.fillStyle = css("--acc"); g.globalAlpha = 0.12;
  for (const [s, e] of measuringSpans(cap)) if (e > a && s < b) g.fillRect(X(Math.max(s, a)), 0, X(Math.min(e, b)) - X(Math.max(s, a)), H);
  g.globalAlpha = 1; g.fillStyle = css("--mut");
  for (let k = 0; k <= 4; k++) {
    const v = lo + ((hi - lo) * k) / 4, y = Y(v);
    g.beginPath(); g.moveTo(L, y); g.lineTo(w, y); g.stroke();
    g.fillText(v.toFixed(0), 2, Math.max(10, y + 4));
  }
  axisX(g, w, h, L, B, a, b, cap);
  // inizio cattura
  g.strokeStyle = css("--mut"); g.setLineDash([4, 4]);
  if (cap.pre >= a && cap.pre < b) { g.beginPath(); g.moveTo(X(cap.pre), 0); g.lineTo(X(cap.pre), H); g.stroke(); }
  g.setLineDash([]);

  // inviluppo min/max per colonna di pixel
  g.strokeStyle = css("--fg"); g.beginPath();
  const cols = Math.max(1, Math.floor(w - L)), per = (b - a) / cols;
  for (let c = 0; c < cols; c++) {
    const s = Math.floor(a + c * per), e = Math.max(s + 1, Math.floor(a + (c + 1) * per));
    let mn = Infinity, mx = -Infinity;
    for (let i = s; i < e && i < b; i++) { const v = cap.counts[i]; if (v < mn) mn = v; if (v > mx) mx = v; }
    const x = L + c + 0.5;
    if (c === 0) g.moveTo(x, Y(mx));
    g.lineTo(x, Y(mx)); g.lineTo(x, Y(mn));
  }
  g.stroke();

  for (const e of cap.edges) {
    if (e.index < a || e.index >= b) continue;
    g.fillStyle = e.valid ? css("--ok") : css("--ko");
    g.beginPath(); g.arc(X(e.index), Y(cap.counts[e.index]), b - a > 5000 ? 2 : 3.5, 0, 7); g.fill();
  }
}

function drawRpm() {
  const { g, w, h } = setup($("rpm"));
  if (!current) { g.fillText("Nessuna cattura", 8, 20); return; }
  const cap = current, [a, b] = windowRange(cap), L = 40, B = 16, H = h - B;
  const marks = status ? status.marks : cap.marks, us = cap.tickNs / 1000;
  const maxRpm = status ? status.maxRpm : 40000;
  const pts = [];
  for (let i = 1; i < cap.edges.length; i++) {
    const e = cap.edges[i];
    if (e.index < a || e.index >= b) continue;
    pts.push([e.index, Math.min(rpmFromInterval((e.index - cap.edges[i - 1].index) * us, marks), maxRpm * 1.5), e.valid]);
  }
  if (!pts.length) { g.fillText("Nessun fronte in questa finestra", 8, 20); return; }
  const top = Math.max(...pts.map((p) => p[1]), 1000) * 1.05;
  const X = (i) => L + ((i - a) * (w - L)) / (b - a), Y = (r) => H - (r * (H - 4)) / top - 2;
  for (let k = 0; k <= 4; k++) {
    const r = (top * k) / 4, y = Y(r);
    g.beginPath(); g.moveTo(L, y); g.lineTo(w, y); g.stroke();
    g.fillText(Math.round(r), 2, Math.max(10, y + 4));
  }
  axisX(g, w, h, L, B, a, b, cap);
  if (maxRpm < top) {
    g.strokeStyle = css("--ko"); g.setLineDash([4, 4]); g.beginPath(); g.moveTo(L, Y(maxRpm)); g.lineTo(w, Y(maxRpm)); g.stroke(); g.setLineDash([]);
    g.fillStyle = css("--ko"); g.fillText("maxrpm", w - 50, Y(maxRpm) - 3);
  }
  for (const [i, r, ok] of pts) {
    g.fillStyle = ok ? css("--ok") : css("--ko");
    g.fillRect(X(i) - 1.5, Y(r) - 1.5, 3, 3);
  }
}

function draw() { drawWave(); drawRpm(); }
$("zoom").onchange = draw;
$("pan").oninput = draw;
addEventListener("resize", draw);
draw();

// ---------------------------------------------------------------- download
function download(name, text, type) {
  const url = URL.createObjectURL(new Blob([text], { type }));
  const l = document.createElement("a");
  l.href = url; l.download = name; l.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}
const stamp = (c) => c.receivedAt.replace(/[:.]/g, "-").slice(0, 19);
$("json").onclick = () => {
  if (!current) return;
  const out = { ...current, counts: Array.from(current.counts, (v) => Math.round(v * 100) / 100), status };
  download(`spinlite-cattura-${stamp(current)}.json`, JSON.stringify(out), "application/json");
};
$("csv").onclick = () => current && download(`spinlite-cattura-${stamp(current)}.csv`, captureCsv(current), "text/csv");

// ---------------------------------------------------------------- demo (debug.html#demo)
// Segnale finto: un lancio che accelera fino a ~12.000 RPM e rallenta, con un
// fronte doppio ogni tanto. Serve a vedere la pagina senza dispositivo.
function demoCapture() {
  const n = 20000, pre = 3000, counts = new Float32Array(n).fill(3900), edges = [];
  for (let i = 0; i < n; i++) counts[i] += Math.sin(i * 1.7) * 3;
  let t = pre, k = 0;
  while (t < n - 40) {
    const s = (t - pre) / 10000, rpm = 800 + 11500 * Math.min(1, s * 4) * Math.exp(-Math.max(0, s - 0.3) * 1.5);
    const per = Math.max(6, Math.round(600000 / rpm));
    const amp = 1700 + 200 * Math.sin(k);
    for (let j = 0; j < Math.max(2, per / 3); j++) counts[t + j] = 3900 - amp;
    edges.push({ index: t, amplitude: Math.round(amp), periodUs: per * 100, valid: k > 3 && k % 37 !== 0 });
    if (k % 37 === 0) edges.push({ index: t + 2, amplitude: 120, periodUs: 0, valid: false });
    t += per; k++;
  }
  return {
    id: 1, receivedAt: new Date().toISOString(), tickNs: 100000, pre, counts, complete: true, edges, lostEdges: 0,
    phases: [{ index: pre, phase: 1 }, { index: pre + 900, phase: PHASE_MEASURING }, { index: pre + 13000, phase: 3 }],
    presence: { start: true, during: true, armedEnd: false }, level: 3900, hysteresis: 500, swing: 1700, noise: 3,
    resultRpm: 12210, minMark: 80, marks: 1,
  };
}
if (location.hash === "#demo") {
  captures = [demoCapture()];
  refreshList();
  select(captures[0]);
  term("[demo: segnale simulato, nessun dispositivo]\n");
}

// ---------------------------------------------------------------- connessione
function setConnected(on) {
  $("connect").textContent = on ? "Scollega" : "Collega";
  $("cmd").disabled = $("send").disabled = !on;
  document.querySelectorAll("button.q").forEach((b) => (b.disabled = !on));
}

$("connect").onclick = async () => {
  if (device && device.gatt.connected) { device.gatt.disconnect(); return; }
  try {
    device = await navigator.bluetooth.requestDevice({ filters: [{ services: [BBP_SERVICE] }], optionalServices: [BBP_SERVICE, DEBUG_SERVICE] });
    device.addEventListener("gattserverdisconnected", () => { setConnected(false); setState("Scollegato"); chr = null; });
    setState("Connessione…");
    const server = await device.gatt.connect();
    let svc;
    try { svc = await server.getPrimaryService(DEBUG_SERVICE); }
    catch { setState("Collegato, ma il firmware non ha la diagnosi: aggiornalo."); return; }
    chr = await svc.getCharacteristic(DEBUG_CHAR);
    chr.addEventListener("characteristicvaluechanged", onNotify);
    await chr.startNotifications();
    assembler = new CaptureAssembler();
    setConnected(true);
    setState("Collegato a " + (device.name || "dispositivo"));
    term(`[collegato ${new Date().toLocaleTimeString()}]\n`);
    setTimeout(() => sendCmd("stato"), 300);
  } catch (e) {
    setState(e.name === "NotFoundError" ? "Nessun dispositivo scelto" : "Errore: " + e.message);
  }
};
