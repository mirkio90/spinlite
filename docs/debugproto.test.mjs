// Esegui con: node docs/debugproto.test.mjs
import assert from "node:assert/strict";
import { parseStatus, parseText, CaptureAssembler, analyze, guessMarks, captureCsv } from "./debugproto.js";

const put16 = (p, o, v) => { p[o] = v & 255; p[o + 1] = (v >> 8) & 255; };
const put32 = (p, o, v) => { for (let i = 0; i < 4; i++) p[o + i] = Math.floor(v / 2 ** (8 * i)) & 255; };
const C = (c) => c.charCodeAt(0);

// Stessa disposizione di buildStatus in debug_ble.cpp
function buildStatus() {
  const b = new Uint8Array(46);
  b[0] = C("S"); b[1] = 2; b[2] = 0x02 | 0x04 | 0x10; b[3] = 1;
  put16(b, 4, 3660); put16(b, 6, 3); put16(b, 8, 2100); put16(b, 10, 630); put16(b, 12, 12345);
  put32(b, 14, 3987); put32(b, 18, 1075); put32(b, 22, 2); put32(b, 26, 0); put32(b, 30, 10080670);
  put16(b, 34, 80); put16(b, 36, 1000); put16(b, 38, 40000); b[40] = 30; b[41] = 0; put16(b, 42, 250); put16(b, 44, 1000);
  return b;
}
const st = parseStatus(buildStatus());
assert.equal(st.phaseName, "MISURA");
assert.equal(st.present, true);
assert.equal(st.armed, true);
assert.equal(st.fault, false);
assert.equal(st.captureReady, true);
assert.equal(st.level, 3660);
assert.equal(st.liveRpm, 12345);
assert.equal(st.anomalies, 1075);
assert.equal(st.rateHz, 10080.67);
assert.equal(st.maxRpm, 40000);
assert.equal(st.quietMs, 1000);
assert.equal(parseStatus(new Uint8Array(20)), null);

assert.equal(parseText(Uint8Array.of(C("T"), ...new TextEncoder().encode("LANCIO,1234\n"))), "LANCIO,1234\n");

// Cattura simulata, spedita come fa shipStep: header, fronti, campioni a pezzi, fine.
// marks = periodo in campioni per segno; amps = ampiezza di ogni segno.
function simulate({ periods, amp = 2000, n = 20000, pre = 3000, valid = () => true, phases = [[3000, 1]], presence = 0x02, result = 0, payload = 244 }) {
  const raw = new Uint16Array(n).fill(4095 * 4);
  const edges = [];
  let t = pre, k = 0;
  while (t < n - 50 && periods.length) {
    const per = periods[k % periods.length];
    for (let j = 0; j < 10 && t + j < n; j++) raw[t + j] = (4095 - amp) * 4;
    edges.push({ index: t, amplitude: amp, periodUs: per * 100, valid: valid(k) });
    t += per; k++;
  }
  const id = 7;
  const pk = [];
  const h = new Uint8Array(30 + 24);
  h[0] = C("C"); h[1] = id; put16(h, 2, n); put16(h, 4, pre); put32(h, 6, 100000);
  put16(h, 10, edges.length); h[14] = phases.length; h[15] = presence;
  put16(h, 16, 4095); put16(h, 24, result); put16(h, 26, 80); h[28] = 1; h[29] = 4;
  phases.forEach(([i, ph], j) => { put16(h, 30 + 3 * j, i); h[32 + 3 * j] = ph; });
  pk.push(h);
  const perE = Math.floor((payload - 4) / 8);
  for (let s = 0; s < edges.length; s += perE) {
    const m = Math.min(perE, edges.length - s), b = new Uint8Array(4 + 8 * m);
    b[0] = C("E"); b[1] = id; put16(b, 2, s);
    for (let i = 0; i < m; i++) {
      const e = edges[s + i];
      put16(b, 4 + 8 * i, e.index); put16(b, 6 + 8 * i, e.amplitude); put32(b, 8 + 8 * i, e.periodUs + (e.valid ? 2 ** 31 : 0));
    }
    pk.push(b);
  }
  const perW = Math.floor((payload - 4) / 2);
  for (let s = 0; s < n; s += perW) {
    const m = Math.min(perW, n - s), b = new Uint8Array(4 + 2 * m);
    b[0] = C("W"); b[1] = id; put16(b, 2, s);
    for (let i = 0; i < m; i++) put16(b, 4 + 2 * i, raw[s + i]);
    pk.push(b);
  }
  pk.push(Uint8Array.of(C("D"), id));
  return { pk, edges };
}

function assemble(pk) {
  const a = new CaptureAssembler();
  let cap = null;
  for (const p of pk) { const r = a.push(p); if (r) cap = r; }
  return cap;
}

// 1) lancio regolare a 15.000 RPM (40 campioni = 4 ms), riconosciuto
{
  const { pk, edges } = simulate({ periods: [40], phases: [[3000, 1], [3200, 2], [8000, 3]], result: 15000 });
  const cap = assemble(pk);
  assert.ok(cap.complete);
  assert.equal(cap.edges.length, edges.length);
  assert.equal(cap.edges[5].periodUs, 4000);
  assert.equal(cap.edges[5].valid, true);
  assert.equal(cap.counts[0], 4095);
  assert.equal(cap.counts[3000], 2095);
  assert.equal(cap.marks, 1);
  const { stats, notes } = analyze(cap, { marks: 1, minMark: 80, minRpm: 1000, maxRpm: 40000 });
  assert.equal(Math.round(stats.peakRpm), 15000);
  assert.equal(stats.marksGuess, 1);
  assert.ok(notes.some((n) => n.level === "ok" && n.text.includes("15000 RPM")));
  assert.ok(!notes.some((n) => n.level === "ko"), JSON.stringify(notes));
  const csv = captureCsv(cap).split("\n");
  assert.equal(csv.length, 20001);
  assert.equal(csv[3001], "0.000,2095.00,1,2000,4000,1");
}

// 2) anello con 2 segni diversi (30 + 50 campioni) e marks = 1: troppo veloce, mai in MISURA
{
  const { pk } = simulate({ periods: [6, 10], valid: (k) => k % 4 === 0, presence: 0 });
  const cap = assemble(pk);
  const { stats, notes } = analyze(cap, { marks: 1, minMark: 80, minRpm: 1000, maxRpm: 40000 });
  assert.equal(stats.marksGuess, 2);
  assert.ok(stats.tooFast > 100);
  assert.ok(notes.some((n) => n.text.includes("set marks 2")));
  assert.ok(notes.some((n) => n.level === "ko" && n.text.includes("MISURA")));
  assert.ok(notes.some((n) => n.text.includes("Tasto di presenza mai premuto")));
}

// 3) segni deboli
{
  const { pk } = simulate({ periods: [40], amp: 50 });
  const { notes } = analyze(assemble(pk), { marks: 1, minMark: 80 });
  assert.ok(notes.some((n) => n.level === "ko" && n.text.includes("Segni deboli")));
}

// 4) nessun segno
{
  const { pk } = simulate({ periods: [] });
  const { notes } = analyze(assemble(pk), {});
  assert.equal(notes.at(-1).level, "ko");
  assert.ok(notes.at(-1).text.includes("Nessun segno"));
}

// 5) pacchetto perso: cattura incompleta
{
  const { pk } = simulate({ periods: [40] });
  pk.splice(pk.length - 3, 1);
  const cap = assemble(pk);
  assert.equal(cap.complete, false);
  assert.ok(analyze(cap).notes[0].text.includes("incompleta"));
}

// 6) MTU minimo per la cattura (payload 60): stesso risultato
{
  const { pk, edges } = simulate({ periods: [40], payload: 60 });
  const cap = assemble(pk);
  assert.ok(cap.complete);
  assert.equal(cap.edges.length, edges.length);
}

assert.equal(guessMarks([1, 2, 3]), 1);
console.log("debugproto: tutti i test superati");
