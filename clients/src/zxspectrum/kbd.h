/**
 * @file kbd.h
 * @brief Keyboard - ZX Spectrum.
 */

#ifndef ZXSPECTRUM_KBD_H
#define ZXSPECTRUM_KBD_H

#include <stdint.h>

/** The next key (see key_codes.h), or 0 when none is new; call it once a frame */
uint8_t kbd_get(void);

#endif /* ZXSPECTRUM_KBD_H */
