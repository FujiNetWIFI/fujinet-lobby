/* Canonical home: fujinet-config nes/ (fn-config-nes worktree). This is a
 * synced copy -- fix bugs THERE, re-sync. */

#include <conio.h>
#include <string.h>

#include "fujidisp.h"

/* The palette, Family BASIC's: black ground, white text, light blue frame
 * (and a dark blue no screen uses yet). Every attribute is 0, so this one
 * background palette is the whole screen. */
static const unsigned char palette[4] = { 0x0F, 0x30, 0x21, 0x02 };

void __fastcall__ disp_pal_set(unsigned char idx, unsigned char val);

/* The shadow: what each cell shows, without the reverse bit. In WRAM, where
 * cc65 keeps BSS on this target; the console's own 2K holds the stacks and
 * the conio buffer. */
static char shadow[DISP_ROWS][DISP_COLS];

static unsigned char cur_col, cur_row;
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
    unsigned char idx;

    for (idx = 0; idx < 4; idx++)
        disp_pal_set(idx, palette[idx]);
    revers(0);
    disp_cls();
}

void disp_cls(void)
{
    cur_on = false;
    clrscr();
    memset(shadow, ' ', sizeof shadow);
}

void disp_row_clear(unsigned char row)
{
    if (row >= DISP_ROWS)
        return;
    revers(0);
    cclearxy(IN_L, row, IN_W);
    memset(&shadow[row][IN_L], ' ', IN_W);
}

void disp_at_hi(unsigned char col, unsigned char row, const char *str,
                bool highlight)
{
    if (row >= DISP_ROWS || col > IN_R)
        return;
    revers(highlight ? 1 : 0);
    gotoxy(col, row);
    while (*str && col <= IN_R) {
        char chr = clean(*str++);

        cputc(chr);
        shadow[row][col++] = chr;
    }
    revers(0);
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
    chr = clean(chr);
    revers(highlight ? 1 : 0);
    cputcxy(col, row, chr);
    revers(0);
    shadow[row][col] = chr;
}

void disp_char(unsigned char col, unsigned char row, char chr)
{
    disp_char_hi(col, row, chr, false);
}

void disp_tile(unsigned char col, unsigned char row, unsigned char tile)
{
    if (row >= DISP_ROWS || col >= DISP_COLS)
        return;
    revers(0);
    cputcxy(col, row, (char)tile);
    shadow[row][col] = (char)tile;
}

void disp_box(unsigned char left, unsigned char top, unsigned char right,
              unsigned char bottom, const char *title)
{
    unsigned char idx;

    disp_tile(left, top, T_TL);
    disp_tile(right, top, T_TR);
    disp_tile(left, bottom, T_BL);
    disp_tile(right, bottom, T_BR);
    for (idx = (unsigned char)(left + 1); idx < right; idx++) {
        disp_tile(idx, top, T_HLINE);
        disp_tile(idx, bottom, T_HLINE);
    }
    for (idx = (unsigned char)(top + 1); idx < bottom; idx++) {
        disp_tile(left, idx, T_VLINE);
        disp_tile(right, idx, T_VLINE);
    }
    if (title) {
        unsigned char len = (unsigned char)strlen(title);
        unsigned char span = (unsigned char)(right - left - 1);
        unsigned char pos;

        if (len + 2 > span)
            len = (unsigned char)(span - 2);
        pos = (unsigned char)(left + 1 + (span - len - 2) / 2);
        disp_char(pos, top, ' ');
        for (idx = 0; idx < len; idx++)
            disp_char((unsigned char)(pos + 1 + idx), top, title[idx]);
        disp_char((unsigned char)(pos + 1 + len), top, ' ');
    }
}

void disp_frame(const char *title)
{
    disp_cls();
    disp_box(FRAME_L, FRAME_T, FRAME_R, FRAME_B, title);
}

void disp_row_invert(unsigned char row, bool inverted)
{
    unsigned char col;

    if (row >= DISP_ROWS)
        return;
    revers(inverted ? 1 : 0);
    gotoxy(IN_L, row);
    for (col = IN_L; col <= IN_R; col++)
        cputc(shadow[row][col]);
    revers(0);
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

static void cursor_paint(bool lit)
{
    revers(0);
    cputcxy(cur_col, cur_row, lit ? (char)T_CURSOR : shadow[cur_row][cur_col]);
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
    unsigned char pos = 5;

    buf[5] = '\0';
    do {
        buf[--pos] = (char)('0' + (value % 10u));
        value /= 10u;
    } while (value != 0 && pos != 0);
    disp_at(col, row, buf + pos);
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
