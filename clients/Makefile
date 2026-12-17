PRODUCT = lobby
PLATFORMS += adam
#PLATFORMS += adam_cpm
PLATFORMS += apple2
PLATFORMS += atari
PLATFORMS += atari5200
PLATFORMS += atari7800
PLATFORMS += c64
PLATFORMS += coco
PLATFORMS += msdos
PLATFORMS += model2
PLATFORMS += msxrom
PLATFORMS += pmd85
PLATFORMS += zxspectrum

# You can run 'make <platform>' to build for a specific platform,
# or 'make <platform>/<target>' for a platform-specific target.
# Example shortcuts:
#   make coco        → build for coco
#   make apple2/disk → build the 'disk' target for apple2

# SRC_DIRS and INCLUDE_DIRS may use the literal %PLATFORM% token.
# It expands to the chosen PLATFORM plus any of its combos.
SRC_DIRS = src src/%PLATFORM%
INCLUDE_DIRS = include include/%PLATFORM%

CFLAGS = -DBUILD_$(PLATFORM_UC)

# FUJINET_LIB can be
# - a version number such as 4.7.6
# - a directory which contains the libs for each platform
# - a zip file with an archived fujinet-lib
# - a URL to a git repo
# - empty which will use whatever is the latest
# - undefined, no fujinet-lib will be used
FUJINET_LIB = https://github.com/FujiNetWIFI/fujinet-lib.git

# HIRESTXT_LIB can be
# - a version number such as 0.5.0.2
#   (0.5.1.7+ defaults to the no-VT52 build; append +vt52 for the full one)
# - a directory which contains the built library
# - a URL to a git repo
# - empty which will use whatever is the latest
# - undefined, no hirestxt-mod will be used
# Only used for coco/dragon builds.
#
# Pinned so a new hirestxt-mod release can't change the build.
HIRESTXT_LIB = 0.5.1.7

# Define extra dirs ("combos") that expand with a platform.
# Format: platform+=combo1,combo2
PLATFORM_COMBOS = \
  c64+=commodore \
  atarixe+=atari \
  msxrom+=msx \
  msxdos+=msx \
  adam_cpm+=adam

# Empty suppresses the framework re-adding BASIC.SYSTEM to the apple2 disk.
DISK_BASIC_SYSTEM =

include mekkogx/toplevel-rules.mk

# If you need to add extra platform-specific steps, do it below:
#   coco/r2r:: coco/custom-step1
#   coco/r2r:: coco/custom-step2
# or
#   apple2/disk: apple2/custom-step1 apple2/custom-step2

# Disk BASIC's own reserved workspace (FCBs, sector buffers) and the
# hirestxt screen buffer both live below $2600; code must load above that,
# not merely above the screen buffer. Use cmoc's stock $2800 default.
LDFLAGS_EXTRA_COCO = --org=2800 --limit=7C00
CFLAGS_EXTRA_COCO += -Wno-const

# The top 1K of RAM is the 40x24 text screen (src/atari5200/conio.c)
LDFLAGS_EXTRA_ATARI5200 = -Wl -D,__RESERVED_MEMORY__=0x400
# fujinet-atari5200.h is in the lib's source tree, not its include dir
CFLAGS_EXTRA_ATARI5200 = --include-dir $(FUJINET_LIB_INCLUDE)/../bus/atari5200

# The atari7800 target is only on this branch of fujinet-lib-experimental so
# far; switch to the default once fujinet-lib main has it
ifeq ($(PLATFORM),atari7800)
  FUJINET_LIB = https://github.com/tschak909/fujinet-lib-experimental.git\#add-atari7800
endif

LDFLAGS_EXTRA_MODEL2 = -pragma-define:CRT_TRIM_BSS=1

# Adam system font instead of the z88dk default
LDFLAGS_EXTRA_ADAM = -pragma-redirect:CRT_FONT=_font_8x8_coleco_adam_system

AUTOEXEC_COCO = src/coco/autoexec.bas
AUTOEXEC_MSDOS = src/msdos/AUTOEXEC.BAT

coco/disk-post::
	decb copy -t $(AUTOEXEC_COCO) $(R2R_DIR)/coco/$(PRODUCT).dsk,AUTOEXEC.BAS

# The disk boots FreeDOS: the FujiNet ISA card's ROM boots slot 1 with no DOS
# loaded. KERNEL.SYS goes on first (its boot sector wants it contiguous), the
# boot code replaces mformat's after its BPB (bytes 0-2 and 62-509).
FREEDOS_MSDOS = src/msdos/freedos
CONFIG_SYS_MSDOS = src/msdos/CONFIG.SYS

msdos/disk-post::
	img=$(R2R_DIR)/msdos/$(PRODUCT).img; \
	$(RM) $$img; \
	dd if=/dev/zero of=$$img bs=1024 count=$(DISK_SIZE_KB); \
	mformat -i $$img -f $(DISK_SIZE_KB) -v LOBBY; \
	dd if=$(FREEDOS_MSDOS)/bootsect.bin of=$$img bs=1 count=3 conv=notrunc; \
	dd if=$(FREEDOS_MSDOS)/bootsect.bin of=$$img bs=1 skip=62 seek=62 count=448 conv=notrunc; \
	mcopy -i $$img $(FREEDOS_MSDOS)/KERNEL.SYS $(FREEDOS_MSDOS)/COMMAND.COM "::/"; \
	mcopy -t -i $$img $(CONFIG_SYS_MSDOS) "::CONFIG.SYS"; \
	mcopy -t -i $$img $(AUTOEXEC_MSDOS) "::AUTOEXEC.BAT"; \
	mcopy -i $$img $(CACHE_PLATFORM)/disk/* "::/"

atari/r2r-post::
	cp $(R2R_DIR)/atari/$(PRODUCT).com $(R2R_DIR)/atari/$(PRODUCT).xex

# ZX Spectrum: the lobby runs from RAM at 8000h, as CONFIG does: no tape
# loader, the stack under FF58h, a map to check BSS against it.
LDFLAGS_EXTRA_ZXSPECTRUM = -pragma-define:CRT_DISABLELOADER=1 \
  -pragma-define:REGISTER_SP=0xFF58 -pragma-define:CLIB_EXIT_STACK_SIZE=0 -m

# The card boots it as a 16K Interface 2 cartridge, lobby.rom, which unpacks
# it to 8000h (src/zxspectrum/cart/lobbycart.asm). It needs 48K.
CART_ZXSPECTRUM = src/zxspectrum/cart

zxspectrum/executable-post::
	rm -rf $(OBJ_DIR)/cart
	mkdir -p $(OBJ_DIR)/cart
	cp $(CART_ZXSPECTRUM)/*.asm $(OBJ_DIR)/cart/
	z88dk-zx0 -f $(EXECUTABLE:.tap=.bin) $(OBJ_DIR)/cart/lobby.zx0
	cd $(OBJ_DIR)/cart && z88dk-z80asm -b -m -o=lobbycart.bin lobbycart.asm
	python3 -c 'import sys; img = open(sys.argv[1], "rb").read(); \
	  sys.exit("lobby.rom: %d bytes, more than 16K" % len(img)) if len(img) > 16384 else None; \
	  open(sys.argv[2], "wb").write(img + b"\xff" * (16384 - len(img)))' \
	  $(OBJ_DIR)/cart/lobbycart.bin $(R2R_PD)/$(PRODUCT_BASE).rom

