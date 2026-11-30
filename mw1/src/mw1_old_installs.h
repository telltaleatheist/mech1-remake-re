#pragma once
// The Remake's earlier Setups for the old installs at the start (PM's mw3_old_installs.h; re-setup-kit
// docs/plan-old-installs.md): its own Setup's (mw1/tools/package/installer.iss) AppId and old default folder,
// {autopf}\MechWarrior 1 Remake, and mods/ the player's beside install/. Its key and family-root folder are
// game_folder_name()'s (mw1::kGameKey, kTitle), its table the repo's built-in one. Header only: the tests read it.
#include "frontend/sdl/mw3_old_installs.h"
#include "mw1_start.h"

namespace mw1 {

inline constexpr const char* kAppId = "{C33F5AC5-1EFA-4952-81EA-A76A9A48AF28}";  // installer.iss's Mw1AppId

inline sdlfe::OldInstallNames old_install_names() { return {kTitle, {kAppId}, {"mods"}}; }

}  // namespace mw1
