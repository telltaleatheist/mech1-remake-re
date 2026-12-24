# The Remake serves its own setup (mw3-re's docs/launcher-split.md a5, 2026-11-26): MechWarrior (1989)'s files through
# `mw1 --setup <ask>` (mw1_recipe.h), on stand-in BTECH.EXE folders as test_mw1_files lays them out: the game's folder,
# any file in it and a folder one or two above it found, a file beside it not; MechWarrior 3 refused in its words; an
# install copied into <write dir>/mw1/game and saved as mw1_game=, NEV_UNIV.EXE (a tool beside the game) left out of it
# and of a download, a --folder left out; our copy in place and found by
# the search; a download unpacked (only the game's folder), a damaged or wrong one refused with the copy as it was; a
# folder there we did not make never replaced. The status says setup 2 (it answers --shared too: the kit's served_setup, 2026-11-28) and takes the launcher's --with for its needs;
# since b5 its needs are the other two games (never in its missing: a need given that does not hold its game is only
# logged), its own state, where and missing MechWarrior (1989)'s files', with its user folder and play 1. Without a user folder (a system that names none) the setup refuses in words.
# cmake -DMW1_BIN=<mw1> -DDIR=<scratch> [-DMW3=<MW3 install> -DPM=<PM install>] -P mw1_setup.cmake
cmake_minimum_required(VERSION 3.20)
set(failed)
file(REMOVE_RECURSE "${DIR}")
set(wd "${DIR}/wd")
set(game "${DIR}/dos/MECHWAR")
set(ours "${wd}/mw1/game")
file(WRITE "${game}/btech.exe" "first")  # any case
file(WRITE "${game}/MW_MAIN.EXE" "main")
file(WRITE "${game}/SOUNDS/A.VOC" "voc")
file(WRITE "${game}/NEV_UNIV.EXE" "tool")  # not the game's: left out of the copy and the unpacking
file(WRITE "${DIR}/dos/other/readme.txt" "notes")

# ask(name want-exit regex args...): mw1 on the scratch write dir; its last line (the done) must match.
function(ask name want regex)
  execute_process(COMMAND "${MW1_BIN}" ${ARGN} --write-dir "${wd}" RESULT_VARIABLE r OUTPUT_VARIABLE out ERROR_VARIABLE err
                  TIMEOUT 120)
  string(STRIP "${out}" out)
  string(REGEX REPLACE ".*\n" "" last "${out}")
  message("${name}: exit ${r}; ${last}")
  if(NOT r EQUAL want OR NOT last MATCHES "${regex}")
    set(failed ${failed} "${name}" PARENT_SCOPE)
  endif()
endfunction()
# expect(name <if() condition>): variables named, not quoted, so if() reads them.
function(expect name)
  if(NOT (${ARGN}))
    message("${name}: not so")
    set(failed ${failed} "${name}" PARENT_SCOPE)
  endif()
endfunction()

ask(status 0 "\"state\": \"missing\", \"missing\": \\[\"MechWarrior \\(1989\\)\"\\]}.*\"needs\": \\[\"mech3-pm\", \"mech3\"\\], \"setup\": 2, \"user\": \"${wd}\", \"play\": 1}$" --status)
# A setup verb this program doesn't know (a newer launcher's): the kit's refusal, never a start of the game.
ask(unknown_verb 2 "\"ok\": false, \"summary\": \"not a setup this game answers\"}$" --setup --a-later-verb)
# An older launcher's --with mech1 still names the 1989 files: ready on them, the other two (needs) not in missing.
ask(status_with_mw1 0 "\"state\": \"ready\", \"where\": \"${game}\"}" --status --with "mech1=${game}")
# A need given that does not hold its game: logged, never in missing.
execute_process(COMMAND "${MW1_BIN}" --status --with "mech3=${DIR}/nowhere" --with "mech1=${game}" --write-dir "${wd}"
                RESULT_VARIABLE r OUTPUT_VARIABLE out ERROR_VARIABLE err TIMEOUT 120)
message("status_bad_need: exit ${r}; ${err}")
if(NOT r EQUAL 0 OR NOT out MATCHES "\"state\": \"ready\", \"where\": \"[^\"]*\"}" OR NOT err MATCHES "--with mech3=.*nowhere does not hold MechWarrior 3")
  set(failed ${failed} status_bad_need)
endif()
if(MW3 AND PM AND EXISTS "${MW3}/zbd/reader.zbd" AND EXISTS "${PM}/zbd/reader.zbd")
  ask(status_with_all 0 "\"state\": \"ready\", \"where\": \"${game}\"}" --status --with "mech3-pm=${PM}" --with "mech3=${MW3}" --with "mech1=${game}")
  ask(status_with_needs 0 "\"state\": \"missing\", \"missing\": \\[\"MechWarrior \\(1989\\)\"\\]}" --status --with "mech3-pm=${PM}" --with "mech3=${MW3}")
  ask(mw3_refused 2 "\"ok\": false, \"summary\": \"This is MechWarrior 3, one of the other games" --setup --look "${MW3}")
endif()
ask(describe 0 "\"ok\": true, \"into\": \"${ours}\", \"title\": \"MechWarrior \\(1989\\)\"" --setup --describe)
ask(look_folder 0 "\"ok\": true, \"path\": \"${game}\", \"words\": \"MechWarrior \\(1989\\)'s folder.\"" --setup --look "${game}")
ask(look_file_in_it 0 "\"ok\": true, \"path\": \"${game}\"" --setup --look "${game}/MW_MAIN.EXE")
ask(look_above 0 "\"ok\": true, \"path\": \"${game}\"" --setup --look "${DIR}/dos")
ask(look_two_above 0 "\"ok\": true, \"path\": \"${game}\"" --setup --look "${DIR}")
ask(look_beside 2 "\"ok\": false, \"summary\": \"No copy of MechWarrior \\(1989\\) was found in readme.txt.\"" --setup --look "${DIR}/dos/other/readme.txt")
expect(looks_write_nothing NOT EXISTS ${wd})

# An install: copied into our folder, saved, the --folder left out (nothing made there).
ask(install 0 "\"ok\": true, .*\"where\": \"${ours}\", \"summary\": \"MechWarrior \\(1989\\) is in ${ours}.\"" --setup --install "${DIR}/dos" --folder "${DIR}/elsewhere")
file(STRINGS "${wd}/mw1.cfg" cfg REGEX "^mw1_game=")
set(want "mw1_game=${ours}")
expect(install_saved cfg STREQUAL want)
expect(no_folder_claimed NOT EXISTS ${DIR}/elsewhere)
file(READ "${ours}/SOUNDS/A.VOC" voc)
expect(install_whole voc STREQUAL "voc" AND NOT EXISTS ${ours}.copying)
expect(install_leaves_out_the_tool NOT EXISTS ${ours}/NEV_UNIV.EXE AND EXISTS ${ours}/MW_MAIN.EXE)
ask(status_installed 0 "\"state\": \"ready\", \"where\": \"${ours}\"}" --status)
# Again (BT-200, the kit's): a file the player added stays in its place, one they changed goes to "kept files", said.
file(WRITE "${ours}/SOUNDS/MINE.VOC" "mine")
file(WRITE "${ours}/SOUNDS/A.VOC" "my voc")
ask(install_again 0 "\"ok\": true, .*\"summary\": \"MechWarrior \\(1989\\) is in ${ours}. 1 file of yours is kept in ${ours}/kept files.\"" --setup --install "${DIR}/dos")
file(READ "${ours}/SOUNDS/MINE.VOC" mine)
file(READ "${ours}/SOUNDS/A.VOC" voc)
set(kept_voc "")
if(EXISTS "${ours}/kept files/SOUNDS/A.VOC")
  file(READ "${ours}/kept files/SOUNDS/A.VOC" kept_voc)
endif()
expect(again_keeps_the_players mine STREQUAL "mine" AND voc STREQUAL "voc" AND kept_voc STREQUAL "my voc")
file(REMOVE_RECURSE "${ours}/kept files" "${ours}/SOUNDS/MINE.VOC")
file(REMOVE_RECURSE "${DIR}/dos")  # the original deleted: ours plays on
ask(own_in_place 0 "\"ok\": true, \"in_place\": true, \"path\": \"${ours}\"" --setup --look "${ours}/btech.exe")
ask(search 0 "\"ok\": true, \"path\": \"${ours}\"" --setup --search)

# A download: only the game's folder unpacked, replacing our copy whole.
file(WRITE "${DIR}/z/MechWarrior (1989)/MW/BTECH.EXE" "second")
file(WRITE "${DIR}/z/MechWarrior (1989)/readme.txt" "notes")
file(WRITE "${DIR}/z/MechWarrior (1989)/MW/MW_MAIN.EXE" "main")
file(WRITE "${DIR}/z/MechWarrior (1989)/MW/nev_univ.exe" "tool")  # any case
execute_process(COMMAND ${CMAKE_COMMAND} -E tar cf "${DIR}/mw.zip" --format=zip "MechWarrior (1989)" WORKING_DIRECTORY "${DIR}/z")
ask(download 0 "\"ok\": true, .*\"words\": \"A download of MechWarrior \\(1989\\).\", \"where\": \"${ours}\"" --setup --install "${DIR}/mw.zip")
file(READ "${ours}/BTECH.EXE" exe)
expect(download_taken exe STREQUAL "second" AND NOT EXISTS ${ours}/readme.txt AND NOT EXISTS ${ours}/SOUNDS)
expect(download_leaves_out_the_tool NOT EXISTS ${ours}/nev_univ.exe AND NOT EXISTS ${ours}/NEV_UNIV.EXE AND EXISTS ${ours}/MW_MAIN.EXE)
# Damaged (cut short) and wrong (no BTECH.EXE): refused, our copy as it was.
# Cut from a zip of a 4 KB BTECH.EXE alone, so the cut falls inside the game's own entry.
string(RANDOM LENGTH 4096 big)
file(WRITE "${DIR}/c/MechWarrior (1989)/MW/BTECH.EXE" "${big}")
execute_process(COMMAND ${CMAKE_COMMAND} -E tar cf "${DIR}/whole.zip" --format=zip "MechWarrior (1989)" WORKING_DIRECTORY "${DIR}/c")
execute_process(COMMAND sh -c "head -c 300 '${DIR}/whole.zip' > '${DIR}/cut.zip'")
ask(damaged 2 "\"ok\": false, .*\"summary\": \"That download is damaged" --setup --install "${DIR}/cut.zip")
file(WRITE "${DIR}/w/MW3/Mech3.exe" "mw3")
execute_process(COMMAND ${CMAKE_COMMAND} -E tar cf "${DIR}/wrong.zip" --format=zip MW3 WORKING_DIRECTORY "${DIR}/w")
ask(wrong 2 "\"ok\": false, \"summary\": \"No copy of MechWarrior \\(1989\\) was found in wrong.zip" --setup --install "${DIR}/wrong.zip")
file(READ "${ours}/BTECH.EXE" exe)
expect(refusals_keep_ours exe STREQUAL "second" AND NOT EXISTS ${ours}.unpacking)

# A folder at our place that we did not make: never replaced.
set(wd "${DIR}/wd2")
file(WRITE "${wd}/mw1/game/mine.txt" "the player's")
ask(not_ours 2 "\"ok\": false, .*not one the launcher made" --setup --install "${DIR}/mw.zip")
file(READ "${wd}/mw1/game/mine.txt" mine)
set(want "the player's")
expect(not_ours_kept mine STREQUAL want AND NOT EXISTS ${wd}/mw1.cfg)

# No user folder (Linux with neither XDG_DATA_HOME nor HOME; the Mac's and Windows' always name one): refused in words,
# nothing written.
if(UNIX AND NOT APPLE)
  execute_process(COMMAND env -u HOME -u XDG_DATA_HOME "${MW1_BIN}" --setup --install "${DIR}/mw.zip" RESULT_VARIABLE r
                  OUTPUT_VARIABLE out ERROR_QUIET TIMEOUT 120)
  string(STRIP "${out}" out)
  message("no_folder: exit ${r}; ${out}")
  if(NOT r EQUAL 2 OR NOT out MATCHES "\"ok\": false, \"summary\": \"The data folder cannot be used.\"}$")
    set(failed ${failed} no_folder)
  endif()
endif()

# Original files another family game holds (2026-11-28; the kit's shared originals): `--setup --shared` copies MechWarrior
# 1 Rebuild's install made from the catalog's 1989 zip, each file checked against the list both games ship. None there:
# said, nothing made. One that is not the zip's files: refused, nothing made. MW1_1989_DIR (the zip's MECHWAR folder,
# unpacked, NEV_UNIV.EXE out) given: copied into our folder, marked ours, saved.
set(home "${DIR}/home")
set(shared_wd "${DIR}/shared-wd")
set(rebuild "${home}/Applications/BattleTech/MechWarrior 1 Rebuild")
file(MAKE_DIRECTORY "${home}/Applications")
function(shared name want regex)
  execute_process(COMMAND ${CMAKE_COMMAND} -E env "HOME=${home}" "XDG_DATA_HOME=${home}/share" "APPDATA=${home}/Roaming"
                          "LOCALAPPDATA=${home}/Local" "REKIT_APPLICATIONS=${home}/Applications" RE_KIT_TEST=1
                          "${MW1_BIN}" --setup --shared --write-dir "${shared_wd}"
                  RESULT_VARIABLE r OUTPUT_VARIABLE out ERROR_VARIABLE err TIMEOUT 120)
  string(STRIP "${out}" out)
  string(REGEX REPLACE ".*\n" "" last "${out}")
  message("${name}: exit ${r}; ${last}")
  if(NOT r EQUAL want OR NOT last MATCHES "${regex}")
    set(failed ${failed} "${name}" PARENT_SCOPE)
  endif()
endfunction()
shared(shared_none 2 "\"ok\": false, \"summary\": \"no other game holds these original files\"}$")
file(WRITE "${rebuild}/rebuild-game-folder.txt" "game=mw1r\n")
file(WRITE "${rebuild}/install/BTECH.EXE" "not the zip's")
file(WRITE "${rebuild}/install/rebuild-source.txt"
     "sha256=4a021357987a77b8d81f55b63a3f5bfc2719cf921803f499a83015884ab4e2c2\nname=MechWarrior_1989.zip\n")
shared(shared_not_the_zips 2 "\"ok\": false, \"summary\": \".*MechWarrior 1 Rebuild/install: [^\"]* is missing\"}$")
expect(shared_refused_makes_nothing NOT EXISTS ${shared_wd}/mw1/game AND NOT EXISTS ${shared_wd}/mw1/game.part)
if(DEFINED ENV{MW1_1989_DIR} AND EXISTS "$ENV{MW1_1989_DIR}/BTECH.EXE")
  file(REMOVE_RECURSE "${rebuild}/install")
  file(COPY "$ENV{MW1_1989_DIR}/" DESTINATION "${rebuild}/install")
  file(WRITE "${rebuild}/install/rebuild-source.txt"
       "sha256=4a021357987a77b8d81f55b63a3f5bfc2719cf921803f499a83015884ab4e2c2\nname=MechWarrior_1989.zip\n")
  shared(shared_copied 0 "\"ok\": true, .*\"where\": \"${shared_wd}/mw1/game\", \"summary\": \"copied from ")
  file(STRINGS "${shared_wd}/mw1.cfg" cfg REGEX "^mw1_game=")
  set(want "mw1_game=${shared_wd}/mw1/game")
  expect(shared_saved cfg STREQUAL want)
  expect(shared_ours EXISTS ${shared_wd}/mw1/game/mw3-launcher-unpacked.txt AND EXISTS ${shared_wd}/mw1/game/rebuild-source.txt)
  expect(shared_real_copy EXISTS ${shared_wd}/mw1/game/BTECH.EXE AND EXISTS ${rebuild}/install/BTECH.EXE)
else()
  message("shared_copied: skipped (MW1_1989_DIR names no unpacked MECHWAR folder)")
endif()

# Other games' files (2026-11-28; the kit's needs): a start of its own reads MechWarrior 3 where the family keeps it
# (<root>/MechWarrior 3/install), never copied; Pirate's Moon missing opens WHAT MECHWARRIOR 1 REMAKE NEEDS (a test run
# downloads nothing); a picked folder holding MechWarrior 3 is refused for Pirate's Moon by the Remake's own installer,
# and no Pirate's Moon folder is left behind. The MechWarrior 3 stand-in is a reader.zbd whose last 12 bytes say MW3
# (pm::install_kind reads only those).
function(has name text)
  string(FIND "${needs_out}" "${text}" at)
  if(at EQUAL -1)
    message("${name}: no \"${text}\"")
    set(failed ${failed} "${name}" PARENT_SCOPE)
  endif()
endfunction()
block()
  set(nhome "${DIR}/needs-home")
  set(nroot "${nhome}/Applications/BattleTech")
  file(REMOVE_RECURSE "${nhome}" "${DIR}/needs-wd")
  file(WRITE "${nroot}/rebuild-games.txt" "# A rebuild's games.\n")
  file(WRITE "${nroot}/MechWarrior 3/rebuild-game-folder.txt" "game=mw3\n")
  file(MAKE_DIRECTORY "${nroot}/MechWarrior 3/install/zbd")
  execute_process(COMMAND sh -c "printf 'ZBD\\000\\000\\000\\000\\000\\001\\000\\000\\000\\000\\000\\000\\000' > '${nroot}/MechWarrior 3/install/zbd/reader.zbd'")
  file(WRITE "${DIR}/needs-1989/BTECH.EXE" "MZ")
  execute_process(COMMAND ${CMAKE_COMMAND} -E env "HOME=${nhome}" "XDG_DATA_HOME=${nhome}/share" "APPDATA=${nhome}/Roaming"
                          "LOCALAPPDATA=${nhome}/Local" "REKIT_APPLICATIONS=${nhome}/Applications" RE_KIT_TEST=1 MW1_NO_DEV_GAMES=1
                          SDL_VIDEO_DRIVER=dummy SDL_AUDIO_DRIVER=dummy REKIT_SETUP_FRAMES=60 REKIT_SETUP_NEEDS=row1:folder
                          "REKIT_SETUP_PICKER=path:${nroot}/MechWarrior 3/install"
                          "${MW1_BIN}" --with "mech1=${DIR}/needs-1989" --write-dir "${DIR}/needs-wd"
                  RESULT_VARIABLE r OUTPUT_VARIABLE needs_out ERROR_VARIABLE err TIMEOUT 300)
  expect(needs_exit r EQUAL 0)
  has(needs_mw3_found "setup: needs: MechWarrior 3 found at ${nroot}/MechWarrior 3/install")
  has(needs_rows "setup: screen needs: DOWNLOAD, SEARCH AGAIN, PICK A FOLDER, PICK A FILE, PLAY, QUIT")
  has(needs_pm_row "setup: row Pirate's Moon: missing, not found on this computer (no download in a test run)")
  has(needs_pm_refused "setup: needs: Pirate's Moon not installed: ")
  expect(needs_nothing_left NOT EXISTS "${nroot}/Pirate's Moon")
  # The found one saved where it is (the start saves what it finds); the refused pick never.
  file(STRINGS "${DIR}/needs-wd/mw1.cfg" cfg)
  set(want_mw3 "mw3_install=${nroot}/MechWarrior 3/install")
  list(FIND cfg "${want_mw3}" mw3_line)
  expect(needs_saved_in_place NOT mw3_line EQUAL -1)
  list(FILTER cfg INCLUDE REGEX "^install=")  # Pirate's Moon's line
  list(LENGTH cfg pm_lines)
  expect(needs_refused_not_saved pm_lines EQUAL 0)
  if(failed)
    message("${needs_out}")
  endif()
  set(failed ${failed} PARENT_SCOPE)
endblock()

# BT-244: MechWarrior 3 set up by the Remake from a disc whose cue has a track the game can't play: the setup ends on the
# words, once, then the start goes on; the next start says nothing. The disc: an image of the 1.2 patch's cabinet.
file(GLOB patch_cab "${MW3}/../patch-1.2/*/data1.cab")
find_program(BSDTAR bsdtar)
if(MW3 AND PM AND patch_cab AND BSDTAR AND EXISTS "${PM}/zbd/reader.zbd")
  block()
    set(nhome "${DIR}/left-home")
    set(nroot "${nhome}/Applications/BattleTech")
    get_filename_component(patch "${patch_cab}" DIRECTORY)
    file(WRITE "${nroot}/rebuild-games.txt" "# A rebuild's games.\n")
    file(WRITE "${nroot}/Pirate's Moon/rebuild-game-folder.txt" "game=pm\n")
    file(COPY "${PM}/zbd/reader.zbd" DESTINATION "${nroot}/Pirate's Moon/install/zbd")
    file(WRITE "${DIR}/left-1989/BTECH.EXE" "MZ")
    file(COPY "${patch}/data1.cab" "${patch}/data1.hdr" DESTINATION "${DIR}/left-disc")
    execute_process(COMMAND "${BSDTAR}" -cf d.iso --format=iso9660 data1.cab data1.hdr WORKING_DIRECTORY "${DIR}/left-disc")
    file(WRITE "${DIR}/left-disc/t2.flac" "fLaC and more")
    file(WRITE "${DIR}/left-disc/t3.ape" "MAC and more")
    file(WRITE "${DIR}/left-disc/x.cue" "FILE \"d.iso\" BINARY\n  TRACK 01 MODE1/2048\n    INDEX 01 00:00:00\nFILE \"t2.flac\" WAVE\n  TRACK 02 AUDIO\n"
         "    INDEX 01 00:00:00\nFILE \"t3.ape\" WAVE\n  TRACK 03 AUDIO\n    INDEX 01 00:00:00\n")
    set(said "Music track 3 is an APE file, which this game can't play. It was left out.")
    foreach(start first next)
      execute_process(COMMAND ${CMAKE_COMMAND} -E env "HOME=${nhome}" "XDG_DATA_HOME=${nhome}/share" "APPDATA=${nhome}/Roaming"
                              "LOCALAPPDATA=${nhome}/Local" "REKIT_APPLICATIONS=${nhome}/Applications" RE_KIT_TEST=1 MW1_NO_DEV_GAMES=1
                              MW3_START_ONLY=1 SDL_VIDEO_DRIVER=dummy SDL_AUDIO_DRIVER=dummy REKIT_SETUP_FRAMES=600
                              REKIT_SETUP_NEEDS=row0:file "REKIT_SETUP_PICKER=path:${DIR}/left-disc/x.cue"
                              "${MW1_BIN}" --with "mech1=${DIR}/left-1989" --write-dir "${DIR}/left-wd"
                      RESULT_VARIABLE r OUTPUT_VARIABLE needs_out ERROR_VARIABLE err TIMEOUT 300)
      string(REGEX MATCHALL "Music track 3 is an APE file, which this game can't play" times "${needs_out}${err}")
      list(LENGTH times times)
      message("left_out, the ${start} start: exit ${r}, said ${times}")
      expect(left_exit_${start} r EQUAL 0)
      has(left_goes_on_${start} "start only: install ")
      if(start STREQUAL "first")
        expect(left_said_once times EQUAL 1)
        has(left_screen "setup: screen said: OK")
        has(left_words "setup: warning MechWarrior 3: ${said}")
      else()
        expect(left_not_again times EQUAL 0)
      endif()
    endforeach()
    expect(left_flac_taken EXISTS "${nroot}/MechWarrior 3/music/track02.flac")
    set(failed ${failed} PARENT_SCOPE)
  endblock()
else()
  message("left_out: skipped (no game copies, patch or bsdtar)")
endif()

if(failed)
  message(FATAL_ERROR "mw1setup failed: ${failed}")
endif()
message("mw1setup: all passed")
