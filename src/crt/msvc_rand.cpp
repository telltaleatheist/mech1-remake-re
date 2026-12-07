#include "crt/msvc_rand.h"

namespace crt {

namespace {
// MSVCRT keeps one seed per thread; the game draws from its main thread only.
uint32_t g_seed = 1;
uint32_t g_draw_seed = 1;  // ours (BT-47)
bool g_draw = false;
}  // namespace

bool& rand_draw_stream() { return g_draw; }
uint32_t rand_state() { return g_seed; }

std::optional<uint32_t>& rand_fixed_seed() {
  static std::optional<uint32_t> s;
  return s;
}

void msvc_srand(uint32_t seed) { g_seed = rand_fixed_seed() ? *rand_fixed_seed() : seed; }

int msvc_rand() {
  uint32_t& s = g_draw ? g_draw_seed : g_seed;
  s = s * 214013u + 2531011u;
  return static_cast<int>((s >> 16) & 0x7fff);
}

}  // namespace crt
