/**
 * @file zxio.h
 * @brief The keyboard's rows and the frame interrupt - ZX Spectrum (zx_io.asm).
 */

#ifndef ZXSPECTRUM_ZXIO_H
#define ZXSPECTRUM_ZXIO_H

#include <stdint.h>

/** One keyboard row, the half-row address's high byte in row: bits 0-4 low while a key is down */
uint8_t con_row(uint8_t row) __z88dk_fastcall;

/** Interrupts on, then wait for the next frame's */
void zx_halt(void);

#endif /* ZXSPECTRUM_ZXIO_H */
