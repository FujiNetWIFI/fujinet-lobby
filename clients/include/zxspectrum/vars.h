#ifdef __SPECTRUM__

#ifndef VARS_H
#define VARS_H

#include <stdbool.h>
#include "key_codes.h"

/**
 * What a piece of text is: textcolor() takes one of these, and src/zxspectrum/conio.c
 * gives it CONFIG's colors for it. revers(1) shows it as a key's name.
 */
#define R_TEXT    0     /* anything else */
#define R_TITLE   1     /* the title bar */
#define R_USER    2     /* the name on the title bar */
#define R_HEAD    3     /* a list's headings */
#define R_RULE    4     /* the dashed rules */
#define R_NAME    5     /* a game or table */
#define R_COUNT   6     /* its players */
#define R_HINT    7     /* the footer; reversed, a key */
#define R_STATUS  8     /* what the lobby is doing */
#define R_ERROR   9     /* what went wrong */
#define R_NOTE    10    /* the QA notice, the name prompt and its help */
#define R_FIELD   11    /* the name being typed */

/**
 * Keys cgetc() returns (key_codes.h): CAPS SHIFT with 5-8 are the arrows. The
 * _2 alternates are the same keys without CAPS SHIFT, a Sinclair cursor
 * joystick; no key makes the _3 codes.
 */
#define KEY_LEFT_ARROW_2    '5'
#define KEY_LEFT_ARROW_3    0xF0
#define KEY_RIGHT_ARROW_2   '8'
#define KEY_RIGHT_ARROW_3   0xF1
#define KEY_UP_ARROW_2      '7'
#define KEY_UP_ARROW_3      0xF2
#define KEY_DOWN_ARROW_2    '6'
#define KEY_DOWN_ARROW_3    0xF3
#define KEY_SPACEBAR        KEY_SPACE

#define CHAR_CURSOR         0x81    /* vid.h's G_BLOCK */

/**
 * conio compatibility.
 *
 * The screen is CONFIG's 32x24 cells (src/zxspectrum/vid.c), not z88dk's
 * console, so its names are redirected. This header is reached from
 * platform.h, which main.c and io.c include *after* <conio.h>, so these land
 * on every call site.
 */
#undef gotoxy
#define gotoxy(col, row)  zx_gotoxy(col, row)
#undef cputc
#define cputc(chr)        zx_cputc(chr)
#undef cputs
#define cputs(text)       zx_cputs(text)
#undef cclear
#define cclear(count)     zx_cclear(count)
#undef clrscr
#define clrscr()          zx_clrscr()
#undef revers
#define revers(onoff)     zx_revers(onoff)
#undef textcolor
#define textcolor(role)   zx_textcolor(role)
#undef cgetc
#define cgetc()           zx_cgetc()
#undef kbhit
#define kbhit()           zx_kbhit()

/* Row 23 is the status bar, so it is not reported: the shared client's
   bottom panel then lands on rows 19-22, under the divider on row 18. */
#undef screensize
#define screensize(width, height) do { *(width) = 32; *(height) = 23; } while (0)

void zx_gotoxy(unsigned char col, unsigned char row);
void zx_cputc(unsigned char chr);
void zx_cputs(const char *text);
void zx_cclear(unsigned char count);
void zx_clrscr(void);
unsigned char zx_revers(unsigned char onoff);
unsigned char zx_textcolor(unsigned char role);
unsigned char zx_cgetc(void);
unsigned char zx_kbhit(void);

/** @brief The title bar (the user's name at its right end), the status bar
    (the lobby's host, from endpoint) and the divider over the panel */
void zx_frame(bool qa_mode, const char *user, const char *endpoint);

/** @brief The list's divider, titled left and right; drops the bar and any
    scrolling name, as the list is drawn again under it */
void zx_list_head(const char *left, const char *right);

/** @brief A line of the list: name cut to its room, the count at the right,
    the bar on it if selected, where a name too long scrolls */
void zx_list_row(unsigned char col, unsigned char row, unsigned char width, unsigned char indent,
                 const char *name, const char *count, bool selected);

/** @brief The keys' hints under the divider */
void zx_footer(bool in_game, bool any);

/** @brief The card resets the Spectrum into CONFIG */
void zx_config(void);

#endif /* VARS_H */

#endif /* __SPECTRUM__ */
