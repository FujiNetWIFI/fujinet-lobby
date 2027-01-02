/* lobby.c -- FujiNet Game Lobby for the Atari 7800: entry point, the state
 * dispatcher, and the drawing helpers every screen shares.
 *
 * ../nes/ on the 7800: resolve a username, list the lobby's games and then a
 * game's tables, boot the chosen table's client. The screens and the flow are
 * the NES lobby's. The platform layer (maria, fujidisp, fujiin, fujiedit,
 * sfx) is fujinet-config atari7800/'s, and so is the look.
 */

#include <string.h>

#include "fujidisp.h"
#include "fujiin.h"
#include "sfx.h"
#include "state.h"

unsigned char state;

bool qa_mode;
bool in_game;
unsigned char game_type;
char game_name[GAME_FIELD];
unsigned char table_id;
char table_name[TABLE_FIELD];

char username[NAME_MAX + 1];

void status_line(const char *str)
{
    disp_row_clear(STATUS_ROW);
    disp_at(IN_L, STATUS_ROW, str);
}

/* "?MOUNT ERROR 8A", and a BEEP.
 * The code is the cartridge's own (FN_ETIMEOUT and friends) when the
 * transaction itself failed, else the reply command -- $15, a NAK from the
 * FujiNet. */
void fail(const char *what)
{
    fail_code(what, FN_ERRCODE != FN_OK ? FN_ERRCODE : FN_REPLYCMD);
}

void fail_code(const char *what, unsigned char code)
{
    unsigned char col = (unsigned char)(IN_L + 1 + strlen(what));

    disp_row_clear(STATUS_ROW);
    disp_at(IN_L, STATUS_ROW, "?");
    disp_at(IN_L + 1, STATUS_ROW, what);
    disp_at(col, STATUS_ROW, " ERROR ");
    disp_at_hex8((unsigned char)(col + 7), STATUS_ROW, code);
    sfx_beep();
}

void wait_frames(unsigned char count)
{
    while (count--)
        mt_sync();
}

/* A single rule across the text area, joined to the frame by tees. */
static void rule(unsigned char row)
{
    unsigned char col;

    disp_tile(FRAME_L, row, T_TEE_L);
    for (col = IN_L; col <= IN_R; col++)
        disp_tile(col, row, T_RULE);
    disp_tile(FRAME_R, row, T_TEE_R);
}

/* Text set into a frame edge, padded by a space either side the way
 * disp_box() sets its title. */
static void edge_text(unsigned char col, unsigned char row, const char *str)
{
    disp_char(col, row, ' ');
    disp_at((unsigned char)(col + 1), row, str);
    disp_char((unsigned char)(col + 1 + strlen(str)), row, ' ');
}

void draw_frame(void)
{
    disp_frame(NULL);
    edge_text(IN_L, FRAME_T, qa_mode ? "QA LOBBY" : "FUJINET LOBBY");
    if (username[0] != 0)
        edge_text((unsigned char)(IN_R - 1 - strlen(username)), FRAME_T,
                  username);
    rule(RULE1_ROW);
    rule(RULE2_ROW);
    rule(RULE3_ROW);
}

/* " (1)VIEW (2)NAME <>PAGE " over the games, " (1)JOIN (2)BACK <>PAGE " over
 * a game's tables. */
void draw_legend(void)
{
    unsigned char col = IN_L;

    disp_char(col++, LEGEND_ROW, ' ');
    disp_tile(col++, LEGEND_ROW, T_BTN_1);
    disp_at(col, LEGEND_ROW, in_game ? "JOIN " : "VIEW ");
    col += 5;
    disp_tile(col++, LEGEND_ROW, T_BTN_2);
    disp_at(col, LEGEND_ROW, in_game ? "BACK " : "NAME ");
    col += 5;
    disp_tile(col++, LEGEND_ROW, T_PAD_L);
    disp_tile(col++, LEGEND_ROW, T_PAD_R);
    disp_at(col, LEGEND_ROW, "PAGE ");
}

/* The power-on screen: no frame, the name typing itself out a character at a
 * time, then OK and the blinking cursor. Any press cuts it short. */
static void splash(void)
{
    static const char name[] = "FUJINET LOBBY";
    unsigned char idx;

    for (idx = 0; name[idx]; idx++) {
        disp_char((unsigned char)(IN_L + idx), 1, name[idx]);
        sfx_blip();
        wait_frames(1);
    }
    disp_at(IN_L, 2, "FOR THE ATARI 7800");
    disp_at(IN_L, 3, "(C) FUJINET PROJECT");
    disp_at(IN_L, 4, "OK");
    disp_cursor_at(IN_L, 5);
    for (idx = 0; idx < 60; idx++) {
        if (in_read() != IN_NONE)
            break;
        disp_cursor_tick();
    }
    disp_cursor_off();
}

void main(void)
{
    disp_init();
    sfx_init();
    in_init();

    if (!fuji_a7800_present()) {
        disp_at(IN_L, 1, "?NO FUJINET CART");
        sfx_beep();
        for (;;)
            ;
    }

    fuji_a7800_set_tv(mt_pal);

    splash();
    name_resolve();

    state = ST_LIST;
    for (;;) {
        switch (state) {
        case ST_BOOT:
            st_boot();
            break;
        default:
            st_list();
            break;
        }
    }
}
