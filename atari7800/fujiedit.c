/* fujiedit.c -- the text editor: the question on one line ("HOST NAME?"),
 * the answer under it with the blinking block cursor, and below, framed, the
 * on-screen keyboard for the joystick. */

#include <string.h>

#include "fujidisp.h"
#include "fujiedit.h"
#include "fujiin.h"

#define TITLE_ROW  1
#define VALUE_ROW  2
#define VALUE_COL  IN_L
#define VALUE_W    IN_W
#define BOX_L      5
#define BOX_T      4
#define BOX_R      26
#define BOX_B      17
#define GRID_COL0  8
#define GRID_ROW0  6
#define GRID_PITCH 2
#define GRID_COLS  16
#define GRID_ROWS  4
#define ACT_ROW    15
#define ACT_CELLS  5
#define FOOT_ROW   19

char fn_entry[FN_ENTRY_MAX];

static unsigned char glen;
static unsigned char gmax;
static unsigned char gcase;
static unsigned char grid_x, grid_y;

static const char *act_text[ACT_CELLS] = { "CASE", "SPC", "DEL", "OK", "ESC" };
static const unsigned char act_col[ACT_CELLS] = { 7, 12, 16, 20, 23 };

static char cell_char(unsigned char cell_x, unsigned char cell_y)
{
    char chr = (char)(0x20 + cell_y * GRID_COLS + cell_x);

    if (gcase && chr >= 'A' && chr <= 'Z')
        chr = (char)(chr + 0x20);
    return chr;
}

static unsigned char grid_screen_row(unsigned char cell_y)
{
    return (unsigned char)(GRID_ROW0 + cell_y * GRID_PITCH);
}

static void draw_cell(unsigned char cell_x, unsigned char cell_y, bool sel)
{
    disp_char_hi((unsigned char)(GRID_COL0 + cell_x), grid_screen_row(cell_y),
                 cell_char(cell_x, cell_y), sel);
}

/* A grid row is one string, then the picked cell is lit. */
static void draw_grid(void)
{
    char line[GRID_COLS + 1];
    unsigned char cell_x, cell_y;

    line[GRID_COLS] = '\0';
    for (cell_y = 0; cell_y < GRID_ROWS; cell_y++) {
        for (cell_x = 0; cell_x < GRID_COLS; cell_x++)
            line[cell_x] = cell_char(cell_x, cell_y);
        disp_at(GRID_COL0, grid_screen_row(cell_y), line);
    }
    if (grid_y < GRID_ROWS)
        draw_cell(grid_x, grid_y, true);
}

static void draw_actions(void)
{
    unsigned char idx;

    for (idx = 0; idx < ACT_CELLS; idx++)
        disp_at_hi(act_col[idx], ACT_ROW, act_text[idx],
                   (bool)(grid_y == GRID_ROWS && grid_x == idx));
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

static void move_to(unsigned char new_x, unsigned char new_y)
{
    if (grid_y == GRID_ROWS)
        disp_at_hi(act_col[grid_x], ACT_ROW, act_text[grid_x], false);
    else
        draw_cell(grid_x, grid_y, false);

    grid_x = new_x;
    grid_y = new_y;

    if (grid_y == GRID_ROWS)
        disp_at_hi(act_col[grid_x], ACT_ROW, act_text[grid_x], true);
    else
        draw_cell(grid_x, grid_y, true);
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
        unsigned char event = in_read();

        disp_cursor_tick();
        switch (event) {
        case IN_NONE:
            break;

        case IN_UP:
            if (grid_y == GRID_ROWS)
                move_to((unsigned char)(grid_x * 3 + 1), GRID_ROWS - 1);
            else if (grid_y > 0)
                move_to(grid_x, (unsigned char)(grid_y - 1));
            break;

        case IN_DOWN:
            if (grid_y < GRID_ROWS - 1)
                move_to(grid_x, (unsigned char)(grid_y + 1));
            else if (grid_y == GRID_ROWS - 1)
                move_to((unsigned char)(grid_x * ACT_CELLS / GRID_COLS),
                        GRID_ROWS);
            break;

        case IN_LEFT:
            if (grid_x > 0)
                move_to((unsigned char)(grid_x - 1), grid_y);
            break;

        case IN_RIGHT:
            if (grid_y == GRID_ROWS) {
                if (grid_x + 1 < ACT_CELLS)
                    move_to((unsigned char)(grid_x + 1), grid_y);
            } else if (grid_x + 1 < GRID_COLS) {
                move_to((unsigned char)(grid_x + 1), grid_y);
            }
            break;

        case IN_FIRE:
            if (grid_y < GRID_ROWS) {
                type_char(cell_char(grid_x, grid_y));
                break;
            }
            switch (grid_x) {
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
    grid_x = 0;
    grid_y = 2;

    disp_cls();
    disp_at(IN_L, TITLE_ROW, title);
    disp_at((unsigned char)(IN_L + strlen(title)), TITLE_ROW, "?");
    disp_box(BOX_L, BOX_T, BOX_R, BOX_B, "KEYBOARD");
    disp_at(IN_L, FOOT_ROW, "1--PICK  2--DEL  SEL--CASE");
    disp_at(IN_L, FOOT_ROW + 1, "PAUSE--OK  ESC CELL--CANCEL");
    draw_grid();
    draw_actions();
    draw_value();

    accepted = edit_loop();
    disp_cursor_off();
    return accepted;
}
