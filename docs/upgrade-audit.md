# Upgrade audit: a player's data and old copies (2026-11-28)

The release gate: an upgrade never loses a save, never leaves one where the new
copy doesn't look, and leaves no old copy of ours behind. It never deletes a
folder that isn't ours. When in doubt, the data is kept. This is Pirate's
Moon's. MechWarrior 3's is the same file on `main` (the shared code's fixes
arrive by merge). The kit's side is its DESIGN.md (Where a game lives, Existing
installs).

## 1. Where a player's own data has lived

**The user folder** is `SDL_GetPrefPath(org, "Pirate's Moon")`:

| Releases | Windows | Mac | Linux |
|---|---|---|---|
| pm-v0.9.0 to pm-v1.2.4 | `%APPDATA%\MicroProse\Pirate's Moon` | `~/Library/Application Support/MicroProse/Pirate's Moon` | `~/.local/share/MicroProse/Pirate's Moon` |
| pm-v1.2.5 on | `...\BattleTech\Pirate's Moon` | `.../BattleTech/Pirate's Moon` | `.../BattleTech/Pirate's Moon` |
| Started by Windows launchers up to 1.3.1 | `<MechWarrior 3's folder>\Pirate's Moon` (a path bug) | | |

The Mac app was named "Pirate's Moon.app" in every release.

A player's moved DATA FOLDER is found through the `data-folder.txt` pointer.

What it holds:
- `pilots/` (saves and pilots)
- `mw3.cfg` and `mw3pm.cfg` (settings)
- `settings.reg` ("MechWarrior 3 EP1")
- `configs/` (saved controls)
- `keys`
- `mods/` and `campaigns/` (mods)
- `music/` and `video/`
- the logs

**The original game's files:**
- Up to pm-v1.4.2, the user folder's `install/`.
- From pm-v1.4.3, `L/install`.
- A player's own installed copy is read where it is and never written: ADD
  FROM MY DISC writes music to the media folder and `soundsH` to the user
  folder.

## 2. Install kinds and what this release does to each

| From | Where the new copy lands | Old copy of ours removed | Data carried |
|---|---|---|---|
| Setup, `{autopf}\Pirate's Moon Rebuild` (every PM Setup before pm-v1.4.3, all users) | `<family root>\Pirate's Moon` (gap 4); a silent run with no `/DIR` in place, the next update moves it | yes: by its own uninstaller, before this install (its files only) | the user folder isn't touched |
| Setup, a picked folder | the same folder | in place | as above |
| Windows zip | stays (its folder is L when it holds only the package's files) | swapped in place (`stay` kept) | as above |
| Mac app in /Applications or ~/Applications | moved once into `<root>/Pirate's Moon/` | a rename: no second copy | as above |
| Mac app anywhere else | stays (the player's pick) | the .app replaced in place | as above |
| AppImage | stays; L is `~/BattleTech/Pirate's Moon` | `$APPIMAGE` replaced in place | as above |
| A launcher-installed copy (`games/pm`) | stays (its folder is L) | the launcher updates it in place | as above |

For every kind, the data moves the same way:
- **MicroProse → BattleTech:** renamed once, with a pointer left behind
  (`family_move`).
- **The nested folder:** what the right folder lacks moves into it, never over
  a file (`adopt_nested`; test
  `data_folder_adopts_pirates_moons_nested_folder`).
- **The user folder's `install/` → `L/install`:** renamed, or copied, checked
  and then removed. Only when it's ours and `mw3.cfg` names it.

## 3. Gaps, and what was done

1. **Movies converted again and the old ones orphaned; music likewise.**
   - The shared settle step, fixed on `main` and merged here: `video/`
     follows `install/` into L by the same move.
   - The user folder's `music/` never moves: players' own rips go there. It
     is read before L's, and a disc's music goes to L only while the user
     folder has none (`disc_music_dir`).
2. **Update backups missed the controls and `mw3pm.cfg`.**
   - The backup took `pilots`, `settings.reg`, `mw3.cfg` and `keys`.
   - It now also takes `configs` and `mw3pm.cfg`.
   - This isn't a loss path: an update never writes the user folder.
3. **Not ours to delete:** a player's own unzip, an app dragged elsewhere, or a
   second AppImage. The notes say where their pilots are and that the old
   folder can go.
4. **The old-default Setup copy (`Program Files\Pirate's Moon Rebuild`, fixed).**
   - Every PM Setup through pm-v1.4.2 installed there for all users, under
     one AppId, and none shipped a list of its files.
   - From pm-v1.4.3 the Setup's `[Code]` (MW3's, for PM) installs into
     `<family root>\Pirate's Moon`. Per-user is the default, and an earlier
     install keeps its mode.
   - An old-default copy is first removed by its own uninstaller (its files
     only, the folder only when empty), then the new one installs and the
     taskbar pins are pointed at it. A copy with a list but no uninstaller is
     cleaned by its list (`SafeRel` guards every line).
   - A silent run with no `/DIR` (an older kit's update) installs in place,
     and the next update moves it: `old_defaults` is
     `{"Pirate's Moon Rebuild"}` again.
   - A folder holding someone else's files is refused on the folder page.
   - A run the other way while installed one way is refused
     (`RefuseOtherScope`).
   - The family record is read as UTF-8 and checked (`ReadUtf8File`,
     `UsableFolderPath`), and written with `by=pm`.
   - All users: `install\`, `video\` and `music\` are users-modify, removed
     at uninstall only when empty.
   - The PC cases: game_setup_cases (bt dev 2).

5. **The game's files left in the old default (found 2026-11-29, fixed).**
   - The path: an older kit's silent update installs the new Setup in place in
     `Pirate's Moon Rebuild` (case 5); the game's start moves its files there;
     the next update moves the program into the family folder, leaving
     `install/`, `video/` and the mark behind.
   - **Fix:** main's settle step (merged): `install=` naming `X/install`, X
     marked `game=pm`, not L, no program in it, `install/` and `video/`
     follow into L by the kit's move (only into a missing or empty folder),
     `music/` never, X removed once empty. Every Setup run tidies the three
     old defaults (`TidyOldDefaults`): a user can't remove an all-users
     folder.
   - Test: `sdl_pm_game_folder_takes_an_earlier_game_folders_install`.
   - The Setup keeps X's mark while X holds anything (`OnlyMarkLeft`, bt dev
     2's case 9): `RemoveOwnOld` deleted the mark from a folder it then
     couldn't remove, and neither the start nor `TidyOldDefault` would touch
     an unmarked folder.
6. **A move whose source could not all be removed (2026-11-29, fixed).**
   Main's fix, merged: `install=` names L's checked copy at once; the
   leftover is recorded in the user folder (`install-left-behind.txt`) and
   retried at each start, a file removed only when its copy in L matches by
   SHA-256, and only lines for this game's own places (the user folder's
   `install/` or `video/`, or inside an earlier game folder marked `game=pm`,
   into L's) acted on. Test: `sdl_pm_game_folder_retries_what_a_move_left_behind`
   (the Mac; main has the breaks).
   Never a folder into itself (review): a line or a settle move whose two
   folders are one (a portable copy, or two spellings on a case-insensitive
   file system) or one inside the other removes and moves nothing
   (`sdl_pm_game_folder_never_clears_or_moves_a_folder_into_itself`).
7. **A second user of an all-users install (2026-11-29, checked).** The
   second user's start reads L's `install/` and `video/` in place and writes
   no `install=` (`sdl_pm_game_folder_second_user_reads_l_in_place`).

## 4. Tests

The same as MechWarrior 3's (main's `docs/upgrade-audit.md`, section 4), with
PM's folders. Plus the nested-folder adoption, already covered by
`data_folder_adopts_pirates_moons_nested_folder`.

**FIND THE GAME's pick (2026-11-28):** an installed copy picked on mw3pm's own
find screen is played where it is, as in MechWarrior 3; a disc, image or
download is copied in (`sdl_program_pm_offers_a_found_copy_and_shift_chooses_again`).
