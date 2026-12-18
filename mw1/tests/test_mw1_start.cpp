// mw1's start (src/mw1_start.h): its own flags apart from the game's,
// mw1.cfg, which installs win, and the argv handed to PM's game main.
#include "check.h"
#include "own_home.h"
// A test's own user folders (the kit's own_home.h, BT-119): refused, nothing written, unless the kit's resolve inside.
#define OWN_HOME(var, path)                                                                                       \
  const rekit_test::UserFolders var(path);                                                                        \
  if (!var.ok()) {                                                                                                \
    std::printf("  FAILED %s:%d: %s: nothing written\n", __FILE__, __LINE__, var.why().c_str());                 \
    ++check::failures;                                                                                            \
    return;                                                                                                       \
  }
#include "mw1_game_files.h"
#include "mw1_release_files.h"
#include "mw1_start.h"
#include "rekit/hash.h"
#include "upgrades/update/games.h"

#include <algorithm>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <string>
#include <vector>

namespace fs = std::filesystem;

namespace {
mw1::Args parse(std::vector<std::string> v) {
  v.insert(v.begin(), "mw1");
  std::vector<char*> raw;
  for (std::string& s : v) raw.push_back(s.data());
  return mw1::parse(static_cast<int>(raw.size()), raw.data());
}
fs::path fresh(const char* name) {
  const fs::path d = fs::path(MW3_TEST_TMP) / name;
  fs::remove_all(d);
  fs::create_directories(d);
  return d;
}
}  // namespace

TEST(mw1_parse_takes_its_own_flags_and_passes_the_rest) {
  const mw1::Args a = parse({"--mw3-install", "/m3", "--install", "/pm", "--mw1-game", "/m1", "--hidden", "--write-dir", "/w"});
  EXPECT(a.given.mw3 == "/m3" && a.given.pm == "/pm" && a.given.mw1 == "/m1" && a.write_dir == "/w");
  // --install and --write-dir are the game's too, so they stay; mw1's own two go.
  EXPECT((a.rest == std::vector<std::string>{"--install", "/pm", "--hidden", "--write-dir", "/w"}));
}

TEST(mw1_game_args_add_the_write_dir_and_the_saved_pm_install) {
  mw1::Args a = parse({"--hidden"});
  a.write_dir = "/w";
  mw1::Installs use;
  use.pm = "/pm";
  EXPECT((mw1::game_args("mw1", a, use) == std::vector<std::string>{"mw1", "--write-dir", "/w", "--install", "/pm", "--hidden", "-nofmv"}));
  // Given on the command line (either form): not added again.
  a = parse({"--install", "/other", "--write-dir", "/w", "-nofmv"});
  EXPECT((mw1::game_args("mw1", a, use) == std::vector<std::string>{"mw1", "--install", "/other", "--write-dir", "/w", "-nofmv"}));
  a = parse({"/bare"});
  a.write_dir = "/w";
  EXPECT((mw1::game_args("mw1", a, use) == std::vector<std::string>{"mw1", "--write-dir", "/w", "/bare", "-nofmv"}));
}

TEST(mw1_cfg_round_trip_and_the_command_line_wins) {
  const fs::path d = fresh("mw1cfg");
  EXPECT(mw1::read_cfg(d.string()).pm.empty());  // no file: nothing
  mw1::Installs in;
  in.pm = "/a b/pm", in.mw3 = "/mw3", in.mw1 = "/dos";
  EXPECT(mw1::write_cfg(d.string(), in));
  const mw1::Installs back = mw1::read_cfg(d.string());
  EXPECT(back.pm == in.pm && back.mw3 == in.mw3 && back.mw1 == in.mw1);
  mw1::Installs given;
  given.mw3 = "/new";
  const mw1::Installs m = mw1::merge(given, back);
  EXPECT(m.mw3 == "/new" && m.pm == in.pm && m.mw1 == in.mw1);
  // send_counts= (the counts' switch): unset is on and not written; a player's 0 kept through every rewrite.
  EXPECT(back.send_counts == -1);
  std::ofstream(d / mw1::kCfg, std::ios::app) << "send_counts=0\n";
  EXPECT(mw1::read_cfg(d.string()).send_counts == 0);
  EXPECT(mw1::write_cfg(d.string(), mw1::merge(given, mw1::read_cfg(d.string()))) && mw1::read_cfg(d.string()).send_counts == 0);
}

TEST(mw1_install_checks) {
  const fs::path d = fresh("mw1dos");
  EXPECT(!mw1::is_mw1_install(d.string()));
  std::ofstream(d / "btech.exe") << "x";  // any case, as the launcher's check
  EXPECT(mw1::is_mw1_install(d.string()));
  EXPECT(!mw1::is_mw1_install(""));
  EXPECT(!mw1::is_mw3_install(d.string()));
  if (fs::exists(fs::path(MW1_MW3_GAME_DIR) / "zbd" / "reader.zbd")) EXPECT(mw1::is_mw3_install(MW1_MW3_GAME_DIR));
  if (fs::exists(fs::path(MW3PM_GAME_DIR) / "zbd" / "reader.zbd")) EXPECT(!mw1::is_mw3_install(MW3PM_GAME_DIR));
}

// FIXES 139: the write dir's old name moved to the new one (mw1::move_write_dir).
namespace {
void put(const fs::path& f, const std::string& text) {
  fs::create_directories(f.parent_path());
  std::ofstream(f, std::ios::binary) << text;
}
std::string got(const fs::path& f) {
  std::ifstream in(f, std::ios::binary);
  return std::string(std::istreambuf_iterator<char>(in), std::istreambuf_iterator<char>());
}
// A player's folder: settings, a save in a slot folder, mw1.cfg.
void player_folder(const fs::path& d, const std::string& tag) {
  put(d / "mw1.cfg", "install=/pm-" + tag + "\n");
  put(d / "saves" / "slot1" / "mw1save.txt", "company " + tag + "\n");
  put(d / "options.ini", std::string("x\0y", 3) + tag);
}
bool player_folder_is(const fs::path& d, const std::string& tag) {
  return got(d / "mw1.cfg") == "install=/pm-" + tag + "\n" && got(d / "saves" / "slot1" / "mw1save.txt") == "company " + tag + "\n" &&
         got(d / "options.ini") == std::string("x\0y", 3) + tag;
}
}  // namespace

TEST(mw1_write_dir_old_only_moves_whole) {
  for (const bool rename : {true, false}) {  // renamed in place, and the copy that is checked
    const fs::path root = fresh("mw1move_old");
    const fs::path from = root / mw1::kOldApp, to = root / mw1::kApp;
    player_folder(from, "old");
    fs::create_directories(to);  // as SDL_GetPrefPath leaves it: made, empty
    const mw1::WriteDirMove m = mw1::move_write_dir(from.string(), to.string(), rename);
    EXPECT(m.how == (rename ? mw1::Moved::kRenamed : mw1::Moved::kCopied) && m.why.empty());
    EXPECT(m.use == to.string() && player_folder_is(to, "old"));
    EXPECT(!fs::exists(from) && !fs::exists(to.string() + ".moving"));
    EXPECT(mw1::read_cfg(m.use).pm == "/pm-old");
  }
}

TEST(mw1_write_dir_both_keeps_both) {
  const fs::path root = fresh("mw1move_both");
  const fs::path from = root / mw1::kOldApp, to = root / mw1::kApp;
  player_folder(from, "old");
  player_folder(to, "new");
  const mw1::WriteDirMove m = mw1::move_write_dir(from.string(), to.string());
  EXPECT(m.how == mw1::Moved::kBothKept && m.use == to.string());
  EXPECT(player_folder_is(to, "new") && player_folder_is(from, "old"));  // nothing merged, nothing overwritten
}

TEST(mw1_write_dir_new_only_stays) {
  const fs::path root = fresh("mw1move_new");
  const fs::path from = root / mw1::kOldApp, to = root / mw1::kApp;
  player_folder(to, "new");
  const mw1::WriteDirMove m = mw1::move_write_dir(from.string(), to.string());
  EXPECT(m.how == mw1::Moved::kNothing && m.use == to.string() && player_folder_is(to, "new") && !fs::exists(from));
  EXPECT(mw1::move_write_dir("", to.string()).how == mw1::Moved::kNothing);
}

// The copy (no rename) with read-only files, and on POSIX read-only folders too: once the copy is checked and in
// place, the old tree's read-only bits are cleared and the old folder removed whole.
TEST(mw1_write_dir_copy_removes_a_read_only_old) {
  const fs::path root = fresh("mw1move_ro_copy");
  const fs::path from = root / mw1::kOldApp, to = root / mw1::kApp;
  player_folder(from, "old");
  const auto ro = fs::perms::owner_read | fs::perms::group_read | fs::perms::others_read;
  for (const char* f : {"mw1.cfg", "options.ini", "saves/slot1/mw1save.txt"}) fs::permissions(from / f, ro);
#ifndef _WIN32
  const auto ro_dir = fs::perms::owner_read | fs::perms::owner_exec;
  fs::permissions(from / "saves" / "slot1", ro_dir), fs::permissions(from / "saves", ro_dir), fs::permissions(from, ro_dir);
#endif
  fs::create_directories(to);
  const mw1::WriteDirMove m = mw1::move_write_dir(from.string(), to.string(), false);
  EXPECT(m.how == mw1::Moved::kCopied && m.why.empty() && m.use == to.string());
  EXPECT(!fs::exists(from) && player_folder_is(to, "old") && !fs::exists(to.string() + ".moving"));
}

#ifndef _WIN32
#include <unistd.h>
// A read-only old folder: its files reach the new one whole; the old one, which can't be emptied, is left.
TEST(mw1_write_dir_read_only_old) {
  if (geteuid() == 0) return;  // root reads and removes anything
  for (const bool rename : {true, false}) {
    const fs::path root = fresh("mw1move_ro");
    const fs::path from = root / mw1::kOldApp, to = root / mw1::kApp;
    player_folder(from, "old");
    const auto ro = fs::perms::owner_read | fs::perms::owner_exec;
    fs::permissions(from / "saves" / "slot1", ro), fs::permissions(from / "saves", ro), fs::permissions(from, ro);
    const mw1::WriteDirMove m = mw1::move_write_dir(from.string(), to.string(), rename);
    EXPECT(m.how == mw1::Moved::kRenamed || m.how == mw1::Moved::kCopied);
    EXPECT(m.use == to.string() && player_folder_is(to, "old"));
    if (fs::exists(from)) EXPECT(player_folder_is(from, "old") && !m.why.empty());  // left whole, and said
    put(to / "saves" / "slot1" / "mw1save.txt", "saved again\n");  // the new one is a write dir the game can write in
    EXPECT(got(to / "saves" / "slot1" / "mw1save.txt") == "saved again\n");
    for (const fs::path& d : {from, from / "saves", from / "saves" / "slot1", to, to / "saves", to / "saves" / "slot1"}) {
      std::error_code ec;
      fs::permissions(d, fs::perms::owner_all, ec);
    }
  }
}

// A move that fails (a save it can't read): the old folder is as it was and used, the half copy gone.
TEST(mw1_write_dir_failed_move_keeps_the_old) {
  if (geteuid() == 0) return;
  const fs::path root = fresh("mw1move_fail");
  const fs::path from = root / mw1::kOldApp, to = root / mw1::kApp;
  player_folder(from, "old");
  const fs::path locked = from / "saves" / "slot1" / "mw1save.txt";
  fs::permissions(locked, fs::perms::none);
  fs::create_directories(to);
  const mw1::WriteDirMove m = mw1::move_write_dir(from.string(), to.string(), false);
  fs::permissions(locked, fs::perms::owner_read | fs::perms::owner_write);
  EXPECT(m.how == mw1::Moved::kFailed && m.use == from.string() && !m.why.empty());
  EXPECT(m.why.rfind("the copy failed: ", 0) == 0);  // the copy's own error, not only the byte check's
  EXPECT(player_folder_is(from, "old") && !fs::exists(to.string() + ".moving"));
  EXPECT(fs::is_directory(to) && fs::is_empty(to));  // as SDL left it: the next start tries again
}
#endif

// FIXES 147: the user folder settled at the start (mw1::settle_user_folder), in each platform's form of the app data
// folder: Windows' AppData\Roaming, the Mac's Library/Application Support, Linux's .local/share.
namespace {
const char* const kAppDataForms[] = {"AppData/Roaming", "Library/Application Support", ".local/share"};
struct Family {
  fs::path usual, old_remake, critical;
};
Family family(const char* test, const char* form) {
  const fs::path base = fresh(test) / form;
  return {base / mw1::kOrg / mw1::kApp, base / mw1::kOldOrg / mw1::kApp, base / mw1::kOldOrg / mw1::kOldApp};
}
// The old place holds only the pointer, naming the folder in use.
bool pointer_only(const fs::path& old, const fs::path& to) {
  std::vector<std::string> names;
  for (const auto& e : fs::directory_iterator(old)) names.push_back(e.path().filename().string());
  return names == std::vector<std::string>{"data-folder.txt"} && got(old / "data-folder.txt") == to.string() + "\n";
}
}  // namespace

TEST(mw1_user_folder_fresh_starts_in_battletech) {
  for (const char* form : kAppDataForms) {
    const Family f = family("mw1family_fresh", form);
    fs::create_directories(f.usual);  // as SDL_GetPrefPath leaves it
    const mw1::UserFolder u = mw1::settle_user_folder(f.usual.string());
    EXPECT(u.use == f.usual.string() && u.said.empty());
    EXPECT(!fs::exists(f.old_remake.parent_path()));  // nothing made under MicroProse
  }
}

TEST(mw1_user_folder_old_critical_hit_moves_to_battletech) {
  for (const char* form : kAppDataForms) {
    const Family f = family("mw1family_crit", form);
    player_folder(f.critical, "crit");
    fs::create_directories(f.usual);
    const mw1::UserFolder u = mw1::settle_user_folder(f.usual.string());
    EXPECT(u.use == f.usual.string() && player_folder_is(f.usual, "crit") && u.said.size() == 2);
    EXPECT(!fs::exists(f.critical) && pointer_only(f.old_remake, f.usual));
    EXPECT(mw1::read_cfg(u.use).pm == "/pm-crit");
  }
}

TEST(mw1_user_folder_old_microprose_moves_to_battletech) {
  for (const char* form : kAppDataForms) {
    const Family f = family("mw1family_mp", form);
    player_folder(f.old_remake, "remake");
    fs::create_directories(f.usual);
    const mw1::UserFolder u = mw1::settle_user_folder(f.usual.string());
    EXPECT(u.use == f.usual.string() && player_folder_is(f.usual, "remake") && u.said.size() == 1);
    EXPECT(pointer_only(f.old_remake, f.usual));
    // The next start: already moved, nothing more to do.
    const mw1::UserFolder again = mw1::settle_user_folder(f.usual.string());
    EXPECT(again.use == f.usual.string() && again.said.empty() && player_folder_is(f.usual, "remake"));
    EXPECT(pointer_only(f.old_remake, f.usual));
  }
}

TEST(mw1_user_folder_both_old_folders_the_remake_s_moves) {
  for (const char* form : kAppDataForms) {
    const Family f = family("mw1family_both", form);
    player_folder(f.critical, "crit");
    player_folder(f.old_remake, "remake");
    fs::create_directories(f.usual);
    const mw1::UserFolder u = mw1::settle_user_folder(f.usual.string());
    // FIXES 139's rule: with files in both, the newer one is used and the Critical Hit folder left as it is.
    EXPECT(u.use == f.usual.string() && player_folder_is(f.usual, "remake"));
    EXPECT(player_folder_is(f.critical, "crit") && pointer_only(f.old_remake, f.usual));
  }
}

TEST(mw1_user_folder_already_moved_is_left_alone) {
  for (const char* form : kAppDataForms) {
    const Family f = family("mw1family_moved", form);
    player_folder(f.usual, "new");
    put(f.old_remake / "data-folder.txt", f.usual.string() + "\n");
    player_folder(f.critical, "crit");  // a stray older folder: never merged into one in use
    const mw1::UserFolder u = mw1::settle_user_folder(f.usual.string());
    EXPECT(u.use == f.usual.string() && u.said.empty() && player_folder_is(f.usual, "new"));
    EXPECT(pointer_only(f.old_remake, f.usual) && player_folder_is(f.critical, "crit"));
  }
}

TEST(mw1_user_folder_development_build_moves_nothing) {
  const Family f = family("mw1family_dev", kAppDataForms[2]);
  player_folder(f.old_remake, "remake");
  fs::create_directories(f.usual);
  const mw1::UserFolder u = mw1::settle_user_folder(f.usual.string(), false);
  EXPECT(u.use == f.old_remake.string() && u.said.empty() && player_folder_is(f.old_remake, "remake"));
  EXPECT(fs::is_empty(f.usual));
}

#ifndef _WIN32
// A read-only parent: BattleTech can't be made beside MicroProse. The old folder is used, whole, and the move is
// tried again at the next start. (POSIX only: a Windows folder has no read-only bit that stops a new folder in it.)
TEST(mw1_user_folder_read_only_parent_keeps_the_old) {
  if (geteuid() == 0) return;
  for (const char* form : kAppDataForms) {
    const Family f = family("mw1family_ro", form);
    player_folder(f.old_remake, "remake");
    const fs::path base = f.usual.parent_path().parent_path();
    fs::permissions(base, fs::perms::owner_read | fs::perms::owner_exec);
    const mw1::UserFolder u = mw1::settle_user_folder(f.usual.string());
    fs::permissions(base, fs::perms::owner_all);
    EXPECT(u.use == f.old_remake.string() && u.said.size() == 1 && player_folder_is(f.old_remake, "remake"));
    EXPECT(!fs::exists(f.old_remake / "data-folder.txt") && !fs::exists(f.usual));
    // Writable again: the next start moves it.
    const mw1::UserFolder later = mw1::settle_user_folder(f.usual.string());
    EXPECT(later.use == f.usual.string() && player_folder_is(f.usual, "remake") && pointer_only(f.old_remake, f.usual));
  }
}
#endif

// FIXES 145: a saved install inside a family folder that has moved, looked for where it is now.
namespace {
// The candidates as paths: their text is in the platform's own separators (Windows', whatever the saved path had).
std::vector<fs::path> places_for(const fs::path& saved) {
  std::vector<fs::path> out;
  for (const std::string& p : mw1::moved_install_places(saved.string())) out.emplace_back(p);
  return out;
}
std::vector<fs::path> normal(std::vector<fs::path> v) {
  for (fs::path& p : v) p = p.lexically_normal();
  return v;
}
}  // namespace

TEST(mw1_moved_install_places_battletech_then_the_pointer) {
  for (const char* form : kAppDataForms) {
    const fs::path base = fresh("mw1family_install") / form;
    const fs::path old_pm = base / mw1::kOldOrg / "Pirate's Moon", new_pm = base / mw1::kOrg / "Pirate's Moon";
    const fs::path elsewhere = fresh("mw1family_install_elsewhere") / "PM data";
    put(old_pm / "data-folder.txt", elsewhere.string() + "\r\n");
    const std::vector<fs::path> places = places_for(old_pm / "install");
    EXPECT((normal(places) == normal({new_pm / "install", elsewhere / "install"})));
    // The family folder itself, and a deeper path.
    EXPECT(normal(places_for(old_pm)).front() == new_pm.lexically_normal());
    EXPECT(normal(places_for(old_pm / "install" / "zbd")).front() == (new_pm / "install" / "zbd").lexically_normal());
    // No pointer: BattleTech's place only. Inside no MicroProse folder: none.
    fs::remove(old_pm / "data-folder.txt");
    EXPECT(normal(places_for(old_pm / "install")) == normal({new_pm / "install"}));
    EXPECT(mw1::moved_install_places((new_pm / "install").string()).empty());
    EXPECT(mw1::moved_install_places("").empty());
  }
}

// The launcher's record of where MW1 is (sdl_games.h's record_self): a player's start only.
TEST(mw1_records_its_program_for_a_players_start) {
  auto rest = [](std::vector<const char*> argv) {
    argv.insert(argv.begin(), "mw1");
    return mw1::parse(static_cast<int>(argv.size()), const_cast<char**>(argv.data())).rest;
  };
  EXPECT(mw1::records_program(rest({})));
  EXPECT(mw1::records_program(rest({"--windowed", "--write-dir", "/w"})));
  EXPECT(!mw1::records_program(rest({"--hidden"})));
  EXPECT(!mw1::records_program(rest({"--write-dir", "/w", "--status"})));
}

namespace {
// Every name under `root`, with a file's bytes, to see that nothing was made or changed.
std::vector<std::string> tree(const fs::path& root) {
  std::vector<std::string> out;
  if (fs::exists(root))
    for (const auto& e : fs::recursive_directory_iterator(root))
      out.push_back(e.path().lexically_relative(root).generic_string() + (e.is_regular_file() ? "=" + got(e.path()) : "/"));
  std::sort(out.begin(), out.end());
  return out;
}
}  // namespace

// `mw1 --status` (mw1::status): where mw1.cfg is read, by each platform's form of the app data folder, and that nothing
// is made, moved or written.
TEST(mw1_status_reads_the_folder_in_use_and_writes_nothing) {
  struct Case {
    const char* what;
    bool usual, old_remake, critical;
    const char* pm;  // the mw1.cfg read
  };
  const Case cases[] = {{"a fresh machine", false, false, false, ""},
                        {"BattleTech", true, true, true, "/pm-new"},
                        {"MicroProse", false, true, true, "/pm-remake"},
                        {"Critical Hit", false, false, true, "/pm-crit"}};
  for (const char* form : kAppDataForms)
    for (const Case& c : cases) {
      const Family f = family("mw1status", form);
      const fs::path root = f.usual.parent_path().parent_path().parent_path();
      if (c.usual) player_folder(f.usual, "new");
      if (c.old_remake) player_folder(f.old_remake, "remake");
      if (c.critical) player_folder(f.critical, "crit");
      const auto before = tree(root);
      const std::string folder = mw1::settle_user_folder(f.usual.string(), false).use;
      const rekit::Status s = mw1::status(folder, {}, "mw1-v1.1.0");
      if (mw1::read_cfg(folder).pm != c.pm) std::printf("%s: read %s\n", c.what, folder.c_str());
      EXPECT(mw1::read_cfg(folder).pm == c.pm);
      EXPECT(s.state == rekit::Status::kMissing && s.missing.size() == 1);  // no MechWarrior (1989)
      EXPECT(tree(root) == before);
    }
}

// What it says: the launcher's parse_status reads it, the id is neither MechWarrior 3's nor Pirate's Moon's (the
// launcher's identify), and a release's version is one of MW1's tags, a development build's none.
TEST(mw1_status_is_read_as_mw1_by_the_launcher) {
  rekit::Status s;
  std::string error;
  EXPECT(rekit::parse_status(rekit::status_json(mw1::status("", {}, "mw1-v1.1.0")), &s, &error) && error.empty());
  EXPECT(s.game == "mech1-remake" && s.game != "mech3" && s.game != "mech3-pm" && s.game != "mech1");
  EXPECT(s.version == "mw1-v1.1.0" && upgrades::update::game_tag(upgrades::update::Game::kMw1, s.version));
  EXPECT((s.needs == std::vector<std::string>{"mech3-pm", "mech3"}) && s.play == rekit::kPlayOptions && s.where.empty());
  EXPECT((s.missing == std::vector<std::string>{"MechWarrior (1989)"}));  // its own files only: the needs never
  rekit::Status dev;
  EXPECT(rekit::parse_status(rekit::status_json(mw1::status("", {}, "mw1-v1.1.0-3-gabc1234")), &dev));
  EXPECT(!upgrades::update::game_tag(upgrades::update::Game::kMw1, dev.version));
}

// ready (on MechWarrior (1989)'s files, where their folder) and missing, from mw1.cfg, from the command line over it,
// and from a folder that has moved; the other games' absence (needs) never in missing.
TEST(mw1_status_ready_and_missing) {
  const fs::path dos = fresh("mw1status_dos");
  put(dos / "BTECH.EXE", "x");
  const fs::path wd = fresh("mw1status_wd");
  mw1::Installs in;
  in.mw1 = dos.string();
  mw1::write_cfg(wd.string(), in);
  const auto before = tree(wd);
  rekit::Status s = mw1::status(wd.string(), {}, "mw1-v1.1.0");
  EXPECT(s.state == rekit::Status::kReady && s.where == dos.string() && s.user == wd.string() && s.missing.empty());
  EXPECT(tree(wd) == before);
  // The command line's, over mw1.cfg's.
  mw1::Installs given;
  given.mw1 = (wd / "none").string();
  EXPECT(mw1::status(wd.string(), given, "mw1-v1.1.0").state == rekit::Status::kMissing);
  // FIXES 145: a saved place that has moved is followed, and not saved.
  const fs::path base = fresh("mw1status_moved");
  put(base / mw1::kOrg / "DOS" / "BTECH.EXE", "x");
  in.mw1 = (base / mw1::kOldOrg / "DOS").string();
  mw1::write_cfg(wd.string(), in);
  s = mw1::status(wd.string(), {}, "mw1-v1.1.0");
  EXPECT(s.state == rekit::Status::kReady && fs::path(s.where).lexically_normal() == (base / mw1::kOrg / "DOS").lexically_normal());  // either separator (BT-148)
  EXPECT(mw1::read_cfg(wd.string()).mw1 == in.mw1);
  // All three, where this machine has the games.
  if (mw1::is_pm_install(MW3PM_GAME_DIR) && mw1::is_mw3_install(MW1_MW3_GAME_DIR)) {
    in.pm = MW3PM_GAME_DIR, in.mw3 = MW1_MW3_GAME_DIR, in.mw1 = dos.string();
    mw1::write_cfg(wd.string(), in);
    s = mw1::status(wd.string(), {}, "mw1-v1.1.0");
    EXPECT(s.state == rekit::Status::kReady && s.missing.empty() && s.where == dos.string());
  } else {
    std::printf("status: no game/pm or game/mw3: ready not tested\n");
  }
}

// The family folder (docs/upgrade-audit.md, 1 and 6): a 1.2.0 user folder, its copy of MechWarrior (1989) in mw1/game
// (ours: the marker) and named by mw1.cfg, a save planted; the Remake's L a package's folder. The copy moves into
// L/install, mw1.cfg follows, the save and the other settings stay where they were, and L carries the Remake's mark.
TEST(mw1_game_folder_takes_the_user_folders_copy) {
  const fs::path d = fresh("mw1_game_folder_settle"), l = d / "MechWarrior 1 Remake", wd = d / "user";
  auto put = [](const fs::path& p, const std::string& t) { fs::create_directories(p.parent_path()), std::ofstream(p, std::ios::binary) << t; };
  auto text = [](const fs::path& p) {
    std::ifstream f(p, std::ios::binary);
    return std::string((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
  };
  const fs::path old = wd / "mw1" / "game";
  put(old / "BTECH.EXE", "btech"), put(old / "mw3-launcher-unpacked.txt", "ours\n");
  put(wd / "mw1save1.txt", "the company"), put(wd / "mw3.cfg", "widemenus=1\n");
  mw1::Installs saved;
  saved.mw1 = old.string(), saved.pm = (d / "pm").string(), saved.save_slot = 2;
  EXPECT(mw1::write_cfg(wd.string(), saved));
  put(l / "mw1", "program");  // a package's folder: its program and the record of its files
  put(l / "rebuild-files.sha256", rekit::sha256_path_hex(l / "mw1") + "  mw1\n");
  const mw1::GameFolderSettle g = mw1::settle_game_folder(l.string(), wd.string(), "");
  for (const std::string& line : g.said) std::printf("  %s\n", line.c_str());
  EXPECT(text(l / "rebuild-game-folder.txt").find("game=mw1\n") != std::string::npos);
  EXPECT(text(l / "install" / "BTECH.EXE") == "btech" && !fs::exists(old) && !fs::exists(wd / "mw1"));
  const mw1::Installs now = mw1::read_cfg(wd.string());
  EXPECT(fs::equivalent(now.mw1, l / "install") && g.install == now.mw1 && now.pm == saved.pm && now.save_slot == 2);
  EXPECT(text(wd / "mw1save1.txt") == "the company" && text(wd / "mw3.cfg") == "widemenus=1\n");
  // From now the Remake's own copy is L/install (files::unpacked_dir), and back with no game folder.
  mw1::files::set_game_folder(l.string());
  EXPECT(fs::path(mw1::files::unpacked_dir(wd.string())) == l / "install");
  mw1::files::set_game_folder("");
  EXPECT(fs::path(mw1::files::unpacked_dir(wd.string())) == old);
  // A second start: nothing left to move, nothing changed.
  EXPECT(mw1::settle_game_folder(l.string(), wd.string(), "").install.empty() && text(l / "install" / "BTECH.EXE") == "btech");
}

// Never a folder into itself (review, 2026-11-29): L inside the old copy, its install/ empty (the kit would fill it,
// then remove the old copy with L in it), and the user folder inside L's install/: nothing moves, nothing goes.
TEST(mw1_game_folder_never_moves_a_folder_into_itself) {
  const fs::path d = fresh("mw1_game_folder_into_itself");
  auto put = [](const fs::path& p, const std::string& t) { fs::create_directories(p.parent_path()), std::ofstream(p, std::ios::binary) << t; };
  auto text = [](const fs::path& p) {
    std::ifstream f(p, std::ios::binary);
    return std::string((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
  };
  const auto plant = [&](const fs::path& wd, const fs::path& l) {
    const fs::path old = wd / "mw1" / "game";
    put(old / "BTECH.EXE", "btech"), put(old / "mw3-launcher-unpacked.txt", "ours\n");
    mw1::Installs saved;
    saved.mw1 = old.string();
    EXPECT(mw1::write_cfg(wd.string(), saved));
    put(l / "mw1", "program");
    put(l / "rebuild-files.sha256", rekit::sha256_path_hex(l / "mw1") + "  mw1\n");
    fs::create_directories(l / "install");
    const mw1::GameFolderSettle g = mw1::settle_game_folder(l.string(), wd.string(), "");
    for (const std::string& line : g.said) std::printf("  %s\n", line.c_str());
    EXPECT(g.install.empty() && text(old / "BTECH.EXE") == "btech" && text(l / "mw1") == "program");
  };
  const fs::path wd = d / "inside" / "user";
  plant(wd, wd / "mw1" / "game" / "BattleTech" / "MechWarrior 1 Remake");  // L inside the old copy
  const fs::path l = d / "outside" / "MechWarrior 1 Remake";
  plant(l / "install" / "user", l);  // the user folder inside L/install
}

// What is not ours to move stays and is read where it is: a copy without our marker (the player's own), a copy
// mw1.cfg does not name (the player chose another since), and any copy when L/install already holds files.
TEST(mw1_game_folder_leaves_what_is_not_ours) {
  const fs::path d = fresh("mw1_game_folder_leaves");
  auto put = [](const fs::path& p, const std::string& t) { fs::create_directories(p.parent_path()), std::ofstream(p, std::ios::binary) << t; };
  struct Case { const char* name; bool marker, named, l_full; } cases[] = {
      {"unmarked", false, true, false}, {"not named", true, false, false}, {"L full", true, true, true}};
  for (const Case& c : cases) {
    const fs::path base = d / c.name, l = base / "L", wd = base / "user", old = wd / "mw1" / "game";
    put(l / "mw1", "program"), put(old / "BTECH.EXE", "btech");
    if (c.marker) put(old / "mw3-launcher-unpacked.txt", "ours\n");
    if (c.l_full) put(l / "install" / "BTECH.EXE", "another");
    mw1::Installs saved;
    saved.mw1 = c.named ? old.string() : (base / "elsewhere").string();
    EXPECT(mw1::write_cfg(wd.string(), saved));
    const mw1::GameFolderSettle g = mw1::settle_game_folder(l.string(), wd.string(), "");
    std::printf("  %s: %s\n", c.name, g.said.empty() ? "" : g.said.back().c_str());
    EXPECT(g.install.empty() && fs::is_regular_file(old / "BTECH.EXE") && mw1::read_cfg(wd.string()).mw1 == saved.mw1);
    if (c.l_full) {
      std::ifstream f(l / "install" / "BTECH.EXE");
      std::string s;
      std::getline(f, s);
      EXPECT(s == "another");
    }
  }
}

// A need's files moved by that game's own start (Pirate's Moon from pm-v1.4.3: its user folder's install/ into its game
// folder, install= repointed): mw1.cfg's old path is followed to where that game's mw3.cfg says it is now, never got
// again (docs/upgrade-audit.md, 1).
TEST(mw1_follow_install_reads_a_games_own_cfg) {
  const fs::path d = fresh("mw1_follow_own_cfg"), user = d / "Pirate's Moon", l = d / "PM folder";
  fs::create_directories(user);
  fs::create_directories(l / "install");
  std::ofstream(l / "install" / "pm-here") << "x";
  std::ofstream(user / "mw3.cfg") << "widemenus=1\r\ninstall=" << (l / "install").string() << "\r\n";
  bool (*holds)(const std::string&) = [](const std::string& dir) { return fs::exists(fs::path(dir) / "pm-here"); };
  EXPECT(fs::path(mw1::follow_install((user / "install").string(), holds)) == l / "install");
  EXPECT(fs::path(mw1::follow_install((user / "install").string() + "/", holds)) == l / "install");
  // Its mw3.cfg naming a folder without the game, or no mw3.cfg: the path as it was.
  std::ofstream(user / "mw3.cfg", std::ios::trunc) << "install=" << (d / "gone").string() << "\n";
  EXPECT(mw1::follow_install((user / "install").string(), holds) == (user / "install").string());
  fs::remove(user / "mw3.cfg");
  EXPECT(mw1::follow_install((user / "install").string(), holds) == (user / "install").string());
}

// The names the update asks for are the names packaging makes (mw1_release_files.h; the catalog's rev 13).
TEST(mw1_update_files_are_what_packaging_makes) {
  const auto read = [](const char* rel) {
    std::ifstream f(fs::path(MW3_SOURCE_DIR) / rel, std::ios::binary);
    return std::string((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
  };
  const auto with = [](std::string s, const std::string& v) {
    const std::string k = "v{version}";
    const size_t at = s.find(k);
    return at == std::string::npos ? std::string() : s.replace(at, k.size(), v);
  };
  const mw1::ReleaseFiles& f = mw1::kReleaseFiles;
  EXPECT(std::string(f.setup) == "Mech1-Remake-Setup-v{version}.exe" && std::string(f.zip) == "Mech1-Remake-v{version}-win64.zip" &&
         std::string(f.mac) == "Mech1-Remake-v{version}-mac.dmg" && std::string(f.linux_appimage) == "Mech1-Remake-v{version}-x86_64.AppImage");
  const std::string mac = read("mw1/tools/package/make_app.sh"), linux_sh = read("mw1/tools/package/make_appimage.sh"),
                    cmd = read("mw1/tools/package/package.cmd"), iss = read("mw1/tools/package/installer.iss");
  EXPECT(mac.find("V=\"${VER#mw1-}\"") != std::string::npos && cmd.find("set V=%VER:mw1-=%") != std::string::npos);
  EXPECT(cmd.find("\"/DFileVersion=%V%\"") != std::string::npos);
  std::string zip = with(f.zip, "%V%");
  zip = zip.substr(0, zip.size() - 4);  // the folder's name; the zip adds .zip
  const std::string setup = with(f.setup, "{#FileVersion}");
  const struct { const char* what; const std::string& text; std::string made; } k[] = {
      {"make_app.sh", mac, "\"$OUT/" + with(f.mac, "$V") + "\" folder"},
      {"make_app.sh (old)", mac, "\"$OUT/MW1-Remake-$VER-mac.dmg\" flat"},
      {"make_appimage.sh", linux_sh, "build-mw1-linux/dist/" + with(f.linux_appimage, "${VER#mw1-}")},
      {"package.cmd", cmd, "set NAME=" + zip},
      {"installer.iss", iss, "OutputBaseFilename=" + setup.substr(0, setup.size() - 4)},
  };
  for (const auto& c : k) {
    const bool found = !c.made.empty() && c.text.find(c.made) != std::string::npos;
    std::printf("  %s: %s %s\n", c.what, c.made.c_str(), found ? "found" : "MISSING");
    EXPECT(found);
  }
}

#ifndef _WIN32  // setenv
// No folder from the system for settings and saves (2026-11-29; XDG_DATA_HOME set but empty, no HOME): the
// platform's default made and used, said; no write dir and the player's words, the folder named, only when that
// cannot be made or written either, so the start quits instead of playing with nothing saved. A --write-dir or the
// usual one: used.
TEST(mw1_start_without_a_system_folder_takes_the_default) {
  namespace fs = std::filesystem;
  const fs::path home = fs::path(MW3_TEST_TMP) / "mw1_no_system_folder";
  std::error_code ec;
  fs::remove_all(home, ec);
  fs::create_directories(home, ec);
  OWN_HOME(own, fs::path(MW3_TEST_TMP) / "mw1_no_system_folder_own");  // the rest; HOME is emptied below
  const char* had = std::getenv("HOME");
  const std::string old_home = had ? had : "";
  const char* had_xdg = std::getenv("XDG_DATA_HOME");
  const std::string old_xdg = had_xdg ? had_xdg : "";
  setenv("HOME", home.string().c_str(), 1);
  setenv("XDG_DATA_HOME", "", 1);
#if defined(__APPLE__)
  const fs::path fallback = home / "Library" / "Application Support" / "BattleTech" / mw1::kApp;
#else
  const fs::path fallback = home / ".local" / "share" / "BattleTech" / mw1::kApp;
#endif
  std::string words, said;
  int asked = 0;
  auto none = [&] { ++asked; return std::string(); };
  EXPECT(mw1::start_write_dir("", none, &words, &said) == fallback.string() && asked == 1 && words.empty());
  EXPECT(said.find("using " + fallback.string()) != std::string::npos && fs::is_directory(fallback, ec));
  fs::remove_all(home, ec);
  fs::create_directories(home, ec);
  fs::permissions(home, fs::perms::owner_read | fs::perms::owner_exec, ec);  // nothing can be made there
  EXPECT(mw1::start_write_dir("", none, &words, &said).empty() && said.empty());
  EXPECT(words.find(fallback.string() + " cannot be made or written") != std::string::npos && words[0] == 'T');
  fs::permissions(home, fs::perms::owner_all, ec);
  EXPECT(mw1::start_write_dir("", [] { return std::string("/usual"); }, &words, &said) == "/usual" && words.empty());
  EXPECT(mw1::start_write_dir("/given", none, &words, &said) == "/given" && words.empty() && asked == 2);
  if (had) setenv("HOME", old_home.c_str(), 1);
  else unsetenv("HOME");
  if (had_xdg) setenv("XDG_DATA_HOME", old_xdg.c_str(), 1);
  else unsetenv("XDG_DATA_HOME");
}
#endif

#if defined(__APPLE__)
// The search for MechWarrior 3 and Pirate's Moon at the start (find_other_games, 2026-11-30) reads /Applications/BattleTech
// and ~/Applications/BattleTech as they are: the stand-in's copy of MW3 is found and nothing is made or removed in
// either (a write probe there would change the folder's time).
TEST(mw1_find_other_games_reads_the_family_folders_without_writing) {
  const fs::path d = fresh("mw1_find_other_games");
  const fs::path apps = d / "apps", home = d / "home";
  const fs::path mw3 = apps / "BattleTech" / "MechWarrior 3" / "install";
  fs::create_directories(mw3 / "zbd");
  fs::create_directories(home / "Applications" / "BattleTech");
  OWN_HOME(own, home);
  {
    const uint32_t tail[3] = {7, 1, 0};  // MW3's archive end: "version (1), count" (pm::install_kind)
    std::ofstream f(mw3 / "zbd" / "reader.zbd", std::ios::binary);
    f << "zbd";
    f.write(reinterpret_cast<const char*>(tail), sizeof tail);
  }
  auto keep_env = [](const char* n) { const char* v = std::getenv(n); return std::make_pair(v != nullptr, std::string(v ? v : "")); };
  const auto had_home = keep_env("HOME"), had_apps = keep_env("REKIT_APPLICATIONS");
  setenv("HOME", home.string().c_str(), 1);
  setenv("REKIT_APPLICATIONS", apps.string().c_str(), 1);
  auto when = [](const fs::path& p) { std::error_code ec; return fs::last_write_time(p, ec); };
  const auto a0 = when(apps), b0 = when(apps / "BattleTech"), h0 = when(home / "Applications" / "BattleTech");
  const mw1::Installs got = mw1::find_other_games();
  std::printf("  found mw3 [%s], pm [%s]\n", got.mw3.c_str(), got.pm.c_str());
  EXPECT(got.mw3 == mw3.string() && got.pm.empty());
  EXPECT(when(apps) == a0 && when(apps / "BattleTech") == b0 && when(home / "Applications" / "BattleTech") == h0);
  EXPECT(!fs::exists(apps / "BattleTech" / ".rekit-write-probe") && !fs::exists(home / "Applications" / "BattleTech" / ".rekit-write-probe"));
  for (const auto& [name, was] : {std::make_pair("HOME", had_home), std::make_pair("REKIT_APPLICATIONS", had_apps)})
    if (was.first) setenv(name, was.second.c_str(), 1);
    else unsetenv(name);
  std::error_code ec;
  fs::remove_all(d, ec);
}
#endif

// Portable (rekit/portable.h, 2026-11-30): the saves and settings.reg come in once, copied from the usual folder (or
// the earlier MicroProse one while the usual holds nothing), mw1.cfg and mw3.cfg (paths) left out; a copy that can't
// be portable keeps the usual folder and says so once for that copy. Every folder is the test's own.
TEST(mw1_portable_start_copies_the_saves_in_once) {
  const fs::path top = fresh("mw1_portable");
  auto put = [](const fs::path& f, const std::string& text) {
    fs::create_directories(f.parent_path());
    std::ofstream(f, std::ios::binary) << text;
  };
  auto got = [](const fs::path& f) {
    std::ifstream in(f, std::ios::binary);
    return std::string(std::istreambuf_iterator<char>(in), {});
  };
  const fs::path usual = top / "BattleTech" / mw1::kApp, data = top / "prog" / rekit::kPortableData;
  put(usual / "mw1save1.txt", "slot1"), put(usual / "mw1save1.prev", "prev1"), put(usual / "pilots" / "Jose.mw3", "jose");
  put(usual / "settings.reg", "opts"), put(usual / "mw1.cfg", "install=" + (top / "pm").string() + "\n");
  put(usual / "mw3.cfg", "install=" + (top / "pm").string() + "\n");
  fs::create_directories(data);
  rekit::Portable p;
  p.marked = p.on = true, p.data = data.string();
  mw1::PortableStart r = mw1::portable_start(p, usual.string());
  EXPECT(r.dir == data.string());
  EXPECT(got(data / "mw1save1.txt") == "slot1" && got(data / "mw1save1.prev") == "prev1");
  EXPECT(got(data / "pilots" / "Jose.mw3") == "jose" && got(data / "settings.reg") == "opts");
  EXPECT(!fs::exists(data / "mw1.cfg") && !fs::exists(data / "mw3.cfg"));
  EXPECT(got(usual / "mw1save1.txt") == "slot1" && fs::exists(usual / "pilots" / "Jose.mw3"));  // copied, not moved
  EXPECT(r.note.find(usual.string()) != std::string::npos && fs::exists(data / rekit::kPortableCopied));
  std::printf("note: %s\n", r.note.c_str());
  // Once: a later start brings nothing again, nor says it.
  put(usual / "mw1save2.txt", "slot2");
  r = mw1::portable_start(p, usual.string());
  EXPECT(r.dir == data.string() && r.note.empty() && !fs::exists(data / "mw1save2.txt"));
  // The usual folder empty, the player's still in the earlier MicroProse one: read from there, nothing moved.
  const fs::path usual2 = top / "two" / "BattleTech" / mw1::kApp, old2 = top / "two" / "MicroProse" / mw1::kApp;
  const fs::path data2 = top / "prog2" / rekit::kPortableData;
  put(old2 / "mw1save3.txt", "slot3"), put(old2 / "mw1.cfg", "install=/x\n");
  fs::create_directories(data2);
  p.data = data2.string();
  r = mw1::portable_start(p, usual2.string());
  EXPECT(got(data2 / "mw1save3.txt") == "slot3" && fs::exists(old2 / "mw1save3.txt") && !fs::exists(usual2));
  // Marked but not portable (the folder can't be written): the usual folder, logged, in the corner once per copy.
  rekit::Portable no;
  no.marked = true, no.why = "the folder can't be written";
  r = mw1::portable_start(no, usual.string());
  EXPECT(r.dir.empty() && r.note.empty() && r.log.size() == 1);
  EXPECT(!mw1::portable_refused_note(no, usual.string(), "/copyA/").empty());
  EXPECT(mw1::portable_refused_note(no, usual.string(), "/copyA/").empty());
  EXPECT(!mw1::portable_refused_note(no, usual.string(), "/copyB/").empty());
  EXPECT(mw1::portable_refused_note(rekit::Portable{}, usual.string(), "/copyC/").empty());  // not marked: nothing
}
