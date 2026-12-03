// SpinLite - protocollo della diagnosi via Bluetooth (firmware: debug_ble.cpp).
// Tutto little-endian. Il primo byte di ogni notifica e' il tipo:
//   'S' stato (46 byte)              'T' testo della console
//   'C' inizio cattura               'E' fronti (record da 8 byte)
//   'W' campioni (u16, somma di `scale` letture ADC)   'D' fine cattura
// Modulo senza DOM: lo usa debug.js e lo prova debugproto.test.mjs.

export const DEBUG_SERVICE = "5350d000-6a3c-4d2e-9b1f-7c51e0a1d000";
export const DEBUG_CHAR = "5350d001-6a3c-4d2e-9b1f-7c51e0a1d000";
export const PHASES = ["ASSESTAMENTO", "PRONTO", "MISURA", "RIARMO"];
export const PHASE_MEASURING = 2;

const u16 = (p, i) => p[i] | (p[i + 1] << 8);
const u32 = (p, i) => (p[i] | (p[i + 1] << 8) | (p[i + 2] << 16)) + p[i + 3] * 0x1000000;
const ch = (c) => c.charCodeAt(0);

export function parseStatus(p) {
  if (!p || p.length < 46 || p[0] !== ch("S")) return null;
  const f = p[2];
  return {
    phase: p[1],
    phaseName: PHASES[p[1]] ?? `fase ${p[1]}`,
    fault: !!(f & 0x01),
    present: !!(f & 0x02),
    armed: !!(f & 0x04),
    capturing: !!(f & 0x08),
    captureReady: !!(f & 0x10),
    marks: p[3],
    level: u16(p, 4),
    noise: u16(p, 6),
    swing: u16(p, 8),
    hysteresis: u16(p, 10),
    liveRpm: u16(p, 12),
    edges: u32(p, 14),
    anomalies: u32(p, 18),
    launches: u32(p, 22),
    overflows: u32(p, 26),
    rateHz: u32(p, 30) / 1000,
    minMark: u16(p, 34),
    minRpm: u16(p, 36),
    maxRpm: u16(p, 38),
    endPercent: p[40],
    single: !!p[41],
    endGapMs: u16(p, 42),
    quietMs: u16(p, 44),
  };
}

export function parseText(p) {
  if (!p || p.length < 1 || p[0] !== ch("T")) return null;
  return new TextDecoder().decode(p.subarray(1));
}

// Rimette insieme una cattura: 'C', poi 'E' e 'W' in ordine qualsiasi, poi 'D'.
export class CaptureAssembler {
  constructor() { this.cap = null; }

  // Ritorna la cattura completa all'arrivo di 'D', altrimenti null.
  push(p) {
    const t = String.fromCharCode(p[0]);
    if (t === "C" && p.length >= 30) {
      const nPh = p[14];
      const scale = p[29] || 4;
      const pf = p[15];
      this.cap = {
        id: p[1],
        nSamples: u16(p, 2),
        pre: u16(p, 4),
        tickNs: u32(p, 6),
        nEdges: u16(p, 10),
        lostEdges: u16(p, 12),
        presence: { start: !!(pf & 1), during: !!(pf & 2), armedEnd: !!(pf & 4) },
        level: u16(p, 16),
        hysteresis: u16(p, 18),
        swing: u16(p, 20),
        noise: u16(p, 22),
        resultRpm: u16(p, 24),
        minMark: u16(p, 26),
        marks: p[28] || 1,
        scale,
        phases: [],
        edges: new Array(u16(p, 10)),
        raw: new Uint16Array(u16(p, 2)),
        got: 0,
      };
      for (let i = 0; i < nPh && 30 + 3 * i + 2 < p.length; i++)
        this.cap.phases.push({ index: u16(p, 30 + 3 * i), phase: p[32 + 3 * i] });
      return null;
    }
    const c = this.cap;
    if (!c || p[1] !== c.id) return null;
    if (t === "E") {
      let k = u16(p, 2);
      for (let o = 4; o + 8 <= p.length; o += 8, k++) {
        if (k >= c.edges.length) break;
        const w = u32(p, o + 4);
        c.edges[k] = { index: u16(p, o), amplitude: u16(p, o + 2), periodUs: w % 0x80000000, valid: w >= 0x80000000 };
      }
    } else if (t === "W") {
      let k = u16(p, 2);
      for (let o = 4; o + 2 <= p.length && k < c.raw.length; o += 2, k++, c.got++) c.raw[k] = u16(p, o);
    } else if (t === "D") {
      this.cap = null;
      return finish(c);
    }
    return null;
  }
}

function finish(c) {
  const counts = new Float32Array(c.raw.length);
  for (let i = 0; i < counts.length; i++) counts[i] = c.raw[i] / c.scale;
  const edges = c.edges.filter(Boolean);
  return {
    id: c.id,
    receivedAt: new Date().toISOString(),
    tickNs: c.tickNs,
    pre: c.pre,
    counts,
    complete: c.got >= c.raw.length && edges.length === c.nEdges,
    edges,
    lostEdges: c.lostEdges,
    phases: c.phases,
    presence: c.presence,
    level: c.level,
    hysteresis: c.hysteresis,
    swing: c.swing,
    noise: c.noise,
    resultRpm: c.resultRpm,
    minMark: c.minMark,
    marks: c.marks,
  };
}

const median = (a) => {
  if (!a.length) return 0;
  const s = [...a].sort((x, y) => x - y);
  return s[Math.floor(s.length / 2)];
};

// RPM apparente tra due fronti consecutivi, con `marks` segni per giro.
export const rpmFromInterval = (dtUs, marks) => (dtUs > 0 ? 60e6 / (dtUs * marks) : 0);

// Diagnosi automatica. cfg: soglie correnti (dallo stato), facoltative.
// Ritorna { stats, notes: [{ level: "ok"|"warn"|"ko", text }] }.
export function analyze(cap, cfg = {}) {
  const marks = cfg.marks || cap.marks || 1;
  const minMark = cfg.minMark || cap.minMark || 0;
  const minRpm = cfg.minRpm || 1000;
  const maxRpm = cfg.maxRpm || 40000;
  const usPerSample = cap.tickNs / 1000;
  const notes = [];
  const add = (level, text) => notes.push({ level, text });

  let lo = Infinity, hi = -Infinity, sat = 0;
  for (const v of cap.counts) {
    if (v < lo) lo = v;
    if (v > hi) hi = v;
    if (v >= 4090) sat++;
  }
  const e = cap.edges;
  const valid = e.filter((x) => x.valid);
  const amps = e.map((x) => x.amplitude);
  const ampMed = median(amps);
  const weak = minMark ? amps.filter((a) => a < minMark).length : 0;
  // Intervalli solo tra segni sopra minmark: le increspature (firmware vecchi,
  // isteresi bassa dopo un lungo fermo) darebbero "giri" da 1-3 ms.
  const strong = minMark ? e.filter((x) => x.amplitude >= minMark) : e;
  const timed = strong.length >= 3 ? strong : e;
  const dts = [];
  for (let i = 1; i < timed.length; i++) dts.push((timed[i].index - timed[i - 1].index) * usPerSample);
  const rpms = dts.map((d) => rpmFromInterval(d, marks)).filter((r) => r > 0);
  const tooFast = rpms.filter((r) => r > maxRpm).length;
  const sortedRpm = [...rpms].sort((a, b) => a - b);
  // 90o percentile: i fronti doppi (intervalli brevissimi) non fanno da massimo
  const peakRpm = sortedRpm.length ? sortedRpm[Math.floor((sortedRpm.length - 1) * 0.9)] : 0;
  const validRpm = valid.filter((x) => x.periodUs > 0).map((x) => 60e6 / x.periodUs);
  const peakValid = validRpm.length ? Math.max(...validRpm) : 0;
  const measuring = cap.phases.some((p) => p.phase === PHASE_MEASURING);
  const marksGuess = guessMarks(dts);

  const stats = {
    edges: e.length, valid: valid.length, invalid: e.length - valid.length, lostEdges: cap.lostEdges,
    min: lo, max: hi, depth: hi - lo, saturatedPct: (100 * sat) / cap.counts.length,
    ampMedian: ampMed, ampMin: amps.length ? Math.min(...amps) : 0, ampMax: amps.length ? Math.max(...amps) : 0,
    weak, tooFast, peakRpm, peakValid, measuring, marksGuess, marks, minMark, minRpm, maxRpm,
  };

  if (!cap.complete) add("warn", "Cattura incompleta: alcuni pacchetti Bluetooth sono andati persi. I numeri sotto sono parziali.");
  if (cap.resultRpm) add("ok", `Lancio riconosciuto dal firmware: ${cap.resultRpm} RPM.`);

  if (e.length === 0) {
    add("ko", `Nessun segno visto. Il segnale va da ${lo.toFixed(0)} a ${hi.toFixed(0)}: il sensore non vede l'anello bianco/nero. Distanza circa 1 mm; prova "raw" e gira a mano.`);
    return { stats, notes };
  }

  if (minMark && ampMed < minMark)
    add("ko", `Segni deboli: ampiezza tipica ${ampMed} contro minmark ${minMark}. Avvicina il sensore, oppure prova "set minmark ${Math.max(20, Math.round(ampMed * 0.6))}".`);
  else if (minMark && weak > e.length * 0.2)
    add("warn", `${weak} segni su ${e.length} sotto minmark (${minMark}): il sensore e' al limite. Ampiezza tipica ${ampMed}.`);
  else add("ok", `Ampiezza dei segni buona: tipica ${ampMed}, minimo ${stats.ampMin} (minmark ${minMark}).`);

  if (tooFast > Math.max(3, rpms.length * 0.1))
    add("ko", `${tooFast} intervalli tra segni piu' brevi di ${maxRpm} RPM (maxrpm) con marks = ${marks}: o l'anello ha piu' segni per giro, o ogni segno da' due fronti (rumore).`);

  if (marksGuess > 1)
    add("warn", `Le distanze tra i segni si ripetono ogni ${marksGuess}: l'anello sembra avere ${marksGuess} segni per giro diversi tra loro. Prova "set marks ${marksGuess}".`);

  const invalidPct = (100 * (e.length - valid.length)) / e.length;
  if (invalidPct > 25) add("warn", `${e.length - valid.length} fronti su ${e.length} scartati (${invalidPct.toFixed(0)}%). Guarda nel grafico dove sono i punti rossi.`);

  if (!measuring && !cap.resultRpm) {
    let why = `Servono 3 giri coerenti sopra ${minRpm} RPM (minrpm).`;
    if (peakRpm && peakRpm < minRpm) why += ` Qui la velocita' massima apparente e' ${Math.round(peakRpm)} RPM: rotazione troppo lenta (a mano?).`;
    else if (peakRpm > maxRpm) why += ` Qui la velocita' apparente arriva a ${Math.round(peakRpm)} RPM, sopra maxrpm: controlla marks.`;
    else if (peakRpm) why += ` Velocita' apparente massima ${Math.round(peakRpm)} RPM: i giri non sono abbastanza regolari.`;
    add("ko", "Il rilevatore non e' mai entrato in MISURA. " + why);
  } else if (measuring && !cap.resultRpm) {
    add("warn", "Il rilevatore e' entrato in MISURA ma la cattura e' finita prima del risultato (lancio piu' lungo di 1,7 s?).");
  }

  if (!cap.presence.during)
    add("warn", "Tasto di presenza mai premuto durante la cattura: un lancio vero verrebbe scartato (riga SCARTATO). Controlla che il pistoncino lo prema con la trottola montata.");
  else add("ok", "Tasto di presenza premuto durante la cattura.");

  if (stats.saturatedPct > 50 && stats.depth < 300)
    add("warn", "Segnale quasi sempre in saturazione (4095) e poco profondo: il sensore e' troppo lontano o non vede il bianco.");
  if (cap.lostEdges) add("warn", `${cap.lostEdges} fronti oltre il limite di 1024 non registrati: troppo rumore o troppi segni.`);
  return { stats, notes };
}

// Cerca una ripetizione nelle distanze tra i segni: con k segni per giro non
// uguali, dt[i] somiglia a dt[i+k] molto piu' che a dt[i+1]. 1 = nessuna.
export function guessMarks(dts) {
  if (dts.length < 24) return 1;
  const m = median(dts);
  const d = dts.filter((x) => x > 0.2 * m && x < 5 * m);
  if (d.length < 24) return 1;
  const score = (k) => {
    let s = 0, n = 0;
    for (let i = 0; i + k < d.length; i++) { s += Math.abs(d[i] - d[i + k]) / (d[i] + d[i + k]); n++; }
    return n ? s / n : 1;
  };
  const s1 = score(1);
  if (s1 < 0.08) return 1; // gia' regolari tra segni vicini
  for (let k = 2; k <= 8; k++) if (score(k) < s1 * 0.4) return k; // il piu' piccolo che si ripete
  return 1;
}

// Riga per riga in CSV: tempo, livello, fronte.
export function captureCsv(cap) {
  const us = cap.tickNs / 1000;
  const at = new Map(cap.edges.map((e) => [e.index, e]));
  const out = ["tempo_ms,livello,fronte,ampiezza,periodo_us,valido"];
  for (let i = 0; i < cap.counts.length; i++) {
    const e = at.get(i);
    const t = ((i - cap.pre) * us) / 1000;
    out.push(`${t.toFixed(3)},${cap.counts[i].toFixed(2)}${e ? `,1,${e.amplitude},${e.periodUs},${e.valid ? 1 : 0}` : ",,,,"}`);
  }
  return out.join("\n");
}
