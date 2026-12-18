// mw1: the MW1 remake, MechWarrior 1 Remake (VISION.md, The code base). The third
// program over the shared engine, built on Pirate's Moon's game code the way
// mw3pm is: PM's game main (mw3_main.cpp) with its own write dir and the
// player's three installs. For now it starts into PM's frontend as it is.
//
//   mw1 [--install PM-DIR] [--mw3-install MW3-DIR] [--mw1-game MW1-DIR]
//       [--write-dir DIR] [anything mw3pm takes]
//
//   --install DIR      Pirate's Moon's folder (the game's own install)
//   --mw3-install DIR  MechWarrior 3's folder (its worlds c2 and c4b)
//   --mw1-game DIR     MechWarrior (1989)'s DOS folder (BTECH.EXE)
//   --new-company      a new company, over the saved one (mw1save.txt)
//   --mw1-worlds DIR   MW3's converted worlds (default: the write dir's worlds/)
//   --write-dir DIR    settings and saves (default: the user's app data,
//                      "MechWarrior 1 Remake", apart from MW3's and PM's;
//                      the old "MechWarrior 1 Critical Hit" moved to it, FIXES 139)
//
// Each folder given is checked and saved to mw1.cfg in the write dir, so the
// next start without them (the launcher's or a plain one) uses them again.
// MW3's worlds are converted into the write dir's worlds/ when they are due
// (mw1_worlds.h), with a progress window unless --hidden, then registered.
#include <SDL3/SDL.h>

#include <algorithm>
#include <atomic>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <mutex>
#include <string>
#include <thread>
#include <vector>
#if defined(__APPLE__)
#include <CoreFoundation/CoreFoundation.h>
#include <mach-o/dyld.h>
extern "C" CFStringRef NSHomeDirectory(void);  // Foundation's, its NSString a CFString
#elif defined(_WIN32)
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <shlobj.h>
#endif

#include "platform/hires_2d.h"
#include "platform/menu_pointer.h"
#include "platform/pause_hud.h"
#include "platform/mode_labels.h"
#include "platform/list_wheel.h"
#include "platform/pointer_hands_off.h"
#include "gamez/zutil/zutl_path.h"
#include "frontend/sdl/crash_report.h"
#include "frontend/sdl/mw3_recipe.h"
#include "frontend/sdl/sdl_games.h"
#include "frontend/sdl/sdl_platform.h"
#include "frontend/sdl/sdl_twod_host.h"
#include "gamez/ztwod/twod_host.h"
#include "mech3/app_hooks.h"
#include "platform/hires_lists.h"
#include "mw1_game.h"
#include "mw1_hud_labels.h"
#include "mw1_bounds.h"
#include "mw1_mission_maps.h"
#include "mw1_missions.h"
#include "mw1_old_installs.h"
#include "mw1_movie.h"
#include "mw1_pilots.h"
#include "mw1_game_files.h"
#include "mw1_recipe.h"
#include "mw1_release_files.h"
#include "rekit/sdl/setup_screen.h"
#include "mw1_save.h"
#include "mw1_music.h"
#include "mw1_start.h"
#include "mw1_worlds.h"
#include "rekit/sdl/setup_serve.h"
#include "rekit/family_root.h"
#include "rekit/family.h"
#include "rekit/disc_images.h"
#include "rekit/portable.h"
#include "rekit/sdl/update.h"
#include "pm/pm_game.h"

int mw3_game_main(int argc, char** argv);

namespace {

// SDL's folder for `org`/MechWarrior 1 Remake, made when missing, without a trailing separator; "" when it can't be.
std::string pref_path(const char* org) {
  std::string dir;
  if (char* p = SDL_GetPrefPath(org, mw1::kApp)) dir = p, SDL_free(p);
  while (dir.size() > 1 && (dir.back() == '/' || dir.back() == '\\')) dir.pop_back();
  return dir;
}

// The same folder for --status, only named: SDL_GetPrefPath makes the folder it names. Its places: Windows' roaming
// app data, the Mac's Application Support, Linux's XDG_DATA_HOME or ~/.local/share. "" when the system names none.
std::string usual_folder_unmade() {
  std::filesystem::path base;
#if defined(_WIN32)
  wchar_t wide[MAX_PATH];
  if (FAILED(SHGetFolderPathW(nullptr, CSIDL_APPDATA, nullptr, SHGFP_TYPE_CURRENT, wide))) return {};
  char utf8[MAX_PATH * 4];  // as SDL names it
  if (WideCharToMultiByte(CP_UTF8, 0, wide, -1, utf8, sizeof utf8, nullptr, nullptr) <= 0) return {};
  base = utf8;
#elif defined(__APPLE__)
  // Foundation's home, as NSSearchPathForDirectoriesInDomains (SDL's) reads it.
  char home[4096];
  if (!CFStringGetFileSystemRepresentation(NSHomeDirectory(), home, sizeof home)) return {};
  base = std::filesystem::path(home) / "Library" / "Application Support";
#else
  base = rekit::user_data_base();  // XDG_DATA_HOME or ~/.local/share, an empty HOME the account's (2026-11-29)
  if (base.empty()) return {};
#endif
  return (base / mw1::kOrg / mw1::kApp).string();
}

// The usual write dir, the family's BattleTech/MechWarrior 1 Remake, with the earlier folders moved to it
// (FIXES 139 and 147, mw1::settle_user_folder): in a package only, so a development build never moves its developer's
// own folders. SDL makes the new folder when asked for it, so an empty one counts as missing. When even that can't be
// made (a read-only app data folder), the earlier place, MicroProse's, as before 1.1.0.
std::string usual_write_dir() {
  const std::string dir = pref_path(mw1::kOrg);
  if (dir.empty()) {
    const std::string old = pref_path(mw1::kOldOrg);
    if (!old.empty())
      std::printf("mw1: the family folder %s/%s could not be made: the earlier folder is used\n", mw1::kOrg, mw1::kApp);
    return old;
  }
#if defined(MW3_PACKAGE_BUILD)
  const mw1::UserFolder u = mw1::settle_user_folder(dir);
#else
  const mw1::UserFolder u = mw1::settle_user_folder(dir, false);
#endif
  for (const std::string& line : u.said) std::printf("mw1: %s\n", line.c_str());
  return u.use;
}

}  // namespace

namespace {
// A run no player is at, from the arguments for PM's game main. mw3_main.cpp's program() turns pointer_hands_off on
// for --hidden, --frames N (N > 0), --campaign-chain and --action-chain; a --shot run is one too. Keep these in step
// with mw3_main's (its Args, read only there). The Mac's alone uses it (SDL_MAC_BACKGROUND_APP, below).
#if defined(__APPLE__)
bool no_player_at(const std::vector<std::string>& rest) {
  for (size_t i = 0; i < rest.size(); ++i) {
    const std::string& s = rest[i];
    if (s == "--hidden" || s == "--shot" || s == "--campaign-chain" || s == "--action-chain") return true;
    if (s == "--frames" && i + 1 < rest.size() && std::atoi(rest[i + 1].c_str()) > 0) return true;
  }
  return false;
}
#endif

// The conversion with a small window before PM's frontend: a bar, the step in its title (as mw3's first-run movie
// import shows its own). The run in a thread, the window on this one; no window when SDL's video doesn't start.
bool convert_in_window(const zipkit::Options& o, std::string* error) {
  std::mutex m;
  std::string step = "starting";
  std::atomic<float> part{0};
  std::atomic<bool> finished{false};
  bool ok = false;
  zipkit::Options run = o;
  const int worlds = static_cast<int>(o.worlds.size());
  int index = -1;
  std::string last;
  run.progress = [&](const std::string& world, const std::string& s, int done, int total) {
    if (o.progress) o.progress(world, s, done, total);
    if (world != last) last = world, ++index;
    std::lock_guard<std::mutex> lock(m);
    step = world + ": " + s;
    part = (static_cast<float>(index) + (total > 0 ? static_cast<float>(done) / static_cast<float>(total) : 0.0f)) /
           static_cast<float>(worlds > 0 ? worlds : 1);
  };
  std::thread worker([&] {
    ok = zipkit::mw3_to_pm(run, error);
    finished = true;
  });
  SDL_Window* win = nullptr;
  SDL_Renderer* ren = nullptr;
  const bool video = SDL_Init(SDL_INIT_VIDEO);
  if (video) SDL_CreateWindowAndRenderer("MechWarrior 1: converting MechWarrior 3's worlds", 480, 64, 0, &win, &ren);
  std::string shown;
  while (!finished) {
    SDL_Event ev;
    while (video && SDL_PollEvent(&ev)) {
    }
    if (win) {
      std::string now;
      {
        std::lock_guard<std::mutex> lock(m);
        now = step;
      }
      if (now != shown) shown = now, SDL_SetWindowTitle(win, ("MechWarrior 1: converting MechWarrior 3's worlds (" + now + ")").c_str());
    }
    if (ren) {
      SDL_SetRenderDrawColor(ren, 0, 0, 0, 255);
      SDL_RenderClear(ren);
      const SDL_FRect frame{16, 20, 448, 24};
      SDL_SetRenderDrawColor(ren, 0, 160, 0, 255);
      SDL_RenderRect(ren, &frame);
      const SDL_FRect bar{18, 22, 444.0f * part.load(), 20};
      SDL_RenderFillRect(ren, &bar);
      SDL_RenderPresent(ren);
    }
    SDL_Delay(30);
  }
  worker.join();
  if (ren) SDL_DestroyRenderer(ren);
  if (win) SDL_DestroyWindow(win);
  if (video) SDL_Quit();  // PM's game main starts SDL afresh
  return ok;
}
}  // namespace

// This program's own folder (FIXES.md item 105): a .app's Contents/MacOS, the AppImage's usr/bin, the Windows
// folder; where the launcher sits beside us. SDL's base path is that too but in a .app, where it is Resources (where
// mw1data goes, as the packages put the launcher's art: tools/macos/make_app.sh).
static std::filesystem::path own_dir() {
#if defined(__APPLE__)
  char buf[4096];
  uint32_t n = sizeof buf;
  if (_NSGetExecutablePath(buf, &n) == 0) return std::filesystem::weakly_canonical(std::filesystem::path(buf)).parent_path();
#endif
  const char* base = SDL_GetBasePath();
  return base ? std::filesystem::path(base) : std::filesystem::path(".");
}

// The program's version tag (mw3_main.cpp's, MW1's describe here: FIXES.md item 105).
extern "C" const char mw3_version_tag[];

int main(int argc, char** argv) {
  rekit::use_family(rekit::kBattleTechFamily);  // BT-86: the recipe's setup runs before mw3_game_main's (rekit/family.h)
  rekit::register_disc_images();                // BT-126 (rekit/disc_images.h)
  // FIXES 123: the log's first line, the crash report and the crash box name MW1 and MW1's version, not Pirate's
  // Moon's (mw3_game_main's, through sdlfe::program_name: unset, PM's own).
  const char* version = mw3_version_tag + std::strlen("MW3-PROGRAM-VERSION:");
  sdlfe::program_name() = {"mw1", mw1::kTitle, version};
  // The in-game setup menu's (mw3_main.cpp, menu_hooks): the Remake's issues, its own releases (the catalog's "mw1"),
  // and no CHANGE (PM's find screen; the Remake's three games' files are chosen in the launcher).
  sdlfe::program_name().report_url = "https://github.com/telltaleatheist/mech1-remake-re/issues";
  sdlfe::program_name().update_key = "mw1", sdlfe::program_name().update_repo = "mech1-remake-re";
  sdlfe::program_name().update_tag_prefix = "mw1-v";
#if defined(_WIN32)
  sdlfe::program_name().update_file = mw1::kReleaseFiles.zip;
  sdlfe::program_name().update_file_setup = mw1::kReleaseFiles.setup;
#elif defined(__APPLE__)
  sdlfe::program_name().update_file = mw1::kReleaseFiles.mac;
#else
  sdlfe::program_name().update_file = mw1::kReleaseFiles.linux_appimage;
#endif
  sdlfe::program_name().change_files = false;
  // FIXES 125's slots, and the one save before 1.0.2 (moved to slot 1 at the start: kept until then).
  sdlfe::program_name().keep = {mw1::kCfg, "mw1save1.txt", "mw1save1.prev", "mw1save2.txt", "mw1save2.prev",
                                "mw1save3.txt", "mw1save3.prev", "mw1save.txt", "mw1save.prev"};
  sdlfe::program_name().files_note = "To use other game files, change them in the BattleTech launcher.";
  sdlfe::program_name().upgrades_reachable = mw1::game_loop_menu_upgrades_reachable;
  sdlfe::program_name().upgrades_open = mw1::game_loop_menu_open_enhancements;  // MW1's SETTINGS, not PM's page
  sdlfe::program_name().reset_own = mw1::game_loop_menu_reset_own;
  sdlfe::program_name().settings = {mw1::kCfg};  // backed up before RESET SETTINGS, with PM's
  // The counts' switch: mw1.cfg's send_counts=0 (docs/in-game-menu.md, Counts), read when the start check asks.
  sdlfe::program_name().counts_on = [](const std::string& wd) { return mw1::read_cfg(wd).send_counts != 0; };
  sdlfe::program_name().badge = "badge_mw1.png";  // the medallion, beside setup-kit-settings.json in every package
  sdlfe::window_name() = mw1::kTitle;  // FIXES 139: the game window's title, over PM's
  // A crash's box (Mac, Linux): the crash's handler starts this program again as `mw1 --crash-box <text>`, which
  // shows the box and is all it does. Before MW1's start, which would have taken it for a game's start.
  if (sdlfe::crash_box_main(argc, argv)) return 0;
  // --version first, before a write dir, an install or a window (FIXES.md item 105): the tag's version, as the
  // launcher reads it from the file.
  for (int i = 1; i < argc; ++i)
    if (std::strcmp(argv[i], "--version") == 0) {
      std::printf("mw1 (%s) %s\n", mw1::kTitle, version);
      return 0;
    }
  mw1::Args a = mw1::parse(argc, argv);
  // The Remake's game folder L (kit DESIGN.md, Where a game lives): the Setup's folder, the package's, or the family
  // folder's MechWarrior 1 Remake; MechWarrior (1989)'s files go into L/install from 1.2.1 (files::unpacked_dir). None
  // (a development build, a folder holding other files): the user folder's mw1/game, as before. Found, never made here.
  // Portable (rekit/portable.h; Windows): set before any folder or family lookup, so the family record, old installs
  // and family_move follow it.
  {
    const char* base = SDL_GetBasePath();
    rekit::use_portable(rekit::portable_mode(base ? base : ""));
  }
  mw1::use_remake_old_install_names();  // game_folder_name() and the old installs at PM's start: the Remake's
  const rekit::GameLocation where = sdlfe::mw3_game_location();
  mw1::files::set_game_folder(where.folder);
  auto settle_folder = [&where](const std::string& write_dir, bool to_stderr) {
    if (where.folder.empty()) return;
    for (const std::string& line : mw1::settle_game_folder(where.folder, write_dir, "").said)
      std::fprintf(to_stderr ? stderr : stdout, "mw1: %s\n", line.c_str());
  };
  // --setup with a launcher's ask (the kit contract, rekit/sdl/setup_serve.h; 2026-11-26): MechWarrior (1989)'s files,
  // found and copied by the Remake's recipe (mw1_recipe.h), before anything else; never PM's (mw3_game_main's) setup.
  bool folder_dropped = false;
  if (const std::vector<std::string> ask = mw1::setup_ask(argc, argv, &folder_dropped); !ask.empty()) {
    const std::string usual = usual_folder_unmade();
    std::string folder = !a.write_dir.empty() ? a.write_dir : usual.empty() ? usual : mw1::settle_user_folder(usual, false).use;
    if (folder.empty()) {  // no user folder to copy into or save in: said, nothing done
      rekit::SetupMessage m;
      m.done = true, m.summary = "The data folder cannot be used.";
      std::printf("%s\n", rekit::setup_message_json(m).c_str());
      return rekit::kSetupFailed;
    }
    while (folder.size() > 1 && folder.back() == '/') folder.pop_back();
    if (folder_dropped) std::fprintf(stderr, "mw1: setup: --folder left out: MechWarrior (1989) goes into the user folder\n");
    // An ask that writes: the user folder's copy moved into L first, as a start would (settle_game_folder).
    if (ask[0] == "--install" || ask[0] == "--add" || ask[0] == "--first-run") settle_folder(folder, true);
    rekit::sdl::SetupOptions o;
    o.user_folder = folder, o.default_out = mw1::files::unpacked_dir(folder);
    mw1::Installs saved = mw1::read_cfg(folder);
    o.in_use = saved.mw1;
    if (const char* base = SDL_GetBasePath()) o.program_dir = base;
    o.log_prefix = "mw1: setup: ";
    o.log = [](const std::string& line) { std::fprintf(stderr, "mw1: setup: %s\n", line.c_str()); };
    const rekit::sdl::SetupResult r = rekit::sdl::serve_setup(mw1::files_recipe(folder, o.program_dir), o, ask);
    if (!r.install_dir.empty()) {  // the files in use from now: mw1.cfg's mw1_game=, as the start keeps them
      std::error_code ec;
      std::filesystem::create_directories(folder, ec);
      mw1::files::own_unpacked(r.install_dir, folder);  // another game's copy the kit made there: ours to replace later
      saved.mw1 = r.install_dir;
      if (mw1::write_cfg(folder, saved)) std::fprintf(stderr, "mw1: MechWarrior (1989) %s saved to %s\n", r.install_dir.c_str(), mw1::kCfg);
    }
    return r.exit;
  }
  // --status (the launcher contract): answered here, before anything is made, moved, opened or shown, as the launcher
  // asks an AppImage what it is. Nothing is written: the folder is found, not made (usual_folder_unmade).
  if (std::find(a.rest.begin(), a.rest.end(), "--status") != a.rest.end()) {
    const std::string usual = usual_folder_unmade();
    const std::string folder = !a.write_dir.empty() ? a.write_dir : rekit::portable().on ? rekit::portable().data
                               : usual.empty() ? usual : mw1::settle_user_folder(usual, false).use;
    rekit::Status st = mw1::status(folder, a.given, version);
    // What its served setup answers (the kit's served_setup): --shared too, as the recipe lists the 1989 source
    // files, so a launcher from 2.3.0 asks it (one that sees an older setup: 1 never does).
    st.setup = rekit::sdl::served_setup(mw1::files_recipe(folder, SDL_GetBasePath() ? SDL_GetBasePath() : ""));
    std::printf("%s\n", rekit::status_json(st).c_str());
    return std::fflush(stdout) == 0 ? 0 : 1;
  }
  // A Mac app dragged straight into Applications (every Remake before 1.2.1): moved into BattleTech/MechWarrior 1
  // Remake and started again from there (the kit's move_loose_mac_app_at_start), as Pirate's Moon's. Only a player's
  // plain start: the restart through `open` takes no arguments, and a run no player is at never moves anything.
  if (argc == 1 && !platform::pointer_hands_off() && rekit::sdl::move_loose_mac_app_at_start(mw1::kGameKey, mw1::kTitle, [](const std::string& line) {
        std::printf("mw1: %s\n", line.c_str());
      }))
    return 0;  // started again from its game folder
  std::string no_folder, fallback;
  mw1::PortableStart portable;
  if (a.write_dir.empty()) portable = mw1::portable_start(rekit::portable(), usual_folder_unmade());
  for (const std::string& line : portable.log) std::printf("mw1: %s\n", line.c_str());
  const bool usual = a.write_dir.empty() && portable.dir.empty();
  a.write_dir = mw1::start_write_dir(usual ? a.write_dir : !a.write_dir.empty() ? a.write_dir : portable.dir,
                                     usual_write_dir, &no_folder, &fallback);
  if (!fallback.empty()) std::printf("mw1: %s\n", fallback.c_str());
  if (usual) {  // portable.txt here but not used: said in the corner once for this copy
    const char* base = SDL_GetBasePath();
    portable.note = mw1::portable_refused_note(rekit::portable(), a.write_dir, base ? base : "");
  }
  sdlfe::program_name().start_note = portable.note;  // in the menu corner, with PM's
  if (a.write_dir.empty()) {
    std::printf("mw1: %s\n", no_folder.c_str());
    if (mw1::records_program(a.rest)) SDL_ShowSimpleMessageBox(SDL_MESSAGEBOX_ERROR, mw1::kTitle, no_folder.c_str(), nullptr);
    return 1;
  }
  {
    std::error_code ec;
    std::filesystem::create_directories(a.write_dir, ec);
  }
  settle_folder(a.write_dir, false);
  // Where this program is, for the launcher (its rebuild-program.txt in the user folder, after the folder has moved):
  // a copy installed without it is found and linked. A released build's only, never the launcher's own copy.
  if (mw1::records_program(a.rest)) sdlfe::games::record_self(a.write_dir, upgrades::update::Game::kMw1, version);
  const mw1::Installs saved = mw1::read_cfg(a.write_dir);
  mw1::Installs use = mw1::merge(a.given, saved);
  // FIXES 145: an install saved inside a family folder that has since moved (MicroProse to BattleTech, the launcher
  // 1.3.2's and ours) is looked for where that folder is now, and saved there when it holds the game.
  auto follow = [](std::string& dir, const char* game, bool (*holds)(const std::string&)) {
    const std::string place = mw1::follow_install(dir, holds);
    if (place != dir) std::printf("mw1: %s: %s is now %s\n", game, dir.c_str(), place.c_str());
    dir = place;
  };
  follow(use.pm, "Pirate's Moon", mw1::is_pm_install);
  follow(use.mw3, "MechWarrior 3", mw1::is_mw3_install);
  follow(use.mw1, "MechWarrior (1989)", mw1::is_mw1_install);
  // A folder that is not the game it is given for is said and not used (nor saved).
  if (!use.pm.empty() && pm::install_kind(use.pm) != pm::Install::kPm) {
    std::fprintf(stderr, "mw1: %s is %s: not used for Pirate's Moon\n", use.pm.c_str(), pm::install_words(pm::install_kind(use.pm)));
    use.pm.clear();
  }
  if (!use.mw3.empty() && !mw1::is_mw3_install(use.mw3)) {
    std::fprintf(stderr, "mw1: %s is %s: not used for MechWarrior 3\n", use.mw3.c_str(), pm::install_words(pm::install_kind(use.mw3)));
    use.mw3.clear();
  }
  if (!use.mw1.empty() && !mw1::is_mw1_install(use.mw1)) {
    std::fprintf(stderr, "mw1: %s has no BTECH.EXE: not used for MechWarrior (1989)\n", use.mw1.c_str());
    use.mw1.clear();
  }
  // MechWarrior 3 and Pirate's Moon not given nor saved, or not there any more (2026-11-28): looked for where the family
  // keeps them, read there (a saved path that no longer holds the game is not a reason to get it again).
  if (use.mw3.empty() || use.pm.empty()) {
    const mw1::Installs nearby = mw1::find_other_games();
    if (use.mw3.empty() && !nearby.mw3.empty()) use.mw3 = nearby.mw3, std::printf("mw1: MechWarrior 3 found at %s\n", nearby.mw3.c_str());
    if (use.pm.empty() && !nearby.pm.empty()) use.pm = nearby.pm, std::printf("mw1: Pirate's Moon found at %s\n", nearby.pm.c_str());
  }
  const bool changed = use.pm != saved.pm || use.mw3 != saved.mw3 || use.mw1 != saved.mw1;
  if (changed && !a.write_dir.empty() && mw1::write_cfg(a.write_dir, use))
    std::printf("mw1: installs saved to %s/%s\n", a.write_dir.c_str(), mw1::kCfg);
  // Development builds: the repo's test copies when nothing else names one (never saved). MW1_NO_DEV_GAMES (checks of
  // the start's own setup) leaves them out.
  const char* no_dev = std::getenv("MW1_NO_DEV_GAMES");
  const bool dev_games = !(no_dev && *no_dev);
  (void)dev_games;
#ifdef MW1_PM_GAME_DIR
  if (dev_games && use.pm.empty() && pm::install_kind(MW1_PM_GAME_DIR) == pm::Install::kPm) use.pm = MW1_PM_GAME_DIR;
#endif
#ifdef MW1_MW3_GAME_DIR
  if (dev_games && use.mw3.empty() && mw1::is_mw3_install(MW1_MW3_GAME_DIR)) use.mw3 = MW1_MW3_GAME_DIR;
#endif
#ifdef MW1_DOS_GAME_DIR
  if (dev_games && use.mw1.empty() && mw1::is_mw1_install(MW1_DOS_GAME_DIR)) use.mw1 = MW1_DOS_GAME_DIR;
#endif
  std::printf("mw1: MechWarrior 1 Remake, write dir %s\nmw1:   Pirate's Moon %s\nmw1:   MechWarrior 3 %s\nmw1:   MechWarrior (1989) %s\n",
              a.write_dir.c_str(), use.pm.empty() ? "(not found)" : use.pm.c_str(), use.mw3.empty() ? "(not found)" : use.mw3.c_str(),
              use.mw1.empty() ? "(not found)" : use.mw1.c_str());
#ifdef _WIN32
  const std::filesystem::path launcher = own_dir() / "mw3launcher.exe";
#else
  const std::filesystem::path launcher = own_dir() / "mw3launcher";  // a .app's MacOS, not SDL's Resources
#endif
  std::error_code launcher_ec;
  const bool have_launcher = !launcher.empty() && std::filesystem::exists(launcher, launcher_ec);
  // Any of the three missing on a start of its own (2026-11-28): the kit's setup gets them by itself. MechWarrior (1989)
  // from another family game's copy or the catalog, then MechWarrior 3 and Pirate's Moon (its needs): found where the
  // family keeps them and read there, else downloaded after one question into their own family folders. Its window
  // opens only when that fails or the player says NOT NOW. Under the launcher (RE_LAUNCHER) the launcher gets them,
  // once; a run no player is at (--hidden) asks nothing.
  const char* by_launcher = std::getenv("RE_LAUNCHER");
  bool set_up = false;
  if ((use.mw1.empty() || use.mw3.empty() || use.pm.empty()) && !(by_launcher && *by_launcher) && !a.write_dir.empty() &&
      std::find(a.rest.begin(), a.rest.end(), "--hidden") == a.rest.end()) {
    set_up = true;
    rekit::sdl::SetupOptions o;
    o.user_folder = a.write_dir, o.default_out = mw1::files::unpacked_dir(a.write_dir);
    if (const char* base = SDL_GetBasePath()) o.program_dir = base;
    o.play_button = true;
    if (!use.mw1.empty()) o.in_use = use.mw1, o.needs_only = true;  // only the other two games' files
    o.log = [](const std::string& line) { std::printf("mw1: setup: %s\n", line.c_str()), std::fflush(stdout); };
    rekit::sdl::Theme t;
    t.header = "MECHWARRIOR 1 REMAKE";
    if (!o.program_dir.empty()) t.badge = (std::filesystem::path(o.program_dir) / "badge_mw1.png").string();
    rekit::sdl::Game g = mw1::files_recipe(a.write_dir, o.program_dir);
    mw1::add_needs(g, use.mw3, use.pm, a.write_dir, have_launcher ? launcher.string() : std::string());
    const rekit::sdl::SetupResult r = rekit::sdl::run_setup(g, t, o);
    if (r.exit == rekit::kSetupReady && !r.install_dir.empty() && mw1::is_mw1_install(r.install_dir)) {
      mw1::files::own_unpacked(r.install_dir, a.write_dir);  // a copy the kit made there: the Remake's to replace later
      use.mw1 = r.install_dir;
      if (r.needs.size() == 2 && mw1::is_mw3_install(r.needs[0])) use.mw3 = r.needs[0];
      if (r.needs.size() == 2 && mw1::is_pm_install(r.needs[1])) use.pm = r.needs[1];
      if (mw1::write_cfg(a.write_dir, use))
        std::printf("mw1: installs saved to %s/%s (MechWarrior (1989) %s, MechWarrior 3 %s, Pirate's Moon %s)\n", a.write_dir.c_str(),
                    mw1::kCfg, use.mw1.c_str(), use.mw3.c_str(), use.pm.c_str());
    }
    if (r.to_launcher) return 0;  // GET THEM FROM THE LAUNCHER: it starts us with them
  }
  // Still without all three: the setup window was quit (it said what is missing), or a launcher started us without
  // them: say so and offer the launcher beside us, which finds them and starts us with them. Not for --hidden runs.
  if (set_up && (use.pm.empty() || use.mw3.empty() || use.mw1.empty())) return 0;
  if ((use.pm.empty() || use.mw3.empty() || use.mw1.empty()) &&
      std::find(a.rest.begin(), a.rest.end(), "--hidden") == a.rest.end()) {
    std::string missing;
    if (use.pm.empty()) missing += "\n  - Pirate's Moon";
    if (use.mw3.empty()) missing += "\n  - MechWarrior 3";
    if (use.mw1.empty()) missing += "\n  - MechWarrior (1989)";
    const std::string text = "MechWarrior 1 Remake needs the game files of:" + missing +
                             (have_launcher ? "\n\nThe BattleTech launcher gets them: open it and start MechWarrior 1 Remake there."
                                            : "\n\nThe BattleTech launcher gets them: start MechWarrior 1 Remake from it.");
    std::printf("mw1: missing installs:%s\n", missing.c_str());
    const SDL_MessageBoxButtonData buttons[] = {{SDL_MESSAGEBOX_BUTTON_RETURNKEY_DEFAULT, 1, have_launcher ? "Open the launcher" : "OK"},
                                                {SDL_MESSAGEBOX_BUTTON_ESCAPEKEY_DEFAULT, 0, "Quit"}};
    const SDL_MessageBoxData box{SDL_MESSAGEBOX_WARNING, nullptr, mw1::kTitle, text.c_str(),
                                 have_launcher ? 2 : 1, buttons, nullptr};
    int chose = 0;
    SDL_ShowMessageBox(&box, &chose);
    if (chose == 1 && have_launcher) {
      const std::string exe = launcher.string();
      const char* run[] = {exe.c_str(), nullptr};
      if (SDL_Process* p = SDL_CreateProcess(run, false)) SDL_DestroyProcess(p);  // detached: the launcher lives on
      else std::fprintf(stderr, "mw1: could not start %s: %s\n", exe.c_str(), SDL_GetError());
    }
    return 0;
  }
  mw1::set_mw1_game_dir(use.mw1);  // the Bar's pitches, from the player's MW_MAIN.EXE (mw1_pilots.h)
  // MW1's loop over PM's game: the hub at the main menu, the contract's mission, the settlement (mw1_game.h).
  // MW1_SEED (tests) fixes the company's and the contracts' rolls; MW1_REACH=<node> (a test override) makes every
  // contract reach that structure on c2's second Instant Action map.
  const char* seed = std::getenv("MW1_SEED");
  mw1::install_game_loop(seed ? static_cast<uint32_t>(std::strtoul(seed, nullptr, 10)) : 0, std::getenv("MW1_REACH"));
  // The company's saves in the write dir (mw1_save.h, FIXES 125: three slots; the one save before 1.0.2 becomes slot
  // 1), the slot in play mw1.cfg's. MW1's main menu first (mw1_menu.h); --new-company is NEW CAMPAIGN at once in the
  // slot in play (the intro, its old save kept as its .prev).
  if (!a.write_dir.empty()) {
    std::string said;
    if (mw1::migrate_slots(a.write_dir, &said)) std::printf("mw1: saves: %s\n", said.c_str());
    mw1::set_game_loop_slots(a.write_dir, use.save_slot >= 1 ? use.save_slot : 1, a.new_company);
  }
  mw1::set_game_loop_start(a.new_company ? mw1::Start::kNewCampaign : mw1::Start::kMenu);
  // FIXES.md item 100: MW1's menu theme (the CD's extra track, mw1data's music/), its settings from mw1.cfg; a run no
  // player hears (--nosound, --hidden) plays no music aloud.
  mw1::music::install(a.write_dir);
  // FIXES.md item 116: no disc music. The missions play MW1's combat tracks (mw1_music.h); neither the player's ripped
  // tracks nor Pirate's Moon's are read.
  // MW1's own data (the hub's layout), beside the program: mounted after what is (PM's install comes in the game main).
  if (const char* base = SDL_GetBasePath()) {
    const std::filesystem::path data = std::filesystem::path(base) / "mw1data";
    std::error_code ec;
    if (std::filesystem::is_directory(data, ec)) zutl::mount(data.string()), mw1::movie::set_data_folder(data.string());
    else std::printf("mw1: no mw1data beside the program (%s): the hub is PM's message boxes\n", data.string().c_str());
  }
  // MW1's map table (mw1_missions.h): the maps and structures the contracts choose from; none, the milestone's map.
  {
    std::string why;
    mw1::set_map_table(mw1::parse_maps(mw1::kMapsFile, &why));
    mw1::set_map_pools(mw1::parse_pools(mw1::kMapsFile, &why));  // item 46
    std::printf("mw1: %zu maps in %s%s%s\n", mw1::map_table().size(), mw1::kMapsFile, why.empty() ? "" : ": ", why.c_str());
  }
  // FIXES 138 (mw1_bounds.h): the mission areas MW1 gives the maps without their own, and the enemy places it moves.
  {
    std::string why;
    mw1::set_bounds(mw1::parse_bounds(mw1::kBoundsFile, &why));
    std::printf("mw1: %zu mission areas, %zu moved places in %s%s%s\n", mw1::bounds().bounds.size(), mw1::bounds().moves.size(),
                mw1::kBoundsFile, why.empty() ? "" : ": ", why.c_str());
  }
  // MW1_WORLD=<folder>ia<n> (a test override): every contract a battle on that world's Instant Action map, e.g.
  // mw3c2ia1. Without it the contracts choose their map and objective (mw1_missions.h, data/mw1maps.zrd).
  if (const char* w = std::getenv("MW1_WORLD")) {
    const std::string s = w;
    const size_t at = s.rfind("ia");
    if (at != std::string::npos && at > 0) mw1::set_game_loop_world(s.substr(0, at), std::atoi(s.c_str() + at + 2));
  }
  // MW3's worlds (mw1_worlds.h): converted into the write dir's worlds/ when due, then registered by name.
  const std::string worlds =
      !a.worlds.empty() ? a.worlds : a.write_dir.empty() ? std::string() : (std::filesystem::path(a.write_dir) / mw1::kWorldsFolder).string();
  const bool hidden = std::find(a.rest.begin(), a.rest.end(), "--hidden") != a.rest.end();
  // As mw3_main's start (the engine's, 2026-11-23): on the Mac a run no player is at stays a background process, never
  // taking the keyboard from the app in front when it starts or exits. Set here, before mw1's first SDL start (the
  // worlds' converting window), from the same arguments as PM's program() reads later (MW3_POINTER_HANDS_OFF=1 too).
  // As SDL_MAC_BACKGROUND_APP in the environment (tests/main.cpp's way), not SDL_SetHint: the converting window's
  // SDL_Quit drops the hints set, and SDL reads the variable at the game's own start after it too.
#if defined(__APPLE__)
  if (platform::pointer_hands_off() || no_player_at(a.rest)) setenv("SDL_MAC_BACKGROUND_APP", "1", 1);
#endif
  mw1::movie::set_hidden(hidden);  // FIXES.md item 54: no movie under --hidden (MW1_MOVIE=1 plays it anyway)
  const zipkit::Progress said = [](const std::string& world, const std::string& step, int done, int total) {
    std::printf("mw1:   %s: %s (%d of %d)\n", world.c_str(), step.c_str(), done + 1, total);
    std::fflush(stdout);
  };
  mw1::prepare_worlds(use.mw3, worlds, said, hidden ? mw1::Convert{} : mw1::Convert(convert_in_window),
                      [](const std::string& line) { std::printf("mw1: %s\n", line.c_str()), std::fflush(stdout); });
  for (const std::string& w : mw1::register_worlds(worlds)) std::printf("mw1: world %s from %s\n", w.c_str(), worlds.c_str());
  mw1::mission_maps::set_install(use.mw3);  // FIXES 140: MW3's mission maps, read from its install
  // The 2D's text and pictures at the window's resolution (FIXES.md item 12, research/hires-2d.md): MW1's alone.
  // MW1_HIRES=0 (a test override) keeps the canvas only, as PM's and MW3's programs draw.
  const char* hires = std::getenv("MW1_HIRES");
  platform::set_hires_2d(!(hires && std::strcmp(hires, "0") == 0));
  std::printf("mw1: high-resolution 2D %s\n", platform::hires_2d() ? "on" : "off (MW1_HIRES=0)");
  // FIXES.md item 82: the HUD pictures' numbers and letters drawn as text in PM's HUD face above canvas size.
  if (platform::hires_2d()) mw1::use_hud_label_font();
  // FIXES.md item 30 (the owner): the menus leave the mouse free fullscreen too (to a second screen), as MW3's do in a
  // window; a mission holds it.
  platform::set_menus_free_pointer(true);
  // FIXES.md item 83 (the lead): the pause's grab without the HUD's marker line (platform/pause_hud.h).
  platform::set_pause_hides_hud_marker(true);
  // FIXES.md item 83 (the lead): RESOLUTION's modes all "W x H", their own sizes (platform/mode_labels.h).
  platform::set_uniform_mode_labels(true);
  // FIXES 102 (the owner): the wheel scrolls the Mech Lab's lists as the arrows do (platform/list_wheel.h).
  platform::set_list_wheel(true);
  // FIXES.md item 88: the pause test's count of the grab's recorded texts (the SDL host's lists).
  mw1::recorded_lines() = [](const void* owner, const int32_t r[4], uint32_t colour) {
    auto* host = dynamic_cast<sdlfe::SdlTwodHost*>(&ztwod::host());
    if (!host) return -1;
    int32_t n = 0;
    if (const auto* cmds = host->hires_lists().of(owner))
      for (const platform::hires::Command& c : *cmds)
        n += c.kind == platform::hires::Kind::kText && c.colour == colour &&
             !platform::hires::intersect(c.rect, platform::hires::Rect{r[0], r[1], r[2], r[3]}).empty();
    return n;
  };
  // MW1's wide layouts (the _WIDE dialogs, the hub's columns) are placed for 854: on a narrower wide shape (16:10's
  // 768) they ran past the right edge (mech1-remake-re issue #1), so its menus stay 4:3 there. Before the game
  // starts: the menus' mode is chosen once, early.
  mech3::Engine::wide_menus_min_width() = 853;
  // The rest is PM's game main, on its own write dir and PM install.
  std::vector<std::string> args = mw1::game_args(argv[0], a, use);
  std::vector<char*> raw;
  for (std::string& s : args) raw.push_back(s.data());
  raw.push_back(nullptr);
  return mw3_game_main(static_cast<int>(args.size()), raw.data());
}
