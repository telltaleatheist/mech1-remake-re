#include "upgrades/clock/clock_check.h"

#include <cstdint>
#include <cstdio>
#include <cstring>

#include "crt/msvc_rand.h"
#include <vector>

#include "mech3/app_mech.h"
#include "mech3/mech.h"
#include "mech3/mech_control.h"
#include "mech3/mech_parts.h"
#include "mech3/weapon.h"
#include "upgrades/clock/fixed_clock.h"

// sensors.h and app_sensors.h name zgame's Handle in mech3, which mech.h names otherwise.
namespace mech3 {
void* chain_object(uint32_t h);
namespace ai {
std::vector<uint32_t>& entity_list();
}  // namespace ai
}  // namespace mech3

namespace fclock {

namespace {
void put(std::string& out, float f) {
  uint32_t b;
  std::memcpy(&b, &f, 4);
  char s[12];
  std::snprintf(s, sizeof s, " %08x", b);
  out += s;
}
}  // namespace

std::string state_digest(float mission_clock) {
  std::string out;
  char line[96];
  std::snprintf(line, sizeof line, "steps %llu seed %08x clock", static_cast<unsigned long long>(state().steps),
                crt::rand_state());
  out += line;
  put(out, mission_clock);
  out += '\n';
  int k = 0;
  for (const uint32_t e : mech3::ai::entity_list()) {
    auto* m = static_cast<mech3::Mech*>(mech3::chain_object(e));
    if (!m || !mech3::entity_is_mech(m)) continue;
    std::snprintf(line, sizeof line, "mech %d:", k++);
    out += line;
    if (m->transform)
      for (int i = 0; i < 12; ++i) put(out, m->transform[i]);
    put(out, m->velocity.x), put(out, m->velocity.y), put(out, m->velocity.z);
    put(out, m->heat), put(out, m->jet_fuel), put(out, m->coolant);
    if (m->controls) put(out, m->controls->throttle), put(out, m->controls->throttle_target);
    if (m->torso) put(out, m->torso->yaw), put(out, m->torso->pitch);
    if (const float* l = m->controls ? m->controls->look_position() : nullptr) put(out, l[0]), put(out, l[1]);
    out += " parts";
    for (const mech3::MechPart* p : m->parts) put(out, p->armor), put(out, p->internal);
    out += " reload";
    if (const auto* w = static_cast<const mech3::WeaponManager*>(m->ammo))
      for (uint32_t i = 0; i < w->count && i < 16; ++i)
        if (w->weapons[i]) put(out, w->weapons[i]->reload);
    out += '\n';
  }
  uint64_t h = 1469598103934665603ull;
  for (const char c : out) h = (h ^ static_cast<uint8_t>(c)) * 1099511628211ull;
  std::snprintf(line, sizeof line, "hash %016llx\n", static_cast<unsigned long long>(h));
  return out + line;
}

}  // namespace fclock
