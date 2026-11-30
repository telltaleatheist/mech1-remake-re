## MechWarrior 1 Remake 1.2.3

- **Windows: old copies an earlier Setup left behind are cleared.** A Remake folder from an earlier Setup that no
  uninstaller points to any more is tidied at the Remake's start and by the new Setup: only the files the Remake
  installed there, each checked against the record of what was installed, are removed. Anything else in it, your
  own files included, stays, and what stayed is said once in the menu's corner. MechWarrior 3's and Pirate's Moon's
  folders are never touched by it.
- **A copy of MechWarrior (1989)'s files left half made by a Remake before 1.2.2 is cleared.** A setup stopped part
  way through used to leave a second copy of the game beside the install folder for good; the Remake now removes it
  at its start, and only when it is one of those copies.
- **Linux: a system that names no folder for settings and saves** (XDG_DATA_HOME set but empty) now gets the usual
  default folder, made and used, instead of a copy that saved nothing. When even that can't be made, the Remake says
  so, names the folder, and quits.
- **Mac: the Remake no longer writes a test file into Applications/BattleTech** each time it looks for MechWarrior 3
  and Pirate's Moon there. It reads the folder as it is.
- **The SETUP reminder shows at every start,** started from the launcher too, for a few seconds in the corner.
- **Started from the launcher, the Remake shows UPDATE AVAILABLE in its corner when the launcher knows of a newer
  version,** and sends you back to the launcher to get it. Started on its own, it keeps its own update check.
- **The log records each order you give your lance,** the lancemate it went to, and whether it was taken, or why
  not. Play doesn't change; it helps when you report a problem.
- **Moving the game files into a folder inside their own folder is refused** before anything is touched, and two
  setups running at once no longer spoil each other's copy of the game files.
- **The Remake counts its installs and updates.** When it is set up for the first time, or updated (from the menu,
  by the launcher, or by installing a newer version yourself), it sends one message to the rebuild's website with only
  the game's name, the old and new version numbers, what did the update and where the download came from. Nothing
  about you or your computer is sent. To turn it off, add the line `send_counts=0` to `mw1.cfg` in your saves folder.

Your saves and settings are kept.
