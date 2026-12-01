#!/bin/bash
# On the branch `pm`: builds "Pirate's Moon.app" and its DMG (docs/macos.md), mw3pm alone, no launcher:
# a package build (MW3_PACKAGE: no development copy of the game in it), the
# libraries it loads copied into Contents/Frameworks with their paths
# rewritten to @rpath, the icon, Info.plist, every binary signed, then the
# DMG, signed, notarized and stapled (docs/macos.md, Signing).
#
#   tools/macos/make_app.sh                          run from the repo root
#   tools/macos/make_app.sh --deps                   the release form: universal
#        (arm64, x86_64), macOS 12 and later, against the libraries
#        tools/deps/build_deps.sh mac built (build-deps/mac/prefix), not Homebrew's
#
# Signing (2026-11-26: releases are Developer ID signed and notarized) is the setup kit's
# (extern/re-setup-kit/tools/macos/sign_notarize.sh, its header and README), from the environment, so no
# name or team is ever in the repo:
#   RE_SIGN_IDENTITY    the keychain's "Developer ID Application: ..." identity (its name or SHA-1), the
#                       hardened runtime and a secure timestamp. Unset: ad hoc.
#   RE_NOTARY_PROFILE   a notarytool keychain profile (xcrun notarytool store-credentials): the DMG
#                       notarized, its ticket stapled, Gatekeeper's verdict checked.
#   RE_ALLOW_UNSIGNED=1 a build that will not be notarized goes on (development builds, install_app.sh);
#                       refused without it, so an unnotarized DMG never reaches a release.
#   The MW3_SIGN_IDENTITY, MW3_NOTARY_PROFILE and MW3_ALLOW_UNSIGNED names are read too.
#   --identity "<IDENTITY>" is RE_SIGN_IDENTITY given on the command line.
#
# Out: build-mac/dist/Pirate's Moon.app and
#      build-mac/dist/Mech3-PM-<version>-mac.dmg (the game's folder) and PM-Rebuild-<git describe>-mac.dmg (its old
#      name, a flat image for released updaters; docs/release.md, Old names)
set -euo pipefail
cd "$(dirname "$0")/../.."
SIGNER=extern/re-setup-kit/tools/macos/sign_notarize.sh
DEPS=""
while [ $# -gt 0 ]; do
  case "$1" in
    --identity) export RE_SIGN_IDENTITY="${2:?--identity needs a name}"; shift 2 ;;
    --deps) DEPS="$PWD/build-deps/mac/prefix"; shift ;;
    *) echo "unknown option $1" >&2; exit 2 ;;
  esac
done
if [ -n "$DEPS" ] && [ ! -d "$DEPS/lib" ]; then echo "no $DEPS: run tools/deps/build_deps.sh mac first" >&2; exit 1; fi
# Notarized, or said why not, before anything is built.
[ -x "$SIGNER" ] || { echo "no $SIGNER: git submodule update --init" >&2; exit 1; }
MODE=$("$SIGNER" check)  # refused here unless it will be notarized or RE_ALLOW_UNSIGNED=1
NOTARIZE=0; [ "$MODE" = notarize ] && NOTARIZE=1
if [ -z "$DEPS" ]; then
  echo "note: Homebrew's libraries (this Mac's macOS, arm64 only); THIRD-PARTY.txt describes the --deps build: not for release" >&2
fi
NAME="Pirate's Moon"  # the app as installed (CFBundleName, the display name); the DMG is Mech3-PM-
BUNDLE_ID="com.owenmorgan.mw3pmrebuild"  # its own, so it does not replace MW3's
VER="$(git describe --tags --match 'pm-v[0-9]*' --always --dirty)"
V="${VER#pm-}"  # the new names' version, without the tag's prefix (pm-v1.4.3: v1.4.3)
OUT=build-mac/dist
APP="$OUT/$NAME.app"

# The build, from scratch, as package.cmd does on Windows.
rm -rf build-mac-pkg
CONF=(-G Ninja -DCMAKE_BUILD_TYPE=Release -DMW3_PACKAGE=ON)
if [ -n "$DEPS" ]; then
  CONF+=(-DCMAKE_PREFIX_PATH="$DEPS" -DCMAKE_OSX_ARCHITECTURES="arm64;x86_64" -DCMAKE_OSX_DEPLOYMENT_TARGET=12.0)
  export PKG_CONFIG_LIBDIR="$DEPS/lib/pkgconfig"  # its FFmpeg, not Homebrew's
fi
cmake -S . -B build-mac-pkg "${CONF[@]}" >/dev/null
cmake --build build-mac-pkg --target mw3pm >/dev/null

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Frameworks" "$APP/Contents/Resources"
# PM's package has no launcher for now: mw3pm is the app's executable (the combined package is a later decision).
cp build-mac-pkg/mw3pm "$APP/Contents/MacOS/mw3pm"
# mw3pm's own find screen (--setup, Shift held, files found elsewhere) is drawn from its document: the launcher's art
# (ours) in Resources, SDL's base path. Without assets/launcher/ui it cannot be drawn (1.5.0).
mkdir -p "$APP/Contents/Resources/assets/launcher/ui"
cp assets/launcher/ui/* "$APP/Contents/Resources/assets/launcher/ui/"
cp assets/launcher/*.png assets/launcher/font.ttf assets/launcher/font_body.ttf assets/launcher/click.wav assets/launcher/hover.wav "$APP/Contents/Resources/assets/launcher/"

# Every library outside the system, followed through the ones they load:
# copied by their real file, named by their install name's file, and every
# reference to them rewritten to @rpath/<that name>.
python3 - "$APP" "$DEPS" <<'EOF'
import glob, os, shutil, subprocess, sys
app = sys.argv[1]
prefix = sys.argv[2] if len(sys.argv) > 2 else ''
exes = [os.path.join(app, 'Contents/MacOS', n) for n in ('mw3pm',)]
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

# The icon: make_icon.py's drawing at each iconset size.
ICONSET="build-mac/mw3.iconset"
rm -rf "$ICONSET" && mkdir -p "$ICONSET"
python3 - "$ICONSET" <<'EOF'
import sys, pathlib, importlib.util
spec = importlib.util.spec_from_file_location('make_icon', 'tools/windows/make_icon.py')
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
out = pathlib.Path(sys.argv[1])
for n in (16, 32, 128, 256, 512):
    (out / f'icon_{n}x{n}.png').write_bytes(m.png(n))
    (out / f'icon_{n}x{n}@2x.png').write_bytes(m.png(2 * n))
EOF
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/mw3.icns"

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>$NAME</string>
  <key>CFBundleDisplayName</key><string>$NAME</string>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>LSHasLocalizedDisplayName</key><true/>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleExecutable</key><string>mw3pm</string>
  <key>CFBundleIconFile</key><string>mw3</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VER</string>
  <key>CFBundleVersion</key><string>$VER</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>LSMinimumSystemVersion</key><string>$(otool -l "$APP/Contents/MacOS/mw3pm" | awk '/LC_BUILD_VERSION/{b=1} b&&/minos/{print $2; exit}')</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.games</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>LSArchitecturePriority</key><array><string>arm64</string></array>
  <key>NSHumanReadableCopyright</key><string>A fan rebuild; MechWarrior is a trademark of its owners. Needs your own copy of MechWarrior 3.</string>
</dict>
</plist>
EOF

# The name shown (Finder, Dock, Launchpad, the menu bar): Pirate's Moon alone keeps its own (main's combined package
# shows BattleTech; 2026-11-20).
SHOWN="$NAME"
mkdir -p "$APP/Contents/Resources/en.lproj"
printf 'CFBundleName = "%s";\nCFBundleDisplayName = "%s";\n' "$SHOWN" "$SHOWN" > "$APP/Contents/Resources/en.lproj/InfoPlist.strings"

# The read-me and the notices beside the program: its first-open paragraph the notarized build's or the other's.
mkdir -p build-mac
python3 -I - "$NOTARIZE" tools/macos/README.txt build-mac/README.txt <<'PY'
import sys
want = '[notarized]' if sys.argv[1] == '1' else '[unsigned]'
out, keep = [], True
for line in open(sys.argv[2]).read().splitlines(keepends=True):
    tag = line.strip()
    if tag in ('[notarized]', '[unsigned]', '[end]'):
        keep = tag in (want, '[end]')
        continue
    if keep:
        out.append(line)
open(sys.argv[3], 'w').write(''.join(out))
PY
cp build-mac/README.txt "$APP/Contents/Resources/README.txt"
if [ -f LICENSE ]; then cp LICENSE "$APP/Contents/Resources/LICENSE.txt"; fi
mkdir -p "$APP/Contents/Resources/assets/fonts" "$APP/Contents/Resources/licenses/liberation" "$APP/Contents/Resources/licenses/anton"
cp assets/fonts/*.ttf "$APP/Contents/Resources/assets/fonts/"
cp assets/fonts/Liberation-OFL.txt "$APP/Contents/Resources/licenses/liberation/OFL.txt"
cp assets/fonts/Anton-OFL.txt "$APP/Contents/Resources/licenses/anton/OFL.txt"
mkdir -p "$APP/Contents/Resources/licenses/saira-condensed"
cp assets/launcher/font-OFL.txt "$APP/Contents/Resources/licenses/saira-condensed/OFL.txt"
mkdir -p "$APP/Contents/Resources/licenses/rmlui"
cp third_party/rmlui/LICENSE.txt "$APP/Contents/Resources/licenses/rmlui/"
cp third_party/rmlui/Include/RmlUi/Core/Containers/LICENSE.txt "$APP/Contents/Resources/licenses/rmlui/LICENSE-containers.txt"
cp tools/macos/THIRD-PARTY.txt "$APP/Contents/Resources/THIRD-PARTY.txt"
# The setup kit's settings file (rekit/settings.h), in the game's program_dir (Contents/Resources), so the record
# below lists it.
cp assets/setup-kit-settings.json "$APP/Contents/Resources/setup-kit-settings.json"
# Pirate's Moon's badge for the menu's header (menu_theme in mw3_main.cpp), beside the settings file.
cp assets/launcher/badge_pm.png "$APP/Contents/Resources/badge_pm.png"
# libarchive, zlib and liblzma: linked in with --deps (build_deps.sh keeps
# their licences in the prefix); Homebrew's libarchive is a dylib, its
# licences copied with it above.
if [ -n "$DEPS" ]; then
  [ -d "$DEPS/share/licenses/libarchive-3.7.9" ] || { echo "no licences in $DEPS/share/licenses: run tools/deps/build_deps.sh mac again" >&2; exit 1; }
  cp -R "$DEPS/share/licenses/." "$APP/Contents/Resources/licenses/"
  # FreeType's, the version and the place THIRD-PARTY.txt says: an older prefix, or one without its source trees
  # (work/src), left it out and the package was made all the same.
  FTL="$APP/Contents/Resources/licenses/libSDL3_ttf.0.dylib/freetype-2.14.3/FTL.TXT"
  [ -s "$FTL" ] || { echo "no FreeType licence in the app ($FTL): run tools/deps/build_deps.sh mac again" >&2; exit 1; }
fi

# Signing (the kit's script): every Mach-O inside first (the libraries), then the app, whose own executable,
# mw3pm, is signed with it. tools/macos/mw3.entitlements grants nothing: the app needs no exception.
# The record of the app's files for the in-game menu's CHECK MY FILES (the kit's tools/files_manifest.py), at
# Contents/Resources/rebuild-files.sha256 (the games' program_dir) and covering Resources only: codesign refuses a
# plain file at the top of Contents ("code object is not signed at all"), and the app's signature already seals
# Info.plist and the Mach-Os (codesign rewrites each one, so a record could never match them). Written before signing
# so the seal covers it; any Mach-O in Resources is left out too.
LEAVE=()
while IFS= read -r -d '' f; do
  [[ "$(file -b "$f")" == Mach-O* ]] && LEAVE+=(--leave-out "$(basename "$f")")
done < <(find "$APP/Contents/Resources" -type f -print0)
python3 -I extern/re-setup-kit/tools/files_manifest.py "$APP/Contents/Resources" ${LEAVE[@]+"${LEAVE[@]}"} || exit 1  # bash 3.2: an empty array is unbound under set -u
if ! grep -q '  setup-kit-settings.json$' "$APP/Contents/Resources/rebuild-files.sha256"; then
  echo "the record does not list setup-kit-settings.json" >&2; exit 1
fi
if ! grep -q '  badge_pm.png$' "$APP/Contents/Resources/rebuild-files.sha256"; then
  echo "the record does not list badge_pm.png" >&2; exit 1
fi
"$SIGNER" app "$APP" --entitlements tools/macos/mw3.entitlements
# Notarized and stapled before any image is made of it, so the folder image's app carries its ticket too
# (2026-11-29: it shipped unstapled when the app was stapled only after the first image's notarization).
"$SIGNER" notarize "$APP"
# The package carries mw3pm as the app's executable.
for p in mw3pm; do [ -x "$APP/Contents/MacOS/$p" ] || { echo "no $p in the app" >&2; exit 1; }; done
[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Contents/Info.plist")" = mw3pm ] || { echo "the app does not start the launcher" >&2; exit 1; }
PROGRAMS="mw3pm"
# The smoke (2026-11-29): every program in the app starts as signed and answers --version, and the games --status
# with a scratch write dir (nothing of the player's read or written). Run from an unlaunched ditto copy whose code
# directory hash is the app's, never the app itself: a notarized bundle that has been launched can't be stapled
# (stapler Error 73), and the images below staple it again.
cdhash() { codesign -dvvv "$1" 2>&1 | sed -n 's/^CDHash=//p'; }
SMOKE=$(mktemp -d "${TMPDIR:-/tmp}/mw3pm-smoke.XXXXXX")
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

# The DMG: the app and a link to Applications, compressed, signed. Mech3-PM (2026-11-28; the kit's DESIGN.md, Release
# file names) ships the game's folder, "Pirate's Moon/Pirate's Moon.app", so the folder dragged to Applications is the
# game's (Where a game lives); Read me.txt and the Applications link stay at the image's root. Released kits' updates
# take only an app at the root, so the old-name copy (PM-Rebuild-, tools/package/old_names.txt on main) is its own
# flat image of the same signed app, never a byte copy of the new one.
make_dmg() {  # <dmg> folder|flat
  local dmg="$1" layout="$2" stage="build-mac/dmg"
  rm -rf "$stage" "$dmg" && mkdir -p "$stage"
  if [ "$layout" = folder ]; then mkdir -p "$stage/$NAME" && cp -R "$APP" "$stage/$NAME/"; else cp -R "$APP" "$stage/"; fi
  ln -s /Applications "$stage/Applications"
  cp build-mac/README.txt "$stage/Read me.txt"
  # No local path or user name in anything shipped (release.md, Privacy).
  python3 -I tools/deps/check_paths.py "$stage" || exit 1
  hdiutil create -volname "$NAME" -srcfolder "$stage" -ov -format UDZO "$dmg" >/dev/null
  # The DMG signed; when notarizing, its ticket stapled to it and to the app here, Gatekeeper's verdict on both, and
  # a rejection stops the build with Apple's log (the kit's script).
  "$SIGNER" dmg "$dmg" "$APP"
  echo "DMG: $dmg"
}
make_dmg "$OUT/Mech3-PM-$V-mac.dmg" folder
make_dmg "$OUT/PM-Rebuild-$VER-mac.dmg" flat  # the old name, for released updaters
echo "App: $APP"
