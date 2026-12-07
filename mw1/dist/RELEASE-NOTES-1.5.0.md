## MechWarrior 1 Remake 1.5.0 (2026-12-07)

- **A fixed game clock: a battle plays the same at any frame rate.** The engine the Remake runs on moves the game once
  for every frame it draws, so how a battle played depended on how fast your computer drew it; the Remake used to scale
  each frame's step to make up for that, which came close but never matched exactly. Now a battle's game runs in steps
  of exactly 1/30 of a second however fast your screen draws: walking, heat, weapons and the AI play the same at 60, 144
  or any other rate.
- **Still smooth on a fast screen.** Each frame is drawn between the game's last two steps, so on a 144 Hz screen the
  picture moves every frame, not in jumps of 1/30 of a second. The screens' fades keep their pace too.
- **The aim moves every frame.** The mouse's aim is drawn every frame, not just at each step: the reticle follows the
  mouse at once, and with PRECISE MOUSE so do the torso and the cockpit view.
- **You can switch it off.** Put the line `fixedclock=0` in `mw3.cfg` in your saves folder (beside `mw1.cfg`) to go
  back to a step every frame, as in 1.4, or start the Remake with `--no-fixed-clock` for one run.

Your saves and settings are kept.
