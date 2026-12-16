#!/usr/bin/env bash
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
ISO=""
DATA=""
WIDE=1
DRY=0
while [ $# -gt 0 ]; do
  case "$1" in
    --iso) ISO="${2:?--iso needs a path}"; shift 2 ;;
    --data) DATA="${2:?--data needs a path}"; shift 2 ;;
    --no-widescreen) WIDE=0; shift ;;
    --dry-run) DRY=1; shift ;;
    -h|--help)
      echo "usage: $0 [--iso FILE.iso] [--data DIR] [--no-widescreen] [--dry-run]"
      exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
done

if [ -z "$DATA" ]; then
  DATA="${RECOMPLAUNCHER_DATA:-${XDG_DATA_HOME:-$HOME/.local/share}/Ape Escape Pumped and Primed Recomp}"
fi
mkdir -p "$DATA/game" "$DATA/textures" "$DATA/states" "$DATA/logs"

if [ -z "$ISO" ] && [ -f "$DATA/iso_path.txt" ]; then
  saved="$(head -n 1 "$DATA/iso_path.txt" || true)"
  if [ -n "$saved" ] && [ -f "$saved" ]; then ISO="$saved"; fi
fi
if [ -z "$ISO" ]; then
  if command -v zenity >/dev/null 2>&1 && [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
    ISO="$(zenity --file-selection --title='Choose your Pumped & Primed disc image' --file-filter='PlayStation 2 ISO (*.iso) | *.iso' || true)"
  fi
  if [ -z "$ISO" ]; then
    read -r -p "Path to your Ape Escape: Pumped & Primed (USA) .iso: " ISO || true
  fi
fi
[ -n "$ISO" ] || { echo "No disc image selected." >&2; exit 1; }
if [ "$DRY" = 0 ] && [ ! -f "$ISO" ]; then
  echo "Disc image not found: $ISO" >&2
  exit 1
fi
printf '%s\n' "$ISO" > "$DATA/iso_path.txt"

RUNNER="$DIR/ps2run"
ELF="$DIR/SLUS_210.96"
[ -x "$RUNNER" ] || { echo "Game runner missing: $RUNNER" >&2; exit 1; }
[ -f "$ELF" ] || { echo "Game executable missing: $ELF" >&2; exit 1; }

WINDOW_FLAG="--window"
[ "${RECOMPLAUNCHER_MODE:-}" = "bigpicture" ] && WINDOW_FLAG="--fullscreen"
ARGS=("$RUNNER" "$ELF" --disc "$ISO" "$WINDOW_FLAG")
[ "$WIDE" = 1 ] && ARGS+=(--widescreen)
ARGS+=(--game-dir "$DATA/game" --quick-dir "$DATA" --memcard "$DATA/memorycard.ps2")

if [ "$DRY" = 1 ]; then
  printf '%q ' "${ARGS[@]}"
  printf '\n'
  exit 0
fi

export PS2_TEX_OVERRIDES="${PS2_TEX_OVERRIDES:-$DATA/textures}"
export PS2_TEX_HOT_RELOAD="${PS2_TEX_HOT_RELOAD:-1}"
export PS2_WINDOW_TITLE="${PS2_WINDOW_TITLE:-Ape Escape: Pumped & Primed}"
export LD_LIBRARY_PATH="$DIR${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
exec "${ARGS[@]}"
