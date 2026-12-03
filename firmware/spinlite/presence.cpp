#include "presence.h"

namespace spinlite {

void PresenceGate::reset(bool pressed, uint32_t nowMs) {
  stable_ = raw_ = armed_ = pressed;
  holding_ = false;
  rawSinceMs_ = nowMs;
}

bool PresenceGate::update(bool pressed, uint32_t nowMs, bool measuring) {
  // armamento a tempo dopo il rilascio: scade solo fuori misura
  if (holding_ && !measuring && nowMs - releasedMs_ >= HOLD_MS) {
    holding_ = false;
    armed_ = false;
  }
  if (pressed != raw_) {
    raw_ = pressed;
    rawSinceMs_ = nowMs;
  }
  if (raw_ == stable_ || nowMs - rawSinceMs_ < DEBOUNCE_MS) return false;
  stable_ = raw_;
  if (stable_) {
    armed_ = true;
    holding_ = false;
  } else if (armed_ && !measuring) {
    holding_ = true; // il pistoncino si e' staccato: resta armato per HOLD_MS
    releasedMs_ = nowMs;
  }
  return true;
}

bool PresenceGate::consumeLaunch() {
  const bool valid = armed_;
  armed_ = false;
  holding_ = false;
  return valid;
}

} // namespace spinlite
