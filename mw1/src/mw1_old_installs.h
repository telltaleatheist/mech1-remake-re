#pragma once
// The Remake's earlier Setups for the old installs at the start (PM's mw3_old_installs.h; re-setup-kit
// docs/plan-old-installs.md): its own Setup's (mw1/tools/package/installer.iss) AppId and old default folder,
// {autopf}\MechWarrior 1 Remake, and mods/ the player's beside install/. Its key and family-root folder are
// game_folder_name()'s (kGameKey, kTitle), its table the repo's built-in one. Header only: the tests call it.
#include "frontend/sdl/mw3_old_installs.h"
#include "frontend/sdl/mw3_recipe.h"
#include "mw1_start.h"

namespace mw1 {

inline constexpr const char* kAppId = "{C33F5AC5-1EFA-4952-81EA-A76A9A48AF28}";  // installer.iss's Mw1AppId

inline sdlfe::OldInstallNames old_install_names() { return {kTitle, {kAppId}, {"mods"}}; }

// The Remake's names for PM's start, as mw1_main sets them first thing (the tests call this same one): its game
// folder (kGameKey, kTitle) and its earlier Setups.
inline void use_remake_old_install_names() {
  sdlfe::game_folder_name() = {kGameKey, kTitle};
  sdlfe::old_install_names() = old_install_names();
}

}  // namespace mw1
