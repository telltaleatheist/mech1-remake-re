// The Remake's old installs at the start (mw1_old_installs.h, set by mw1_main.cpp; PM's mw3_old_installs.h does the
// clearing inside mw3_game_main): its own Setup's folders, key mw1 and AppId, never Pirate's Moon's. Built into
// mw3pmsdltests (mw1/CMakeLists.txt), beside PM's own old-installs tests; Windows too (the PC run).
#include <cstdio>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <string>
#include <vector>

#if defined(_WIN32)
namespace {
int setenv(const char* name, const char* value, int) { return _putenv_s(name, value); }
int unsetenv(const char* name) { return _putenv_s(name, ""); }
}  // namespace
#endif

#include "../../tests/check.h"  // the engine's (the kit's tests have a check.h of their own)
#include "../src/mw1_old_installs.h"
#include "frontend/sdl/mw3_recipe.h"
#include "rekit/game_folder.h"
#include "rekit/hash.h"
#include "rekit/old_install.h"

namespace {
namespace fs = std::filesystem;

// An environment variable set for the test, put back after.
struct Env {
  std::string name, old;
  bool had = false;
  Env(const char* n, const char* v) : name(n) {
    if (const char* o = std::getenv(n)) had = true, old = o;
    v ? (void)setenv(n, v, 1) : (void)unsetenv(n);
  }
  ~Env() { had ? (void)setenv(name.c_str(), old.c_str(), 1) : (void)unsetenv(name.c_str()); }
};

// The Remake's names, as mw1_main.cpp sets them; PM's (the suite's) put back after.
struct AsTheRemake {
  sdlfe::GameFolderName folder = sdlfe::game_folder_name();
  sdlfe::OldInstallNames names = sdlfe::old_install_names();
  AsTheRemake() {
    sdlfe::game_folder_name() = {mw1::kGameKey, mw1::kTitle};
    sdlfe::old_install_names() = mw1::old_install_names();
  }
  ~AsTheRemake() { sdlfe::game_folder_name() = folder, sdlfe::old_install_names() = names; }
};

std::string text(const fs::path& p) {
  std::ifstream f(p, std::ios::binary);
  return std::string((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
}

}  // namespace

// Under a check (MW3_OLD_INSTALLS_ROOT stands in for the machine): an earlier Setup's folder of the Remake, the old
// default MechWarrior 1 Remake under each program folder or a family root, loses only what is ours; one with a file
// changed keeps it and mods/; a registered one, the launcher's (no unins000.*), this install's own and Pirate's Moon's
// Setup folder stay; what stayed is said once in the Remake's words, and the settle step's leftovers too.
TEST(mw1_old_installs_at_the_start) {
  const fs::path dir = fs::path(MW3_TEST_TMP) / "mw1_old_installs";
  std::error_code ec;
  fs::remove_all(dir, ec);
  auto put = [](const fs::path& p, const std::string& t) { fs::create_directories(p.parent_path()), std::ofstream(p, std::ios::binary) << t; };
  EXPECT(std::getenv("RE_KIT_TEST") != nullptr);
  const AsTheRemake remake;
  const fs::path root = dir / "machine", wd = dir / "user", own = dir / "own" / "MechWarrior 1 Remake";
  const Env stand_in("MW3_OLD_INSTALLS_ROOT", root.string().c_str());
  const sdlfe::OldInstallPlaces places = sdlfe::mw3_old_install_places();
  rekit::OldInstallGame game;
  std::string why;
  EXPECT(sdlfe::mw3_old_install_game(places, wd.string(), &game, &why));
  EXPECT(why.empty() && game.known_files.size() > 50 && game.key == "mw1" && game.user_folder == wd.string());
  EXPECT(game.app_ids == (std::vector<std::string>{"{C33F5AC5-1EFA-4952-81EA-A76A9A48AF28}"}) &&
         game.players == (std::vector<std::string>{"mods"}));
  const std::string r = "MechWarrior 1 Remake";
  EXPECT(game.folders == (std::vector<std::string>{(root / "pf64" / r).string(), (root / "pf32" / r).string(), (root / "userpf" / r).string(),
                                                    (root / "pf64" / "BattleTech" / r).string(), (root / "userpf" / "BattleTech" / r).string()}));
  auto setup_folder = [&](const fs::path& d, bool unins) {
    put(d / "mw1.exe", "program"), put(d / "data" / "a.txt", "alpha");
    put(d / "rebuild-files.sha256", rekit::sha256_path_hex(d / "mw1.exe") + "  mw1.exe\n" + rekit::sha256_path_hex(d / "data" / "a.txt") + "  data/a.txt\n");
    put(d / "rebuild-game-folder.txt", "game=mw1\n");
    if (unins) put(d / "unins000.dat", "dat"), put(d / "unins000.exe", "exe");
  };
  const fs::path whole = root / "pf64" / r, changed = root / "pf32" / r, registered = root / "userpf" / r,
                 launcher = root / "userpf" / "BattleTech" / r, pm = root / "pf64" / "Pirate's Moon Rebuild";
  setup_folder(whole, true), setup_folder(changed, true), setup_folder(registered, true), setup_folder(launcher, false);
  setup_folder(own, true), setup_folder(pm, true);
  put(changed / "data" / "a.txt", "alpha, edited"), put(changed / "mods" / "mine" / "x.txt", "mod");
  game.registered = [&] { return std::vector<fs::path>{registered}; };
  const sdlfe::OldInstallsStart first = sdlfe::mw3_clear_old_installs(game, own.string(), wd.string());
  for (const std::string& line : first.log) std::printf("  %s\n", line.c_str());
  EXPECT(!fs::exists(whole));
  EXPECT(text(changed / "data" / "a.txt") == "alpha, edited" && text(changed / "mods" / "mine" / "x.txt") == "mod" &&
         !fs::exists(changed / "mw1.exe") && !fs::exists(changed / "unins000.exe"));
  EXPECT(fs::exists(registered / "mw1.exe") && fs::exists(launcher / "mw1.exe") && fs::exists(own / "unins000.exe") &&
         fs::exists(pm / "mw1.exe") && fs::exists(pm / "unins000.exe"));
  EXPECT(first.note.find(changed.string()) != std::string::npos && first.note.find(whole.string()) == std::string::npos &&
         first.note.find("MechWarrior 1 Remake") != std::string::npos && first.note.find("Pirate's Moon") == std::string::npos);
  const sdlfe::OldInstallsStart second = sdlfe::mw3_clear_old_installs(game, own.string(), wd.string());
  for (const std::string& line : second.log) std::printf("  again: %s\n", line.c_str());
  EXPECT(second.note.empty() && fs::exists(registered / "mw1.exe"));
  // The settle step's leftovers in the corner, in the Remake's words.
  const std::string left = sdlfe::mw3_settle_note(wd.string(), {(dir / "old" / "install").string()});
  std::printf("  %s\n", left.c_str());
  EXPECT(left.find("Some of MechWarrior 1 Remake's earlier files in " + (dir / "old" / "install").string()) == 0);
  EXPECT(sdlfe::mw3_settle_note(wd.string(), {}).empty());
  fs::remove_all(dir, ec);
}

// The places check for a Windows run: the Remake's candidates from the real lookups, only read and never handed to
// clear_old_installs, each printed with what is in it. On the Mac and Linux the lookups name nothing.
TEST(mw1_old_installs_real_places_listed) {
  const AsTheRemake remake;
  sdlfe::OldInstallPlaces places;
  {
    const Env real("RE_KIT_TEST", nullptr);  // the real lookups: read here, nothing cleared
    places = sdlfe::mw3_old_install_places();
  }
  EXPECT(std::getenv("RE_KIT_TEST") != nullptr);
  rekit::OldInstallGame game;
  std::string why;
  EXPECT(sdlfe::mw3_old_install_game(places, MW3_TEST_TMP, &game, &why));
  std::error_code ec;
  for (const std::string& p : places.programs) std::printf("  program folder: %s\n", p.c_str());
  for (const std::string& r : places.roots) std::printf("  family root: %s\n", r.c_str());
  bool named = true;
  for (const std::string& f : game.folders) {
    const fs::path d(f);
    named = named && d.filename() == "MechWarrior 1 Remake";
    std::printf("  candidate: %s: %s%s%s%s\n", f.c_str(), fs::is_directory(d, ec) ? "there" : "none",
                fs::exists(d / "unins000.exe", ec) || fs::exists(d / "unins000.dat", ec) ? ", unins000" : "",
                fs::exists(d / "rebuild-files.sha256", ec) ? ", record" : "", fs::exists(d / rekit::kGameFolderMark, ec) ? ", mark" : "");
  }
  EXPECT(named && game.key == "mw1");
#if defined(_WIN32)
  EXPECT(places.programs.size() >= 2 && !places.roots.empty());
  EXPECT(game.folders.size() == places.programs.size() + places.roots.size());
#else
  EXPECT(places.programs.empty() && places.roots.empty() && game.folders.empty());
#endif
}
