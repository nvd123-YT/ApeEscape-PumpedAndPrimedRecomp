# Ape Escape: Pumped & Primed Recomp

Native desktop recompilation of **Ape Escape: Pumped & Primed (USA, SLUS-21096)** for Windows, macOS and Linux, built with the [PS2 Native Recomp](https://github.com/exoteric33/ps2-native-recomp) toolkit (pinned commit `841a53b`).

<a href="https://recomplauncher.com"><picture><source media="(prefers-color-scheme: dark)" srcset="https://recomplauncher.com/assets/press/launcher/badge-light.svg"><img alt="Get it on RecompLauncher" src="https://recomplauncher.com/assets/press/launcher/badge-dark.svg" height="48"></picture></a>

## Status

The game boots, reaches the title screen and plays in a window on macOS. The Linux and Windows packages are built and smoke-tested in CI. This is an experimental recompilation; it has not been played through from start to finish.

## Features

- **Widescreen 16:9** (`--widescreen`, on by default in the launchers).
- **Resolution scale 1x to 4x** (480p to 4K) in the pause menu or `keys.ini` (`scale = 1..4`). 8K and rewind are not in this toolkit version.
- **Save states**: `F5` quick save, `F8` quick load (newest save). Memory card saves work too.
- **Pause menu**: `Esc` (or `F1`) opens it. Entries: Resume, Quick save, Quick load, Picture look, Resolution, Text and menus filter, Overscan crop, Full screen, Show keys, Change keys, Quit. The game waits while the menu is open.
- **Keyboard and controller input**: keyboard and SDL game controllers work in the game and in the pause menu. Default keys: arrows = D-pad, `WASD` = left stick, `IJKL` = right stick, `Space`/`Enter` = Cross, `E` = Circle, `F` = R1, `Q`/`R` = L2/R2, `Shift` = L1, `X`/`C` = L3/R3, `Enter`/`P` = Start, `Tab`/`Backspace` = Select, `F2` = picture look, `F11` = full screen. Controller: A/B/X/Y = Cross/Circle/Square/Triangle, shoulders, sticks, D-pad, Start/Select. Hold Select + Start or press Guide to open the pause menu; D-pad moves, A chooses, B goes back. Keys can be changed in the pause menu or in `keys.ini`.
- **Texture mods**: the launchers set `PS2_TEX_OVERRIDES` to the `textures` folder in the save folder and turn on hot reload. Dump textures with `PS2_TEX_DUMP=<folder>`, edit the PNG files, and put them in `textures` with `textures_index.tsv`. Overrides support 1x, 2x, 4x and 8x textures.
- **Cheats**: PCSX2 `.pnach` patches can be applied at build time with `scripts/port.sh ... --pnach FILE --pnach-section NAME`. No PCSX2 patch file exists for this game's CRC (`413706BB`), and no built-in cheat menu is included.

## Downloads

Releases contain one package per system. Each package includes the pre-built game runner, the launcher, `SLUS_210.96`, SDL2 and `recomplauncher.json`. You must supply your own ISO dump of the USA disc.

- **Windows:** `ApeEscape-PumpedAndPrimed-Windows-x64.zip` — extract and run `ApeEscape-PumpedAndPrimed.exe`.
- **macOS (Apple Silicon):** `ApeEscape-PumpedAndPrimed-macOS-arm64.zip` — unzip and move `Ape Escape Pumped and Primed.app` to Applications. A `.dmg` with the same app is also in the release.
- **Linux:** `ApeEscape-PumpedAndPrimed-Linux-x64.tar.gz` — extract and run `ApeEscape-PumpedAndPrimed.sh`.

The launcher asks for your ISO the first time and remembers it. Saves, quick states, `keys.ini`, logs and the `textures` mods folder live in the user data folder:

- Windows: `%APPDATA%\Ape Escape Pumped and Primed Recomp`
- macOS: `~/Library/Application Support/Ape Escape Pumped and Primed Recomp`
- Linux: `~/.local/share/Ape Escape Pumped and Primed Recomp`

## RecompLauncher

`recomplauncher.json` follows the [RecompLauncher SDK](https://recomplauncher.com/sdk) format 1. It is at the repo root and at the top of every release package. It checks the ISO for `SLUS_210.96`, starts the launcher with `--iso {input:game}`, exposes resolution, picture look, text filter and widescreen settings, and lists saves, logs and the mods folder.

## Build from source

Requirements: Bash 4+, Git, CMake, Ninja, Python 3, a C++20 compiler and real SDL2 2.32.x (`libsdl2-dev` on Linux; on macOS, build SDL2 from the [libsdl.org release](https://github.com/libsdl-org/SDL/releases/tag/release-2.32.10) and set `SDL2_PREFIX` to that install folder, because Homebrew's `sdl2` is now the `sdl2-compat` shim that needs SDL3 at run time). The build script fetches the pinned toolkit, applies `patches/0001-esc-pause-menu.patch`, runs the recompiler and packages the app.

```bash
bash scripts/build-local.sh "/path/to/Ape Escape - Pumped & Primed (USA).iso"
```

On macOS this makes `dist/Ape Escape Pumped and Primed.app`, `dist/ApeEscape-PumpedAndPrimed-macOS-<arch>.zip` and `.dmg`. On Linux it makes `dist/ApeEscape-PumpedAndPrimed-Linux-x64.tar.gz`. The script needs about 2 GB of disk space and 10 to 20 minutes.

The GitHub Actions workflow does the same on Ubuntu, macOS and Windows runners. It downloads the private CHD from the `GAME_ASSETS_LINK` secret, converts it to ISO, builds the game, smoke-tests the packages and uploads them. Pushing a tag like `v1.0.0` creates a GitHub release with all three packages.

## Legal and credits

Use a disc image you are legally entitled to use. This repository does not contain the game disc image. The generated C++ and built game runner are translations of the game's own code; keep them for your own use and do not redistribute them. Upstream toolkit: [ps2-native-recomp](https://github.com/exoteric33/ps2-native-recomp) by exoteric33, based on [ps2-web-recomp](https://github.com/snuri00/ps2-web-recomp) by Samir Nuri (MIT). Ape Escape is a trademark of Sony Interactive Entertainment. This is an independent project, not affiliated with or endorsed by Sony.
