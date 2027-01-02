/* constants.h -- the NES Lobby client's fixed numbers.
 *
 * RAM RULES. The NES has 2K of its own (zero page, the hardware stack, cc65's
 * PPU write buffer and the C stack) and, behind a FujiNet cartridge, 8K of
 * WRAM at $6000 that cc65's NES target uses for DATA/BSS. That is roomy next
 * to the ColecoVision this is ported from (../coleco), so one rule there is
 * relaxed and the rest are kept:
 *
 *   - A page's entries ARE copied to WRAM (st_list.c's `entries`), bounded at
 *     LIST_ROWS of fixed width, so the bar can move and the panel follow it
 *     without asking the server again.
 *   - A whole page fits one read of the cartridge's 1K reply window at $5000:
 *     16 tables are 576 bytes.
 *   - The reply window is only repainted by committing a transaction, so
 *     nothing reads a record out of it after a later transaction.
 *   - No arrays as locals beyond a few bytes, no printf family.
 */

#ifndef CONSTANTS_H
#define CONSTANTS_H

/* States. The name editor is a blocking call, not a state, because
 * fn_edit() runs no mailbox transactions and returns in place. */
enum {
  ST_LIST = 0,
  ST_BOOT
};

/* Screen geometry. cc65's conio is 32x28 (NTSC); the Family BASIC frame
 * (fujidisp.h) is rows 2-25, cols 1-30, with a 28-column text area inside.
 * Laid out the way the Google Calendar NES client lays out its screens:
 *
 *   row 2      the frame's top edge: "FUJINET LOBBY" left, username right
 *   row 3      "GAME", or the name of the game whose tables are listed
 *   row 4      rule
 *   rows 5-19  the games, or one game's tables
 *   row 20     rule
 *   rows 21-22 the selected name, spelled out
 *   row 23     rule
 *   row 24     status
 *   row 25     the frame's bottom edge, with the button legend set into it
 *
 * Arrows in the frame's right side, at the first and last list rows, say
 * there are more entries above or below.
 */
#define LABEL_ROW     3
#define RULE1_ROW     4
#define LIST_TOP      5
#define LIST_ROWS     15
#define LIST_LAST_ROW (LIST_TOP + LIST_ROWS - 1)
#define RULE2_ROW     20
#define PANEL_ROW     21        /* and PANEL_ROW + 1 */
#define RULE3_ROW     23
#define STATUS_ROW    24
#define LEGEND_ROW    25        /* = FRAME_B */

#define GAME_COL      2         /* a game's name */
#define TABLE_COL     3         /* a table's, indented under its game */
#define COUNT_END     29        /* the players, right-aligned to here */

/* Tiles this client adds below $20 (font.txt). */
#define T_RULE        0x19
#define T_TEE_L       0x0E
#define T_TEE_R       0x0F
#define T_BTN_A       0x08
#define T_BTN_B       0x09
#define T_PAD_L       0x0B
#define T_PAD_R       0x0C
#define T_MORE_UP     0x1A
#define T_MORE_DOWN   0x1B

/* The lobby's binary replies (server/README.md), bin=1, as read by
 * clients/src/main.c:
 *   /games              3-byte header {count, reserved, reserved}, then games
 *   /games/{type}       the same header, then tables
 *   /games/{type}/{id}  the table's two urls, no header */
#define LIST_HEADER    3

#define GAME_TYPE      0        /*   1  appkey key_id for the URL handoff */
#define GAME_NAME      1        /*  17 */
#define GAME_PLAYERS   18       /*   1  players online */
#define GAME_STRIDE    19

#define TABLE_ID       0        /*   1 */
#define TABLE_NAME     1        /*  33 */
#define TABLE_SEATS    34       /*   1 */
#define TABLE_PLAYERS  35       /*   1 */
#define TABLE_STRIDE   36

#define JOIN_SERVER    0        /*  65  written to appkey[game_type] */
#define JOIN_CLIENT    65       /*  65  TNFS host+path to mount and boot */
#define JOIN_SIZE      130

#define GAME_FIELD     17
#define TABLE_FIELD    33
#define URL_FIELD      65

/* One more than is drawn: a sixteenth entry only says there is a next page. */
#define FETCH_ENTRIES (LIST_ROWS + 1)

/* Username appkey: creator=1/app=1/key=0, the slot every FujiNet client
 * shares. The booted game's server URL goes to key = game_type. */
#define AK_CREATOR_LO 1
#define AK_CREATOR_HI 0
#define AK_APP        1
#define NAME_MAX      8         /* 2-8 chars, A-Z/0-9, like intv/st_name.bas */

#define HOST_SLOTS    8
#define HOST_STRIDE   32        /* READ_HOST_SLOTS: 8 x 32 bytes */
#define PAYLOAD_LEN   256       /* SET_DEVICE_FULLPATH's fixed buffer */

/* The NES has exactly one thing to mount into: the cartridge. */
#define DEVICE_SLOT   0
#define MODE_READ     1

/* fn_commit()'s wait, in seconds, around the network device's OPEN and
 * CLOSE: the cartridge gives those 90 s (an HTTPS round trip from a cold
 * ESP32 can be slow), so ours must outlast it for the cart's own timeout to
 * be the one that surfaces. */
#define NET_TIMEOUT   95

/* The normal and QA lobbies. Overridable for testing -- LOBBY_URL= and QA_URL=
 * on make's command line land here through the generated build/lobby_url.h. */
#include "lobby_url.h"
#ifndef LOBBY_URL
#define LOBBY_URL "N:https://lobby.fujinet.online/games"
#endif
#ifndef QA_URL
#define QA_URL "N:https://qalobby.fujinet.online/games"
#endif

#endif /* CONSTANTS_H */
