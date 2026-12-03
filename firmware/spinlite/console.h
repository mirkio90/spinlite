// SpinLite - console seriale (USB CDC, 115200), non bloccante.
//
// Comandi: aiuto, stato, raw [s], fronti, storico, cancella,
// set <parametro> <valore>, salva, default, test [rpm] [s], presenza [on|off].
// Solo per Arduino.
#pragma once
#include <Print.h>
#include <stddef.h>
#include <stdint.h>

#include "bbp_protocol.h"
#include "presence.h"
#include "rpm_detector.h"

namespace spinlite {
namespace console {

// Cio' che la console puo' vedere e modificare; lo passa spinlite.ino.
struct Hooks {
  const bbp::History *history = nullptr; // storico (sola lettura)
  DetectorConfig *config = nullptr;      // soglie correnti: "set" le modifica
  void (*clearHistory)() = nullptr;      // comando "cancella"
  PresenceGate *presence = nullptr;      // comandi "presenza" e "test"
};

void begin(const Hooks &hooks);

// Da chiamare a ogni giro di loop(): legge i caratteri disponibili, esegue le
// righe complete e alimenta "raw" e "fronti". Non aspetta mai.
void loop();

// Uscita della console (seriale + specchio per il Bluetooth). Da usare anche per
// le righe LANCIO/SCARTATO, cosi' arrivano alla pagina di diagnosi.
Print &out();

// Riga di comando arrivata dal Bluetooth. Thread-safe: la esegue loop().
void inject(const char *text, size_t len);

// Specchio dell'uscita per debug_ble: attivo solo con un client iscritto.
void setMirror(bool on);
// Preleva fino a max byte dallo specchio. Solo dal task del loop.
size_t takeMirror(uint8_t *dst, size_t max);

} // namespace console
} // namespace spinlite
