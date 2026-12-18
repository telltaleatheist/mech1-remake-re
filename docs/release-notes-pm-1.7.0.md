# Pirate's Moon Rebuild 1.7.0 (2026-12-07)

The game now plays the same at any frame rate.

## New

- **A fixed game clock.** The original moves the game once for every frame
  it draws, so how it plays depends on how fast your computer draws it. The
  rebuild used to scale each frame's step to make up for that, which came
  close to the original at 30 frames a second but never matched it exactly.
  Now a mission's game runs in steps of exactly 1/30 of a second, the pace
  the original was made at, however fast your screen draws: walking, jump
  jets, falls, heat, weapons, turrets, the AI and the missile lock play as
  the original did at 30 frames a second, at 60, 144 or any other rate.
- **Still smooth on a fast screen.** Each frame is drawn between the game's
  last two steps, so on a 144 Hz screen the picture moves every frame, not
  in jumps of 1/30 of a second.
- **The aim moves every frame.** The mouse's aim is drawn every frame, not
  just at each step: the reticle follows the mouse at once, and with
  PRECISE MOUSE so do the torso and the cockpit view.
- **You can switch it off.** Put the line `fixedclock=0` in `mw3.cfg` in
  your saves folder to go back to a step every frame, as in 1.6, or start
  the game with `--no-fixed-clock` for one run.

## Versions

- Pirate's Moon: 1.7.0. Your pilots, saves, settings, mods and game files are
  kept.
