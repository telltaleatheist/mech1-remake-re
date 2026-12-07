#pragma once
#include <string>

// Ours (BT-47), for the tests: the game's state as text, to compare runs drawn at different frame rates under the
// fixed clock (`mw3 --step-state N`, docs/fixed-clock.md).
namespace fclock {

// The steps run, the mission clock, the game's random seed, then each mech on zEntity's list: its node's matrix,
// velocity, heat, jet fuel, coolant, throttle, the torso's yaw and pitch, the pointer's place, every part's armour and structure and every weapon's reload, the
// floats as hex bits. The last line is an FNV-1a hash of the rest.
std::string state_digest(float mission_clock);  // the Core state's +0x14

}  // namespace fclock
