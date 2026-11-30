# The Mech Complex's live 'Mech after a clip (FIXES.md item 157): mw1 with MW1_SCREEN=preview_fit and MW1_MOVIE=1 opens
# the Mech Complex, goes BACK, plays the DropShip's clip a few frames and skips it, opens the Mech Complex again, reads
# the frame back and finds the 'Mech's pixels inside its see-through box ("inside", or OUTSIDE). Each shape on a new
# write dir: a 4K frame in a smaller window (the report's), a 16:9 frame in a window its size, 4:3 in a larger window.
# cmake -DMW1_BIN=<mw1> -DDIR=<scratch dir> -P preview_fit.cmake
cmake_minimum_required(VERSION 3.20)
foreach(shape 4k_small 16x9_same 4x3_large)
  set(wd "${DIR}/${shape}")
  file(REMOVE_RECURSE "${wd}")
  file(MAKE_DIRECTORY "${wd}")
  set(size "")
  if(shape STREQUAL "4k_small")  # mode 16 at 3840x2160, in a 3008x1692 window
    set(mode 10)
    set(size "\"ScreenWidth\"=dword:00000f00\n\"ScreenHeight\"=dword:00000870\n")
    set(window 3008x1692)
  elseif(shape STREQUAL "16x9_same")  # mode 16 at 2000x1125, in a window that size
    set(mode 10)
    set(size "\"ScreenWidth\"=dword:000007d0\n\"ScreenHeight\"=dword:00000465\n")
    set(window 2000x1125)
  else()  # 640x480, in a 1280x960 window
    set(mode 05)
    set(window 1280x960)
  endif()
  file(WRITE "${wd}/settings.reg" "Windows Registry Editor Version 5.00\n\n"
             "[HKEY_CURRENT_USER\\SOFTWARE\\MicroProse\\MechWarrior 3 EP1\\1.0]\n\"InGameVMode\"=dword:000000${mode}\n${size}")
  execute_process(COMMAND ${CMAKE_COMMAND} -E env MW1_SCREEN=preview_fit MW1_MOVIE=1 SDL_AUDIO_DRIVER=dummy
                          "${MW1_BIN}" --write-dir "${wd}" --nosound --hidden --window ${window}
                  RESULT_VARIABLE r OUTPUT_VARIABLE out ERROR_VARIABLE err TIMEOUT 180)
  string(REGEX MATCH "mw1 preview fit: [^\n]*" line "${out}")
  message("${shape}: ${line}")
  if(NOT r EQUAL 0 OR NOT line MATCHES ": inside$")
    if(NOT line)
      set(line "no report")
    endif()
    string(REGEX REPLACE ".*((\n[^\n]*){12})$" "\\1" tail "${out}${err}")
    message(FATAL_ERROR "${shape}: the 'Mech not inside its box after the clip (exit '${r}', ${line}); the run's last lines:${tail}")
  endif()
endforeach()
file(REMOVE_RECURSE "${DIR}")
