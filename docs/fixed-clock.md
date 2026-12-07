# The fixed game clock (BT-47)

Mech3.exe moves the game once per drawn frame, by that frame's time. The per-second fixes (`zfix per_second`,
fixes.md, Frame rate) scale each per-frame step so play is close to 30 fps at any rate, but not the same: a
step scaled by dt is not the step the exe takes at 1/30 s, and anything not yet found still follows the frame
rate. The fixed clock runs a mission's game logic in steps of exactly 1/30 s, the exe's 30 fps frame, however
fast the game is drawn. At any frame rate the game then plays as the exe at 30 fps.

Ours, in `upgrades/clock/fixed_clock.*` and the Core state's frame (`mech3/app_states.cpp`, `frame_stepped`).
**Off by default** until it is played: `mw3.cfg` `fixedclock=1`, or `--fixed-clock` / `--no-fixed-clock` for a
run. `zfix::fixed_clock_on()` (it needs `fixed`, so the probes never see it).

## The clock

- ztimer keeps the time between passes as whole nanoseconds too (`raw_ns`, from `Clock::ticks_ns`, SDL's
  counter), beside its float seconds.
- What is owed is counted in nanoseconds x 30; each 10^9 is one step. No float drift: 30 steps a second, exactly.
- A pass's time is capped as ztimer caps a frame (`max_dt`, 0.125 s): a stall slows the game rather than piling
  up steps (at most 3 or 4 a pass).
- ztimer's totals (`total_scaled`, `total_raw`) are the step clock for the whole pass, the steps and the drawing:
  the sound's cue times and zWeapon's net clock read `total_raw`, and both are now the step's. The campaign
  chain's stall check reads the same.
- Entering a mission starts the clock from nothing owed and step 0; returning from the pause screen starts it
  from nothing owed.

## The Core frame split (0x00481e70)

Each step: ztimer's dt 1/30 s; the mech, weapon and hit copies of the frame time (`sync_frame_step`); the mission
clock; the input poll and the cursor; the network poll; the action lists (0x004f7d80: every mech, AI, weapon,
shot); sensors, missions, the pilot; the HUD's play part (below). Then once: ztimer's dt is the drawn frame's,
and the sound, the camera, the scene walk, the weather, the HUD, the message box and the flip run as before.

The exe's frame counter [0x0072f338] counts steps under the clock: the game reads it (a turret's turn by
`frame % n`, the static stamps, the net's collision window, zAInet, zWeapon). The drawing's once-a-frame guards
(the material cycle 0x005376c0, the UV scroll 0x00541ad0, the sound listener 0x004f4370) read a drawn-frame counter instead
(`zcls::draw_frame()`), so they run once a drawn frame as before.

## The HUD

The missile lock (0x00443d20 from Hud::update 0x0043c820), its timers (HudReticle::update 0x004441a0) and the
torso's aim at the reticle's point (0x0041bd80 from 0x0041cd40) are play, not drawing. Under the clock they run
once a step (`Hud::step`, `hud_step`); the drawn HUD shows the last step's lock. The reticle's pick already runs
in the mech's own update.

## Random numbers

The game and its drawing share one CRT generator. Under the clock the drawing (weather, sound groups, the 2D
primitives' tint, the HUD's static) draws from its own sequence (`crt::rand_draw_stream`), so the game's sequence
is the same at any frame rate.

## What the review asked to check

- **World matrices with several steps a frame.** A node's world matrix is cached and marked dirty when it moves
  (Object3d +0x60, node flag 0x80000, data flag 0x20); any read recomputes it. Nothing in the game reads a value
  only the scene walk refreshes: the walk's drawn flag 0x80000000 is read by the animation tick for anim def flag
  4 only, which no shipped anim.zbd sets, and the hit queries' detail test reads the model's own LOD data. So no
  transform walk between steps; the same-state test runs at 15 fps (two steps a frame) to show it.
- **Random numbers.** Above.
- **The mouse.** The poll runs once a step, so the counts are read and cut toward zero once a step (the fraction
  carried, fixes.md, Slow mouse motion). At 30 fps that is one read a drawn frame, as without the clock; above 30
  fps the counts of several frames are read together, and the total motion is the same.
- **Raw time readers.** Above: the sound's cue times, zWeapon's net clock and the campaign chain's stall check now
  see the step clock.

## The per-second fixes under the clock

At 1/30 s most per-second fixes give the exe's value to the bit (the throttle, the jets, the gait, falls, the
ground probes' pushes, the beam recharge, `exp_neg_dt`, the support rise). Five do not, and take the exe's own
form while the clock is on (`zfix::step_fixes()`): lava heat (0.05 a step), smoke wind (`random_accel` a step) and
drag (the e^-x table), the turrets' turn (`frame % n`, the step counter), and the ground probes' landing. The
fixes for what is drawn once a frame (rain and snow, the message panel, the HUD's static, the coolant gauge, the
pocket, and the menus outside a mission) keep `per_second`. With the clock off everything is as before.

## The test

`mw3 --step-state N` holds the player's controls by step number (throttle, turns, jets, fire, twist) and prints
the game's state after N steps: every mech's matrix, velocity, heat, fuel, coolant, throttle, parts and reloads,
the mission clock and the game's random seed, as hex bits, with a hash. `sdl_program_fixed_clock_same_state_at_any_rate`
runs c1m1 for 600 steps at `--frame-ms` 67, 33, 17 and 7 and checks the four are the same to the bit; with the
switch off, 33 and 7 differ.

## Not yet

Drawing between steps (blending the last two steps by `fclock::alpha()`, BT-49); the aim shown before the step
takes it (BT-50). Pirate's Moon and the MW1 Remake take the clock after it is played (BT-48).
