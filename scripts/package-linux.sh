#!/usr/bin/env bash
# Builds the Linux tar.gz from a finished native build.
# usage: scripts/package-linux.sh <toolkit-dir> <build-dir> <out-dir> [game-name]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
src="${1:?toolkit dir}"
build="${2:?build dir}"
out="${3:?output dir}"
name="${4:-apepumped}"

stage="$out/linux-stage/Ape Escape Pumped and Primed"
rm -rf "$out/linux-stage"
mkdir -p "$stage"

cp "$build/ps2run" "$stage/ps2run"
cp "$src/games/$name/disc/SLUS_210.96" "$stage/SLUS_210.96"
cp "$ROOT/packaging/linux-launcher.sh" "$stage/ApeEscape-PumpedAndPrimed.sh"
chmod +x "$stage/ApeEscape-PumpedAndPrimed.sh" "$stage/ps2run"
cp "$ROOT/recomplauncher.json" "$stage/recomplauncher.json"
cp "$ROOT/README.md" "$stage/README.md"

sdl_source="$(ldd "$build/ps2run" | awk '/libSDL2/{print $3; exit}')"
if [ -z "$sdl_source" ] || [ ! -f "$sdl_source" ]; then
  sdl_source="$(find /usr/lib /usr/lib64 /usr/lib/x86_64-linux-gnu -maxdepth 2 -name 'libSDL2-2.0.so.0' -print -quit 2>/dev/null || true)"
fi
test -f "$sdl_source"
cp -L "$sdl_source" "$stage/libSDL2-2.0.so.0"

tarball="$out/ApeEscape-PumpedAndPrimed-linux-x86_64.tar.gz"
rm -f "$tarball"
tar -czf "$tarball" -C "$out/linux-stage" "Ape Escape Pumped and Primed"
rm -rf "$out/linux-stage"
echo "Linux package ready: $tarball"
