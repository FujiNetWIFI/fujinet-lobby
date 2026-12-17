#ifdef __SPECTRUM__

/**
 * @brief   conio for the ZX Spectrum lobby: text into vid.c's cells
 *
 * The shared client writes with conio. Each character goes into vid.c's
 * buffer in the colors CONFIG gives its role (textcolor), and cputs draws the
 * lines it wrote at once, so a status line shows before the network call
 * after it. The bars, dividers, selection bar and hints are fujinet-config's
 * (src/zxspectrum: ui.c, layout.h); the list's own lines are zx_list_row's.
 */

#include <stdint.h>
#include <stdbool.h>
#include <string.h>

#include "zxspectrum/vars.h"
#include "vid.h"
#include "kbd.h"
#include "scroll.h"
#include "zxio.h"

#define TEXT_X    1   /* where CONFIG starts its text */
#define TITLE_Y   0
#define FOOT_Y    18  /* the divider over the panel */
#define HINT1_Y   20
#define HINT2_Y   21
#define STATUS_Y  23

/* Each role's colors, in R_* order */
static const uint8_t pens[] = {
  PEN_TEXT,      /* R_TEXT */
  PEN_BAR,       /* R_TITLE */
  PEN_BAR_NAME,  /* R_USER */
  PEN_PANE,      /* R_HEAD */
  PEN_RULE,      /* R_RULE */
  PEN_TEXT,      /* R_NAME */
  PEN_LABEL,     /* R_COUNT */
  PEN_HINT,      /* R_HINT */
  PEN_TEXT,      /* R_STATUS */
  PEN_BAD,       /* R_ERROR */
  PEN_LABEL,     /* R_NOTE */
  PEN_FIELD,     /* R_FIELD */
};

static uint8_t at_col, at_row, role, rev, key;
static uint8_t bar_row = VID_NONE;

void zx_gotoxy(unsigned char col, unsigned char row)
{
  at_col = col;
  at_row = row;
}

void zx_cputc(unsigned char chr)
{
  if (chr == '\r')
  {
    at_col = TEXT_X;
    return;
  }
  if (chr == '\n')
  {
    at_row++;
    return;
  }
  if (at_col >= VID_COLS)
  {
    at_col = 0;
    at_row++;
  }
  vid_pen = rev ? PEN_KEY : pens[role];
  vid_put(at_col, at_row, chr);
  at_col++;
}

void zx_cputs(const char *text)
{
  static uint8_t first;

  first = at_row;
  while (*text)
    zx_cputc((unsigned char)*text++);
  vid_flush_rows(first, at_row);
}

void zx_cclear(unsigned char count)
{
  while (count--)
    zx_cputc(' ');
}

void zx_clrscr(void)
{
  scroll_forget(VID_NONE);
  vid_begin();
  bar_row = VID_NONE;
  at_col = 0;
  at_row = 0;
}

unsigned char zx_revers(unsigned char onoff)
{
  static uint8_t was;

  was = rev;
  rev = onoff;
  return was;
}

unsigned char zx_textcolor(unsigned char new_role)
{
  static uint8_t was;

  was = role;
  role = new_role;
  return was;
}

/* The screen is drawn whenever the lobby looks for a key; a name too long for
   its place moves on a step while none comes */
unsigned char zx_kbhit(void)
{
  vid_flush();
  if (!key)
    key = kbd_get();
  if (!key)
    scroll_tick();
  return key != 0;
}

unsigned char zx_cgetc(void)
{
  static uint8_t pressed;

  while (!zx_kbhit())
    zx_halt();
  pressed = key;
  key = 0;
  return pressed;
}

void zx_frame(bool qa_mode, const char *user, const char *endpoint)
{
  static uint8_t col, len;
  static const char *host, *end;

  vid_pen = PEN_BAR;
  vid_fill(0, TITLE_Y, VID_COLS, ' ');
  col = vid_text(TEXT_X, TITLE_Y, "FujiNet ", 8, false);
  vid_pen = PEN_BAR_NAME;
  col = vid_text(col, TITLE_Y, "Lobby", 5, false);
  if (qa_mode)
  {
    vid_pen = PEN_ALARM;
    vid_text(col + 1, TITLE_Y, " QA ", 4, false);
  }
  if (user && *user)
  {
    len = (uint8_t)strlen(user);
    vid_pen = PEN_BAR_NAME;
    vid_text(VID_COLS - 1 - len, TITLE_Y, user, len, false);
  }

  /* The host of N:https://host/games */
  host = strstr(endpoint, "://");
  host = host ? host + 3 : endpoint;
  end = strchr(host, '/');
  len = (uint8_t)(end ? end - host : strlen(host));
  vid_pen = PEN_BAR;
  vid_fill(0, STATUS_Y, VID_COLS, ' ');
  vid_text(TEXT_X, STATUS_Y, host, len, false);

  vid_pen = PEN_RULE;
  vid_fill(0, FOOT_Y, VID_COLS, G_RULE);
  vid_flush();
}

void zx_list_head(const char *left, const char *right)
{
  static uint8_t col, len;

  scroll_forget(VID_NONE);
  vid_bar(VID_NONE, 0);
  bar_row = VID_NONE;

  vid_pen = PEN_RULE;
  vid_fill(0, 1, VID_COLS, G_RULE);
  vid_put(TEXT_X, 1, ' ');
  vid_pen = PEN_PANE;
  col = vid_text(TEXT_X + 1, 1, left, VID_COLS - 14, false);
  vid_put(col, 1, ' ');

  len = (uint8_t)strlen(right);
  vid_pen = PEN_MORE;
  vid_put(VID_COLS - 3 - len, 1, ' ');
  vid_text(VID_COLS - 2 - len, 1, right, len, false);
  vid_put(VID_COLS - 2, 1, ' ');
  vid_flush_rows(1, 1);
}

void zx_list_row(unsigned char col, unsigned char row, unsigned char width, unsigned char indent,
                 const char *name, const char *count, bool selected)
{
  static uint8_t room, len;

  scroll_forget(row);
  len = (uint8_t)strlen(count);
  room = width - indent - 1 - len;

  vid_pen = PEN_TEXT;
  vid_fill(col, row, width, ' ');
  vid_text(col + indent, row, name, room, false);
  vid_pen = PEN_LABEL;
  vid_text(col + width - len, row, count, len, false);

  if (selected)
  {
    bar_row = row;
    vid_bar(row, 0);
    scroll_start(col + indent, row, room, name, PEN_TEXT);
  }
  else if (bar_row == row)
  {
    bar_row = VID_NONE;
    vid_bar(VID_NONE, 0);
  }
  vid_flush_rows(row, row);
}

/* A key's name, then what it does; the column after a gap of two */
static uint8_t hint(uint8_t col, uint8_t row, const char *name, const char *text)
{
  vid_pen = PEN_KEY;
  col = vid_text(col, row, name, VID_COLS, false);
  vid_pen = PEN_HINT;
  col = vid_text(col, row, text, VID_COLS, false);
  return col + 2;
}

void zx_footer(bool in_game, bool any)
{
  static uint8_t col;

  col = TEXT_X;
  if (any)
    col = hint(col, HINT1_Y, "ENTER", in_game ? " Play" : " View");
  hint(col, HINT1_Y, "BREAK", in_game ? " Back" : " Exit");

  col = hint(TEXT_X, HINT2_Y, "R", " Refresh");
  col = hint(col, HINT2_Y, "Q", " QA");
  hint(col, HINT2_Y, "C", " Name");
  vid_flush_rows(HINT1_Y, HINT2_Y);
}

#endif /* __SPECTRUM__ */
