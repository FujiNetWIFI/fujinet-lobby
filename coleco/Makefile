# FujiNet Game Lobby for the ColecoVision, in Z80 assembly.
#
# Standalone, like the other console lobbies: not part of ../clients/.
# Needs zmac 1.3 (ZMAC=, else zmac on PATH, else ~/Workspace/zmac-1.3/zmac)
# and python3.
#
#   make            build/lobby.rom (32768 bytes, claim stamped, checked)
#   make LOBBY_URL='N:http://127.0.0.1:8096/games'   against a local lobby
#                   (QA_URL= likewise); a plain make goes back
#   make run        MAME, windowed, against a fujinet-pc (see run.sh)
#   make drive      a scripted headless session: STEPS='t:SELECT;k:fire;d'
#                   (emu/drive.lua lists the step language)
#   make clean
#
# MAME_DIR is a MAME with the fujinet cartridge device applied
# (fujinet-firmware/pico/coleco/emu/apply.sh), FUJINET_TCP a fujinet-pc's
# BoIP listener.

MAME_DIR    ?= $(HOME)/Workspace/mame
FUJINET_TCP ?= 127.0.0.1:9995
STEPS       ?= t:SELECT;d;q
SECONDS     ?= 180

.PHONY: all run drive clean FORCE
all: build/lobby.rom

# Always rebuilt: the urls ride the environment, and it takes a moment.
build/lobby.rom: FORCE
	LOBBY_URL='$(LOBBY_URL)' QA_URL='$(QA_URL)' ./build.sh

FORCE:

run: build/lobby.rom
	./run.sh

# MAME runs from its own tree, or it ignores -autoboot_script.
drive: build/lobby.rom
	mkdir -p build/snap
	cd $(MAME_DIR) && DRIVE_STEPS='$(STEPS)' FUJINET_TCP=$(FUJINET_TCP) \
	  ./mame coleco -cartslot fujinet -cart $(CURDIR)/build/lobby.rom \
	  -video none -sound none -nothrottle -seconds_to_run $(SECONDS) \
	  -snapshot_directory $(CURDIR)/build/snap \
	  -autoboot_script $(CURDIR)/emu/drive.lua

clean:
	rm -rf build
