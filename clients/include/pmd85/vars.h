#ifdef __PMD85__

#ifndef VARS_H
#define VARS_H

/**
 * Platform specific key map for common input.
 *
 * Codes from the lobby's own keyboard scan (src/pmd85/keyboard.asm): z88dk's
 * codes without getk()'s 10/13 swap, plus |<- and ->|, which z88dk drops.
 * The |<- END ->| row acts as up/down/down, as the emulator maps the PC's
 * arrows there.
 */

#define KEY_LEFT_ARROW      0x0C // left arrow
#define KEY_LEFT_ARROW_2    ','
#define KEY_LEFT_ARROW_3    '<'

#define KEY_RIGHT_ARROW     0x09 // right arrow
#define KEY_RIGHT_ARROW_2   '.'
#define KEY_RIGHT_ARROW_3   '>'

#define KEY_UP_ARROW        0x0B // up arrow
#define KEY_UP_ARROW_2      0x8F // |<-
#define KEY_UP_ARROW_3      0x01 // DUMMY

#define KEY_DOWN_ARROW      0x0A // END
#define KEY_DOWN_ARROW_2    0x90 // ->|
#define KEY_DOWN_ARROW_3    0x02 // DUMMY

#define KEY_RETURN          0x0D // EOL
#define KEY_ESCAPE          0x1B // K0
#define KEY_SPACEBAR        0x20
#define KEY_BACKSPACE       0x7F // DEL

#define CHAR_CURSOR         '_'

/**
 * conio compatibility. Must follow <conio.h>.
 *
 * z88dk's generic console is 48x32 characters on the PMD 85, all drawn in
 * software, so the lobby uses a centred 40x25 window like CONFIG does:
 * less to draw, and the same layout as the other 40 column platforms.
 * gotoxy() adds the window's offset.
 *
 * The keyboard scan reports a held key on every call, so kbhit()/cgetc()
 * are replaced with versions that do CONFIG's key repeat timing
 * (src/pmd85/conio.c).
 */

#define PMD85_SCREEN_W  40
#define PMD85_SCREEN_H  25
#define PMD85_X0        ((48 - PMD85_SCREEN_W) / 2)
#define PMD85_Y0        ((32 - PMD85_SCREEN_H) / 2)

/* z88dk's screensize() takes unsigned int*; callers pass uint8_t*. */
#undef screensize
#define screensize(px, py) do { *(px) = PMD85_SCREEN_W; *(py) = PMD85_SCREEN_H; } while (0)

#undef gotoxy
#define gotoxy(x, y) gotoxy_callee((x) + PMD85_X0, (y) + PMD85_Y0)

#undef cgetc
#define cgetc() pmd85_cgetc()
#undef kbhit
#define kbhit() pmd85_kbhit()

unsigned char pmd85_cgetc(void);
unsigned char pmd85_kbhit(void);

/* z88dk's 8080 itoa() reverses nothing and corrupts the stack (src/pmd85/itoa.c).
   Must follow <stdlib.h>. */
#undef itoa
#define itoa(n, s, r) pmd85_itoa(n, s, r)
char *pmd85_itoa(int num, char *s, int radix);

/* The selection bar is toggled in video memory (src/pmd85/conio.c); see
   display_list(). Rows are printed normal, so each call flips the bar. */
#define HIGHLIGHT_ROW
void highlight_row(unsigned char x, unsigned char y, unsigned char w);

/* Absent from z88dk's conio. */
unsigned char revers(unsigned char onoff);
void cclear(unsigned char length);

#endif /* VARS_H */

#endif /* __PMD85__ */
