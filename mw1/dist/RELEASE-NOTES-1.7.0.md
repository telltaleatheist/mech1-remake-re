## MechWarrior 1 Remake 1.7.0 (2026-12-18)

- **MOUSE VECTOR and LAB DRAG are on the SETTINGS page,** under CONTROLS, both off by default (`mousevector=` and
  `labdrag=` in the settings file), and KEY BINDINGS' CHANGE button has its own row again.
- **A lost graphics device closes the game and says why,** instead of crashing inside SDL. The crash log also gives
  SDL's last error, so a report can be traced.
- **Quitting can no longer crash while the sounds are freed.** A set of sounds loaded twice could, at quit, look again
  at a smaller set it holds after that set was already freed. Every set is now unloaded before any is freed.
- **A short start screen,** about five seconds before the game's first picture, shows the keys that open the setup
  and settings menu. Any key, click or pad button skips it.
- **Finding MechWarrior 3 or Pirate's Moon looks in Downloads too.** When no installed copy or disc is found, the
  setup looks for the disc images and zips they're usually downloaded as, by name or size, in Downloads (on Windows
  and Linux also the Desktop and Documents). On the Mac it reads only Downloads, so macOS asks you once at most.
- **The setup reads Nero (.nrg) disc images.**
- **Installs and updates check files faster** on the Mac and Windows, and a Mac update is 2 to 4 seconds faster.

Your saves and settings are kept.
