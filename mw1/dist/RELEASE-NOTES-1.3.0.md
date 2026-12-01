## MechWarrior 1 Remake 1.3.0 (2026-12-01)

- **Windows: a portable zip.** `Mech1-Remake-v1.3.0-win64-portable.zip` is the usual zip with a `portable.txt`
  beside `mw1.exe`. A copy made from it keeps your saves, settings and the log in `user-data` in its own folder, and
  writes nothing in `%APPDATA%` or the registry, so it can live on a USB stick or in any folder you like. The first
  start copies in your saves, pilots, settings and key layouts from your usual folder, if there are any (copied,
  never moved: the usual folder keeps them too). Delete `portable.txt` to use the usual folder again, or put one
  (any text file of that name) beside `mw1.exe` in a copy from the usual zip to make it portable. If the copy's
  folder can't be written to, the Remake uses the usual folder and says why in the menu's corner. The usual zip and
  the Setup are not portable, and updating them never makes a copy portable. A portable copy updates itself from the
  menu like any other and stays portable.
- **The Mech Complex's 'Mech and the lab are in place after the DropShip's clip.** After the clip, the 3D was drawn
  too big and down and to the right at a high resolution setting, until a mission started.
- **The Medium and Small Lasers have their firing sounds.** Their weapon data named the sounds with two words
  swapped, so they fired with only the beam's hum. They now play the firing sounds recorded for them, which ship
  with the game.
- **The ER Micro Laser and the two machine guns have their names,** not raw `MSG_WPN_` codes.
- **Updates of zip and portable copies on Windows wait out a file the antivirus holds for a moment,** instead of
  giving up.

Your saves and settings are kept.
