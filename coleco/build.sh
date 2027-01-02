#!/usr/bin/env bash
# build.sh -- assemble the lobby with zmac into build/lobby.rom: 32768 bytes,
# the code from 8000H, FFH filler, the "FUJI" claim at 7CFCH, and
# tools/checkrom.py's layout check passed.
#
# Test builds (never ship one):
#   BARTEST=1        a join runs the progress bar with no mount
#   LOBBY_URL=...    the lobby (default N:https://lobby.fujinet.online/games)
#   QA_URL=...       the QA lobby (default N:https://qalobby.fujinet.online/games)
#   ZMAC=path        the assembler; else zmac on PATH, else
#                    ~/Workspace/zmac-1.3/zmac
set -euo pipefail
cd "$(dirname "$0")"

WINDOW=32768
ROM_TOP=$((0x7800))     # image offset: the mailbox pages start here
CLAIM_OFF=$((0x7CFC))

if [ -z "${ZMAC:-}" ]; then
    ZMAC=$(command -v zmac 2>/dev/null || echo "$HOME/Workspace/zmac-1.3/zmac")
fi
[ -x "$ZMAC" ] || { echo "build.sh: no zmac (set ZMAC=)" >&2; exit 1; }

rm -rf build/stage
mkdir -p build/stage
cp lobby.asm ./*.inc build/stage/
python3 tools/mkfont.py font.txt build/stage/font.inc
{
    echo "BARTEST         EQU     ${BARTEST:-0}"
} > build/stage/flags.inc
{
    printf 'str_url_main:           DB      "%s",0\n' \
        "${LOBBY_URL:-N:https://lobby.fujinet.online/games}"
    printf 'str_url_qa:             DB      "%s",0\n' \
        "${QA_URL:-N:https://qalobby.fujinet.online/games}"
} > build/stage/url.inc

# zmac resolves INCLUDE against the working directory.
(cd build/stage && "$ZMAC" -o ../lobby.raw -x ../lobby.lst lobby.asm)

# zmac's raw output starts at the lowest address assembled, so anything
# emitted below 8000H would shift every address in the image.
if [ "$(head -c 2 build/lobby.raw | xxd -p)" != "55aa" ]; then
    echo "build.sh: the image does not start with the cartridge header" >&2
    exit 1
fi
size=$(wc -c < build/lobby.raw)
if [ "$size" -gt "$ROM_TOP" ]; then
    echo "build.sh: $size bytes of code, over the $ROM_TOP-byte ROM top" >&2
    exit 1
fi

{
    cat build/lobby.raw
    head -c $((WINDOW - size)) /dev/zero | tr '\0' '\377'
} > build/lobby.rom
printf 'FUJI' | dd of=build/lobby.rom bs=1 seek=$CLAIM_OFF conv=notrunc status=none
rm -f build/lobby.raw
python3 tools/checkrom.py build/lobby.rom

ram_end=$(grep -o 'ram_end *=[0-9a-f]*' build/lobby.lst | sed 's/.*=//')
echo "lobby.rom: $size of $ROM_TOP bytes of ROM; variables 7000H-${ram_end}H," \
     "$((0x7400 - 0x$ram_end)) bytes for the stack"
