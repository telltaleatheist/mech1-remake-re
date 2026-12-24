#include "mw1_recipe.h"

#include <cstdio>
#include <filesystem>

#include "mw1_game_files.h"
#include "mw1_source_files_1989.h"
#include "mw1_start.h"
#include "frontend/sdl/sdl_music.h"
#include "mech3/disc_music.h"
#include "mech3/game_setup.h"
#include "mech3/source_map.h"
#include "pm/pm_game.h"
#include "rekit/search.h"
#include "rekit/shared_original.h"
#include "rekit/sources.h"

namespace fs = std::filesystem;

namespace mw1 {
namespace {

// The Remake's id stands for the files it takes: a find is the kit's only when its game is the recipe's id.
rekit::SourceRules rules() {
  rekit::SourceRules r;
  rekit::Clue c;
  c.kind = rekit::Clue::kInstall, c.path = "btech.exe", c.limit = 1u << 20;
  c.judge = [](const std::vector<uint8_t>&) {  // any BTECH.EXE, as game_valid: the revision matters only to Elthial's port
    rekit::Identity id;
    id.game = kStatusId, id.rank = 1;
    return id;
  };
  r.clues.push_back(c);
  r.programs = {"btech.exe"};
  return r;
}

// The catalog's download (its "original", as MechWarrior 1 Rebuild's), looked for in Downloads, the Desktop and
// Documents on Windows and Linux (BT-103). Floppies, so no drive look; none on the Mac: the files are downloaded when
// none are found.
std::string find_download() {
  rekit::SearchHints h;
  h.known_files = {{"MechWarrior_1989.zip", 1031629}};
  h.scan_drives = false;
  h.mac_downloads = false;
  const rekit::SourceRules r = rules();
  return rekit::find_download(h, [&r](const std::string& place) {
    const rekit::Found f = rekit::find_source(place, r);
    return f.kind != rekit::Found::kNothing && f.game == kStatusId;
  });
}

std::string main_note(const std::string& dir) {
  return files::has_main(dir) ? std::string() : " It has no MW_MAIN.EXE: the Bar's drinks and news stay greyed.";
}

}  // namespace

std::vector<std::string> setup_ask(int argc, char** argv, bool* dropped) {
  std::vector<std::string> ask;
  *dropped = false;
  for (int i = 1; i < argc; ++i) {
    if (std::string(argv[i]) != "--setup" || i + 1 >= argc) continue;
    const std::string verb = argv[i + 1];
    const int with = verb == "--describe" || verb == "--search" || verb == "--copies" || verb == "--shared" ? 1
                     : verb == "--look" || verb == "--install" || verb == "--add" || verb == "--first-run" ? 2 : 0;
    // A verb this program doesn't know (a newer launcher's) is still the kit's to answer ("not a setup this game
    // answers"), never a start of the game (2026-11-28: --shared asked of 1.2.0 opened the game's box).
    if (with == 0) return verb.rfind("--", 0) == 0 ? std::vector<std::string>{verb} : std::vector<std::string>{};
    if (i + with >= argc) return {};
    for (int k = 1; k <= with; ++k) ask.push_back(argv[i + k]);
    if (i + with + 2 < argc && std::string(argv[i + with + 1]) == "--folder") *dropped = true;
    return ask;
  }
  return ask;
}

rekit::sdl::Game files_recipe(const std::string& write_dir, const std::string& program_dir) {
  rekit::sdl::Game g;
  g.id = kStatusId, g.title = "MechWarrior (1989)", g.folder_key = kStatusId, g.folder_name = "MechWarrior (1989)";
  g.program = "BTECH.EXE";
  g.rules = rules();
  g.pick_words = "its folder, BTECH.EXE, or a download";
  g.find_show = "a download (.zip) or the folder where MechWarrior (1989) is";
  // As the launcher's MECHWARRIOR 1 line: our own copy, beside this program, the usual DOS folders; else a download.
  g.search = [write_dir, program_dir] {
    const std::string found = files::search(program_dir, write_dir);
    return found.empty() ? find_download() : found;
  };
  // The original files from the signed catalog when none is found (2026-11-28): a first start fetches them by itself
  // (the kit's small window), the setup window only after a failure. Another family game's copy made from the same
  // source (MechWarrior 1 Rebuild's) is copied instead, each file checked against the list both games ship.
  g.original_catalogs = {"https://reverse-engineered.com/launcher/catalog.json",
                         "https://raw.githubusercontent.com/telltaleatheist/mw3-re/main/catalog/games.json",
                         "https://git.owenmorgan.com/telltaleatheist/mw3-re/raw/branch/main/catalog/games.json"};
  g.catalog_keys = {"4e2d26a76ab9f92876ca86aa915b9d61de1ed93b854610be07c70179136bfced"};
  g.original_key = "mw1";
  std::string why;
  if (!rekit::parse_source_files(kMw1989SourceFiles, &g.source_files, &why)) std::fprintf(stderr, "mw1: the 1989 file list: %s\n", why.c_str());
  // A folder a level or two above the game (find_source looks only in the folder picked).
  g.find = [](const std::string& path, rekit::Found* found) {
    std::error_code ec;
    if (!fs::is_directory(path, ec)) return false;
    const std::string dir = files::game_in(path, 2);
    if (dir.empty()) return false;
    found->kind = rekit::Found::kInstall, found->game = kStatusId, found->rank = 1, found->path = dir, found->on_disk = true;
    return true;
  };
  g.describe = [](const rekit::Found& k) {
    return k.on_disk ? "MechWarrior (1989)'s folder." + main_note(k.path) : std::string("A download of MechWarrior (1989).");
  };
  g.recognise = [](const std::string& path) {
    std::error_code ec;
    const std::string dir = fs::is_directory(path, ec) ? path : fs::path(path).parent_path().string();
    if (is_mw3_install(dir) || is_pm_install(dir))
      return std::string("This is ") + (is_pm_install(dir) ? "Pirate's Moon" : "MechWarrior 3") +
             ", one of the other games the Remake plays with. Pick MechWarrior (1989)'s own folder or download here.";
    return std::string();
  };
  // Copied (a folder) or unpacked (a download) into <write dir>/mw1/game, swapped in whole: the player's own may be
  // deleted afterwards. `out` is that folder: the Remake gives no other (served_ask).
  g.install = [write_dir](const rekit::Found& k, const std::string&, const std::string&, const rekit::sdl::ProgressFn& p) {
    rekit::sdl::InstallResult r;
    std::string why;
    std::string dir;
    if (k.on_disk) {
      dir = files::copy_in(k.path, write_dir, &why, [&](uint64_t done, uint64_t total, const std::string& file) {
        return p(rekit::sdl::Progress{"Copying MechWarrior (1989)", total ? static_cast<double>(done) / total : 0.0, file});
      }, &r.cancelled);
    } else if (k.steps.empty()) {
      p(rekit::sdl::Progress{"Unpacking MechWarrior (1989)", 0.0, fs::path(k.path).filename().string()});
      dir = files::unpack(k.path, write_dir, &why);
    } else {
      why = "MechWarrior (1989) is in an archive inside that one: unpack the outer one and pick what it holds.";
    }
    r.ok = !dir.empty(), r.install_dir = dir;
    r.summary = r.ok ? "MechWarrior (1989) is in " + dir + "." + main_note(dir) : r.cancelled ? "Stopped. Nothing was changed." : why;
    return r;
  };
  return g;
}

// Mech3.exe's games' files installed by the Remake's MechWarrior 3 code (mech3/game_setup.h): `source` a download, a
// disc or an image, read by map_source; the wrong game refused.
bool install_mech3(const std::string& source, const std::string& out, bool pirates_moon, const std::string& write_dir,
                   const rekit::sdl::ProgressFn& progress, std::string* why) {
  const mech3::source::Found f = mech3::source::map_source(source, [&progress](double fraction, const std::string& entry) {
    return progress({"Looking at the files", fraction * 0.05, entry});
  });
  if (f.cancelled) return *why = "cancelled", false;
  if (f.kind == mech3::source::Found::kNothing) return *why = f.summary.empty() ? "no game was found in " + source : f.summary, false;
  if ((f.game == mech3::source::Found::kPiratesMoon) != pirates_moon)
    return *why = pirates_moon ? "this is MechWarrior 3, not Pirate's Moon" : "this is Pirate's Moon, not MechWarrior 3", false;
  // Its music beside the install, as that game's own setup puts it (<its folder>/music); `out` is <folder>/install.part/install.
  const std::string music = (fs::path(out).parent_path().parent_path() / "music").string();
  mech3::setup::music_plays() = sdlfe::SdlMusicOutput::kinds();  // the same player as theirs
  const mech3::setup::Result r = mech3::setup::install_from_source(f, out, "", music, write_dir, [&progress](const mech3::setup::Progress& p) {
    return progress({p.stage, 0.05 + p.fraction * 0.95, p.message});
  });
  if (r.cancelled) return *why = "cancelled", false;
  if (!r.ok) return *why = r.summary, false;
  // Tracks left out, or a player's own that stayed: a need's install has no place on the screen for them.
  for (const std::string& w : r.warnings) std::fprintf(stderr, "mw1: %s: %s\n", pirates_moon ? "Pirate's Moon" : "MechWarrior 3", w.c_str());
  return true;
}

void add_needs(rekit::sdl::Game& g, const std::string& mw3, const std::string& pm, const std::string& write_dir,
               const std::string& launcher) {
  g.needed_by = kTitle;
  for (const bool is_pm : {false, true}) {
    rekit::sdl::Need n;
    n.key = is_pm ? "pm" : "mw3", n.title = is_pm ? "Pirate's Moon" : "MechWarrior 3";
    n.folder_name = n.user_folder_name = n.title, n.folder_key = n.key;
    // The compact originals (docs/compact.md, "compact 1") read since MechWarrior 3 1.7.0 and Pirate's Moon 1.3.0; this
    // tree carries that code (pm-v1.4.1's).
    n.version = is_pm ? "1.4.1" : "1.7.0";
    const std::string given = is_pm ? pm : mw3;
    n.find = [given, is_pm] {
      if (!given.empty()) return given;
      const Installs nearby = find_other_games();
      return is_pm ? nearby.pm : nearby.mw3;
    };
    n.accept = [is_pm](const std::string& dir, std::string* why) {
      if (is_pm ? is_pm_install(dir) : is_mw3_install(dir)) return true;
      return *why = pm::install_words(pm::install_kind(dir)), false;
    };
    n.install = [is_pm, write_dir](const std::string& source, const std::string& out, const rekit::sdl::ProgressFn& p, std::string* why) {
      return install_mech3(source, out, is_pm, write_dir, p, why);
    };
    g.needs.push_back(std::move(n));
  }
  if (!launcher.empty())
    g.open_launcher = [launcher] {
      const char* run[] = {launcher.c_str(), nullptr};
      SDL_Process* p = SDL_CreateProcess(run, false);
      if (p) SDL_DestroyProcess(p);  // detached: the launcher lives on
      return p != nullptr;
    };
}

}  // namespace mw1
