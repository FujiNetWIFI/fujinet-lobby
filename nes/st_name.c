/* st_name.c -- the shared FujiNet lobby username (appkey creator=1/app=1/
 * key=0), the slot the C clients and every game client read. The port of
 * intv/st_name.bas onto fn_edit(): resolve from the appkey with one retry (a
 * cold RP2040/ESP32 link right after the mailbox comes up can time out the
 * very first transaction), validate 2-8 chars of A-Z/0-9 (the slot is shared
 * by every FujiNet client, so it can hold junk left by something else, and
 * an unescaped character would corrupt a game's query string), and fall back
 * to the on-screen keyboard when empty or invalid. ../coleco/st_name.c, with
 * fn_edit() as a Family BASIC prompt ("YOUR NAME?") that also takes typing
 * from a Family BASIC or Subor keyboard.
 */

#include <string.h>

#include "fujiedit.h"
#include "fujiraw.h"
#include "state.h"

/* Fold a-z to A-Z in place; true if `name` is 2-8 chars of A-Z/0-9. */
static bool fold_valid(char *name)
{
    unsigned char len = (unsigned char)strlen(name);
    unsigned char idx;
    char chr;

    if (len < 2 || len > NAME_MAX)
        return false;
    for (idx = 0; idx < len; idx++) {
        chr = name[idx];
        if (chr >= 'a' && chr <= 'z') {
            chr = (char)(chr - 32);
            name[idx] = chr;
        }
        if (!((chr >= 'A' && chr <= 'Z') || (chr >= '0' && chr <= '9')))
            return false;
    }
    return true;
}

/* Run the editor over a copy of the current name. Only copies back and
 * writes the appkey on a valid accept; cancel leaves the stored name
 * untouched, and a cancel with nothing stored falls back to a placeholder so
 * the rest of the program always has something to draw. */
void name_edit(void)
{
    strcpy(fn_entry, username);
    for (;;) {
        if (!fn_edit("YOUR NAME", NAME_MAX))
            break;
        if (fold_valid(fn_entry)) {
            strcpy(username, fn_entry);
            if (fnraw_appkey_open(0, 1)) {
                fnraw_appkey_write(username);
                fnraw_appkey_close();
            }
            return;
        }
        /* Invalid (too short, or a folded char outside A-Z/0-9): re-run the
         * editor over the attempt so it can be fixed rather than retyped. */
    }
    if (username[0] == 0)
        strcpy(username, "NES");
}

void name_resolve(void)
{
    volatile unsigned char *src;
    unsigned int len;
    unsigned char idx, try;
    bool opened = false;

    draw_frame();
    status_line("READING NAME...");

    username[0] = 0;
    for (try = 0; try < 2 && !opened; try++)
        opened = fnraw_appkey_open(0, 0);
    if (opened) {
        len = fnraw_appkey_read();
        if (len > NAME_MAX)
            len = NAME_MAX;
        src = FN_REPLY + 2;       /* past the 2-byte length prefix */
        for (idx = 0; idx < len; idx++)
            username[idx] = (char)src[idx];
        username[len] = 0;
        fnraw_appkey_close();
        if (fold_valid(username))
            return;
    }

    username[0] = 0;
    name_edit();
}
