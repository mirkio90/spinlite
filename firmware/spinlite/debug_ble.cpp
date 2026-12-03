#include "debug_ble.h"

#include <Arduino.h>
#include <NimBLEDevice.h>
#include <string.h>

#include "adc_sampler.h"
#include "ble_bbp.h"
#include "config.h"
#include "console.h"

namespace spinlite {
namespace debugble {
namespace {

using sampler::CaptureEdge;
using sampler::CaptureInfo;

constexpr const char *SERVICE_UUID = "5350d000-6a3c-4d2e-9b1f-7c51e0a1d000";
constexpr const char *CHR_UUID = "5350d001-6a3c-4d2e-9b1f-7c51e0a1d000";

constexpr uint32_t STATUS_EVERY_MS = 250;
constexpr uint32_t SPACING_MS = 5;     // tra due notifiche
constexpr size_t MAX_PAYLOAD = 244;    // MTU 247 - 3
constexpr size_t STATUS_LEN = 46;
constexpr size_t HEADER_LEN = 30 + 3 * CaptureInfo::PHASES;
constexpr size_t EDGE_REC = 8;

Hooks hooks;
NimBLEServer *server = nullptr;
NimBLECharacteristic *chr = nullptr;

// Scritti dalle callback NimBLE, letti dal loop.
volatile bool gSub = false;
volatile uint16_t gConn = 0;

bool active = false;
uint32_t lastSendMs = 0, lastStatusMs = 0;

// Spedizione della cattura
enum Ship : uint8_t { SHIP_IDLE, SHIP_HEADER, SHIP_EDGES, SHIP_WAVE, SHIP_END };
Ship ship = SHIP_IDLE;
const CaptureInfo *cap = nullptr;
unsigned shipPos = 0;

// Tasto di presenza durante la cattura
bool wasCapturing = false;
bool presStart = false, presDuring = false;

void put16(uint8_t *p, uint16_t v) {
  p[0] = uint8_t(v);
  p[1] = uint8_t(v >> 8);
}
void put32(uint8_t *p, uint32_t v) {
  for (int i = 0; i < 4; ++i) p[i] = uint8_t(v >> (8 * i));
}

class ChrCb : public NimBLECharacteristicCallbacks {
  void onWrite(NimBLECharacteristic *c, NimBLEConnInfo &) override {
    const NimBLEAttValue &v = c->getValue();
    if (v.size() > 0) console::inject(reinterpret_cast<const char *>(v.data()), v.size());
  }
  void onSubscribe(NimBLECharacteristic *, NimBLEConnInfo &info, uint16_t subValue) override {
    gConn = info.getConnHandle();
    gSub = (subValue & 1) != 0;
  }
};

size_t payload() {
  uint16_t mtu = server ? server->getPeerMTU(gConn) : 23;
  if (mtu < 23) mtu = 23;
  size_t p = size_t(mtu) - 3;
  return p > MAX_PAYLOAD ? MAX_PAYLOAD : p;
}

bool send(const uint8_t *buf, size_t len) {
  if (!chr || !chr->notify(buf, len)) return false; // niente buffer liberi: si ritenta
  lastSendMs = millis();
  return true;
}

void buildStatus(uint8_t *b) {
  const LiveStatus s = sampler::status();
  const DetectorConfig c = sampler::config();
  memset(b, 0, STATUS_LEN);
  b[0] = 'S';
  b[1] = uint8_t(s.phase);
  uint8_t f = 0;
  if (s.fault) f |= 0x01;
  if (hooks.presence && hooks.presence->present()) f |= 0x02;
  if (hooks.presence && hooks.presence->armed()) f |= 0x04;
  if (sampler::capturing()) f |= 0x08;
  if (sampler::captureReady()) f |= 0x10;
  b[2] = f;
  b[3] = c.marksPerRev;
  put16(b + 4, s.level);
  put16(b + 6, s.noise);
  put16(b + 8, s.swing);
  put16(b + 10, s.hysteresis);
  put16(b + 12, s.liveRpm);
  put32(b + 14, s.edges);
  put32(b + 18, s.anomalies);
  put32(b + 22, s.launches);
  put32(b + 26, s.overflows);
  put32(b + 30, sampler::rateMilliHz());
  put16(b + 34, c.minMark);
  put16(b + 36, c.minLaunchRpm);
  put16(b + 38, c.maxRpm);
  b[40] = c.endPercent;
  b[41] = c.singleRevPeak ? 1 : 0;
  put16(b + 42, c.endGapMs);
  put16(b + 44, c.quietMs);
}

void buildHeader(uint8_t *b) {
  const DetectorConfig c = sampler::config();
  memset(b, 0, HEADER_LEN);
  b[0] = 'C';
  b[1] = cap->id;
  put16(b + 2, CaptureInfo::SAMPLES);
  put16(b + 4, CaptureInfo::PRE);
  put32(b + 6, cap->tickNs);
  put16(b + 10, cap->nEdges);
  put16(b + 12, cap->lostEdges);
  b[14] = cap->nPhases;
  uint8_t pf = 0;
  if (presStart) pf |= 0x01;
  if (presDuring) pf |= 0x02;
  if (hooks.presence && hooks.presence->armed()) pf |= 0x04;
  b[15] = pf;
  put16(b + 16, cap->level);
  put16(b + 18, cap->hysteresis);
  put16(b + 20, cap->swing);
  put16(b + 22, cap->noise);
  put16(b + 24, cap->resultRpm);
  put16(b + 26, c.minMark);
  b[28] = c.marksPerRev;
  b[29] = ADC_SENSOR_PER_OUTPUT;
  for (unsigned i = 0; i < cap->nPhases; ++i) {
    put16(b + 30 + 3 * i, cap->phases[i].index);
    b[32 + 3 * i] = uint8_t(cap->phases[i].phase);
  }
}

// Un pezzo della cattura per chiamata. false: niente da fare o da ritentare.
void shipStep(size_t pl) {
  uint8_t b[MAX_PAYLOAD];
  switch (ship) {
  case SHIP_HEADER:
    buildHeader(b);
    if (send(b, HEADER_LEN)) {
      ship = SHIP_EDGES;
      shipPos = 0;
    }
    break;
  case SHIP_EDGES: {
    if (shipPos >= cap->nEdges) {
      ship = SHIP_WAVE;
      shipPos = 0;
      break;
    }
    const unsigned per = unsigned((pl - 4) / EDGE_REC);
    unsigned n = cap->nEdges - shipPos;
    if (n > per) n = per;
    b[0] = 'E';
    b[1] = cap->id;
    put16(b + 2, uint16_t(shipPos));
    for (unsigned i = 0; i < n; ++i) {
      const CaptureEdge &e = cap->edges[shipPos + i];
      uint8_t *r = b + 4 + EDGE_REC * i;
      put16(r, e.index);
      put16(r + 2, e.amplitude);
      put32(r + 4, (e.periodUs & 0x7FFFFFFFu) | (e.valid ? 0x80000000u : 0));
    }
    if (send(b, 4 + EDGE_REC * n)) shipPos += n;
    break;
  }
  case SHIP_WAVE: {
    if (shipPos >= CaptureInfo::SAMPLES) {
      ship = SHIP_END;
      break;
    }
    const unsigned per = unsigned((pl - 4) / 2);
    unsigned n = CaptureInfo::SAMPLES - shipPos;
    if (n > per) n = per;
    b[0] = 'W';
    b[1] = cap->id;
    put16(b + 2, uint16_t(shipPos));
    for (unsigned i = 0; i < n; ++i) put16(b + 4 + 2 * i, sampler::captureSample(shipPos + i));
    if (send(b, 4 + 2 * n)) shipPos += n;
    break;
  }
  case SHIP_END:
    b[0] = 'D';
    b[1] = cap->id;
    if (send(b, 2)) {
      ship = SHIP_IDLE;
      cap = nullptr;
      sampler::captureRelease();
    }
    break;
  default:
    break;
  }
}

void setActive(bool on) {
  if (on == active) return;
  active = on;
  sampler::setCapture(on);
  console::setMirror(on);
  ship = SHIP_IDLE;
  cap = nullptr;
  wasCapturing = false;
  lastStatusMs = millis() - STATUS_EVERY_MS;
}

} // namespace

void begin(const Hooks &h) { hooks = h; }

void createService(void *srv) {
  server = static_cast<NimBLEServer *>(srv);
  NimBLEService *svc = server->createService(SERVICE_UUID);
  chr = svc->createCharacteristic(CHR_UUID, NIMBLE_PROPERTY::NOTIFY | NIMBLE_PROPERTY::READ |
                                                NIMBLE_PROPERTY::WRITE | NIMBLE_PROPERTY::WRITE_NR);
  chr->setCallbacks(new ChrCb()); // una volta sola, vive per sempre
  chr->setValue("SpinLite debug");
}

void loop(bool measuring) {
  if (!ble::connected()) gSub = false;
  setActive(gSub);
  if (!active) return;

  // tasto di presenza durante la cattura (anche in MISURA: e' solo una lettura)
  const bool capNow = sampler::capturing();
  const bool pressed = hooks.presence && hooks.presence->present();
  if (capNow && !wasCapturing && !cap) {
    presStart = pressed;
    presDuring = pressed;
  }
  if (capNow && pressed) presDuring = true;
  wasCapturing = capNow;

  if (measuring) return; // segnale analogico pulito: niente radio
  const uint32_t now = millis();
  if (now - lastSendMs < SPACING_MS) return;
  const size_t pl = payload();

  if (ship != SHIP_IDLE) {
    shipStep(pl);
    return;
  }

  uint8_t b[MAX_PAYLOAD];
  b[0] = 'T';
  const size_t n = console::takeMirror(b + 1, pl - 1);
  if (n > 0) {
    send(b, n + 1); // se fallisce il testo si perde: e' solo un'eco
    return;
  }

  if (now - lastStatusMs >= STATUS_EVERY_MS) {
    if (pl >= STATUS_LEN) {
      buildStatus(b);
      if (send(b, STATUS_LEN)) lastStatusMs = now;
    } else {
      lastStatusMs = now; // MTU troppo piccolo: niente stato, solo testo
    }
    return;
  }

  if (!cap && pl >= HEADER_LEN) {
    cap = sampler::captureReady();
    if (cap) ship = SHIP_HEADER;
  }
}

bool subscribed() { return active; }

} // namespace debugble
} // namespace spinlite
