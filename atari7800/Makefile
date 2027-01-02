# FujiNet Game Lobby for the Atari 7800.
#
# Standalone, like ../nes/: a 32K client at $8000 with the cart's 16K of RAM at
# $4000, built with cc65's `atari7800` target and the FujiNet library's
# `atari7800` target (the mailbox transport, the crt0 that leaves INPTCTRL
# unlocked, the linker config and the romstamp).
#
#   make            build/lobby.a78 (what CONFIG boots) and build/lobby.bin,
#                   stamped and checked
#   make run        MAME against a live fujinet-pc
#   make clean
#
# Environment overrides:
#   FNLIB      a library checkout with the atari7800 target (default: FNLIB_REV
#              of FNLIB_URL, cloned into _cache/)
#   PICO_7800  the cartridge bring-up tree, for `make run` and its checkrom.py
#              (default ~/Workspace/fujinet-firmware/pico/atari-7800)
#   LOBBY_URL  endpoint override for testing, e.g.
#              make LOBBY_URL='N:http://127.0.0.1:8080/games'
#   QA_URL     the same for the QA lobby

# The atari7800 target is only on this branch so far
# (fujinet-lib-experimental#152).
FNLIB_URL = https://github.com/tschak909/fujinet-lib-experimental.git
FNLIB_REV = 1ebf9d0597b50c7f3787f6bc85380e1f77033e78
FNLIB_DIR = _cache/fnlib-$(FNLIB_REV)

FNLIB     ?= $(FNLIB_DIR)
PICO_7800 ?= $(HOME)/Workspace/fujinet-firmware/pico/atari-7800

SRCS  = lobby.c st_name.c st_list.c st_boot.c fujiraw.c netraw.c \
        fujidisp.c fujiin.c fujiedit.c sfx.c
ASRCS = maria.s
OBJS  = $(patsubst %.c,build/%.o,$(SRCS)) $(patsubst %.s,build/%.o,$(ASRCS)) \
        build/tiles.o

FNLIB_LIB = $(FNLIB)/r2r/atari7800/fujinet.atari7800.lib
CFG       = $(FNLIB)/makefiles/atari7800-fujinet.cfg
ROMSTAMP  = $(FNLIB)/makefiles/atari7800-romstamp.py
CHECKROM  = $(PICO_7800)/tools/checkrom.py

CFLAGS  = -t atari7800 -O --cpu 6502 -Ibuild \
          -I$(FNLIB)/include -I$(FNLIB)/bus/atari7800
LDFLAGS = -t atari7800 -C $(CFG) -m build/lobby.map

# The endpoint override rides a generated header, content-compared so an
# unchanged URL does not force a rebuild. A plain `make` reverts the build to
# the production endpoints.
URL_H = build/lobby_url.h
URL_CONTENT = '/* unset: the production endpoints in constants.h */'
ifdef LOBBY_URL
URL_CONTENT += '\#define LOBBY_URL "$(LOBBY_URL)"'
endif
ifdef QA_URL
URL_CONTENT += '\#define QA_URL "$(QA_URL)"'
endif

all: build/lobby.a78

.DELETE_ON_ERROR:

$(FNLIB_DIR)/Makefile:
	rm -rf $(FNLIB_DIR)
	git init -q $(FNLIB_DIR)
	git -C $(FNLIB_DIR) fetch -q --depth 1 $(FNLIB_URL) $(FNLIB_REV)
	git -C $(FNLIB_DIR) checkout -q FETCH_HEAD

$(FNLIB_LIB): | $(FNLIB)/Makefile
	$(MAKE) -C $(FNLIB) atari7800

$(URL_H): FORCE | build
	@printf '%s\n' $(URL_CONTENT) > $@.tmp
	@cmp -s $@.tmp $@ && rm -f $@.tmp || mv $@.tmp $@

# The library first: its headers arrive with it.
build/%.o: %.c $(wildcard *.h) $(URL_H) $(FNLIB_LIB) | build
	cl65 $(CFLAGS) -c -o $@ $<

build/%.o: %.s | build
	cl65 -t atari7800 -c -o $@ $<

# The font and frame tiles, as MARIA 320B two-byte characters.
build/tiles.s: font.txt tools/mktiles.py | build
	python3 tools/mktiles.py font.txt $@

build/tiles.o: build/tiles.s
	cl65 -t atari7800 -c -o $@ $<

build:
	mkdir -p build

# Stamped with the "FUJI" claim at $FF70 (without it the cartridge shuts the
# mailbox down the moment the image boots) and checked for read-modify-writes
# on the mailbox and for stores to $00-$1F. The cartridge's own checkrom.py
# runs too when its tree is here.
build/lobby.a78: $(OBJS) $(FNLIB_LIB)
	cl65 $(LDFLAGS) -o build/lobby.bin $(OBJS) $(FNLIB_LIB)
	python3 $(ROMSTAMP) --stamp --map build/lobby.map --a78 $@ build/lobby.bin
	if [ -f $(CHECKROM) ]; then python3 $(CHECKROM) --claim --notia \
	    --map build/lobby.map build/lobby.bin; fi

run: build/lobby.a78
	mkdir -p $(PICO_7800)/build
	cp build/lobby.a78 build/lobby.bin $(PICO_7800)/build/
	cd $(PICO_7800) && ./run.sh lobby

clean:
	rm -rf build

.PHONY: all run clean FORCE
