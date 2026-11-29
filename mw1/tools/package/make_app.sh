#!/bin/bash
# MechWarrior 1 Remake alone, for the Mac: "MechWarrior 1 Remake.app" and its DMG, the package the launcher's
# INSTALL / UPDATE downloads from this repo's Releases (DEPLOY.md). mw1 is the app's executable, mw1data/ in
# Contents/Resources (where SDL_GetBasePath points mw1, as in the combined package), the engine's stand-in fonts in
# Resources/assets/fonts, the libraries it loads in Contents/Frameworks with their paths rewritten to @rpath, its
# own bundle id, every binary signed and the DMG notarized (below). A package build (MW3_PACKAGE: no development game paths). Nothing from
# any game. PM's own tools/macos/make_app.sh is left as it is, so merges from mech3-pm-re never meet this file.
#
#   mw1/tools/package/make_app.sh                    run from the repo root; Homebrew's libraries (not for release)
#   mw1/tools/package/make_app.sh --deps [PREFIX]    the release form: universal (arm64, x86_64), macOS 12 and
#        later, against tools/deps/build_deps.sh mac's libraries (default build-deps/mac/prefix)
#
# Signing (2026-11-26: releases are Developer ID signed and notarized) is the setup kit's
# (extern/re-setup-kit/tools/macos/sign_notarize.sh, its header and README), from the environment, so no name or
# team is ever in the repo: RE_SIGN_IDENTITY (the keychain's Developer ID Application identity, its name or SHA-1;
# unset: ad hoc), RE_NOTARY_PROFILE (a notarytool keychain profile), RE_ALLOW_UNSIGNED=1 for a build that will not be
# notarized (refused without it, so an unnotarized DMG never reaches a release). The MW3_ names are read too.
#
# Out: build-mw1-mac/dist/MechWarrior 1 Remake.app, build-mw1-mac/dist/Mech1-Remake-<vX.Y.Z>-mac.dmg (the app inside a
# "MechWarrior 1 Remake" folder: dragged anywhere, that folder is the game's folder L, kit DESIGN.md, Where a game
# lives) and MW1-Remake-<mw1-vX.Y.Z>-mac.dmg (the same signed app, flat: the old name released copies' updates ask for,
# which they can only take flat; tools/package/old_names.py on mech3-re keeps it as it is)
set -euo pipefail
cd "$(dirname "$0")/../../.."
SIGNER=extern/re-setup-kit/tools/macos/sign_notarize.sh
DEPS=""
while [ $# -gt 0 ]; do
  case "$1" in
    --deps) if [ $# -gt 1 ] && [ "${2#--}" = "$2" ]; then DEPS="$(cd "$2" && pwd)"; shift 2
            else DEPS="$PWD/build-deps/mac/prefix"; shift; fi ;;
    *) echo "unknown option $1" >&2; exit 2 ;;
  esac
done
if [ -n "$DEPS" ] && [ ! -d "$DEPS/lib" ]; then echo "no $DEPS/lib: run tools/deps/build_deps.sh mac first" >&2; exit 1; fi
# Notarized, or said why not, before anything is built.
[ -x "$SIGNER" ] || { echo "no $SIGNER: git submodule update --init" >&2; exit 1; }
"$SIGNER" check >/dev/null  # refused here unless it will be notarized or RE_ALLOW_UNSIGNED=1
if [ -z "$DEPS" ]; then
  echo "note: Homebrew's libraries (this Mac's macOS, arm64 only): not for release" >&2
fi
NAME="MechWarrior 1 Remake"
BUNDLE_ID="com.owenmorgan.mw1remake"  # its own, so it never replaces MW3's or Pirate's Moon's
VER="$(git describe --tags --match 'mw1-v[0-9]*' --always --dirty)"
V="${VER#mw1-}"  # the new names' version (mw1_release_files.h)
OUT=build-mw1-mac/dist
APP="$OUT/$NAME.app"

# The build, from scratch.
BUILD=build-mw1-mac/build
rm -rf "$BUILD"
CONF=(-G Ninja -DCMAKE_BUILD_TYPE=Release -DMW3_PACKAGE=ON -DMW3_BUILD_MW1=ON)
if [ -n "$DEPS" ]; then
  CONF+=(-DCMAKE_PREFIX_PATH="$DEPS" -DCMAKE_OSX_ARCHITECTURES="arm64;x86_64" -DCMAKE_OSX_DEPLOYMENT_TARGET=12.0)
  export PKG_CONFIG_LIBDIR="$DEPS/lib/pkgconfig"
fi
cmake -S . -B "$BUILD" "${CONF[@]}" >/dev/null
cmake --build "$BUILD" --target mw1 > build-mw1-mac/build.log 2>&1 ||
  { grep -E -B2 -A8 "error|FAILED" build-mw1-mac/build.log | tail -40 >&2; echo "mw1 did not build: build-mw1-mac/build.log" >&2; exit 1; }
[ -x "$BUILD/mw1" ] && [ -f "$BUILD/mw1data/zbd/mw1image.zbd" ] || { echo "mw1 or its mw1data was not built in $BUILD" >&2; exit 1; }

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Frameworks" "$APP/Contents/Resources"
cp "$BUILD/mw1" "$APP/Contents/MacOS/mw1"
cp -R "$BUILD/mw1data" "$APP/Contents/Resources/mw1data"

# Every library outside the system, followed through the ones they load (as PM's make_app.sh does).
python3 - "$APP" "$DEPS" <<'EOF'
import glob, os, shutil, subprocess, sys
app = sys.argv[1]
prefix = sys.argv[2] if len(sys.argv) > 2 else ''
exes = [os.path.join(app, 'Contents/MacOS', n) for n in ('mw1',)]
exes = [e for e in exes if os.path.exists(e)]
fw = os.path.join(app, 'Contents/Frameworks')
def deps(f):
    out = subprocess.run(['otool', '-L', f], capture_output=True, text=True, check=True).stdout.splitlines()
    # A universal file's list has a "<file> (architecture x):" header per arch.
    return sorted({l.strip().split(' (')[0] for l in out if l.startswith(('\t', ' '))})
def foreign(p):
    if prefix and p.startswith('@rpath/'):  # build_deps.sh's libraries are named @rpath/<file>
        return True
    return not (p.startswith('/System/') or p.startswith('/usr/lib/') or p.startswith('@'))
def licences(real, name):
    dst = os.path.join(app, 'Contents/Resources/licenses', name)
    if prefix:
        # From the source tree it was built from (build-deps/mac/work/src/<name>-<version>).
        stem = name.split('.')[0].removeprefix('lib')
        srcs = [d for d in glob.glob(os.path.join(os.path.dirname(prefix), 'work/src/*'))
                if os.path.basename(d).lower().startswith(stem.lower() + '-')]
        if stem.startswith('av') or stem.startswith('sw'):
            srcs = glob.glob(os.path.join(os.path.dirname(prefix), 'work/src/ffmpeg-*'))
        if stem == 'SDL3_ttf':  # FreeType is built into it
            srcs += glob.glob(os.path.join(os.path.dirname(prefix), 'work/src/freetype-*'))
        for d in srcs:
            for n in os.listdir(d):
                if n.upper().startswith(('LICEN', 'COPYING')) and os.path.isfile(os.path.join(d, n)):
                    sub = os.path.join(dst, os.path.basename(d))
                    os.makedirs(sub, exist_ok=True)
                    shutil.copy2(os.path.join(d, n), sub)
            # FreeType's LICENSE.TXT points to the FTL it is used under.
            ftl = os.path.join(d, 'docs', 'FTL.TXT')
            if os.path.isfile(ftl):
                shutil.copy2(ftl, os.path.join(dst, os.path.basename(d)))
        return
    # Its licence files, from its keg (Cellar/<formula>/<version>/).
    keg = os.path.dirname(os.path.dirname(real))
    lic = os.path.join(app, 'Contents/Resources/licenses', os.path.basename(os.path.dirname(keg)))
    os.makedirs(lic, exist_ok=True)
    for n in os.listdir(keg):
        if n.upper().startswith(('LICEN', 'COPYING')):
            shutil.copy2(os.path.join(keg, n), lic)
# Homebrew's own libraries can name each other @rpath/<file> (brotli does):
# found beside the library that loads them, or in Homebrew's lib.
origin = {}
def brew_rpath(f, d):
    if prefix or not d.startswith('@rpath/'):
        return None
    for lib in (origin.get(f, ''), '/opt/homebrew/lib', '/usr/local/lib'):
        c = os.path.join(lib, os.path.basename(d)) if lib else ''
        if c and os.path.exists(c):
            return c
    return None
copied, todo = {}, list(exes)
while todo:
    f = todo.pop()
    for d in deps(f):
        found = brew_rpath(f, d)
        if (foreign(d) or found) and d not in copied:
            name = os.path.basename(d)
            dst = os.path.join(fw, name)
            if not os.path.exists(dst):
                src = found or (os.path.join(prefix, 'lib', name) if d.startswith('@rpath/') else d)
                if not os.path.exists(src):
                    sys.exit(f'{d}: not in {prefix}/lib')
                real = os.path.realpath(src)
                shutil.copy2(real, dst)
                origin[dst] = os.path.dirname(real)
                os.chmod(dst, 0o644)
                licences(real, name)
            copied[d] = name
            todo.append(dst)
for f in exes + [os.path.join(fw, n) for n in set(copied.values())]:
    args = []
    for d in deps(f):
        if d in copied:
            args += ['-change', d, '@rpath/' + copied[d]]
    if f not in exes:
        args += ['-id', '@rpath/' + os.path.basename(f)]
    if args:
        subprocess.run(['install_name_tool'] + args + [f], check=True, stderr=subprocess.DEVNULL)
# Only the bundle's rpath: a build against a prefix keeps its absolute lib path.
for exe in exes:
    lc = subprocess.run(['otool', '-l', exe], capture_output=True, text=True, check=True).stdout.split('\n')
    stale = {lc[i + 2].strip().split(' ')[1] for i, l in enumerate(lc) if 'cmd LC_RPATH' in l}  # each arch lists it
    for path in sorted(p for p in stale):
        subprocess.run(['install_name_tool', '-delete_rpath', path, exe], check=True)
    subprocess.run(['install_name_tool', '-add_rpath', '@executable_path/../Frameworks', exe], check=True)
def outside(p):
    return not (p.startswith('/System/') or p.startswith('/usr/lib/') or p.startswith('@'))
left = [d for f in exes + [os.path.join(fw, n) for n in set(copied.values())] for d in deps(f) if outside(d)]
if left:
    sys.exit('still outside the bundle: ' + ', '.join(sorted(set(left))))
print(f'{len(set(copied.values()))} libraries bundled:', ' '.join(sorted(set(copied.values()))))
EOF

# The icon: the launcher's MW1 badge at each iconset size.
ICONSET="build-mw1-mac/mw1.iconset"
rm -rf "$ICONSET" && mkdir -p "$ICONSET"
for n in 16 32 128 256 512; do
  sips -z "$n" "$n" assets/launcher/badge_mw1.png --out "$ICONSET/icon_${n}x${n}.png" >/dev/null
  sips -z "$((2 * n))" "$((2 * n))" assets/launcher/badge_mw1.png --out "$ICONSET/icon_${n}x${n}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/mw1.icns"

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>$NAME</string>
  <key>CFBundleDisplayName</key><string>$NAME</string>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleExecutable</key><string>mw1</string>
  <key>CFBundleIconFile</key><string>mw1</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VER</string>
  <key>CFBundleVersion</key><string>$VER</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>LSMinimumSystemVersion</key><string>$(otool -l "$APP/Contents/MacOS/mw1" | awk '/LC_BUILD_VERSION/{b=1} b&&/minos/{print $2; exit}')</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.games</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>LSArchitecturePriority</key><array><string>arm64</string></array>
  <key>NSHumanReadableCopyright</key><string>A fan remake; MechWarrior is a trademark of its owners. Needs your own copies of MechWarrior (1989), MechWarrior 3 and Pirate's Moon.</string>
</dict>
</plist>
EOF

# The read-me and the notices: MW1's own, and the engine's (its libraries and fonts).
cp mw1/dist/README-MW1.txt "$APP/Contents/Resources/README.txt"
cp mw1/dist/THIRD-PARTY-MW1.txt "$APP/Contents/Resources/THIRD-PARTY-MW1.txt"
cp tools/macos/THIRD-PARTY.txt "$APP/Contents/Resources/THIRD-PARTY.txt"
# The setup kit's settings (the report page, the catalogs; rekit/settings.h) in program_dir, Contents/Resources.
cp assets/setup-kit-settings.json "$APP/Contents/Resources/setup-kit-settings.json"
cp assets/launcher/badge_mw1.png "$APP/Contents/Resources/badge_mw1.png"  # the menu's medallion, beside it
if [ -f LICENSE ]; then cp LICENSE "$APP/Contents/Resources/LICENSE.txt"; fi
mkdir -p "$APP/Contents/Resources/assets/fonts" "$APP/Contents/Resources/licenses/liberation" "$APP/Contents/Resources/licenses/anton"
cp assets/fonts/*.ttf "$APP/Contents/Resources/assets/fonts/"
cp assets/fonts/Liberation-OFL.txt "$APP/Contents/Resources/licenses/liberation/OFL.txt"
cp assets/fonts/Anton-OFL.txt "$APP/Contents/Resources/licenses/anton/OFL.txt"
# The engine's find screen (mw1 --setup) is drawn from its document: the launcher's art (the engine's own) in Resources, SDL's
# base path.
mkdir -p "$APP/Contents/Resources/assets/launcher/ui" "$APP/Contents/Resources/licenses/saira-condensed" "$APP/Contents/Resources/licenses/rmlui"
cp assets/launcher/ui/* "$APP/Contents/Resources/assets/launcher/ui/"
cp assets/launcher/*.png assets/launcher/font.ttf assets/launcher/font_body.ttf "$APP/Contents/Resources/assets/launcher/"
cp assets/launcher/font-OFL.txt "$APP/Contents/Resources/licenses/saira-condensed/OFL.txt"
cp third_party/rmlui/LICENSE.txt "$APP/Contents/Resources/licenses/rmlui/"
cp third_party/rmlui/Include/RmlUi/Core/Containers/LICENSE.txt "$APP/Contents/Resources/licenses/rmlui/LICENSE-containers.txt"
if [ -n "$DEPS" ]; then
  [ -d "$DEPS/share/licenses" ] || { echo "no licences in $DEPS/share/licenses: run tools/deps/build_deps.sh mac again" >&2; exit 1; }
  cp -R "$DEPS/share/licenses/." "$APP/Contents/Resources/licenses/"
  # FreeType's, the version and the place THIRD-PARTY.txt says: an older prefix, or one without its source trees
  # (work/src), left it out and the package was made all the same.
  FTL="$APP/Contents/Resources/licenses/libSDL3_ttf.0.dylib/freetype-2.14.3/FTL.TXT"
  [ -s "$FTL" ] || { echo "no FreeType licence in the app ($FTL): run tools/deps/build_deps.sh mac again" >&2; exit 1; }
fi

# The record of the app's files for the in-game menu's CHECK MY FILES (the kit's tools/files_manifest.py), at
# Contents/Resources/rebuild-files.sha256 (program_dir), covering Resources only, as MechWarrior 3's make_app.sh does:
# codesign seals the rest and rewrites each Mach-O, so any in Resources is left out. Written before signing so the seal
# covers it.
LEAVE=()
while IFS= read -r -d '' f; do
  [[ "$(file -b "$f")" == Mach-O* ]] && LEAVE+=(--leave-out "$(basename "$f")")
done < <(find "$APP/Contents/Resources" -type f -print0)
python3 -I extern/re-setup-kit/tools/files_manifest.py "$APP/Contents/Resources" ${LEAVE[@]+"${LEAVE[@]}"} || exit 1  # bash 3.2: an empty array is unbound under set -u
if ! grep -q '  setup-kit-settings.json$' "$APP/Contents/Resources/rebuild-files.sha256"; then
  echo "the record does not list setup-kit-settings.json" >&2; exit 1
fi
# Signing (the kit's script): every Mach-O inside first (the libraries), then the app, whose own executable, mw1, is
# signed with it. tools/macos/mw3.entitlements grants nothing.
"$SIGNER" app "$APP" --entitlements tools/macos/mw3.entitlements
# Notarized and stapled before any image is made of it, so the folder image's app carries its ticket too
# (2026-11-29: it shipped unstapled when the app was stapled only after the first image's notarization).
"$SIGNER" notarize "$APP"
[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Contents/Info.plist")" = mw1 ] || { echo "the app does not start mw1" >&2; exit 1; }
PROGRAMS="mw1"
# The smoke (2026-11-29): every program in the app starts as signed and answers --version, and the games --status
# with a scratch write dir (nothing of the player's read or written). Run from an unlaunched ditto copy whose code
# directory hash is the app's, never the app itself: a notarized bundle that has been launched can't be stapled
# (stapler Error 73), and the images below staple it again.
cdhash() { codesign -dvvv "$1" 2>&1 | sed -n 's/^CDHash=//p'; }
SMOKE=$(mktemp -d "${TMPDIR:-/tmp}/mw1-smoke.XXXXXX")
ditto "$APP" "$SMOKE/app.app"
WANT=$(cdhash "$APP")
[ -n "$WANT" ] && [ "$(cdhash "$SMOKE/app.app")" = "$WANT" ] || { echo "smoke: the copy is not signed as the app is" >&2; rm -rf "$SMOKE"; exit 1; }
for p in $PROGRAMS; do
  BIN="$SMOKE/app.app/Contents/MacOS/$p"
  ( cd "$SMOKE" && HOME="$SMOKE/home" SDL_AUDIO_DRIVER=dummy SDL_VIDEO_DRIVER=dummy "$BIN" --version ) > "$SMOKE/$p.version" 2>&1 \
    || { echo "smoke: $p --version failed:" >&2; tail -20 "$SMOKE/$p.version" >&2; rm -rf "$SMOKE"; exit 1; }
  case "$p" in mw3|mw3pm|mw1)
    mkdir -p "$SMOKE/wd-$p"
    ( cd "$SMOKE" && HOME="$SMOKE/home" SDL_AUDIO_DRIVER=dummy SDL_VIDEO_DRIVER=dummy "$BIN" --status --write-dir "$SMOKE/wd-$p" ) \
      > "$SMOKE/$p.status" 2>&1 || { echo "smoke: $p --status failed:" >&2; tail -20 "$SMOKE/$p.status" >&2; rm -rf "$SMOKE"; exit 1; }
    grep -q '"game"' "$SMOKE/$p.status" || { echo "smoke: $p --status said no status:" >&2; tail -20 "$SMOKE/$p.status" >&2; rm -rf "$SMOKE"; exit 1; } ;;
  esac
  echo "smoke: $p as signed: $(head -1 "$SMOKE/$p.version")"
done
rm -rf "$SMOKE"
[ -f "$APP/Contents/Resources/mw1data/zbd/mw1image.zbd" ] || { echo "no mw1data in the app" >&2; exit 1; }
case "$VER" in *-dirty) echo "warning: $VER: a dirty tree, not for release" >&2 ;; esac

# The DMGs: the app (in its folder, or flat for the old name) and a link to Applications.
make_dmg() {  # <dmg> folder|flat
  local dmg="$1" layout="$2" stage="build-mw1-mac/dmg"
  rm -rf "$stage" "$dmg" && mkdir -p "$stage"
  if [ "$layout" = folder ]; then mkdir -p "$stage/$NAME" && cp -R "$APP" "$stage/$NAME/"; else cp -R "$APP" "$stage/"; fi
  ln -s /Applications "$stage/Applications"
  cp mw1/dist/README-MW1.txt "$stage/Read me.txt"
  # No local path or user name in anything shipped.
  python3 -I tools/deps/check_paths.py "$stage" || exit 1
  hdiutil create -volname "$NAME" -srcfolder "$stage" -ov -format UDZO "$dmg" >/dev/null
  # The DMG signed; when notarizing, its ticket stapled to it and to the app here, Gatekeeper's verdict on both, and
  # a rejection stops the build with Apple's log (the kit's script).
  "$SIGNER" dmg "$dmg" "$APP"
  echo "DMG: $dmg"
}
make_dmg "$OUT/Mech1-Remake-$V-mac.dmg" folder
make_dmg "$OUT/MW1-Remake-$VER-mac.dmg" flat  # the old name, for released updaters
echo "App: $APP"
