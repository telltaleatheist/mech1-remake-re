// The fixed game clock in the Remake (BT-48, docs/fixed-clock.md, The MW1 Remake): mw1 is Pirate's Moon's game main, so
// the clock, its switch and --step-state are the engine's; this runs them on a Remake battle. Built into
// mw3pmsdltests (mw1/CMakeLists.txt), on its program helpers, as test_mw1_kit_menu.cpp.
#include <algorithm>
#include <cstdio>
#include <filesystem>
#include <fstream>
#include <string>
#include <utility>
#include <vector>

#include "../../tests/check.h"

#if !defined(_WIN32)  // ingame::run is posix_spawn
namespace ingame {
std::string run(const std::string& log, const std::vector<std::string>& args,
                const std::vector<std::pair<const char*, std::string>>& env, int* code, int seconds, const char* bin);
}  // namespace ingame

namespace {
namespace fs = std::filesystem;
bool have_fonts() { return fs::exists(std::string(MW3_GAME_DIR) + "/arial.ttf"); }  // as test_sdl_frontend.cpp's

// A Remake battle (MW1_SCREEN=mission: the hub, the first contract, DEPLOY, the mission left running; MW1_SEED fixes
// the company's and the contracts' rolls) with the player's controls scripted by step (--step-state: throttle, turns,
// jump jets, fire, twist, the mouse), drawn at 15, 30, 59 and 143 frames a second (--frame-ms 67: two steps a frame;
// 7: a step every four or five frames). The menus before it run a different number of frames at each rate; the game
// seeds its random numbers at the mission's start (--seed). After 600 steps (20 s) every mech's matrix, velocity, heat,
// fuel, coolant, throttle, torso, parts and reloads, the pointer, the mission clock and the game's random seed are the
// same to the bit. The control: the switch off, 33 and 7 end apart.
TEST(mw1_fixed_clock_same_state_at_any_rate) {
  if (!have_fonts()) return;
  const auto run = [](const char* ms, bool on, std::string* digest) {
    const std::string dir = std::string(MW3_TEST_TMP) + "/mw1_fixed_clock_" + ms + (on ? "" : "_off");
    std::error_code ec;
    fs::remove_all(dir, ec);
    fs::create_directories(dir + "/wd");
    std::ofstream(dir + "/wd/mw1.cfg") << "install=" << MW3_GAME_DIR << "\nmw3_install=" << MW1_TEST_MW3_DIR << "\n";
    int code = 0;
    const std::string text = ingame::run(
        dir + "/run.log",
        {"--write-dir", dir + "/wd", on ? "--fixed-clock" : "--no-fixed-clock", "--step-state", "600", "--frame-ms", ms,
         "--seed", "1999", "--frames", "1000000", "--nosound", "--hidden"},
        {{"MW1_SEED", "7"}, {"MW1_SCREEN", "mission"}}, &code, 400, MW1_BIN);
    const size_t at = text.find("mw3: state after 600 steps\n");
    *digest = at == std::string::npos ? std::string() : text.substr(at);
    digest->resize(std::min(digest->size(), digest->find('\n', digest->find("hash ")) + 1));  // BT-51: to the hash line
    const size_t hash = digest->find("hash ");
    std::printf("--frame-ms %s, clock %s: %s (exit %d)\n", ms, on ? "on" : "off",
                hash == std::string::npos ? "no state" : digest->substr(hash, 21).c_str(), code);
    if (hash == std::string::npos) std::printf("%s\n", text.substr(text.size() > 1500 ? text.size() - 1500 : 0).c_str());
    return code == 0 && hash != std::string::npos;
  };
  std::string d33, d67, d17, d7, off33, off7;
  EXPECT(run("33", true, &d33));
  EXPECT(d33.find("mech 1:") != std::string::npos);  // the player and the contract's enemies
  EXPECT(run("67", true, &d67));
  EXPECT(run("17", true, &d17));
  EXPECT(run("7", true, &d7));
  EXPECT(d67 == d33);
  EXPECT(d17 == d33);
  EXPECT(d7 == d33);
  EXPECT(run("33", false, &off33));
  EXPECT(run("7", false, &off7));
  EXPECT(off33 != off7);
}
}  // namespace
#endif  // !_WIN32
