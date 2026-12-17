# The FujiNet Game Lobby for the Atari 2600. build.sh is the real build.
#
#   make                        build/lobby.bin
#   make ENDPOINT=http://127.0.0.1:8090/games QA_ENDPOINT=...   a test server
#   make run                    in a MAME window
#   make <harness>              headless: see emu/ and README.md
#
# Standalone, like ../intv/ and ../coleco/: the shared clients/ core assumes a
# keyboard and kilobytes of buffers, and this console has a joystick, three
# buttons and 128 bytes of RAM.

ENDPOINT    ?= https://lobby.fujinet.online/games
QA_ENDPOINT ?= https://qalobby.fujinet.online/games
PLATFORM    ?= atari2600
FN2600      ?= $(HOME)/Workspace/fujinet-firmware/pico/atari-2600
MAME_DIR    ?= $(HOME)/Workspace/mame-a2600
MAME_EXE    ?= a2600
SECS        ?= 60

export ENDPOINT QA_ENDPOINT PLATFORM FN2600 MAME_DIR MAME_EXE SECS

HARNESSES := menutest listtest qatest nametest boottest frames probe

.PHONY: all run $(HARNESSES) install clean FORCE

all: build/lobby.bin

# Always: the endpoints come from the environment, and a changed one has to
# reach the image.
build/lobby.bin: FORCE
	./build.sh

run: all
	./run.sh

$(HARNESSES): all
	./run.sh $@

# Where fujinet-config's LOBBY entry expects to find this.
install: all
	@echo "copy build/lobby.bin to ec.tnfs.io as /atari2600/lobby36.a26"
	@echo "  (fujinet-config/atari-2600/src/hosts.asm:LBPATH)"

clean:
	rm -rf build
