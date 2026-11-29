# Pirate's Moon Rebuild 1.4.3 (2026-11-29)

Pirate's Moon moves into the BattleTech folder beside the other games, takes
its game files and movies with it, tidies the old copy away, and gets new
download names. Your pilots, saves, settings and mods stay where they are.

## Changed

- **Pirate's Moon lives in the BattleTech folder.** On Windows the Setup
  installs into `BattleTech\Pirate's Moon` (just for you to start with; an
  install for everyone stays one). On the Mac the app moves once from
  Applications into `Applications/BattleTech/Pirate's Moon`; on Linux the
  game's folder is `~/BattleTech/Pirate's Moon`.
- **The original game's files go with it.** The copy the game made of your
  Pirate's Moon files, and the movies it converted from them, move into the
  game's folder at its first start, checked file by file before the old copy
  goes. Nothing is converted again. A file Windows would not let go of (open
  in another program) is removed at a later start, once it is free. Your own
  music rips stay in your user folder, as before.
- **The old copy is tidied away.** The Setup removes an earlier Pirate's Moon
  install (`Pirate's Moon Rebuild` in Program Files) with its own
  uninstaller, only its own files, and clears the empty folders it left.
- **New download names:** `Mech3-PM-Setup-v1.4.3.exe`, `Mech3-PM-v1.4.3-win64.zip`,
  `Mech3-PM-v1.4.3-mac.dmg` and `Mech3-PM-v1.4.3-x86_64.AppImage`. The Mac
  image holds the game's folder, `Pirate's Moon/Pirate's Moon.app`: drag the
  folder to Applications. The files under the old names are the same files,
  for earlier copies to update themselves.
- **PRECISE MOUSE, a new row on the UPGRADES page (off to start).** The mouse
  moves the aim exactly as far as you move it: no rounding to whole pixels,
  no smoothing. Off, the mouse aims as it always has.

## Fixed

- **A BattleTech folder whose name has letters outside English** (Jörg,
  日本) no longer stops the Setup or loses its letters.
- **An installed copy picked on FIND THE GAME is played where it is,** as in
  MechWarrior 3; a disc, an image or a download is still copied in.
- **A copy the game read in place and that has since gone** is said in plain
  words on the find screen, instead of a failed start.
- **The mouse wheel scrolls the menus' lists with SMALL FIXES off too.**
- **The movies' codec is loaded from the game's own checked copy,** never
  another build of it found on the computer.
- **Paths are shown with your system's separators** on the find screen and
  in the setup's words.

## Versions

- Pirate's Moon: 1.4.3. Your pilots, saves, settings, mods and game files are
  kept.
