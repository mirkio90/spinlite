// SpinLite - presenza della trottola (tasto premuto dal pistoncino del launcher).
//
// Regola: un lancio vale solo se la trottola e' stata inserita prima.
//   - l'inserimento (fronte libero -> premuto) arma;
//   - un risultato consuma l'armamento: il prossimo lancio vuole un nuovo
//     inserimento, anche se il contatto risulta ancora premuto;
//   - il rilascio DURANTE la misura non disarma, perche' e' il lancio stesso;
//   - il rilascio fuori misura non disarma subito: l'armamento dura ancora
//     HOLD_MS. Sul launcher vero il pistoncino puo' staccarsi dal tasto dopo
//     l'inserimento (prima prova, 03/12/2026); una trottola tolta a mano senza
//     lanciare disarma dopo HOLD_MS.
// Solo logica, testata sul PC: il pin lo legge spinlite.ino.
#pragma once
#include <stdint.h>

namespace spinlite {

class PresenceGate {
public:
  static constexpr uint32_t DEBOUNCE_MS = 30;
  static constexpr uint32_t HOLD_MS = 15000; // armamento dopo il rilascio fuori misura

  // Stato iniziale: una trottola gia' inserita all'avvio conta come inserita.
  void reset(bool pressed, uint32_t nowMs);

  // Da chiamare spesso. true quando lo stato stabile e' appena cambiato.
  bool update(bool pressed, uint32_t nowMs, bool measuring);

  // Da chiamare a ogni risultato: true se il lancio e' valido.
  bool consumeLaunch();

  // Arma senza contatto (autotest).
  void arm() { armed_ = true; }

  bool present() const { return stable_; }
  bool armed() const { return armed_; }

private:
  bool stable_ = false;
  bool raw_ = false;
  bool armed_ = false;
  uint32_t rawSinceMs_ = 0;
  bool holding_ = false;      // rilasciato fuori misura, ancora armato
  uint32_t releasedMs_ = 0;
};

} // namespace spinlite
