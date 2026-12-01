@echo off
rem Builds the package for other players (docs/windows.md, Packaging):
rem On the branch `pm`: build-win\dist\Mech3-PM-<version>-win64\ and its .zip, with mw3pm.exe (no launcher,
rem no movie helpers: PM has no movies). The rest of this note is from MW3's: the
rem 32-bit Indeo helper mw3indeo.exe (the movies through the install's own
rem codec), mw3import.exe (the movies converted when the helper cannot play
rem them, and the disc image's music), every DLL they load (SDL3, SDL3_ttf,
rem SDL3_sound, FFmpeg's, the Visual C++ runtime), README.txt,
rem THIRD-PARTY.txt and the libraries' licence files, and the installer
rem Mech3-PM-Setup-<version>.exe (Inno Setup, tools\windows\installer.iss); <version> is the pm-vX.Y.Z tag without
rem its pm- (2026-11-28: Mech3-PM-v1.4.3-win64.zip), the old names (mw3pm-<tag>-win64.zip, PM-Rebuild-Setup-<tag>.exe)
rem the release's byte copies (tools\package\old_names.txt on main; docs/release.md, Old names).
rem Nothing from the game. Its own build tree, build-win-pkg,
rem configured with MW3_PACKAGE (no development copy of the game in the exes).
rem Usage: tools\windows\package.cmd
setlocal
cd /d "%~dp0\..\.."
for /f "usebackq delims=" %%i in (`"%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do set VS=%%i
if not defined VS (echo No Visual Studio with the C++ tools found. & exit /b 1)
call "%VS%\VC\Auxiliary\Build\vcvars64.bat" >nul || exit /b 1
for /d %%d in (deps\SDL3-3*) do set SDL3_DIR=%CD%\%%d\cmake
rem SDL3_ttf with FreeType 2.14.3, as on the Mac and Linux (tools\windows\build_deps_ttf.cmd; its -VC.zip release's
rem FreeType 2.13.2 draws TTF text a few pixels apart, docs/deps.md).
if not exist deps\ttf\cmake\SDL3_ttfConfig.cmake (echo No deps\ttf: run tools\windows\build_deps_ttf.cmd first. & exit /b 1)
if not exist deps\ttf\share\licenses\freetype-2.14.3\FTL.TXT (echo deps\ttf has no licences: run tools\windows\build_deps_ttf.cmd again. & exit /b 1)
set SDL3_ttf_DIR=%CD%\deps\ttf\cmake
rem The same FreeType for the launcher's RmlUi (linked in, third_party/rmlui).
set Freetype_ROOT=%CD%\deps\ttf
for /d %%d in (deps\SDL3_sound-*) do set SDL3_sound_ROOT=%CD%\%%d
if not defined SDL3_sound_ROOT echo Warning: no deps\SDL3_sound-*: the package's music plays .wav only.
rem SETUP's archives (docs/setup-sources.md): a package always reads them.
if not exist deps\archive\lib\archive.lib (echo No deps\archive: run tools\windows\build_deps_archive.cmd first. & exit /b 1)
if not exist deps\archive\share\licenses\libarchive-3.7.9\COPYING (echo deps\archive has no licences: run tools\windows\build_deps_archive.cmd again. & exit /b 1)

rem The build, from scratch each time so the version and the switches are this checkout's.
if exist build-win-pkg rmdir /s /q build-win-pkg
cmake -S . -B build-win-pkg -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_C_COMPILER=clang-cl -DCMAKE_CXX_COMPILER=clang-cl ^
  -DMW3_PACKAGE=ON "-DSDL3_DIR=%SDL3_DIR%" "-DSDL3_ttf_DIR=%SDL3_ttf_DIR%" || exit /b 1
cmake --build build-win-pkg --target mw3pm || exit /b 1
rem The helper, 32-bit (its own vcvarsall x86, in a child shell).
cmd /c tools\windows\build_indeo.cmd build-win-pkg || exit /b 1

for /f "usebackq delims=" %%v in (`git describe --tags --match "pm-v[0-9]*" --always --dirty 2^>nul`) do set VER=%%v
if not defined VER set VER=dev
set V=%VER:pm-=%
set NAME=Mech3-PM-%V%-win64
set DIST=build-win\dist\%NAME%
if exist "%DIST%" rmdir /s /q "%DIST%"
if exist "build-win\dist\%NAME%.zip" del "build-win\dist\%NAME%.zip"
if exist "build-win\dist\%NAME%-portable.zip" del "build-win\dist\%NAME%-portable.zip"
mkdir "%DIST%\licenses" || exit /b 1

rem The three programs and the DLLs their builds copied beside them.
copy /y build-win-pkg\mw3pm.exe "%DIST%\" >nul || exit /b 1
copy /y build-win-pkg\*.dll "%DIST%\" >nul || exit /b 1
rem The Visual C++ runtime, app-local (a player may not have the redistributable).
for /d %%d in ("%VCToolsRedistDir%x64\Microsoft.VC*.CRT") do (
  for %%f in (msvcp140.dll vcruntime140.dll vcruntime140_1.dll) do if exist "%%d\%%f" copy /y "%%d\%%f" "%DIST%\" >nul
)

rem The read-me, the notices, and each library's own licence files.
copy /y tools\windows\dist\README.txt "%DIST%\" >nul || exit /b 1
rem mw3pm's own find screen (--setup, Shift held, files found elsewhere) is drawn from its document: the launcher's art
rem (ours, assets/launcher: generated, with its prompts).
mkdir "%DIST%\assets\launcher\ui"
copy /y assets\launcher\ui\* "%DIST%\assets\launcher\ui\" >nul || exit /b 1
copy /y assets\launcher\*.png "%DIST%\assets\launcher\" >nul || exit /b 1
copy /y assets\launcher\font.ttf "%DIST%\assets\launcher\" >nul || exit /b 1
copy /y assets\launcher\font_body.ttf "%DIST%\assets\launcher\" >nul || exit /b 1
rem The menu's two sounds (ours: assets\launcher\README.md).
copy /y assets\launcher\click.wav "%DIST%\assets\launcher\" >nul || exit /b 1
copy /y assets\launcher\hover.wav "%DIST%\assets\launcher\" >nul || exit /b 1
copy /y tools\windows\dist\THIRD-PARTY.txt "%DIST%\" >nul || exit /b 1
rem The setup kit's settings file (rekit/settings.h) beside mw3pm.exe, the game's program_dir, so the record lists it.
copy /y assets\setup-kit-settings.json "%DIST%\" >nul || exit /b 1
rem Pirate's Moon's badge for the menu's header (menu_theme in mw3_main.cpp), beside the settings file.
copy /y assets\launcher\badge_pm.png "%DIST%\" >nul || exit /b 1
if exist LICENSE copy /y LICENSE "%DIST%\LICENSE.txt" >nul
rem libarchive, zlib and liblzma: linked into mw3.exe, their licences from
rem tools\windows\build_deps_archive.cmd's prefix; SDL3_ttf's and its FreeType's from build_deps_ttf.cmd's.
for /d %%d in (deps\archive\share\licenses\* deps\ttf\share\licenses\*) do (
  mkdir "%DIST%\licenses\%%~nxd" 2>nul
  copy /y "%%d\*" "%DIST%\licenses\%%~nxd\" >nul || exit /b 1
)
rem The other libraries' release folders (not a -VC.zip SDL3_ttf left in deps\: the package's is deps\ttf's).
for /d %%d in (deps\*) do echo %%~nxd| findstr /i /r /c:"^archive$" /c:"^ttf$" /c:"^SDL3_ttf-" >nul || (
  mkdir "%DIST%\licenses\%%~nxd" 2>nul
  for %%f in ("%%d\LICENSE*" "%%d\COPYING*" "%%d\README-SDL.txt") do copy /y "%%f" "%DIST%\licenses\%%~nxd\" >nul
)
for /d %%d in ("%DIST%\licenses\*") do dir /b /a-d "%%d" >nul 2>nul || echo Warning: no licence file found for %%~nxd: copy it into licenses\%%~nxd by hand.
mkdir "%DIST%\assets\fonts"
copy /y assets\fonts\*.ttf "%DIST%\assets\fonts\" >nul || exit /b 1
mkdir "%DIST%\licenses\liberation"
copy /y assets\fonts\Liberation-OFL.txt "%DIST%\licenses\liberation\OFL.txt" >nul || exit /b 1
mkdir "%DIST%\licenses\anton"
copy /y assets\fonts\Anton-OFL.txt "%DIST%\licenses\anton\OFL.txt" >nul || exit /b 1
mkdir "%DIST%\licenses\pl_mpeg"
copy /y third_party\pl_mpeg\README.md "%DIST%\licenses\pl_mpeg\" >nul || exit /b 1
mkdir "%DIST%\licenses\enet"
copy /y third_party\enet\LICENSE "%DIST%\licenses\enet\" >nul || exit /b 1
mkdir "%DIST%\licenses\miniupnpc"
copy /y third_party\miniupnpc\LICENSE "%DIST%\licenses\miniupnpc\" >nul || exit /b 1
mkdir "%DIST%\licenses\imgui"
copy /y third_party\imgui\LICENSE.txt "%DIST%\licenses\imgui\" >nul || exit /b 1
mkdir "%DIST%\licenses\saira-condensed"
copy /y assets\launcher\font-OFL.txt "%DIST%\licenses\saira-condensed\OFL.txt" >nul || exit /b 1
mkdir "%DIST%\licenses\rmlui"
copy /y third_party\rmlui\LICENSE.txt "%DIST%\licenses\rmlui\" >nul || exit /b 1
copy /y third_party\rmlui\Include\RmlUi\Core\Containers\LICENSE.txt "%DIST%\licenses\rmlui\LICENSE-containers.txt" >nul || exit /b 1
mkdir "%DIST%\licenses\miniz"
copy /y extern\re-setup-kit\third_party\miniz\LICENSE "%DIST%\licenses\miniz\" >nul || exit /b 1

rem Every DLL the programs load is in the folder or part of Windows; no game file is.
powershell -NoProfile -ExecutionPolicy Bypass -File tools\windows\check_dist.ps1 "%DIST%" || exit /b 1

rem The record of the folder's files for the in-game menu's CHECK MY FILES (the kit's files_manifest.ps1: no Python
rem here), before the zip and the setup are made from it; the setup's own uninstaller is not in it.
powershell -NoProfile -ExecutionPolicy Bypass -File extern\re-setup-kit\tools\files_manifest.ps1 "%DIST%" || exit /b 1
findstr /l /c:"  setup-kit-settings.json" "%DIST%\rebuild-files.sha256" >nul || (echo the record does not list setup-kit-settings.json & exit /b 1)
findstr /l /c:"  badge_pm.png" "%DIST%\rebuild-files.sha256" >nul || (echo the record does not list badge_pm.png & exit /b 1)
tar -a -c -f "build-win\dist\%NAME%.zip" -C build-win\dist "%NAME%" || exit /b 1
rem The portable zip for people, <zip>-portable.zip (rekit/portable.h): the same folder with portable.txt, which keeps
rem the player's files in user-data beside the programs. The usual zip above stays unmarked: it is the one every
rem updater fetches, and released ones would take the mark (docs/windows.md, Packaging). Its name never ends in
rem -win64.zip (launchers up to 2.3.3 update themselves from any such zip). The mark is never recorded
rem (files_manifest) and goes again before the Setup is made from this folder.
copy /y tools\windows\dist\portable.txt "%DIST%\portable.txt" >nul || exit /b 1
tar -a -c -f "build-win\dist\%NAME%-portable.zip" -C build-win\dist "%NAME%" || exit /b 1
del "%DIST%\portable.txt" || exit /b 1

rem The installer, Mech3-PM-Setup-<version>.exe (tools\windows\installer.iss),
rem with Inno Setup's compiler: iscc on the PATH (scoop's shim), else its usual folders.
set ISCC=
for %%i in (iscc.exe) do if not "%%~$PATH:i"=="" set "ISCC=%%~$PATH:i"
for %%d in ("%LOCALAPPDATA%\Programs\Inno Setup 7" "%LOCALAPPDATA%\Programs\Inno Setup 6" "%ProgramFiles(x86)%\Inno Setup 7" "%ProgramFiles(x86)%\Inno Setup 6" "%ProgramFiles%\Inno Setup 7") do (
  if not defined ISCC if exist "%%~d\ISCC.exe" set "ISCC=%%~d\ISCC.exe"
)
if not defined ISCC (
  echo Warning: Inno Setup's ISCC.exe not found, so no installer was made ^(docs/windows.md, Packaging^).
  goto :done
)
"%ISCC%" /Qp "/DAppVersion=%VER%" "/DFileVersion=%V%" "/DDist=%CD%\%DIST%" "/O%CD%\build-win\dist" tools\windows\installer.iss || exit /b 1
echo Setup:   build-win\dist\Mech3-PM-Setup-%V%.exe

:done
echo Package: %DIST%
echo Zip:     build-win\dist\%NAME%.zip
echo Portable: build-win\dist\%NAME%-portable.zip
