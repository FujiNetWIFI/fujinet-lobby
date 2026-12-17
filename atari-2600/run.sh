#!/usr/bin/env bash
# run.sh -- run the lobby in MAME.
#
#   ./run.sh [harness]
#
# With a harness (emu/<name>.lua) it runs headless and exits; without one it
# opens a window. The MAME it runs has to have the FujiNet cartridge device
# grafted in: see $FN2600/emu/apply.sh. ~/Workspace/mame-a2600 builds just the
# a2600 driver, as ./a2600.
#
# Facts this wraps, each of which costs time to rediscover:
#   - MAME must run FROM ITS OWN TREE or -autoboot_script is silently ignored.
#   - SDL_VIDEODRIVER=dummy wherever there is no DISPLAY, or SDL dies before
#     -video none is even read.
#   - The cartridge device dials FUJINET_TCP (default 127.0.0.1:9995), and
#     fujinet-pc's BoIP listener takes ONE client: a MAME left running starves
#     the next one, and the symptom is a hang.
#   - NOT -nothrottle by default: anything that waits on a server waits on
#     WALL CLOCK, and an unthrottled run outruns it. FAST=1 opts in.
set -euo pipefail
cd "$(dirname "$0")"
HERE=$(pwd)

SCRIPT=${1:-}
MAME_DIR=${MAME_DIR:-$HOME/Workspace/mame-a2600}
MAME_EXE=${MAME_EXE:-a2600}
SNAP=${SNAP:-$HERE/build/snap}
FN2600=${FN2600:-$HOME/Workspace/fujinet-firmware/pico/atari-2600}

[ -f "$HERE/build/lobby.bin" ] || { echo "run.sh: no build/lobby.bin -- run make" >&2; exit 1; }
mkdir -p "$SNAP"

args=(a2600 -cartslot fujinet -cart "$HERE/build/lobby.bin"
      -snapshot_directory "$SNAP")

# Harnesses write next to the build, and find shared modules in this port's
# emu/ first, then the firmware tree's.
export DRIVE_EXPECT="${DRIVE_EXPECT:-$HERE/build/expect.txt}"
export A2600_EMU="$HERE/emu"
export A2600_FWEMU="$FN2600/emu"

if [ -n "$SCRIPT" ]; then
    LUA="$HERE/emu/$SCRIPT.lua"
    [ -f "$LUA" ] || { echo "run.sh: no harness emu/$SCRIPT.lua" >&2; exit 1; }
    args+=(-autoboot_script "$LUA" -video none -sound none
           -seconds_to_run "${SECS:-60}")
    [ -n "${FAST:-}" ] && args+=(-nothrottle)
fi

[ -n "${DISPLAY:-}" ] || export SDL_VIDEODRIVER=dummy

cd "$MAME_DIR"
exec "./$MAME_EXE" "${args[@]}"
