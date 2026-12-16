#!/usr/bin/env bash
# Builds the recompiled game and packages it for this system from your own ISO.
# usage: bash scripts/build-local.sh "/path/to/Ape Escape - Pumped & Primed (USA).iso"
set -euo pipefail

if [ -z "${BASH_VERSION:-}" ] || [ "${BASH_VERSINFO:-0}" -lt 4 ]; then
  echo "This script needs Bash 4 or newer (macOS: brew install bash, then run it with that bash)." >&2
  exit 1
fi

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
UPSTREAM="https://github.com/exoteric33/ps2-native-recomp.git"
COMMIT="841a53b29175dbf2d118addd7a65ae274e521634"
NAME="apepumped"
ISO="${1:-}"
if [ -z "$ISO" ] || [ ! -f "$ISO" ]; then
  echo "usage: bash scripts/build-local.sh \"/path/to/Ape Escape - Pumped & Primed (USA).iso\"" >&2
  exit 2
fi
ISO="$(cd "$(dirname "$ISO")" && pwd)/$(basename "$ISO")"

for tool in git cmake ninja python3 sdl2-config; do
  command -v "$tool" >/dev/null 2>&1 || { echo "Missing tool: $tool. Install it first (macOS: brew install cmake ninja sdl2; Linux: build-essential cmake ninja-build python3 libsdl2-dev)." >&2; exit 1; }
done
if ! command -v clang++ >/dev/null 2>&1 && ! command -v g++ >/dev/null 2>&1; then
  echo "Missing a C++ compiler (clang++ or g++)." >&2
  exit 1
fi

WORK="${PS2_WORK:-$ROOT/.work}"
SRC="$WORK/ps2-native-recomp"
mkdir -p "$WORK"
if [ ! -d "$SRC/.git" ]; then
  git clone --filter=blob:none "$UPSTREAM" "$SRC"
fi
git -C "$SRC" fetch --quiet origin "$COMMIT" || true
git -C "$SRC" checkout --quiet --force "$COMMIT"
git -C "$SRC" reset --hard --quiet "$COMMIT"
git -C "$SRC" clean -fdq
for patch in "$ROOT"/patches/*.patch; do
  [ -e "$patch" ] || continue
  git -C "$SRC" apply "$patch"
done

cd "$SRC"
bash scripts/setup.sh --native-only
PS2_JOBS="${PS2_JOBS:-3}" bash scripts/port.sh "$NAME" "$ISO" --native-only --widescreen

OUT="$ROOT/dist"
mkdir -p "$OUT"
case "$(uname -s)" in
  Darwin)
    bash "$ROOT/scripts/package-macos.sh" "$SRC" "$SRC/build/native-$NAME" "$OUT" "$NAME"
    ;;
  Linux)
    bash "$ROOT/scripts/package-linux.sh" "$SRC" "$SRC/build/native-$NAME" "$OUT" "$NAME"
    ;;
  *)
    echo "Build finished. Run: $SRC/build/native-$NAME/ps2run $SRC/games/$NAME/disc/SLUS_210.96 --disc \"$ISO\" --window --widescreen --game-dir \"$SRC/games/$NAME\" --memcard \"$SRC/games/$NAME/$NAME.ps2\""
    ;;
esac
