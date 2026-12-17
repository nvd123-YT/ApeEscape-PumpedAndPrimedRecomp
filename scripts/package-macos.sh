#!/usr/bin/env bash
# Builds the macOS .app, .zip and .dmg from a finished native build.
# usage: scripts/package-macos.sh <toolkit-dir> <build-dir> <out-dir> [game-name]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
src="${1:?toolkit dir}"
build="${2:?build dir}"
out="${3:?output dir}"
name="${4:-apepumped}"

arch="$(uname -m)"
app="$out/Ape Escape Pumped and Primed.app"
game="$app/Contents/Resources/Game"
stage="$out/mac-stage"
rm -rf "$app" "$stage"
mkdir -p "$app/Contents/MacOS" "$game"

cp "$build/ps2run" "$game/ps2run"
cp "$src/games/$name/disc/SLUS_210.96" "$game/SLUS_210.96"
cp "$ROOT/recomplauncher.json" "$game/recomplauncher.json"

sdl_load="$(otool -L "$game/ps2run" | sed -n 's/^[[:space:]]*\(.*libSDL2[^ ]*\.dylib\) (.*$/\1/p' | head -1)"
test -n "$sdl_load"
sdl_name="$(basename "$sdl_load")"
sdl_source=""
case "$sdl_load" in
  /*) if [ -f "$sdl_load" ]; then sdl_source="$sdl_load"; fi ;;
esac
if [ -z "$sdl_source" ]; then
  sdl_prefix="${SDL2_PREFIX:-}"
  if [ -z "$sdl_prefix" ] && command -v sdl2-config >/dev/null 2>&1; then sdl_prefix="$(sdl2-config --prefix)"; fi
  if [ -z "$sdl_prefix" ] && command -v brew >/dev/null 2>&1; then sdl_prefix="$(brew --prefix sdl2)"; fi
  if [ -z "$sdl_prefix" ] && [ -d "$HOME/Tools/SDL2-install" ]; then sdl_prefix="$HOME/Tools/SDL2-install"; fi
  if [ -n "$sdl_prefix" ] && [ -d "$sdl_prefix/lib" ]; then
    sdl_source="$(find -L "$sdl_prefix/lib" -maxdepth 1 -name "$sdl_name" -type f -print -quit 2>/dev/null || true)"
    if [ -z "$sdl_source" ]; then
      sdl_source="$(find -L "$sdl_prefix/lib" -maxdepth 1 -name 'libSDL2*.dylib' -type f -print -quit 2>/dev/null || true)"
      if [ -n "$sdl_source" ]; then sdl_name="$(basename "$sdl_source")"; fi
    fi
  fi
fi
if [ -z "$sdl_source" ] || [ ! -f "$sdl_source" ]; then
  echo "SDL2 library ($sdl_name) not found. Set SDL2_PREFIX to the SDL2 install folder." >&2
  exit 1
fi
if otool -L "$sdl_source" 2>/dev/null | grep -q 'sdl2-compat'; then
  echo "$sdl_source is the Homebrew sdl2-compat shim, which needs SDL3 at runtime and fails on Macs without it." >&2
  echo "Build real SDL2 2.32.x from https://github.com/libsdl-org/SDL/releases and set SDL2_PREFIX to that install folder." >&2
  exit 1
fi
echo "Bundling SDL2: $sdl_source"
cp -L "$sdl_source" "$game/$sdl_name"
install_name_tool -change "$sdl_load" "@executable_path/$sdl_name" "$game/ps2run"

cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>ApeEscapePumpedAndPrimed</string>
<key>CFBundleIdentifier</key><string>com.nvdemu.apeescape.pumpedandprimed.recomp</string>
<key>CFBundleName</key><string>Ape Escape Pumped and Primed</string>
<key>CFBundleDisplayName</key><string>Ape Escape: Pumped &amp; Primed</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1.0.0</string>
<key>CFBundleShortVersionString</key><string>1.0.0</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST

xcrun clang++ -std=c++20 -O2 -mmacosx-version-min=13.0 -fobjc-arc -framework Cocoa "$ROOT/packaging/macos_launcher.mm" \
  -o "$app/Contents/MacOS/ApeEscapePumpedAndPrimed"
chmod +x "$app/Contents/MacOS/ApeEscapePumpedAndPrimed"
codesign --force --deep --sign - "$app"

mkdir -p "$stage"
cp -R "$app" "$stage/"
cp "$ROOT/recomplauncher.json" "$stage/recomplauncher.json"
cp "$ROOT/README.md" "$stage/README.md"

zip="$out/ApeEscape-PumpedAndPrimed-macOS-$arch.zip"
rm -f "$zip"
(cd "$stage" && zip -qry "$zip" "Ape Escape Pumped and Primed.app" recomplauncher.json README.md)

dmg="$out/ApeEscape-PumpedAndPrimed-macOS-$arch.dmg"
rm -f "$dmg"
hdiutil create -volname "Ape Escape Pumped and Primed" -srcfolder "$stage" -ov -format UDZO "$dmg" >/dev/null
rm -rf "$stage"
echo "macOS package ready: $zip and $dmg"
