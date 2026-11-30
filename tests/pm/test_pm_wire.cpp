// The PM AI's hooks on the program (zai_wire_pm): what each asks reaches BrainHooks, and a call
// with no answer yet is counted, not dropped.
#include <cstdio>
#include <memory>
#include <string>
#include <vector>

#include "check.h"
#include "mech3/zai_brain_pm.h"
#include "mech3/zai_wire_pm.h"
#include "mech3/zai_wire_states_pm.h"
#include "mech3/zainet.h"

using namespace mech3::ai;

namespace {
struct Fake : BrainHooks {
  std::vector<Contact*> list;
  uint32_t unported(const char*, std::initializer_list<zgame::Arg>) override { return 0; }
  void position(zgame::Handle e, float out[3]) override { out[0] = float(e), out[1] = 2, out[2] = 3; }
  void forward(zgame::Handle, float* x, float* z) override { *x = 0.6f, *z = 0.8f; }
  const std::vector<Contact*>* contacts(zgame::Handle v) override { return v ? &list : nullptr; }
  zgame::Handle contact_entity(const Contact* c) override { return c->seen; }
  bool airborne(zgame::Handle v) override { return v == 5; }
  zgame::Handle vehicle_mech(zgame::Handle v) override { return v == 7 ? v : 0; }
};
struct Installed {
  BrainHooks* old = &brain_hooks();
  explicit Installed(BrainHooks* h) { set_brain_hooks(h); }
  ~Installed() { set_brain_hooks(old); }
};
}  // namespace

TEST(pm_wire_steer_asks_the_brain_hooks) {
  Fake f;
  Installed in(&f);
  WiredSteerPm w;
  float p[3], x, z;
  w.position(7, p);
  EXPECT(p[0] == 7.0f && p[1] == 2.0f && p[2] == 3.0f);
  w.forward(7, &x, &z);
  EXPECT(x == 0.6f && z == 0.8f);
  Contact c;
  c.seen = 9, c.dist2 = 25.0f;
  f.list.push_back(&c);
  EXPECT(w.contacts(1).size() == 1 && w.contacts(1)[0] == &c);
  EXPECT(w.contacts(0).empty());  // no target part, no contacts
  EXPECT(w.contact_entity(&c) == 9);
  EXPECT(w.contact_dist2(&c) == 25.0f);
  EXPECT(w.halted(5) && !w.halted(6));
  EXPECT(w.targetable(7) && !w.targetable(8));
}

TEST(pm_wire_counts_a_call_with_no_answer) {
  Fake f;
  Installed in(&f);
  pm_hooks_missing_clear();
  WiredSteerPm w;
  EXPECT(w.order_steers(nullptr));
  EXPECT(w.order_steers(nullptr));
  const auto& m = pm_hooks_missing();
  EXPECT(m.at("steering with no order") == 2);
  pm_hooks_missing_clear();
}

TEST(pm_wire_a_brain_keeps_one_record) {
  pm_wire_clear();
  Fake f;
  Installed in(&f);
  BuiltinNet net(7, 0);
  AiParams rec;
  rec.put<int32_t>(0x3c, 3);
  rec.put<float>(0x1c, 900.0f);
  rec.put<uint8_t>(0xcc, 5);
  Brain b(&net, rec);
  b.xf4 = 12.0f, b.x2a4 = 1;
  PmBrain& r = pm_brain(b);
  EXPECT(r.tick.mode == 3 && r.tick.sight == 900.0f && r.tick.engage_flags == 5);
  EXPECT(r.steer.brain == &b);  // the steering asks this brain's orders (0x004fa470)
  EXPECT(r.tick.wait_until == 12.0f && r.tick.runs_down == 1);
  r.tick.mode = 0;  // PM's frame writes it: a second ask must not seed it again
  b.params.put<int32_t>(0x3c, 7);
  EXPECT(pm_brain(b).tick.mode == 0);
  pm_forget(b, 0);
  EXPECT(pm_brain(b).tick.mode == 7);
  pm_wire_clear();
}

TEST(pm_wire_targets_go_by_the_vehicle) {
  pm_wire_clear();
  pm_targets(4).marked = 9;
  EXPECT(pm_targets(4).marked == 9 && pm_targets(5).marked == 0);
  pm_wire_clear();
}

TEST(pm_wire_ids_stand_for_pointers) {
  pm_wire_clear();
  int a = 0, b = 0;
  const uint32_t ia = pm_id(&a), ib = pm_id(&b);
  EXPECT(ia && ib && ia != ib);
  EXPECT(pm_id(&a) == ia && pm_ptr(ia) == &a && pm_ptr(ib) == &b);
  EXPECT(pm_id(nullptr) == 0 && pm_ptr(0) == nullptr);
  pm_ids_forget(&a);
  EXPECT(pm_ptr(ia) == nullptr);
  EXPECT(pm_id(&a) != ia);  // a freed id is not given to another object
  pm_wire_clear();
}

TEST(pm_wire_a_hit_reaches_the_attackers) {
  pm_wire_clear();
  Fake f;
  Installed in(&f);
  BuiltinNet net(7, 0);
  AiParams rec;
  Brain b(&net, rec);
  EXPECT(pm_latest_attacker(b) == 0);
  pm_note_hit(b, 33, 5.0f);
  EXPECT(pm_latest_attacker(b) == 33);
  pm_note_hit(b, 44, 40.0f);
  pm_note_hit(b, 33, 5.0f);  // 33 again, but 44 has done the most: the damage counts
  EXPECT(pm_hardest_attacker(b) == 44);
  pm_wire_clear();
  pm_hooks_missing_clear();
}

// Each behaviour whose PM state is ported makes it; the rest fall to MW3's (null). Nothing is started
// before the first run, so no brain is needed here.
TEST(pm_wire_kinds_make_their_states) {
  Order o;
  auto made = [&](StepKind k) {
    Behaviour b(k);
    return std::unique_ptr<BehaviourState>(pm_make_state(b, o));
  };
  auto slot = [](int i) { return static_cast<StepKind>(kVehicleSlotsPm[i]); };
  EXPECT(dynamic_cast<PmAttackState*>(made(StepKind::VehAttack).get()));
  EXPECT(dynamic_cast<PmJumpState*>(made(StepKind::Jump).get()));
  EXPECT(dynamic_cast<PmMoveState*>(made(StepKind::Node).get()));
  EXPECT(dynamic_cast<PmMoveState*>(made(StepKind::ViaNode).get()));
  EXPECT(dynamic_cast<PmMoveState*>(made(StepKind::BackupNode).get()));
  EXPECT(dynamic_cast<PmMoveState*>(made(StepKind::TerminusNode).get()));
  EXPECT(dynamic_cast<PmDeployState*>(made(StepKind::DeployNode).get()));
  EXPECT(dynamic_cast<PmFollowState*>(made(StepKind::VehFollow).get()));
  EXPECT(dynamic_cast<PmRoundState*>(made(slot(2)).get()));
  EXPECT(dynamic_cast<PmCircleState*>(made(slot(3)).get()));
  // The flags the exe's vtables give: the via node, slot 3 and the jump not.
  EXPECT(made(StepKind::VehAttack)->may_fire() && made(StepKind::VehAttack)->may_break_in());
  EXPECT(!made(StepKind::ViaNode)->may_fire() && made(StepKind::Node)->may_fire());
  EXPECT(!made(slot(3))->may_break_in() && !made(StepKind::Jump)->may_fire());
  // vt+0x20, the order idle for the steering: yes on every PM state but the jump's (0x005eedbc: 0x004d5020).
  EXPECT(!made(StepKind::Jump)->idle());
  for (StepKind k : {StepKind::VehAttack, StepKind::ViaNode, StepKind::Node, StepKind::VehFollow})
    EXPECT(made(k)->idle());
  for (int i : {2, 3, 6, 7, 8, 9})
    EXPECT(made(slot(i))->idle());
  EXPECT(dynamic_cast<PmGuardState*>(made(slot(6)).get()));
  EXPECT(dynamic_cast<PmBehindState*>(made(slot(8)).get()));
  for (StepKind k : {StepKind::VehOwn})
    EXPECT(!made(k));
  EXPECT(dynamic_cast<PmPassState*>(made(slot(7)).get()));
  EXPECT(dynamic_cast<PmCloseInState*>(made(slot(9)).get()));
  EXPECT(dynamic_cast<PmKeepRangeState*>(made(slot(5)).get()));
  EXPECT(!made(slot(5))->may_fire() && !made(slot(5))->may_break_in());
}

// The game's log's reasons for PM's lance orders (ours, lance_refused_why_pm): with every hook's answer fixed, a
// reason is given exactly when lance_order_pm (0x004fb690) refuses, for every order but the refit's (7, 12), and
// they name the test that failed.
TEST(pm_lance_refused_why_follows_the_orders_tests) {
  struct Fixed : mech3::ai::LancePmHooks {
    zgame::Handle own = 0, v = 0, net = 0;
    bool leave = false;
    uint32_t team_v = 0, allies_own = 0, enemies_own = 0;
    zgame::Handle own_vehicle() override { return own; }
    zgame::Handle contact_vehicle(zgame::Handle) override { return v; }
    bool leavable() override { return leave; }
    zgame::Handle vehicle_net(zgame::Handle) override { return net; }
    zgame::Handle follow_behaviour(zgame::Handle) override { return 7; }
    void give(zgame::Handle, zgame::Handle) override {}
    zgame::Handle first_order() override { return 1; }
    void pop_to(zgame::Handle) override {}
    int32_t give_net(zgame::Handle) override { return 1; }
    zgame::Handle formation() override { return 9; }
    uint32_t team(zgame::Handle) override { return team_v; }
    uint32_t allies(zgame::Handle) override { return allies_own; }
    uint32_t enemies(zgame::Handle) override { return enemies_own; }
    void keep(zgame::Handle) override {}
    int32_t refit() override { return 0; }
    bool has_radio() override { return false; }
    void radio_line(int32_t) override {}
  };
  int checked = 0, wrong = 0;
  for (int32_t order = -1; order <= 13; ++order) {
    if (order == 7 || order == 12) continue;
    for (int bits = 0; bits < 128; ++bits) {
      Fixed h;
      h.own = bits & 1 ? 0x100 : 0;
      h.v = bits & 2 ? (bits & 4 ? h.own : 0x200) : 0;
      h.net = bits & 8 ? 0x300 : 0;
      h.leave = (bits & 16) != 0;
      h.allies_own = bits & 32 ? 1 : 0, h.enemies_own = bits & 64 ? 2 : 0;
      h.team_v = bits & 32 ? 1 : 2;  // an ally when the own side has the ally bit, else an enemy when it has that one
      const int32_t r = mech3::ai::lance_order_pm(h, order, 1);
      const char* why = mech3::ai::lance_refused_why_pm(h, order, 1);
      ++checked;
      if ((r == 1) != (why == nullptr)) {
        if (++wrong <= 5) std::printf("  order %d bits %02x: answer %d, why %s\n", order, bits, r, why ? why : "(none)");
      }
    }
  }
  std::printf("  %d cases, %d wrong\n", checked, wrong);
  EXPECT(checked == 13 * 128 && wrong == 0);
  Fixed h;
  h.own = 0x100, h.v = 0x200, h.net = 0x300, h.leave = false;
  EXPECT(std::string(mech3::ai::lance_refused_why_pm(h, 0, 1)) == "the lancemate can't leave its current order");
  h.leave = true, h.allies_own = 1, h.team_v = 2;
  EXPECT(std::string(mech3::ai::lance_refused_why_pm(h, 11, 1)) == "the target is not an ally");
  EXPECT(std::string(mech3::ai::lance_refused_why_pm(h, 10, 1)) == "the target is not an enemy");
  h.v = h.own;
  EXPECT(std::string(mech3::ai::lance_refused_why_pm(h, 3, 1)) == "the target is the lancemate itself");
  EXPECT(std::string(mech3::ai::lance_refused_why_pm(h, 2, 1)) == "an order Pirate's Moon does not take");
  EXPECT(mech3::ai::lance_refused_why_pm(h, 12, 1) == nullptr);  // the refit's own
}
