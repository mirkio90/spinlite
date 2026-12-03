// Test del rilevatore con segnali simulati: g++ -std=c++17, nessuna dipendenza.
// I default del profilo QRE1113 vengono da config.h compilato con il sensore QRE.
#define SPINLITE_SENSOR_QRE 1
#include "../firmware/spinlite/config.h"
#include "../firmware/spinlite/rpm_detector.h"
#include "signal_sim.h"

#include <cstdio>
#include <cstdlib>
#include <string>
#include <vector>

using namespace spinlite;

static int failures = 0;
#define CHECK(cond, ...)                                                                           \
  do {                                                                                             \
    if (!(cond)) {                                                                                 \
      std::printf("  FALLITO %s:%d: %s -> ", __FILE__, __LINE__, #cond);                           \
      std::printf(__VA_ARGS__);                                                                    \
      std::printf("\n");                                                                           \
      ++failures;                                                                                  \
    }                                                                                              \
  } while (0)

struct Run {
  std::vector<LaunchResult> results;
  sim::TruePeak truth;
  uint32_t anomalies = 0;
};

static DetectorConfig baseConfig() {
  DetectorConfig c;
  c.tickNs = 100000;
  c.scale = 4;
  c.smooth = 4;
  return c;
}

static Run run(sim::Signal &s, double seconds, DetectorConfig cfg = baseConfig(),
               std::function<void(RpmDetector &, double)> hook = nullptr) {
  RpmDetector d;
  d.configure(cfg);
  Run r;
  const int n = int(seconds * 10000);
  for (int i = 0; i < n; ++i) {
    if (hook) hook(d, s.time());
    if (d.feed(s.next()) & RpmDetector::EV_RESULT) r.results.push_back(d.result());
  }
  r.anomalies = d.anomalies();
  r.truth = sim::truePeak(s.markTimes(), 0, seconds);
  return r;
}

static double err(double measured, double truth) { return truth ? (measured - truth) / truth * 100 : 999; }

static void report(const char *name, const Run &r) {
  std::printf("%-34s lanci=%zu", name, r.results.size());
  if (!r.results.empty()) {
    const auto &x = r.results.front();
    std::printf("  rpm=%u (vero %.0f, %+.2f%%)  giro=%u (vero %.0f, %+.2f%%)  giri=%u  fine=%s", x.rpm,
                r.truth.sustained, err(x.sustainedRpm, r.truth.sustained), x.singleRpm, r.truth.single,
                err(x.singleRpm, r.truth.single), x.revolutions, endName(x.end));
  }
  std::printf("\n");
}

static void expectOne(const char *name, const Run &r, double tolSustained = 0.5, double tolSingle = 1.0) {
  report(name, r);
  CHECK(r.results.size() == 1, "attesi 1 lancio, trovati %zu", r.results.size());
  if (r.results.size() != 1) return;
  const auto &x = r.results.front();
  CHECK(std::abs(err(x.sustainedRpm, r.truth.sustained)) <= tolSustained, "3 giri: %u vs %.0f", x.sustainedRpm,
        r.truth.sustained);
  CHECK(std::abs(err(x.singleRpm, r.truth.single)) <= tolSingle, "giro singolo: %u vs %.0f", x.singleRpm,
        r.truth.single);
  CHECK(x.curveCount >= 3, "curva vuota");
}

static void cleanLaunch() {
  sim::Signal s({}, sim::pullProfile(0.5, 12000));
  expectOne("lancio pulito 12000", run(s, 3));
}

static void severalSpeeds() {
  for (double rpm : {1500.0, 4000.0, 8000.0, 15000.0, 20000.0, 25000.0, 30000.0}) {
    sim::Signal s({}, sim::pullProfile(0.4, rpm), uint32_t(rpm));
    char name[64];
    std::snprintf(name, sizeof name, "velocita' %.0f", rpm);
    expectOne(name, run(s, 3), rpm > 20000 ? 0.8 : 0.5, rpm > 20000 ? 2.0 : 1.0);
  }
}

static void weakMarks() {
  sim::Optics o;
  o.depth = 220; // segno visto attraverso l'apertura del launcher: poco contrasto
  o.noise = 6;
  sim::Signal s(o, sim::pullProfile(0.5, 11000), 7);
  expectOne("segni deboli (220 conteggi)", run(s, 3), 0.8, 2.0);
}

static void noisy() {
  sim::Optics o;
  o.noise = 40;
  o.depth = 900;
  sim::Signal s(o, sim::pullProfile(0.5, 13000), 9);
  expectOne("rumore forte (sigma 40)", run(s, 3), 0.8, 2.5);
}

static void idleNoLaunch() {
  sim::Optics o;
  o.noise = 12;
  o.wander = 35;
  sim::Signal s(o, [](double) { return 0.0; }, 11);
  // qualche disturbo isolato, come una mano che passa davanti
  s.distort = [](double t, double v) {
    const double phase = std::fmod(t, 0.9);
    return phase < 0.004 ? v - 120 : v;
  };
  auto r = run(s, 30);
  report("fermo 30 s con disturbi", r);
  CHECK(r.results.empty(), "nessun lancio atteso, trovati %zu", r.results.size());
}

static void slowRotationNoLaunch() {
  // rotazione lenta a 600 RPM (es. si gira il launcher a mano): sotto soglia
  sim::Signal s({}, [](double t) { return t > 0.5 ? 600.0 : 0.0; }, 13);
  auto r = run(s, 5);
  report("rotazione lenta 600 RPM", r);
  CHECK(r.results.empty(), "nessun lancio atteso, trovati %zu", r.results.size());
}

static void rewindIgnored() {
  sim::Signal s({}, sim::pullProfile(0.5, 14000, 0.18, 0.08, 3500, 0.15, 0.6), 15);
  expectOne("riavvolgimento ignorato", run(s, 4));
}

static void twoLaunches() {
  auto p = sim::sumProfiles(sim::pullProfile(0.5, 9000), sim::pullProfile(4.0, 13000));
  sim::Signal s({}, p, 17);
  auto r = run(s, 7);
  std::printf("%-34s lanci=%zu\n", "due lanci a 3,5 s", r.results.size());
  CHECK(r.results.size() == 2, "attesi 2 lanci, trovati %zu", r.results.size());
  if (r.results.size() == 2) {
    auto t1 = sim::truePeak(s.markTimes(), 0, 3.5), t2 = sim::truePeak(s.markTimes(), 3.5, 7);
    CHECK(std::abs(err(r.results[0].sustainedRpm, t1.sustained)) < 0.5, "primo %u vs %.0f",
          r.results[0].sustainedRpm, t1.sustained);
    CHECK(std::abs(err(r.results[1].sustainedRpm, t2.sustained)) < 0.5, "secondo %u vs %.0f",
          r.results[1].sustainedRpm, t2.sustained);
  }
}

static void spikeDuringLaunch() {
  sim::Signal s({}, sim::pullProfile(0.5, 12000), 19);
  // un disturbo stretto e profondo in mezzo a un giro (es. riflesso)
  s.distort = [](double t, double v) { return (t > 0.75 && t < 0.7504) ? v - 1400 : v; };
  expectOne("disturbo durante il lancio", run(s, 3), 0.5, 1.0);
}

static void spikeAnywhere() {
  // Lo stesso disturbo in 12 posizioni diverse dentro un giro (~5 ms a 12000 RPM):
  // un fronte in piu' non deve mai gonfiare il picco.
  int worstK = -1;
  double worst = 0;
  for (int k = 0; k < 12; ++k) {
    const double at = 0.76 + k * 0.00042;
    sim::Signal s({}, sim::pullProfile(0.5, 12000), uint32_t(100 + k));
    s.distort = [at](double t, double v) { return (t > at && t < at + 0.0004) ? v - 1400 : v; };
    auto r = run(s, 3);
    CHECK(r.results.size() == 1, "posizione %d: %zu lanci", k, r.results.size());
    if (r.results.size() != 1) continue;
    const double e1 = std::abs(err(r.results[0].sustainedRpm, r.truth.sustained));
    const double e2 = std::abs(err(r.results[0].singleRpm, r.truth.single));
    if (std::max(e1, e2) > worst) {
      worst = std::max(e1, e2);
      worstK = k;
    }
  }
  std::printf("%-34s errore peggiore %.2f%% (posizione %d)\n", "disturbo in 12 posizioni", worst, worstK);
  CHECK(worst <= 1.0, "errore %.2f%%", worst);
}

static void repeatability() {
  // 25 lanci con rumore diverso: quanto varia l'errore.
  double worst = 0, sum = 0;
  for (int i = 0; i < 25; ++i) {
    sim::Optics o;
    o.noise = 10;
    o.depth = 600;
    sim::Signal s(o, sim::pullProfile(0.5, 9000 + 300 * i, 0.15 + 0.004 * i), uint32_t(500 + i));
    auto r = run(s, 3);
    CHECK(r.results.size() == 1, "giro %d: %zu lanci", i, r.results.size());
    if (r.results.size() != 1) continue;
    const double e = std::abs(err(r.results[0].sustainedRpm, r.truth.sustained));
    worst = std::max(worst, e);
    sum += e;
  }
  std::printf("%-34s errore medio %.3f%%, peggiore %.3f%%\n", "ripetibilita' (25 lanci)", sum / 25, worst);
  CHECK(worst <= 0.3, "errore peggiore %.3f%%", worst);
}

static void missedMark() {
  sim::Signal s({}, sim::pullProfile(0.5, 12000), 21);
  // per un giro il segno quasi non si vede
  s.distort = [](double t, double v) { return (t > 0.80 && t < 0.806) ? 3000 : v; };
  auto r = run(s, 3);
  expectOne("un segno perso", r, 0.6, 1.0);
}

static void twoMarks() {
  sim::Optics o;
  o.marks = 2;
  o.markOffset = 0.04; // segni non perfettamente opposti
  sim::Signal s(o, sim::pullProfile(0.5, 10000), 23);
  auto cfg = baseConfig();
  cfg.marksPerRev = 2;
  expectOne("2 segni per giro", run(s, 3, cfg), 0.5, 1.0);
}

static void saturatedBaseline() {
  sim::Optics o;
  o.baseline = 4300; // a riposo il sensore satura a 4095
  o.depth = 2200;
  sim::Signal s(o, sim::pullProfile(0.5, 12500), 25);
  expectOne("riposo saturo a 4095", run(s, 3));
}

static void dataLossDuringLaunch() {
  sim::Signal s({}, sim::pullProfile(0.5, 12000), 27);
  bool done = false;
  auto r = run(s, 3, baseConfig(), [&](RpmDetector &d, double t) {
    if (!done && t > 0.72) {
      d.dataLoss();
      done = true;
    }
  });
  report("dati persi durante il lancio", r);
  // il lancio interrotto e' perso e la sua coda non deve diventare un lancio nuovo
  CHECK(r.results.empty(), "nessun risultato atteso, trovati %zu", r.results.size());
}

static void sensorFault() {
  sim::Optics o;
  o.baseline = 5;
  o.depth = 0;
  o.wander = 0;
  o.noise = 1;
  sim::Signal s(o, [](double) { return 0.0; }, 29);
  RpmDetector d;
  d.configure(baseConfig());
  for (int i = 0; i < 20000; ++i) d.feed(s.next());
  std::printf("%-34s guasto=%d\n", "sensore scollegato", d.signalFault());
  CHECK(d.signalFault(), "guasto non rilevato");
}

// Configurazione con i default del profilo QRE1113 (config.h).
static DetectorConfig qreConfig() {
  DetectorConfig c = baseConfig();
  c.minMark = DEFAULT_MIN_MARK;
  c.minLaunchRpm = DEFAULT_MIN_LAUNCH_RPM;
  c.maxRpm = DEFAULT_MAX_RPM;
  c.marksPerRev = DEFAULT_MARKS_PER_REV;
  return c;
}

// QRE1113 con pull-up da 10k: nero = uscita alta e satura a 4095, bianco =
// uscita bassa. Anello meta' bianco e meta' nero (duty 50%), un segno per giro.
static sim::Optics qreOptics(double depth) {
  sim::Optics o;
  o.baseline = 4095;
  o.depth = depth; // il bianco porta AO a 4095 - depth
  o.duty = 0.5;
  o.noise = 8;
  o.wander = 20;
  return o;
}

static void qreLaunches() {
  CHECK(DEFAULT_MIN_MARK == 200, "profilo QRE: soglia %d", DEFAULT_MIN_MARK);
  for (double rpm : {3000.0, 15000.0}) {
    // ampiezza tipica nella base LaunchLab: circa 1000 conteggi (LaunchLab: 900-1100)
    sim::Signal s(qreOptics(1000), sim::pullProfile(0.5, rpm), uint32_t(rpm) + 3);
    char name[64];
    std::snprintf(name, sizeof name, "QRE ampiezza 1000, %.0f RPM", rpm);
    expectOne(name, run(s, 3, qreConfig()));
  }
  // contrasto forte: il bianco arriva vicino al fondo scala
  sim::Signal s(qreOptics(3500), sim::pullProfile(0.5, 15000), 41);
  expectOne("QRE ampiezza 3500, 15000 RPM", run(s, 3, qreConfig()));
  // segno debole, poco sopra la soglia di 200
  sim::Signal w(qreOptics(350), sim::pullProfile(0.5, 3000), 43);
  expectOne("QRE ampiezza 350, 3000 RPM", run(w, 3, qreConfig()), 0.8, 2.0);
}

static void qreIdleNoLaunch() {
  // nero davanti al sensore (saturo a 4095) con deriva e disturbi
  sim::Optics o = qreOptics(1000);
  o.noise = 12;
  sim::Signal s(o, [](double) { return 0.0; }, 45);
  s.distort = [](double t, double v) {
    const double phase = std::fmod(t, 0.9);
    return phase < 0.004 ? v - 60 : v;
  };
  auto r = run(s, 30, qreConfig());
  report("QRE fermo 30 s con disturbi", r);
  CHECK(r.results.empty(), "nessun lancio atteso, trovati %zu", r.results.size());

  // disturbo della radio Bluetooth misurato sul launcher (03/12/2026): a disco
  // fermo, cali di circa 90 conteggi ogni 240 ms e di circa 40 ogni 60 ms
  sim::Signal b(o, [](double) { return 0.0; }, 47);
  b.distort = [](double t, double v) {
    if (std::fmod(t, 0.24) < 0.003) return v - 90;
    if (std::fmod(t, 0.06) < 0.002) return v - 40;
    return v;
  };
  auto rb = run(b, 30, qreConfig());
  report("QRE fermo 30 s, disturbo radio", rb);
  CHECK(rb.results.empty(), "nessun lancio atteso, trovati %zu", rb.results.size());
}

// Cattura vera dal launcher (03/12/2026, pagina di diagnosi BLE): disco meta'
// bianco e meta' nero, segni veri di 450-710 conteggi, ma nel tratto nero il
// segnale ha increspature di 20-50 conteggi. All'inizio, dopo minuti da fermo,
// l'isteresi adattiva era di soli 8 conteggi e quelle increspature diventavano
// fronti (ampiezza 11-25) con periodi da 1,7-3 ms: "giri" a 20.000-35.000 RPM.
// Prima del 7076 giusto il firmware aveva registrato lanci da 24.395 e 24.384.
static void realCapture() {
  std::FILE *f = std::fopen("data/cattura_20261203.txt", "r");
  CHECK(f, "data/cattura_20261203.txt non trovato (lanciare da test/)");
  if (!f) return;
  std::vector<int32_t> v;
  char line[512];
  while (std::fgets(line, sizeof line, f)) {
    if (line[0] == '#') continue;
    char *p = line, *end = nullptr;
    for (long x = std::strtol(p, &end, 10); end != p; x = std::strtol(p, &end, 10)) {
      v.push_back(int32_t(x));
      p = end;
    }
  }
  std::fclose(f);
  CHECK(v.size() == 20000, "campioni letti %zu", v.size());
  if (v.empty()) return;

  DetectorConfig cfg = qreConfig();
  cfg.tickNs = 99199; // frequenza misurata dal dispositivo
  RpmDetector d;
  d.configure(cfg);
  // 5 s fermo prima della cattura: il rilevatore si assesta come sul dispositivo
  for (int i = 0; i < 50000; ++i) d.feed(v.front());
  std::vector<LaunchResult> res;
  unsigned weak = 0, fast = 0;
  for (int32_t x : v) {
    const uint32_t ev = d.feed(x);
    if (ev & RpmDetector::EV_EDGE) {
      const EdgeInfo &e = d.lastEdge();
      // ampiezza 0 = primo fronte dopo l'avvio (nessun minimo prima): senza periodo, innocuo
      if (e.amplitude && e.amplitude < cfg.minMark) ++weak;
      if (e.valid && e.revPeriodNs && e.revPeriodNs < 7000000u) ++fast; // sopra ~8.600 RPM
    }
    if (ev & RpmDetector::EV_RESULT) res.push_back(d.result());
  }
  std::printf("%-34s lanci=%zu", "cattura vera 03/12 (7076 RPM)", res.size());
  if (!res.empty()) std::printf("  rpm=%u  giro=%u  giri=%u", res[0].rpm, res[0].singleRpm, res[0].revolutions);
  std::printf("  fronti deboli=%u  periodi impossibili=%u\n", weak, fast);
  CHECK(res.size() == 1, "atteso 1 lancio, trovati %zu", res.size());
  if (res.size() == 1) CHECK(res[0].rpm >= 6900 && res[0].rpm <= 7250, "rpm %u (atteso circa 7076)", res[0].rpm);
  CHECK(weak == 0, "%u fronti sotto minmark (increspature contate come segni)", weak);
  CHECK(fast == 0, "%u periodi validi sotto 7 ms (il giro piu' veloce vero e' 8 ms)", fast);
}

int main() {
  std::printf("Rilevatore - segnali simulati\n");
  cleanLaunch();
  severalSpeeds();
  weakMarks();
  noisy();
  idleNoLaunch();
  slowRotationNoLaunch();
  rewindIgnored();
  twoLaunches();
  spikeDuringLaunch();
  spikeAnywhere();
  repeatability();
  missedMark();
  twoMarks();
  saturatedBaseline();
  dataLossDuringLaunch();
  sensorFault();
  qreLaunches();
  qreIdleNoLaunch();
  realCapture();
  std::printf(failures ? "\n%d controlli FALLITI\n" : "\nTutti i controlli superati\n", failures);
  return failures ? 1 : 0;
}
