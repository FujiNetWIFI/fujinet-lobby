#ifdef __PMD85__

#include <stdio.h>
#include <stdlib.h>
#include <stdbool.h>
#include <conio.h>
#include "pmd85/vars.h"

/* pmd85_kbhit() and pmd85_cgetc() are in src/pmd85/keyboard.asm. */

unsigned char revers(unsigned char onoff)
{
  static unsigned char prev, was;

  was = prev;
  prev = onoff ? 1 : 0;
  cputs(prev ? "\x1Bp" : "\x1Bq");
  return was;
}

extern void pmd85_fill_cells(unsigned int n) __z88dk_fastcall;
extern void pmd85_invert_cells(unsigned int n) __z88dk_fastcall;
extern unsigned char _console_x, _console_y;

/* Toggle the selection bar on a list row by flipping its pixels, rather than
   printing the row again in reverse. */
void highlight_row(unsigned char x, unsigned char y, unsigned char w)
{
  gotoxy(x, y);
  pmd85_invert_cells(w);
}

/* Writing spaces renders each glyph in software, so fill the cells instead
   (src/pmd85/fill.asm). Wraps at the window's edge, as the panel is cleared
   with one call spanning several rows. */
void cclear(unsigned char length)
{
  static unsigned char n;

  while (length) {
    if (_console_x >= PMD85_X0 + PMD85_SCREEN_W) {
      _console_x = PMD85_X0;
      _console_y++;
    }
    n = PMD85_X0 + PMD85_SCREEN_W - _console_x;
    if (n > length)
      n = length;
    pmd85_fill_cells(n);
    length -= n;
  }
}

#endif /* __PMD85__ */
