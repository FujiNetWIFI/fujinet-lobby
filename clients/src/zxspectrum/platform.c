#ifdef __SPECTRUM__

/**
 * @brief   Platform back-end for the ZX Spectrum card
 *
 * The lobby is a 16K cartridge the card serves in place of the Spectrum's ROM
 * (src/zxspectrum/cart/lobbycart.asm); it runs from RAM at 8000h, with the
 * cartridge's own 0038h answering the frame interrupt.
 */

#include <stdint.h>
#include <stdbool.h>
#include <arch/z80.h>
#include <fujinet-fuji.h>

#include "zxspectrum/vars.h"
#include "vid.h"

#define KEMPSTON      0x1F    /* 000FUDLR while a stick is there */

/* The card's mailbox at 2000h, as fujinet-firmware's pico/zxspectrum/firmware/include/fuji_mailbox.h has it */
#define PORT_PAGE_B   0x293B  /* the page in window slot 2, at 2000h */
#define PORT_CONTROL  0x2A3B
#define PAGE_MAILBOX  0x48
#define CTL_PAGED     0x01

#define MB_CMD_SEQ    0x423   /* echoes REG_CARD_SEQ when a card command is done */
#define MB_REGS       0x500   /* a write to +n sets register n */
#define REG_CARD_ARG  0x14
#define REG_CARD_CMD  0x1C
#define REG_CARD_SEQ  0x1D
#define CMD_RESET     1
#define RESET_CONFIG  1       /* the FujiNet ROM, which runs CONFIG */

extern void panel_status(uint8_t row, const char *msg);
extern void panel_line(uint8_t row, const char *msg);

static volatile uint8_t *const mailbox = (volatile uint8_t *)0x2000;

static bool kempston;

/**
 * @brief The stick on the card's Kempston port, in the JOY_* layout
 */
unsigned char readJoystick(void)
{
  static uint8_t bits, value;

  if (!kempston)
    return 0;
  bits = z80_inp(KEMPSTON);
  value = 0;
  if (bits & 0x08)
    value |= 1;
  if (bits & 0x04)
    value |= 2;
  if (bits & 0x02)
    value |= 4;
  if (bits & 0x01)
    value |= 8;
  if (bits & 0x10)
    value |= 16;
  return value;
}

/**
 * @brief The screen, and whether a Kempston stick answers: with none, the
 * port reads the floating bus, whose top bits are seldom all clear
 */
void initialize(void)
{
  static uint16_t reads;

  vid_init();
  kempston = true;
  for (reads = 0; reads < 2000; reads++)
    if (z80_inp(KEMPSTON) & 0xE0)
    {
      kempston = false;
      break;
    }
}

/**
 * @brief Boot the cartridge the card fetched for slot 1. The card can't boot
 * a tape or a snapshot yet: then say so, and return.
 */
void reboot(void)
{
  static FujiUserRomProgress progress;

  if (fuji_user_rom_status(&progress) == FUJI_USER_ROM_READY)
    fuji_enable_user_rom();
  zx_textcolor(R_ERROR);
  panel_status(0, "This game can't start from");
  panel_line(1, "the card yet.");
}

/**
 * @brief The card resets the Spectrum into CONFIG: its command, then a new
 * sequence number, which it echoes once done
 */
void zx_config(void)
{
  static uint8_t want;
  static uint16_t spin;

  z80_outp(PORT_PAGE_B, PAGE_MAILBOX);
  z80_outp(PORT_CONTROL, CTL_PAGED);
  want = mailbox[MB_CMD_SEQ] + 1;
  mailbox[MB_REGS + REG_CARD_ARG] = RESET_CONFIG;
  mailbox[MB_REGS + REG_CARD_CMD] = CMD_RESET;
  mailbox[MB_REGS + REG_CARD_SEQ] = want;
  for (spin = 1; spin && mailbox[MB_CMD_SEQ] != want; spin++)
    ;
}

#endif /* __SPECTRUM__ */
