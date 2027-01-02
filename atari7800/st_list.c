/* st_list.c -- ST_LIST: the games list and a game's list of tables, as in
 * clients/src/main.c. Pick a game to see its tables, pick a table to join it
 * (ST_BOOT).
 *
 * A page is read in one go and copied into `entries`, so moving the bar costs
 * no traffic. The server is asked for one entry more than is drawn; getting
 * it is what says there is a page after this one.
 */

#include <stdlib.h>
#include <string.h>

#include "fujidisp.h"
#include "fujiin.h"
#include "netraw.h"
#include "sfx.h"
#include "state.h"

/* A game or a table, whichever is listed. */
typedef struct {
    unsigned char key;              /* the game's appkey, or the table's id */
    unsigned char players;
    unsigned char seats;            /* tables only */
    char name[TABLE_FIELD];
} Entry;

static Entry entries[LIST_ROWS];
static unsigned char count;         /* entries on this page */
static unsigned char cur;           /* the selected one */
static unsigned char page;
static bool more;                   /* there is a page after this one */

/* Where the games list was left, for the way back. */
static unsigned char game_page, game_cur;

/* A string clipped to `width` columns. */
static void draw_clipped(unsigned char col, unsigned char row,
                         const char *str, unsigned char width)
{
    unsigned char idx;

    for (idx = 0; idx < width && str[idx] != 0; idx++)
        disp_char((unsigned char)(col + idx), row, str[idx]);
}

/* The selected name in full, since its row may have clipped it: on two lines
 * if it needs them, broken at a space. */
static void panel_draw(void)
{
    const char *name;
    unsigned char len;

    disp_row_clear(PANEL_ROW);
    disp_row_clear(PANEL_ROW + 1);
    if (count == 0)
        return;
    name = entries[cur].name;
    len = (unsigned char)strlen(name);
    if (len > IN_W) {
        for (len = IN_W; len != 0 && name[len] != ' '; len--)
            ;
        if (len == 0)
            len = IN_W;
    }
    draw_clipped(IN_L, PANEL_ROW, name, len);
    name += len;
    if (*name == ' ')
        name++;
    draw_clipped(IN_L, PANEL_ROW + 1, name, IN_W);
}

static void label_draw(void)
{
    disp_row_clear(LABEL_ROW);
    disp_at(IN_L, LABEL_ROW, in_game ? game_name : "GAME");
    disp_at(COUNT_END - 6, LABEL_ROW, in_game ? "PLAYERS" : " ONLINE");
}

static void entry_draw(unsigned char idx)
{
    const Entry *entry = &entries[idx];
    unsigned char row = (unsigned char)(LIST_TOP + idx);
    unsigned char col = in_game ? TABLE_COL : GAME_COL;
    unsigned char left;
    char txt[8];                    /* "255/255" */

    utoa(entry->players, txt, 10);
    if (in_game) {
        strcat(txt, "/");
        utoa(entry->seats, txt + strlen(txt), 10);
    }
    left = (unsigned char)(COUNT_END + 1 - strlen(txt));
    draw_clipped(col, row, entry->name, (unsigned char)(left - 1 - col));
    disp_at(left, row, txt);
}

/* The page in the reply window, into `entries`. */
static void entries_copy(void)
{
    volatile unsigned char *reply = FN_REPLY;
    unsigned char field = in_game ? TABLE_FIELD : GAME_FIELD;
    unsigned char idx, pos;
    Entry *entry = entries;

    for (idx = 0; idx < count; idx++) {
        entry->key = reply[0];      /* GAME_TYPE or TABLE_ID */
        for (pos = 0; pos < (unsigned char)(field - 1); pos++)
            entry->name[pos] = (char)reply[GAME_NAME + pos];
        entry->name[pos] = 0;
        if (in_game) {
            entry->players = reply[TABLE_PLAYERS];
            entry->seats = reply[TABLE_SEATS];
            reply += TABLE_STRIDE;
        } else {
            entry->players = reply[GAME_PLAYERS];
            reply += GAME_STRIDE;
        }
        entry++;
    }
}

/* Read the current page. False if the lobby could not be asked; an empty
 * list is true with a count of 0. */
static bool page_fetch(void)
{
    unsigned char stride = in_game ? TABLE_STRIDE : GAME_STRIDE;
    unsigned char got;
    unsigned int len;
    bool opened;

    count = 0;
    more = false;
    opened = netraw_lobby_open(in_game ? NET_TABLES : NET_GAMES,
                               (unsigned int)page * LIST_ROWS);
    if (opened && netraw_read(LIST_HEADER) >= LIST_HEADER) {
        got = FN_REPLY[0];
        if (got > FETCH_ENTRIES)
            got = FETCH_ENTRIES;
        if (got != 0) {
            len = netraw_read((unsigned int)got * stride);
            if (len < (unsigned int)got * stride)
                got = (unsigned char)(len / stride);
        }
        more = (bool)(got > LIST_ROWS);
        count = more ? LIST_ROWS : got;
        entries_copy();
    }
    netraw_close();
    return (bool)(opened || !netraw_fault);
}

/* Fetch and draw the current page. The old one stays up while it loads. */
static void list_page(void)
{
    unsigned char idx;
    bool reached;

    status_line(in_game ? "GETTING TABLES..." : "GETTING GAMES...");
    reached = page_fetch();
    if (reached && count == 0 && page != 0) {
        /* Past the end of a list that has shrunk: start over. */
        page = 0;
        reached = page_fetch();
    }
    if (cur >= count)
        cur = 0;

    for (idx = 0; idx < LIST_ROWS; idx++) {
        disp_row_clear((unsigned char)(LIST_TOP + idx));
        if (idx < count)
            entry_draw(idx);
    }
    disp_tile(FRAME_R, LIST_TOP, page != 0 ? T_MORE_UP : T_VLINE);
    disp_tile(FRAME_R, LIST_LAST_ROW, more ? T_MORE_DOWN : T_VLINE);
    label_draw();
    draw_legend();
    panel_draw();

    if (count != 0)
        disp_row_invert((unsigned char)(LIST_TOP + cur), true);
    else
        disp_at(TABLE_COL, LIST_TOP + 1,
                !reached ? "LOBBY UNREACHABLE"
                : in_game ? "NO TABLES AVAILABLE" : "NO GAMES ONLINE");

    if (!reached) {
        fail_code("NET", netraw_err);
        disp_at(IN_R - 4, STATUS_ROW, "PAUSE");
    } else {
        status_line(qa_mode ? "PAUSE--RELOAD  SELECT--MAIN"
                            : "PAUSE--RELOAD  SELECT--QA");
    }
}

static void list_draw(void)
{
    draw_frame();
    list_page();
}

static void page_go(unsigned char target)
{
    page = target;
    cur = 0;
    list_page();
}

/* The bar. Off either end it goes to the page that way, and from the last
 * page to the first; a list of one page wraps in place. */
static void bar_move(signed char dir)
{
    unsigned char next = (unsigned char)(cur + dir);

    if (count == 0)
        return;
    if (next >= count) {            /* 255 when off the top */
        if (dir < 0) {
            if (page != 0) {
                page_go((unsigned char)(page - 1));
                return;
            }
            if (more)
                return;
            next = (unsigned char)(count - 1);
        } else {
            if (more || page != 0) {
                page_go(more ? (unsigned char)(page + 1) : 0);
                return;
            }
            next = 0;
        }
    }
    disp_row_invert((unsigned char)(LIST_TOP + cur), false);
    cur = next;
    disp_row_invert((unsigned char)(LIST_TOP + cur), true);
    panel_draw();
}

static void game_open(void)
{
    if (entries[cur].key == 0) {    /* no appkey to hand its server over in */
        sfx_beep();
        return;
    }
    game_type = entries[cur].key;
    strcpy(game_name, entries[cur].name);
    game_page = page;
    game_cur = cur;
    in_game = true;
    page_go(0);
}

static void game_close(void)
{
    in_game = false;
    page = game_page;
    cur = game_cur;
    list_page();
}

void st_list(void)
{
    list_draw();
    while (state == ST_LIST) {
        switch (in_read()) {
        case IN_UP:
            bar_move(-1);
            break;
        case IN_DOWN:
            bar_move(1);
            break;
        case IN_LEFT:
            if (page != 0)
                page_go((unsigned char)(page - 1));
            break;
        case IN_RIGHT:
            if (more)
                page_go((unsigned char)(page + 1));
            break;
        case IN_BACK:
            if (in_game) {
                game_close();
            } else if (in_was_reset()) {
                fuji_a7800_config();    /* does not return */
            } else {
                name_edit();        /* fn_edit owned the screen: full redraw */
                list_draw();
            }
            break;
        case IN_START:
            list_page();
            break;
        case IN_SELECT:
            qa_mode = !qa_mode;
            in_game = false;
            page = 0;
            cur = 0;
            list_draw();
            break;
        case IN_FIRE:
            if (count == 0)
                break;
            if (in_game) {
                table_id = entries[cur].key;
                strcpy(table_name, entries[cur].name);
                state = ST_BOOT;
            } else {
                game_open();
            }
            break;
        }
    }
}
