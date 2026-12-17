/**
 * @file zxspectrum.h
 * @brief Buffers in the RAM under the lobby, at the addresses CONFIG gives them.
 *
 * The lobby runs at 8000h; nothing else uses 7300h-7FFFh, so vid.c's and
 * scroll.c's buffers stay out of BSS, as in fujinet-config's src/zxspectrum.
 */

#ifndef ZXSPECTRUM_ZXSPECTRUM_H
#define ZXSPECTRUM_ZXSPECTRUM_H

#include <stdint.h>

#define RAM_SAVED  ((uint8_t *)0x7480) /* 64 bytes: the cells a scrolling name covers */
#define RAM_SCROLL ((char *)0x7600)    /* 256 bytes: the text scroll.c shows */
#define RAM_WANT   ((uint8_t *)0x7700) /* 768 bytes each: vid.c's cells */
#define RAM_TINTS  ((uint8_t *)0x7A00)
#define RAM_HAVE   ((uint8_t *)0x7D00)

#endif /* ZXSPECTRUM_ZXSPECTRUM_H */
