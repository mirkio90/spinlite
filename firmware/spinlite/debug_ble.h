// SpinLite - diagnosi via Bluetooth per la pagina docs/debug.html.
//
// Un secondo service, creato dopo quello del Battle Pass (i suoi handle non
// cambiano), con una sola caratteristica:
//   5350d001-6a3c-4d2e-9b1f-7c51e0a1d000  NOTIFY, READ, WRITE, WRITE_NR
// Scrivendo testo si manda un comando alla console (come dalla seriale).
// Con le notifiche attive arrivano pacchetti con il tipo nel primo byte:
//   'S' stato ogni 250 ms        'T' testo della console
//   'C' inizio di una cattura    'E' fronti della cattura
//   'W' campioni della cattura   'D' fine della cattura
// Formato dei campi: docs/debugproto.js (il parser della pagina).
//
// Niente invii durante MISURA: tutto aspetta il risultato, come per il Battle Pass.
// Solo per ESP32 (NimBLE-Arduino 2.x).
#pragma once
#include <stdint.h>

#include "presence.h"
#include "rpm_detector.h"

namespace spinlite {
namespace debugble {

struct Hooks {
  const PresenceGate *presence = nullptr;
  const DetectorConfig *config = nullptr;
};

void begin(const Hooks &hooks);

// Da passare a ble::Provider::extraServices.
void createService(void *server);

// Dal loop principale, dopo ble::loop().
void loop(bool measuring);

bool subscribed();

} // namespace debugble
} // namespace spinlite
