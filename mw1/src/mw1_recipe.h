// Ours: the Remake's recipe for the setup kit (re-setup-kit's rekit/sdl/setup_screen.h), so mw1 answers a launcher's
// `--setup --describe | --search | --look | --install` for MechWarrior (1989)'s files itself (rekit/sdl/setup_serve.h;
// mw3-re's docs/launcher-split.md, a5). The finds and the copy are mw1_game_files' (mw1_game_files.h): the game's
// folder, any file in it, a folder a level or two above it, or a download; copied or unpacked into <write dir>/mw1/game.
#pragma once

#include <string>
#include <vector>

#include "rekit/sdl/setup_screen.h"

namespace mw1 {

// `write_dir`: the Remake's user folder (mw1.cfg's); `program_dir`: this program's, for the search beside it.
rekit::sdl::Game files_recipe(const std::string& write_dir, const std::string& program_dir);

// A launcher's ask after `--setup` in argv (its verb and the verb's argument), as mw3's start reads it; empty when
// there is none (no --setup, or the screen's). A `--folder <dir>` after it is dropped, `dropped` set: the Remake's copy
// of MechWarrior (1989) is always <write dir>/mw1/game (about 1 MB), and no game folder is claimed for it.
std::vector<std::string> setup_ask(int argc, char** argv, bool* dropped);

// MechWarrior 3's and Pirate's Moon's files as the kit's needs (DESIGN.md of re-setup-kit, Other games a game needs;
// 2026-11-28), in that order: found where `mw3`/`pm` say or where the family keeps them (find_other_games), read there;
// else downloaded from the catalog's mw3/pm originals and installed by this program's own MechWarrior 3 code into
// that game's family folder, so the rebuilt game reads them there later. `launcher`: a launcher beside this program
// for GET THEM FROM THE LAUNCHER ("": not offered).
void add_needs(rekit::sdl::Game& g, const std::string& mw3, const std::string& pm, const std::string& write_dir,
               const std::string& launcher);

}  // namespace mw1
