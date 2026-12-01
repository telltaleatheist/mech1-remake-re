// The Remake's weapon names (RELEASING step 2, Pirate's Moon's DESC fix): its weapons are Pirate's Moon's, read from
// PM's zbd/reader.zbd; the worlds it makes (zipkit, from MW3's world readers) and lays (mw1/data/arctic) add no
// weapons.zrd of their own. The three PM keys its Mech3Msg.dll lacks read, through the DLL itself as the game reads
// it (zutl::localize), as the DLL's texts with the bug fixes on and as the keys with them off.
#include <cstdio>
#include <cstring>
#include <filesystem>
#include <string>

#include "check.h"
#include "gamez/zgame/zgame_table.h"
#include "gamez/zreader/zreader.h"
#include "gamez/zutil/zfix.h"
#include "gamez/zutil/zutl_msg.h"
#include "gamez/zutil/zutl_msgdll.h"
#include "gamez/zutil/zutl_path.h"
#include "gamez/zutil/zutl_zar.h"
#include "gamez/zweapon/zwep_init.h"
#include "pm/pm_game.h"

namespace fs = std::filesystem;

namespace {
// Whether the archive at `path` holds weapons.zrd (read with the running game's table, `game`'s).
bool holds_weapons(const std::string& path, const zgame::Table& game, bool* opened) {
  zgame::set_game(game);
  zutl_zar::Archive a;
  zutl_zar::init(a);
  *opened = zutl_zar::open(a, path.c_str());
  const bool has = *opened && zutl_zar::find(a, "weapons.zrd") >= 0;
  if (*opened) zutl_zar::close(a);
  zutl_zar::destroy(a);
  return has;
}
}  // namespace

TEST(mw1_weapon_names_come_from_pms_reader) {
  const std::string pm = MW3PM_GAME_DIR, mw3 = MW1_MW3_GAME_DIR;
  if (!fs::is_regular_file(pm + "/zbd/reader.zbd") || !fs::is_directory(mw3 + "/zbd")) {
    std::printf("  (skipped: no %s or %s)\n", (pm + "/zbd/reader.zbd").c_str(), (mw3 + "/zbd").c_str());
    return;
  }
  bool opened = false;
  // The one weapons.zrd: PM's main reader (the check's own control), none in a world's.
  EXPECT(holds_weapons(pm + "/zbd/reader.zbd", pm::table(), &opened) && opened);
  int worlds = 0;
  std::error_code ec;
  for (const auto& d : fs::directory_iterator(mw3 + "/zbd", ec)) {
    if (!d.is_directory()) continue;
    for (const auto& f : fs::directory_iterator(d.path(), ec)) {
      const std::string n = f.path().filename().string();
      if (n.rfind("reader", 0) != 0 || f.path().extension() != ".zbd") continue;
      ++worlds;
      const bool has = holds_weapons(f.path().string(), zgame::mw3_table(), &opened);
      if (!opened || has) std::printf("  %s: %s\n", f.path().string().c_str(), opened ? "holds weapons.zrd" : "not read");
      EXPECT(opened && !has);
    }
  }
  std::printf("  MW3 world readers: %d, none with weapons.zrd\n", worlds);
  EXPECT(worlds > 0);
  for (const auto& f : fs::recursive_directory_iterator(std::string(MW1_DATA_DIR), ec))  // the arctic readers laid
    EXPECT(f.path().filename() != "weapons.zrd");

  // The names, through PM's own Mech3Msg.dll.
  zutl::MessageDll dll;
  EXPECT(zutl::read_message_dll(pm + "/Mech3Msg.dll", dll));
  const zfix::Options saved = zfix::options();
  const zwep::InitHooks hooks = zwep::init_hooks();
  const zutl::Mounts mounts = zutl::mounts();
  zutl::install_messages(&dll);
  zgame::set_game(pm::table());
  zutl::mounts() = zutl::Mounts{};
  zutl::mount(pm.c_str());
  zrdr::init();
  EXPECT(zrdr::open_archive("zbd\\reader.zbd", true));
  const char* const kWeapons[][3] = {{"ERLaser_Micro", "MSG_WPN_ERLASER_MICRO", "MSG_WPN_ERLASER_MCR"},
                                     {"MGUNH", "MSG_WPN_MGUN_HVY", "MSG_WPN_M_GUN_H"},
                                     {"MGUNLT", "MSG_WPN_MGUN_LT", "MSG_WPN_M_GUN_LT"}};
  for (const bool fixed : {true, false}) {
    zfix::options().fixed = fixed;
    zwep::init_hooks() = zwep::InitHooks{};
    zwep::init_hooks().message = zutl::localize;  // as the mission's weapons_load wires it
    EXPECT(zwep::init(nullptr, "weapons.zrd", 0, nullptr) == 0);
    for (const auto& w : kWeapons) {
      const zwep::WeaponDef* d = zwep::find_def(w[0]);
      const std::string want = fixed ? zutl::localize(w[1]) : w[2];
      std::printf("  fixes %s: %s is \"%s\"\n", fixed ? "on" : "off", w[0], d && d->desc ? d->desc : "(none)");
      EXPECT(d && d->desc && want == d->desc);
      if (fixed) EXPECT(want != w[1] && want.rfind("MSG_", 0) != 0);  // the DLL has a text for the right key
    }
    zwep::shutdown(nullptr);
  }
  zrdr::close_archives(true);
  zutl::install_messages(nullptr);
  zutl::mounts() = mounts;
  zgame::set_game(zgame::mw3_table());
  zwep::init_hooks() = hooks;
  zfix::options() = saved;
}
