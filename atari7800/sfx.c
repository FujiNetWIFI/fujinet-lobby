/* sfx.c -- see sfx.h. Plain stores to POKEY channel 1. */

#include "maria.h"
#include "sfx.h"

#define POKEY(reg)   (*(volatile unsigned char *)(0x0450 + (reg)))
#define AUDF1      POKEY(0x0)
#define AUDC1      POKEY(0x1)
#define AUDCTL     POKEY(0x8)
#define SKCTL      POKEY(0xF)

#define PURE       0xA0         /* AUDC: pure tone; low nibble the volume */

/* AUDF for the 64 kHz clock: f = 63921 / (2 * (AUDF + 1)). */
#define F_CLICK    26           /* ~1180 Hz */
#define F_A5       35

/* The arpeggio: C5 E5 G5 C6. */
static const unsigned char accept_notes[4] = { 60, 47, 40, 30 };

static void frames(unsigned char count)
{
    while (count--)
        mt_sync();
}

void sfx_init(void)
{
    SKCTL = 0;
    SKCTL = 3;                  /* out of initialisation: the counters run */
    AUDCTL = 0;
    AUDC1 = 0;
}

static void tone(unsigned char freq, unsigned char vol)
{
    AUDF1 = freq;
    AUDC1 = (unsigned char)(PURE | vol);
}

void sfx_click(void)
{
    unsigned char idx;

    tone(F_CLICK, 8);
    for (idx = 0; idx < 100; idx++)   /* about 0.7 ms */
        ;
    AUDC1 = 0;
}

void sfx_beep(void)
{
    tone(F_CLICK, 8);
    frames(10);
    AUDC1 = 0;
}

void sfx_accept(void)
{
    unsigned char idx;

    for (idx = 0; idx < sizeof accept_notes; idx++) {
        tone(accept_notes[idx], 8);
        frames(2);
    }
    frames(2);
    AUDC1 = 0;
}

void sfx_blip(void)
{
    tone(F_A5, 6);
    frames(2);
    AUDC1 = 0;
}
