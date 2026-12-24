// The Remake's MechWarrior (1989) files (mw1_game_files.h; until launcher split b5 the launcher's, mw3-re's
// tests/test_mw1_files.cpp, moved here with them):
// its folder or any file in it, a folder above it, a download unpacked into the write dir's mw1/game (never over a
// folder we did not make, nothing that climbs out), and the usual places searched.
#include <cstring>
#include <filesystem>
#include <fstream>
#include <string>
#include <vector>

#include "check.h"
#include "mw1_game_files.h"
#include "rekit/files.h"
#include "rekit/manifest.h"

#if MW3_HAVE_LIBARCHIVE
#if defined(_WIN32) && !defined(NOMINMAX)
#define NOMINMAX
#endif
#include <archive.h>
#include <archive_entry.h>
#endif

namespace fs = std::filesystem;
namespace mf = mw1::files;

namespace {

// One folder either way: on Windows the answers keep the separators they were built with (BT-148).
bool same(const std::string& a, const std::string& b) {
  return !a.empty() && fs::path(a).lexically_normal() == fs::path(b).lexically_normal();
}

std::string fresh(const char* name) {
  const std::string d = std::string(MW3_TEST_TMP) + "/mw1_game_files_" + name;
  std::error_code ec;
  fs::remove_all(d, ec);
  fs::create_directories(d, ec);
  return d;
}
void put(const fs::path& p, const std::string& bytes = "x") {
  std::error_code ec;
  fs::create_directories(p.parent_path(), ec);
  std::ofstream(p, std::ios::binary) << bytes;
}
std::string read(const fs::path& p) {
  std::ifstream f(p, std::ios::binary);
  return std::string((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
}

// The list the kit's install leaves of what it put in `dir`: a later one tells the player's own files by it (BT-200).
void listed(const std::string& dir) {
  std::string why;
  EXPECT(rekit::write_manifest(dir, {}, nullptr, &why));
}

#if MW3_HAVE_LIBARCHIVE
// `files` (path -> bytes, in order) as a zip at `path`.
void write_zip(const std::string& path, const std::vector<std::pair<std::string, std::string>>& files) {
  archive* a = archive_write_new();
  archive_write_set_format_zip(a);
  archive_write_open_filename(a, path.c_str());
  for (const auto& [name, data] : files) {
    archive_entry* e = archive_entry_new();
    archive_entry_set_pathname(e, name.c_str());
    archive_entry_set_size(e, static_cast<la_int64_t>(data.size()));
    archive_entry_set_filetype(e, AE_IFREG);
    archive_entry_set_perm(e, 0644);
    archive_write_header(a, e);
    archive_write_data(a, data.data(), data.size());
    archive_entry_free(e);
  }
  archive_write_close(a);
  archive_write_free(a);
}
#endif

}  // namespace

TEST(mw1_game_files_takes_the_folder_any_file_in_it_and_a_folder_above) {
  const std::string d = fresh("pick");
  put(fs::path(d) / "dos" / "MECHWAR" / "btech.exe");  // any case
  put(fs::path(d) / "dos" / "MECHWAR" / "MW_MAIN.EXE");
  put(fs::path(d) / "dos" / "other" / "readme.txt");
  const std::string game = (fs::path(d) / "dos" / "MECHWAR").string();
  std::string why;
  EXPECT(mf::game_valid(game) && mf::has_main(game));
  EXPECT(same(mf::game_of_pick(game, d + "/wd", &why), game));                                // its folder
  EXPECT(same(mf::game_of_pick(game + "/MW_MAIN.EXE", d + "/wd", &why), game));               // any file in it
  EXPECT(same(mf::game_of_pick(d + "/dos", d + "/wd", &why), game));                          // a folder above
  EXPECT(same(mf::game_of_pick(d, d + "/wd", &why), game));                                   // two above
  EXPECT(mf::game_of_pick(d + "/dos/other/readme.txt", d + "/wd", &why) == "");           // beside it: not it
  EXPECT(why.find("no BTECH.EXE") != std::string::npos);
  put(fs::path(d) / "lone" / "BTECH.EXE");  // MW_MAIN.EXE missing: still the game, said elsewhere
  EXPECT(mf::game_valid(d + "/lone") && !mf::has_main(d + "/lone"));
  EXPECT(mf::game_in(d, 0) == "" && same(mf::game_in(d + "/dos", 1), game));
}


TEST(mw1_game_files_searches_the_usual_places_without_a_pick) {
  const std::string d = fresh("search");
  const std::string prog = d + "/app", wd = d + "/wd";
  std::error_code ec;
  fs::create_directories(prog, ec);
  EXPECT(mf::search(prog, wd).empty() || mf::search(prog, wd).find(d) != 0);  // none of ours yet
  put(fs::path(prog) / "MechWarrior" / "MW" / "BTECH.EXE");                       // beside the program, a level down
  EXPECT(mf::search(prog, wd) == (fs::path(prog) / "MechWarrior" / "MW").string());
  put(fs::path(mf::unpacked_dir(wd)) / "BTECH.EXE");  // our unpacked copy comes first
  EXPECT(mf::search(prog, wd) == mf::unpacked_dir(wd));
  const std::vector<std::string> places = mf::search_places(prog, wd);
  for (const std::string& p : places)  // named folders only: never a home folder as a whole
    EXPECT(fs::path(p).filename() != "Documents" && fs::path(p).filename() != "Downloads" && p != std::string(getenv("HOME") ? getenv("HOME") : "-"));
}

#if MW3_HAVE_LIBARCHIVE
TEST(mw1_game_files_unpacks_a_download_into_the_write_dir) {
  const std::string d = fresh("unpack");
  const std::string wd = d + "/wd", zip = d + "/MechWarrior (1989).zip";
  write_zip(zip, {{"MechWarrior (1989)/readme.txt", "notes"},
                  {"MechWarrior (1989)/MW/BTECH.EXE", "btech"},
                  {"MechWarrior (1989)/MW/MW_MAIN.EXE", "main"},
                  {"MechWarrior (1989)/MW/NEV_UNIV.EXE", "tool"},
                  {"MechWarrior (1989)/MW/DATA/MAP.DAT", "map"},
                  {"MechWarrior (1989)/MW/../../escape.txt", "no"},
                  {"MechWarrior (1989)/extra/BTECH.EXE", "deeper copy, not taken"}});
  std::string why;
  const std::string game = mf::game_of_pick(zip, wd, &why);
  std::printf("mw1 unpack: \"%s\" %s\n", game.c_str(), why.c_str());
  EXPECT(game == mf::unpacked_dir(wd));
  EXPECT(read(fs::path(game) / "BTECH.EXE") == "btech" && read(fs::path(game) / "MW_MAIN.EXE") == "main");
  EXPECT(read(fs::path(game) / "DATA" / "MAP.DAT") == "map");
  EXPECT(!fs::exists(fs::path(game) / "NEV_UNIV.EXE"));                     // the download's tool, not the game's
  EXPECT(!fs::exists(fs::path(game) / "readme.txt"));                       // only the game's folder
  EXPECT(!fs::exists(fs::path(d) / "escape.txt") && !fs::exists(fs::path(wd) / "escape.txt") &&
         !fs::exists(fs::path(wd) / "mw1" / "escape.txt"));                 // nothing climbs out
  EXPECT(!fs::exists(game + ".new"));

  // Another download replaces our own copy.
  const std::string zip2 = d + "/flat.zip";
  write_zip(zip2, {{"btech.exe", "second"}});
  listed(game);
  EXPECT(mf::unpack(zip2, wd, &why) == game && read(fs::path(game) / "btech.exe") == "second");
  EXPECT(!fs::exists(fs::path(game) / "MW_MAIN.EXE"));

  // A download without the game: nothing changed, said.
  const std::string zip3 = d + "/wrong.zip";
  write_zip(zip3, {{"MW3/Mech3.exe", "mw3"}});
  why.clear();
  EXPECT(mf::unpack(zip3, wd, &why).empty() && why.find("no BTECH.EXE") != std::string::npos);
  EXPECT(read(fs::path(game) / "btech.exe") == "second");

  // A folder there that we did not make is never replaced.
  const std::string wd2 = d + "/wd2";
  put(fs::path(mf::unpacked_dir(wd2)) / "mine.txt", "the player's");
  why.clear();
  EXPECT(mf::unpack(zip2, wd2, &why).empty() && why.find("not one the launcher made") != std::string::npos);
  EXPECT(read(fs::path(mf::unpacked_dir(wd2)) / "mine.txt") == "the player's");
}

// The break check's half: a damaged download is refused, nothing left behind.
TEST(mw1_game_files_refuses_a_damaged_download) {
  const std::string d = fresh("damaged");
  const std::string zip = d + "/cut.zip", wd = d + "/wd";
  write_zip(zip, {{"MW/BTECH.EXE", std::string(200000, 'b')}});
  std::string bytes = read(zip);
  bytes.resize(bytes.size() / 2);
  std::ofstream(zip, std::ios::binary | std::ios::trunc) << bytes;
  std::string why;
  EXPECT(mf::unpack(zip, wd, &why).empty() && !why.empty());
  EXPECT(!fs::exists(mf::unpacked_dir(wd)) && !fs::exists(mf::unpacked_dir(wd) + ".new"));
}
#endif
// An all-users Setup's L (2026-11-29): L/install there, made with its own rights, in an {app} no player may write. A
// picked folder and a download are put together inside it and put in place there (rekit/files.h, A folder filled in
// place): the folder kept (its mode here, the ACL on Windows), nothing made beside it, again over our own copy.
TEST(mw1_game_files_fill_a_setups_install_folder_in_place) {
  const std::string d = fresh("setup_fill"), wd = d + "/wd", game = d + "/dos/MECHWAR";
  const fs::path app = fs::path(d) / "app", install = app / "install";
  put(fs::path(game) / "BTECH.EXE", "first");
  put(fs::path(game) / "MW_MAIN.EXE", "main");
  fs::create_directories(install);
  const fs::perms own = fs::perms::owner_all | fs::perms::group_read | fs::perms::group_exec;
  fs::permissions(install, own);
  mf::set_game_folder(app.string());
  auto locked = [&](bool on) {
#if !defined(_WIN32)
    fs::permissions(app, on ? fs::perms::owner_read | fs::perms::owner_exec : fs::perms::owner_all);
#else
    (void)on;
#endif
  };
  auto alone = [&] {
    std::vector<std::string> names;
    for (const auto& e : fs::directory_iterator(app)) names.push_back(e.path().filename().string());
    return names == std::vector<std::string>{"install"};
  };
  std::string why;
  locked(true);
  const std::string out = mf::copy_in(game, wd, &why);
  locked(false);
  EXPECT(out == install.string() && why.empty() && read(install / "BTECH.EXE") == "first" && alone());
  const std::string other = d + "/other/MW";
  put(fs::path(other) / "BTECH.EXE", "second");
  locked(true);
  listed(out);
  EXPECT(mf::copy_in(other, wd, &why) == out);
  locked(false);
  EXPECT(read(install / "BTECH.EXE") == "second" && !fs::exists(install / "MW_MAIN.EXE") && alone());
#if MW3_HAVE_LIBARCHIVE
  const std::string zip = d + "/mw.zip";
  write_zip(zip, {{"MW/BTECH.EXE", "third"}});
  locked(true);
  listed(out);
  EXPECT(mf::unpack(zip, wd, &why) == out);
  locked(false);
  EXPECT(read(install / "BTECH.EXE") == "third" && alone());
#endif
  for (const char* k : {rekit::kFillStage, rekit::kFillOld, rekit::kFillMark}) EXPECT(!fs::exists(install / k));
#if !defined(_WIN32)
  EXPECT((fs::status(install).permissions() & fs::perms::all) == own);
#endif
  mf::set_game_folder("");
}

// What a stopped unpack or copy of a Remake before 1.2.2 left beside its install (install.unpacking, install.copying):
// removed when it holds the mark those runs wrote first, or is empty; a folder without it, or a link, is left and
// said. A copy in clears them first (FIXES 155).
TEST(mw1_game_files_clear_a_stopped_older_copy_beside_the_install) {
  const std::string d = fresh("old_stages"), wd = d + "/wd", game = d + "/dos/MECHWAR";
  const fs::path app = fs::path(d) / "app", install = app / "install";
  put(fs::path(game) / "BTECH.EXE", "exe");
  put(app / "install.unpacking" / "mw3-launcher-unpacked.txt", "Unpacked by the MechWarrior 3 Rebuild's launcher");
  put(app / "install.unpacking" / "BTECH.EXE", "half");
  put(app / "install.copying" / "notes.txt", "a player's");
  std::vector<std::string> said = mf::clear_old_stages(install.string());
  EXPECT(!fs::exists(app / "install.unpacking") && fs::exists(app / "install.copying" / "notes.txt") && said.size() == 2);
  EXPECT(said.size() == 2 && said[0].find("removed") != std::string::npos && said[1].find(": left") != std::string::npos);
  fs::remove_all(app / "install.copying");
  fs::create_directories(app / "install.copying");
  EXPECT(mf::clear_old_stages(install.string()).size() == 1 && !fs::exists(app / "install.copying"));  // empty: removed
#if !defined(_WIN32)
  const fs::path elsewhere = fs::path(d) / "elsewhere";
  put(elsewhere / "mw3-launcher-unpacked.txt", "x");
  fs::create_directory_symlink(elsewhere, app / "install.unpacking");
  EXPECT(mf::clear_old_stages(install.string()).size() == 1 && fs::exists(elsewhere / "mw3-launcher-unpacked.txt") &&
         fs::is_symlink(fs::symlink_status(app / "install.unpacking")));
  fs::remove(app / "install.unpacking");
#endif
  put(app / "install.copying" / "mw3-launcher-unpacked.txt", "Copied by the launcher");
  mf::set_game_folder(app.string());
  std::string why;
  EXPECT(mf::copy_in(game, wd, &why) == install.string() && why.empty() && !fs::exists(app / "install.copying"));
  mf::set_game_folder("");
}


// A picked or offered folder copied into the write dir's mw1/game (the kit's copy_folder, then swapped in), so the
// player's own may be deleted afterwards: the copy plays on without it; a second pick replaces our copy; our copy
// picked again is used where it is (no copy onto itself); a folder there we did not make is never replaced; a
// cancel or a failure leaves nothing half-copied and the copy in use as it was.
TEST(mw1_game_files_copies_a_picked_folder_into_the_write_dir) {
  const std::string d = fresh("copy"), wd = d + "/wd", game = d + "/dos/MECHWAR";
  put(fs::path(game) / "BTECH.EXE", "first");
  put(fs::path(game) / "MW_MAIN.EXE", "main");
  put(fs::path(game) / "SOUNDS" / "A.VOC", "voc");
  put(fs::path(game) / "nev_univ.exe", "tool");
  std::string why;
  const std::string out = mf::copy_in(game, wd, &why);
  EXPECT(out == mf::unpacked_dir(wd) && why.empty());
  EXPECT(!fs::exists(fs::path(out) / "nev_univ.exe") && fs::exists(fs::path(out) / "MW_MAIN.EXE"));  // the tool left out
  EXPECT(read(fs::path(out) / "BTECH.EXE") == "first" && read(fs::path(out) / "SOUNDS" / "A.VOC") == "voc");
  EXPECT(mf::in_unpacked(out, wd) && mf::in_unpacked((fs::path(out) / "SOUNDS").string(), wd) && !mf::in_unpacked(game, wd));
  EXPECT(!fs::exists(out + ".new") && !fs::exists(out + ".old"));
  std::error_code ec;
  fs::remove_all(d + "/dos", ec);  // the original deleted: the copy is whole on its own
  EXPECT(mf::game_valid(out) && mf::has_main(out));
  // Our copy picked again (it, or a file in it): used where it is, nothing copied.
  const auto before = fs::last_write_time(fs::path(out) / "BTECH.EXE");
  EXPECT(mf::copy_in(mf::game_of_pick((fs::path(out) / "BTECH.EXE").string(), wd, &why), wd, &why) == out);
  EXPECT(fs::last_write_time(fs::path(out) / "BTECH.EXE") == before && !fs::exists(out + ".new"));
  // Another folder picked: replaces our copy.
  const std::string other = d + "/other/MW";
  put(fs::path(other) / "BTECH.EXE", "second");
  listed(out);
  EXPECT(mf::copy_in(other, wd, &why) == out && read(fs::path(out) / "BTECH.EXE") == "second");
  EXPECT(!fs::exists(fs::path(out) / "SOUNDS"));  // the old copy gone whole, not merged
  // A cancel part way: nothing half-copied, the copy in use as it was.
  const std::string third = d + "/third/MW";
  put(fs::path(third) / "BTECH.EXE", "third");
  put(fs::path(third) / "B.DAT", std::string(4096, 'b'));
  bool cancelled = false;
  int calls = 0;
  EXPECT(mf::copy_in(third, wd, &why, [&](uint64_t, uint64_t, const std::string&) { return ++calls < 2; }, &cancelled).empty());
  EXPECT(cancelled && calls >= 2 && !why.empty());
  EXPECT(read(fs::path(out) / "BTECH.EXE") == "second" && !fs::exists(out + ".new"));
  // A folder there that we did not make: never replaced, nothing copied.
  const std::string wd2 = d + "/wd2";
  put(fs::path(mf::unpacked_dir(wd2)) / "mine.txt", "the player's");
  EXPECT(mf::copy_in(other, wd2, &why).empty() && why.find("not one the launcher made") != std::string::npos);
  EXPECT(read(fs::path(mf::unpacked_dir(wd2)) / "mine.txt") == "the player's" && !fs::exists(mf::unpacked_dir(wd2) + ".new"));
  // Not the game: refused before anything is copied.
  EXPECT(mf::copy_in(d + "/third", wd, &why).empty() && why.find("no BTECH.EXE") != std::string::npos);
  // A folder far bigger than the game (a Games folder or a drive's root holding BTECH.EXE): refused before anything
  // is copied, the copy in use as it was; the size counts what is in its subfolders too. The limit is lowered here
  // so the test writes kilobytes, not half a gigabyte.
  const std::string big = d + "/big";
  put(fs::path(big) / "BTECH.EXE", "big");
  put(fs::path(big) / "OtherGame" / "DATA.BIN", std::string(8192, 'o'));
  calls = 0;
  const auto count = [&](uint64_t, uint64_t, const std::string&) { ++calls; return true; };
  EXPECT(mf::copy_in(big, wd, &why, count, nullptr, 4096).empty() && why.find("far more than MechWarrior") != std::string::npos);
  EXPECT(calls == 0 && read(fs::path(out) / "BTECH.EXE") == "second" && !fs::exists(out + ".new"));
  // The same folder under the limit copies as before.
  EXPECT(mf::copy_in(big, wd, &why, nullptr, nullptr, 65536) == out && read(fs::path(out) / "OtherGame" / "DATA.BIN").size() == 8192);
  EXPECT(mf::kMaxCopyBytes == uint64_t(512) << 20);
}
