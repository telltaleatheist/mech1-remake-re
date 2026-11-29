# Upgrade audit: a player's data and old copies (2026-11-28)

The release gate: an upgrade never loses a save, never leaves one where the new
copy doesn't look, and leaves no old copy of ours behind. It never deletes a
folder that isn't ours. When in doubt, the data is kept. This is the MechWarrior
1 Remake's. MechWarrior 3's is the same file on mech3-re, Pirate's Moon's on
mech3-pm-re (the shared code's fixes arrive by merge). The kit's side is its
DESIGN.md (Where a game lives, Existing installs).

## 1. Where a player's own data has lived

**The user folder** is `SDL_GetPrefPath(org, <name>)`:

| Releases | Folder |
|---|---|
| mw1-v1.0.0 to 1.0.5 | `MicroProse/MechWarrior 1 Critical Hit` |
| 1.0.6 to 1.0.x | `MicroProse/MechWarrior 1 Remake` (FIXES 139 moved it) |
| 1.1.0 on | `BattleTech/MechWarrior 1 Remake` (FIXES 147 moved it, a pointer left behind) |

What it holds:
- `mw1.cfg` (the three games' paths, the save slot in play, sound)
- `mw1save1.txt` to `mw1save3.txt` and their `.prev` (FIXES 125); before
  1.0.2 one `mw1save.txt`, moved to slot 1 at the start
- Pirate's Moon's own settings and data under the Remake's name: `pilots/`,
  `mw3.cfg`, `mw3pm.cfg`, `settings.reg`, `configs/`, `keys`
- caches the game makes again (the arctic maps, the 'Mech renders and icons)
- the logs

**MechWarrior (1989)'s files:**
- Up to 1.2.0, the user folder's `mw1/game` (our copy, unpacked from a
  download or copied from a picked folder; marker `mw3-launcher-unpacked.txt`).
- From 1.2.1, `L/install` in the Remake's game folder L (the kit's
  `game_location`, key `mw1`, "MechWarrior 1 Remake").
- A player's own folder is read where it is (`mw1_game=` names it) and never
  written.

**MechWarrior 3's and Pirate's Moon's files** are read where those games keep
them (`mw1.cfg`'s `mw3=` and `pm=`, else the family's game and user folders).
The Remake never copies them; when it fetches them (its needs), they go into
those games' own folders.

## 2. Install kinds and where L is

| Kind | L | Old copy of ours |
|---|---|---|
| Setup (`{autopf}\MechWarrior 1 Remake`, every release) | the Setup's folder, wherever it is | upgraded in place (one AppId) |
| Windows zip | its folder, when it holds only the package's files | the folder update swaps it in place (`stay` kept) |
| Mac app in /Applications or ~/Applications | moved once into `<root>/MechWarrior 1 Remake/` (`move_loose_mac_app_at_start`) | a rename: no second copy |
| Mac app elsewhere | its folder, when it holds only the app (the dmg's folder from 1.2.1) | the `.app` replaced in place |
| AppImage | `~/BattleTech/MechWarrior 1 Remake` | `$APPIMAGE` replaced in place |
| A launcher-installed copy | its folder | the launcher updates it in place |
| None of these (a folder holding other files, a development build) | none: the user folder's `mw1/game`, as before | |

## 3. The checklist

1. **Files that follow the originals into L.**
   - *MechWarrior 3 and Pirate's Moon (found, fixed).* From 1.8.3 and
     pm-v1.4.3 their own start moves their user folder's `install/` into
     their L. `mw1.cfg` still named the old path, which no longer held the
     game, so the Remake cleared it. The family-folder search was skipped,
     because the path was set when it ran. The setup window then asked for
     the game again: a download of hundreds of MB, and the moved copy
     orphaned.
     - **Fix:** a saved path that was a game's `install/` is followed to
       where that game's own `mw3.cfg` says it is now (`follow_install`), and
       the search runs after a path that no longer holds its game is cleared.
       The new path is saved.
     - Test: `mw1_follow_install_reads_a_games_own_cfg`.
   - *MechWarrior (1989) (found, fixed).* The Remake's copy sat in
     `mw1/game`, which the kit's shared-originals search doesn't look in (a
     game folder's or a user folder's `install/`). So MechWarrior 1 Rebuild
     could not take the Remake's copy and fetched its own.
     - **Fix:** from 1.2.1 the copy is `L/install`. The first start moves the
       user folder's `mw1/game` there by the kit's move (a rename, or copied,
       checked, then removed): only our own copy (the marker), only the one
       `mw1.cfg` names, only into a missing or empty folder. Otherwise it
       stays and is read where it is. `mw1.cfg` follows, and each step is
       logged.
     - A launcher's setup ask that writes (`--setup --install`, `--add`,
       `--first-run`) moves it first too.
     - Tests: `mw1_game_folder_takes_the_user_folders_copy` (with a save
       planted), `mw1_game_folder_leaves_what_is_not_ours`.
2. **users-modify in an all-users Setup (found, fixed).** The Remake writes
   `{app}\install` (MechWarrior (1989)'s files) from 1.2.1, nothing else in
   `{app}`. Pirate's Moon's main, run by the Remake with `-nofmv`, converts no
   movies and writes nothing in any game folder.
   - **Fix:** `[Dirs]` `{app}\install`, users-modify for all users, removed
     at uninstall only when empty.
   - **Also (1.2.2):** the copy and the unpack staged beside it
     (`install.copying`, `install.unpacking`), in `{app}`, which only an
     administrator may write, and an elevated run replaced `install\` and lost
     its rights. Now they are put together inside it and put in place there
     (the kit's `stage_folder`/`put_in_folder`). And the Setup writes the game
     folder's mark (`rebuild-game-folder.txt`, `game=mw1`), which a player's
     start could not write in `{app}`. Test:
     `mw1_game_files_fill_a_setups_install_folder_in_place`.
3. **The update backup (found, fixed).** It took Pirate's Moon's set (`pilots`,
   `settings.reg`, `mw3.cfg`, `mw3pm.cfg`, `keys`, `configs`), plus `mw1.cfg`
   and the three slots with their `.prev`.
   - **Fix:** the pre-1.0.2 `mw1save.txt` and `mw1save.prev` are added. A
     copy that skipped versions still has that save until its first start
     moves it.
   - The caches are made again, so they aren't backed up.
   - **Also (found on MechWarrior 3's Setup, the same here):** the Setup run
     the other way (for everyone while installed for just this user, or the
     reverse) made a second copy and a second Apps entry. It is refused with
     plain words now (`RefuseOtherScope`, shared with every family Setup).
4. **old_defaults without a Setup moving them (n/a).** The Remake sets none.
   Its Setup has always installed to `{autopf}\MechWarrior 1 Remake`, and
   that folder is its L (a Setup's folder is, wherever it is). An update
   installs in place, and there is no old default to move from.
5. **Player-placed files (checked).**
   - A player's own MechWarrior (1989) folder, MechWarrior 3 or Pirate's
     Moon is read in place and never moved.
   - The move takes only our marked copy that `mw1.cfg` names.
   - Uninstall removes `{app}\install` only when empty.
   - The folder update keeps `install/`.
   - Nothing of the player's is in L.
   - The launcher's UNINSTALL of a copy it installed removes the copy's
     folder, which is L from 1.2.1. That would take `L/install`: our copy of
     MechWarrior (1989), about 1 MB and fetched again from the catalog, never
     a save. The launcher's own item, as for MechWarrior 3 (mech3-re's audit,
     gap 5).
   - **For the notes:** a copy the player unpacked themselves is theirs to
     delete; their saves and settings are in the user folder and stay there.
6. **The upgrade from 1.2.0 with a save planted.**
   - Here: `mw1_game_folder_takes_the_user_folders_copy` (a 1.2.0 user
     folder, our copy named by `mw1.cfg`, a save in slot 1, a package-like L).
     Afterwards the copy is in `L/install`, `mw1.cfg` names it, the slot
     setting and the other paths are as they were, the save and Pirate's
     Moon's settings are untouched, L is marked `game=mw1`, and a second
     start changes nothing.
   - On the PC (game_setup_cases): the 1.2.0 Setup for all users, then this
     one. A standard user's start writes `{app}\install`, the saves are read,
     and one Apps entry remains.
7. **The shared settle's later fixes (pm main 9e73ec332, merged 2026-11-29).**
   A move's leftover recorded and retried at each start, never a folder moved
   into or out of one holding it, and an earlier game folder's files followed
   into L. In the Remake these act only on folders marked `game=mw1`
   (`game_folder_name()`'s key), never on Pirate's Moon's own folders, whose
   files the Remake reads where Pirate's Moon keeps them.

## 4. Release names

From 1.2.1 the files are `Mech1-Remake-v<v>-win64.zip`,
`Mech1-Remake-Setup-v<v>.exe`, `Mech1-Remake-v<v>-mac.dmg` (the app in a
"MechWarrior 1 Remake" folder) and `Mech1-Remake-v<v>-x86_64.AppImage`
(`mw1_release_files.h`, the catalog's rev 13). Released copies ask for
`MW1-Remake-<tag>-…`: byte copies under those names ride on each release
(mech3-re's `tools/package/old_names.txt`), and the Mac's is its own flat
image. Checked by `mw1_update_files_are_what_packaging_makes`.
