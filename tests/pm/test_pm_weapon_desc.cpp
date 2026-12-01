// Three Pirate's Moon weapons' DESC keys that its Mech3Msg.dll lacks
// (MSG_WPN_ERLASER_MCR, MSG_WPN_M_GUN_H, MSG_WPN_M_GUN_LT): with the bug fixes
// on, the DLL's own names for them; off, the keys themselves, as the original
// shows them (fixes.md, Message names). A key the DLL has is the same either way.
#include <cstdio>
#include <cstring>
#include <string>

#include "check.h"
#include "gamez/zgame/zgame_table.h"
#include "gamez/zreader/zreader.h"
#include "gamez/zutil/zutl_path.h"
#include "gamez/zutil/zfix.h"
#include "gamez/zweapon/zwep_init.h"
#include "pm/pm_game.h"

namespace {
// PM's Mech3Msg.dll texts for the keys this test reads; any other key comes
// back as itself, as zutl::localize does.
const char* fake_message(const char* key) {
  static const char* const kTexts[][2] = {{"MSG_WPN_ERLASER_MICRO", "ER Laser Micro"},
                                          {"MSG_WPN_MGUN_HVY", "MGUN Heavy"},
                                          {"MSG_WPN_MGUN_LT", "MGUN Lt."},
                                          {"MSG_WPN_ER_PPC", "ER PPC"}};
  for (const auto& t : kTexts)
    if (key && std::strcmp(key, t[0]) == 0) return t[1];
  return key;
}
}  // namespace

TEST(pm_weapon_desc_names_read_as_the_dll_has_them) {
  const std::string path = std::string(MW3PM_GAME_DIR) + "/zbd/reader.zbd";
  if (std::FILE* f = std::fopen(path.c_str(), "rb")) {
    std::fclose(f);
  } else {
    std::printf("  (skipped: no %s)\n", path.c_str());
    return;
  }
  const zfix::Options saved = zfix::options();
  const zwep::InitHooks hooks = zwep::init_hooks();
  const zutl::Mounts mounts = zutl::mounts();
  zgame::set_game(pm::table());  // PM's reader archive, as pm_starter_mods_made_checked_and_loaded reads it
  zutl::mounts() = zutl::Mounts{};
  zutl::mount(MW3PM_GAME_DIR);
  zrdr::init();
  EXPECT(zrdr::open_archive("zbd\\reader.zbd", true));
  const char* const kWeapons[][3] = {{"ERLaser_Micro", "ER Laser Micro", "MSG_WPN_ERLASER_MCR"},
                                     {"MGUNH", "MGUN Heavy", "MSG_WPN_M_GUN_H"},
                                     {"MGUNLT", "MGUN Lt.", "MSG_WPN_M_GUN_LT"}};
  for (const bool fixed : {true, false}) {
    zfix::options().fixed = fixed;
    zwep::init_hooks() = zwep::InitHooks{};
    zwep::init_hooks().message = fake_message;
    EXPECT(zwep::init(nullptr, "weapons.zrd", 0, nullptr) == 0);
    for (const auto& w : kWeapons) {
      const zwep::WeaponDef* d = zwep::find_def(w[0]);
      EXPECT(d && d->desc);
      if (!d || !d->desc) continue;
      std::printf("  fixes %s: %s is \"%s\"\n", fixed ? "on" : "off", w[0], d->desc);
      EXPECT(std::strcmp(d->desc, fixed ? w[1] : w[2]) == 0);
    }
    const zwep::WeaponDef* erppc = zwep::find_def("ERPPC");  // a key the DLL has: the same either way
    EXPECT(erppc && erppc->desc && std::strcmp(erppc->desc, "ER PPC") == 0);
    zwep::shutdown(nullptr);
  }
  zrdr::close_archives(true);
  zutl::mounts() = mounts;
  zgame::set_game(zgame::mw3_table());
  zwep::init_hooks() = hooks;
  zfix::options() = saved;
}
