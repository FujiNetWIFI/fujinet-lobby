#include <string.h>

#include "fujidisp.h"

/* MARIA colours: hue << 4 | luminance. A PAL console's hues sit one
 * higher than an NTSC one's for the same colour. */
#define C_BLACK  0x00
#define C_WHITE  0x0F
#define C_FRAME  0x9A           /* light blue */
#define C_BAR    0x84           /* the selection bar's blue */
#define PAL_HUE  0x10

static unsigned char cur_col, cur_row, cur_under;
static bool cur_on;             /* the cursor is placed */
static bool cur_lit;            /* ...and showing its block right now */
static unsigned char blink;     /* frames into the 24-frame blink */

static unsigned char bar_last[DISP_COLS];

static char clean(char chr)
{
    return (chr < 32 || chr > 126) ? ' ' : chr;
}

void disp_init(void)
{
    unsigned char shift;

    mt_init(' ');
    shift = mt_pal ? PAL_HUE : 0;
    mt_background(C_BLACK);
    mt_palette(0, C_WHITE, C_BLACK, (unsigned char)(C_FRAME + shift));
    mt_palette(1, C_WHITE, (unsigned char)(C_BAR + shift),
               (unsigned char)(C_FRAME + shift));
}

void disp_cls(void)
{
    cur_on = false;
    mt_clear(' ');
}

void disp_row_clear(unsigned char row)
{
    if (row >= DISP_ROWS)
        return;
    mt_at(IN_L, row);
    mt_fill(' ', IN_W);
    mt_at(IN_L, row);
    mt_setpal(0, IN_W);
}

void disp_at_hi(unsigned char col, unsigned char row, const char *str,
                bool highlight)
{
    unsigned char count;

    if (row >= DISP_ROWS || col > IN_R)
        return;
    mt_at(col, row);
    count = mt_text(str, (unsigned char)(IN_R + 1 - col));
    mt_at(col, row);
    mt_setpal(highlight, count);
}

void disp_text(unsigned char col, unsigned char row,
               volatile unsigned char *str, unsigned char max)
{
    unsigned char count;

    if (row >= DISP_ROWS || col > IN_R)
        return;
    if (max > IN_R + 1 - col)
        max = (unsigned char)(IN_R + 1 - col);
    mt_at(col, row);
    count = mt_text((const char *)str, max);
    mt_at(col, row);
    mt_setpal(0, count);
}

void disp_at(unsigned char col, unsigned char row, const char *str)
{
    disp_at_hi(col, row, str, false);
}

void disp_char_hi(unsigned char col, unsigned char row, char chr,
                  bool highlight)
{
    if (row >= DISP_ROWS || col > IN_R)
        return;
    mt_at(col, row);
    mt_put(clean(chr));
    mt_at(col, row);
    mt_setpal(highlight, 1);
}

void disp_char(unsigned char col, unsigned char row, char chr)
{
    disp_char_hi(col, row, chr, false);
}

void disp_tile(unsigned char col, unsigned char row, unsigned char tile)
{
    if (row >= DISP_ROWS || col >= DISP_COLS)
        return;
    mt_at(col, row);
    mt_put(tile);
    mt_at(col, row);
    mt_setpal(0, 1);
}

void disp_box(unsigned char left, unsigned char top, unsigned char right,
              unsigned char bottom, const char *title)
{
    unsigned char idx;

    mt_at(left, top);
    mt_put(T_TL);
    mt_fill(T_HLINE, (unsigned char)(right - left - 1));
    mt_put(T_TR);
    mt_at(left, bottom);
    mt_put(T_BL);
    mt_fill(T_HLINE, (unsigned char)(right - left - 1));
    mt_put(T_BR);
    for (idx = (unsigned char)(top + 1); idx < bottom; idx++) {
        mt_at(left, idx);
        mt_put(T_VLINE);
        mt_at(right, idx);
        mt_put(T_VLINE);
    }
    if (title) {
        unsigned char len = (unsigned char)strlen(title);
        unsigned char span = (unsigned char)(right - left - 1);
        unsigned char start;

        if (len + 2 > span)
            len = (unsigned char)(span - 2);
        start = (unsigned char)(left + 1 + (span - len - 2) / 2);
        mt_at(start, top);
        mt_put(' ');
        for (idx = 0; idx < len; idx++)
            mt_put(title[idx]);
        mt_put(' ');
    }
}

void disp_frame(const char *title)
{
    disp_cls();
    disp_box(FRAME_L, FRAME_T, FRAME_R, FRAME_B, title);
}

void disp_row_invert(unsigned char row, bool inverted)
{
    if (row >= DISP_ROWS)
        return;
    mt_at(IN_L, row);
    mt_setpal(inverted, IN_W);
}

void disp_bar_reset(void)
{
    memset(bar_last, 0xFF, sizeof bar_last);
}

void disp_bar(unsigned char col, unsigned char row, unsigned char cells,
              unsigned char num, unsigned char den)
{
    unsigned int pixels;
    unsigned char idx, tile;

    if (den == 0)
        den = 1;
    if (num > den)
        num = den;
    pixels = (unsigned int)num * (unsigned int)(cells * 8u) / den;
    for (idx = 0; idx < cells && idx < DISP_COLS; idx++) {
        if (pixels >= 8) {
            tile = T_BAR0 + 8;
            pixels -= 8;
        } else {
            tile = (unsigned char)(T_BAR0 + pixels);
            pixels = 0;
        }
        if (bar_last[idx] != tile) {
            bar_last[idx] = tile;
            disp_tile((unsigned char)(col + idx), row, tile);
        }
    }
}

/* What the block covers is read back as it lights, and put back only if
 * the block is still there: a cell redrawn underneath it wins. */
static void cursor_paint(bool lit)
{
    unsigned char here = mt_get(cur_col, cur_row);

    mt_at(cur_col, cur_row);
    if (lit) {
        cur_under = here == T_CURSOR ? ' ' : here;
        mt_put(T_CURSOR);
    } else if (here == T_CURSOR) {
        mt_put(cur_under);
    }
    cur_lit = lit;
}

void disp_cursor_at(unsigned char col, unsigned char row)
{
    if (cur_on)
        cursor_paint(false);
    cur_col = col;
    cur_row = row;
    cur_on = true;
    blink = 0;
    cursor_paint(true);
}

void disp_cursor_tick(void)
{
    bool lit;

    if (!cur_on)
        return;
    /* 12 on, 12 off, counted in calls: the caller ticks once a frame */
    if (++blink >= 24)
        blink = 0;
    lit = (bool)(blink < 12);
    if (lit != cur_lit)
        cursor_paint(lit);
}

void disp_cursor_off(void)
{
    if (cur_on)
        cursor_paint(false);
    cur_on = false;
}

void disp_at_u16(unsigned char col, unsigned char row, unsigned int value)
{
    char buf[6];
    unsigned char idx = 5;

    buf[5] = '\0';
    do {
        buf[--idx] = (char)('0' + (value % 10u));
        value /= 10u;
    } while (value != 0 && idx != 0);
    disp_at(col, row, buf + idx);
}

void disp_at_hex8(unsigned char col, unsigned char row, unsigned char value)
{
    static const char hex[] = "0123456789ABCDEF";
    char buf[3];

    buf[0] = hex[(value >> 4) & 0x0F];
    buf[1] = hex[value & 0x0F];
    buf[2] = '\0';
    disp_at(col, row, buf);
}
