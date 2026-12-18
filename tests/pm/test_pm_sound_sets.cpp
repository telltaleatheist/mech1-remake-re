// Pirate's Moon's sound sets at quit (0x00590990): a set still loaded once more after unload_all unloads its subsets
// again; a subset listed before it was already destroyed (BT-57, docs/fixes.md). Run under ASan (docs/sanitizers.md).
#include <vector>

#include "check.h"
#include "gamez/zsound/zsnd.h"

TEST(pm_sound_sets_freed_at_quit_never_reach_a_freed_subset) {
  zsnd::State& st = zsnd::state();
  std::vector<zsnd::Set*> kept;
  kept.swap(st.sets);
  const int32_t was_open = st.open;
  st.open = 1;
  zsnd::Set* sub = zsnd::make_set("bt57_subset");
  zsnd::Set* top = zsnd::make_set("bt57_set");
  top->subsets.push_back(sub);
  sub->loaded = 2;
  top->loaded = 2;
  zsnd::free_sets(nullptr);
  EXPECT(st.sets.empty());
  st.open = was_open;
  st.sets.swap(kept);
}
