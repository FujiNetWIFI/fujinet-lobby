/* Canonical home: fujinet-config nes/ (fn-config-nes worktree). This is a
 * synced copy -- fix bugs THERE, re-sync. */

/* fujiedit.c -- the text editor, drawn as a Family BASIC prompt: the
 * question on one line ("HOST NAME?"), the answer under it with the blinking
 * block cursor, and below, framed, the on-screen keyboard for the pad. */

#include <string.h>

#include "fujidisp.h"
#include "fujiedit.h"
#include "fujiin.h"

#define TITLE_ROW  3
#define VALUE_ROW  4
#define VALUE_COL  IN_L
#define VALUE_W    IN_W
#define BOX_L      5
#define BOX_T      7
#define BOX_R      26
#define BOX_B      20
#define GRID_COL0  8
#define GRID_ROW0  9
#define GRID_PITCH 2
#define GRID_COLS  16
#define GRID_ROWS  4
#define ACT_ROW    18
#define ACT_CELLS  5
#define FOOT_ROW   22

char fn_entry[FN_ENTRY_MAX];

static unsigned char glen;
static unsigned char gmax;
static unsigned char gcase;
static unsigned char sel_col, sel_row;

static const char *act_text[ACT_CELLS] = { "CASE", "SPC", "DEL", "OK", "ESC" };
static const unsigned char act_col[ACT_CELLS] = { 7, 12, 16, 20, 23 };

static char cell_char(unsigned char cell_col, unsigned char cell_row)
{
    char chr = (char)(0x20 + cell_row * GRID_COLS + cell_col);

    if (gcase && chr >= 'A' && chr <= 'Z')
        chr = (char)(chr + 0x20);
    return chr;
}

static unsigned char grid_screen_row(unsigned char cell_row)
{
    return (unsigned char)(GRID_ROW0 + cell_row * GRID_PITCH);
}

static void draw_cell(unsigned char cell_col, unsigned char cell_row, bool sel)
{
    disp_char_hi((unsigned char)(GRID_COL0 + cell_col),
                 grid_screen_row(cell_row), cell_char(cell_col, cell_row), sel);
}

static void draw_grid(void)
{
    unsigned char cell_col, cell_row;

    for (cell_row = 0; cell_row < GRID_ROWS; cell_row++)
        for (cell_col = 0; cell_col < GRID_COLS; cell_col++)
            draw_cell(cell_col, cell_row,
                      (bool)(sel_row == cell_row && sel_col == cell_col));
}

static void draw_actions(void)
{
    unsigned char idx;

    for (idx = 0; idx < ACT_CELLS; idx++)
        disp_at_hi(act_col[idx], ACT_ROW, act_text[idx],
                   (bool)(sel_row == GRID_ROWS && sel_col == idx));
}

static void draw_value(void)
{
    unsigned char start = 0;
    unsigned char idx;

    if (glen > VALUE_W - 1)
        start = (unsigned char)(glen - (VALUE_W - 1));

    disp_row_clear(VALUE_ROW);
    for (idx = 0; (unsigned char)(start + idx) < glen; idx++)
        disp_char((unsigned char)(VALUE_COL + idx), VALUE_ROW,
                  fn_entry[start + idx]);
    disp_cursor_at((unsigned char)(VALUE_COL + idx), VALUE_ROW);
}

static void move_to(unsigned char new_col, unsigned char new_row)
{
    if (sel_row == GRID_ROWS)
        disp_at_hi(act_col[sel_col], ACT_ROW, act_text[sel_col], false);
    else
        draw_cell(sel_col, sel_row, false);

    sel_col = new_col;
    sel_row = new_row;

    if (sel_row == GRID_ROWS)
        disp_at_hi(act_col[sel_col], ACT_ROW, act_text[sel_col], true);
    else
        draw_cell(sel_col, sel_row, true);
}

static void type_char(char chr)
{
    if (glen >= gmax)
        return;
    fn_entry[glen++] = chr;
    fn_entry[glen] = '\0';
    draw_value();
}

static void backspace(void)
{
    if (glen == 0)
        return;
    fn_entry[--glen] = '\0';
    draw_value();
}

/* The keys, until OK or cancel. */
static bool edit_loop(void)
{
    for (;;) {
        unsigned char event = in_read_text();

        disp_cursor_tick();
        switch (event) {
        case IN_NONE:
            break;

        /* typed on a keyboard */
        case IN_CHAR:
            type_char(in_char());
            break;
        case IN_BS:
            backspace();
            break;
        case IN_ENTER:
            return true;
        case IN_ESC:
            return false;

        case IN_UP:
            if (sel_row == GRID_ROWS)
                move_to((unsigned char)(sel_col * 3 + 1), GRID_ROWS - 1);
            else if (sel_row > 0)
                move_to(sel_col, (unsigned char)(sel_row - 1));
            break;

        case IN_DOWN:
            if (sel_row < GRID_ROWS - 1)
                move_to(sel_col, (unsigned char)(sel_row + 1));
            else if (sel_row == GRID_ROWS - 1)
                move_to((unsigned char)(sel_col * ACT_CELLS / GRID_COLS),
                        GRID_ROWS);
            break;

        case IN_LEFT:
            if (sel_col > 0)
                move_to((unsigned char)(sel_col - 1), sel_row);
            break;

        case IN_RIGHT:
            if (sel_row == GRID_ROWS) {
                if (sel_col + 1 < ACT_CELLS)
                    move_to((unsigned char)(sel_col + 1), sel_row);
            } else if (sel_col + 1 < GRID_COLS) {
                move_to((unsigned char)(sel_col + 1), sel_row);
            }
            break;

        case IN_FIRE:
            if (sel_row < GRID_ROWS) {
                type_char(cell_char(sel_col, sel_row));
                break;
            }
            switch (sel_col) {
            case 0:
                gcase = (unsigned char)(gcase ^ 1);
                draw_grid();
                break;
            case 1:
                type_char(' ');
                break;
            case 2:
                backspace();
                break;
            case 3:
                return true;
            default:            /* ESC -- the only way to cancel */
                return false;
            }
            break;

        case IN_BACK:
            backspace();
            break;

        case IN_SELECT:
            gcase = (unsigned char)(gcase ^ 1);
            draw_grid();
            break;

        case IN_START:
            return true;
        }
    }
}

bool fn_edit(const char *title, unsigned char maxlen)
{
    bool accepted;

    if (maxlen > FN_ENTRY_MAX - 1)
        maxlen = FN_ENTRY_MAX - 1;
    gmax = maxlen;
    fn_entry[maxlen] = '\0';
    glen = (unsigned char)strlen(fn_entry);
    gcase = 0;
    sel_col = 0;
    sel_row = 2;

    disp_cls();
    disp_at(IN_L, TITLE_ROW, title);
    disp_at((unsigned char)(IN_L + strlen(title)), TITLE_ROW, "?");
    disp_box(BOX_L, BOX_T, BOX_R, BOX_B, "KEYBOARD");
    if (in_has_keyboard()) {
        disp_at(IN_L, FOOT_ROW, "RETURN--OK  ESC--CANCEL");
    } else {
        disp_at(IN_L, FOOT_ROW, "A--PICK  B--DEL  SEL--CASE");
        disp_at(IN_L, FOOT_ROW + 1, "START--OK");
    }
    draw_grid();
    draw_actions();
    draw_value();

    accepted = edit_loop();
    disp_cursor_off();
    return accepted;
}
