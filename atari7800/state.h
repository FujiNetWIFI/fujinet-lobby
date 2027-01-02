/* state.h -- the shared globals and the seams between the screen modules.
 *
 * One invariant to keep when adding code: the reply window at $0800 is only
 * repainted by committing a transaction. A page is copied out of it once,
 * into st_list.c's entries; everything after that -- the bar, the panel --
 * works from the copy. fn_edit() runs no transactions, which is what makes
 * "resolve, edit, write back" safe in st_name.c.
 */

#ifndef STATE_H
#define STATE_H

#include <stdbool.h>

#include <fujinet-fuji.h>
#include <fujinet-atari7800.h>
#include <fujinet-bus-atari7800.h>

#include "constants.h"

extern unsigned char state;

extern bool qa_mode;                /* the QA lobby rather than the normal one */
extern bool in_game;                /* listing one game's tables, not the games */
extern unsigned char game_type;     /* that game's appkey */
extern char game_name[GAME_FIELD];
extern unsigned char table_id;      /* the table to join, for st_boot() */
extern char table_name[TABLE_FIELD];

extern char username[NAME_MAX + 1];

/* lobby.c */
void status_line(const char *str);          /* STATUS_ROW, cleared first */
void fail(const char *what);                /* "?WHAT ERROR xx" + BEEP */
void fail_code(const char *what, unsigned char code); /* ...a given code */
void draw_frame(void);                      /* cls + frame + rules + name */
void draw_legend(void);                     /* the buttons, in the bottom edge */
void wait_frames(unsigned char count);      /* count vblanks, input ignored */

/* One screen per state; each draws itself, runs its own event loop, and
 * returns once it has set `state` to something else. */
void st_list(void);
void st_boot(void);                         /* joins table_id; returns only
                                               on failure, with the state
                                               set back to ST_LIST */

/* st_name.c -- blocking, no state of their own */
void name_resolve(void);                    /* appkey -> username, or editor */
void name_edit(void);                       /* OSK; caller redraws after */

#endif /* STATE_H */
