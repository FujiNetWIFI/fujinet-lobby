' st_list.bas -- ST_LIST: the games list and a game's list of tables, as in
' clients/src/main.c. Pick a game to see its tables, pick a table to join it
' (ST_BOOT).
'
' Wire protocol (server/README.md), all HTTP GET with ?bin=1&platform=intv:
'   /games                 3-byte header (count, 2 reserved) + 19-byte games
'   /games/{type}          the same header + 36-byte tables
'   /games/{type}/{id}     the table's server and client urls, no header
' The lists take &pagesize=9&offset=N: the 8 entries of a page and one more,
' which only says that there is a next page. Nine tables are 327 bytes, so every
' reply fits the 512-byte mailbox window in one read.

    DIM list_shown, num_rows, sel_rec
    DIM lb_i, lb_j, lb_row, lb_color, lb_len, lb_old, lb_try
    DIM #lb_addr, #lb_need
    DIM lb_in_game      ' 0 = listing games, 1 = listing one game's tables
    DIM lb_type         ' appkey of the game whose tables are listed
    DIM lb_page, lb_more
    DIM lb_game_page, lb_game_sel   ' where the games list was left
    DIM lb_qa           ' 1 = the QA lobby
    DIM lb_size, lb_name_max        ' record size and name field of this list
    DIM lb_up           ' 1 = the list is on screen, with its colour stack
    DIM pn_val, pn_hund, pn_tens, pn_started
    DIM #pn_dst

' ---------------------------------------------------------------------------
' URL literals (ASCII DATA). IntyBASIC has no string constants; a VARPTR
' onto a DATA label is how fn_putstr gets a ROM source address.
' ---------------------------------------------------------------------------
lit_n_https: DATA 78,58,104,116,116,112,115,58,47,47
lit_qa: DATA 113,97
lit_host: DATA 108,111,98,98,121,46,102,117,106,105,110,101,116,46,111,110,108,105,110,101
lit_games: DATA 47,103,97,109,101,115
lit_query: DATA 63,98,105,110,61,49,38,112,108,97,116,102,111,114,109,61,105,110,116,118
lit_pagesize: DATA 38,112,97,103,101,115,105,122,101,61
lit_offset: DATA 38,111,102,102,115,101,116,61

    CONST LEN_N_HTTPS  = 10
    CONST LEN_QA       = 2
    CONST LEN_HOST     = 20
    CONST LEN_GAMES    = 6
    CONST LEN_QUERY    = 20
    CONST LEN_PAGESIZE = 10
    CONST LEN_OFFSET   = 8

' Screen text for scr_puts, NUL-terminated ASCII: DATA "TEXT" would store
' card numbers instead.
lit_title: DATA 76,79,66,66,89,0   ' LOBBY
lit_qa_title: DATA 81,65,32,76,79,66,66,89,0   ' QA LOBBY
lit_game: DATA 71,65,77,69,0   ' GAME
lit_online: DATA 79,78,76,73,78,69,0   ' ONLINE
lit_players: DATA 80,76,65,89,69,82,83,0   ' PLAYERS
lit_get_games: DATA 82,69,84,82,73,69,86,73,78,71,32,71,65,77,69,83,46,46,0   ' RETRIEVING GAMES..
lit_get_tables: DATA 82,69,84,82,73,69,86,73,78,71,32,84,65,66,76,69,83,46,46,0   ' RETRIEVING TABLES..

' ---------------------------------------------------------------------------
' lb_url_base: "N:https://[qa]lobby.fujinet.online/games[/type]" into FN_TX.
' lb_url_query: the query string every request ends in.
' lb_url_list:  the whole url of the current list and page.
' ---------------------------------------------------------------------------
lb_url_base: PROCEDURE
    #fn_txlen = 0
    #fn_src = VARPTR lit_n_https(0) : fn_len = LEN_N_HTTPS : GOSUB fn_putstr
    IF lb_qa = 1 THEN
        #fn_src = VARPTR lit_qa(0) : fn_len = LEN_QA : GOSUB fn_putstr
    END IF
    #fn_src = VARPTR lit_host(0) : fn_len = LEN_HOST : GOSUB fn_putstr
    #fn_src = VARPTR lit_games(0) : fn_len = LEN_GAMES : GOSUB fn_putstr
    IF lb_in_game = 1 THEN pn_val = lb_type : GOSUB lb_url_part
END

' lb_url_part: append "/<pn_val>".
lb_url_part: PROCEDURE
    POKE (FN_TX + #fn_txlen), 47 : #fn_txlen = #fn_txlen + 1
    GOSUB fn_putnum
END

lb_url_query: PROCEDURE
    #fn_src = VARPTR lit_query(0) : fn_len = LEN_QUERY : GOSUB fn_putstr
END

lb_url_list: PROCEDURE
    GOSUB lb_url_base
    GOSUB lb_url_query
    #fn_src = VARPTR lit_pagesize(0) : fn_len = LEN_PAGESIZE : GOSUB fn_putstr
    pn_val = FETCH_ENTRIES : GOSUB fn_putnum
    #fn_src = VARPTR lit_offset(0) : fn_len = LEN_OFFSET : GOSUB fn_putstr
    pn_val = lb_page * ENTRIES_PER_PAGE : GOSUB fn_putnum
END

' ---------------------------------------------------------------------------
' num_put: write pn_val (0-255) in decimal at #pn_dst, which it advances.
' fn_putnum: the same, appended to FN_TX at #fn_txlen.
' ---------------------------------------------------------------------------
num_put: PROCEDURE
    pn_hund = pn_val / 100
    pn_tens = (pn_val / 10) % 10
    pn_started = 0
    IF pn_hund > 0 THEN
        POKE #pn_dst, pn_hund + 48 : #pn_dst = #pn_dst + 1
        pn_started = 1
    END IF
    IF pn_tens > 0 OR pn_started > 0 THEN
        POKE #pn_dst, pn_tens + 48 : #pn_dst = #pn_dst + 1
    END IF
    POKE #pn_dst, (pn_val % 10) + 48 : #pn_dst = #pn_dst + 1
END

fn_putnum: PROCEDURE
    #pn_dst = FN_TX + #fn_txlen
    GOSUB num_put
    #fn_txlen = #pn_dst - FN_TX
END

' ---------------------------------------------------------------------------
' do_list: entry point, dispatched from the main state machine.
' ---------------------------------------------------------------------------
do_list: PROCEDURE
    IF list_shown = 0 THEN
        GOSUB lb_fetch_page
        GOSUB lb_render_list
        list_shown = 1
    END IF

    GOSUB in_poll

    IF in_key = KEYPAD_1 THEN
        lb_up = 0
        GOSUB lb_edit_name
        list_shown = 0
        RETURN
    END IF
    IF in_key = KEYPAD_2 THEN
        IF lb_page > 0 THEN lb_page = lb_page - 1 : sel_rec = 0 : list_shown = 0
        RETURN
    END IF
    IF in_key = KEYPAD_3 THEN
        IF lb_more = 1 THEN lb_page = lb_page + 1 : sel_rec = 0 : list_shown = 0
        RETURN
    END IF
    IF in_key = KEYPAD_9 THEN
        list_shown = 0
        RETURN
    END IF
    IF in_key = KEYPAD_0 THEN
        lb_qa = 1 - lb_qa
        lb_in_game = 0 : lb_page = 0 : sel_rec = 0
        list_shown = 0
        RETURN
    END IF
    IF in_key = KEYPAD_CLEAR OR in_disc = DISC_LEFT THEN
        ' From the games there is nowhere to go: only a power cycle brings
        ' CONFIG back.
        IF lb_in_game = 1 THEN GOSUB lb_close_game
        RETURN
    END IF

    IF num_rows = 0 THEN RETURN

    IF in_btn <> 0 OR in_key = KEYPAD_ENTER THEN
        IF lb_in_game = 1 THEN
            lb_up = 0
            state = ST_BOOT
        ELSE
            GOSUB lb_open_game
        END IF
        RETURN
    END IF

    IF in_disc = DISC_UP THEN GOSUB lb_move_up : RETURN
    IF in_disc = DISC_DOWN THEN GOSUB lb_move_down : RETURN

    GOSUB scroll_step
END

' ---------------------------------------------------------------------------
' lb_open_game / lb_close_game: into the selected game's tables, and back to
' the games list where it was left.
' ---------------------------------------------------------------------------
lb_open_game: PROCEDURE
    #lb_addr = SC_RECS + sel_rec * REC_GAME_SIZE
    IF (PEEK(#lb_addr) AND 255) = 0 THEN RETURN

    lb_type = PEEK(#lb_addr) AND 255
    FOR lb_j = 0 TO GAME_NAME_LEN - 1
        POKE (SC_GAME + lb_j), PEEK(#lb_addr + REC_NAME + lb_j) AND 255
    NEXT lb_j
    lb_game_page = lb_page
    lb_game_sel = sel_rec

    lb_in_game = 1 : lb_page = 0 : sel_rec = 0
    list_shown = 0
END

lb_close_game: PROCEDURE
    lb_in_game = 0
    lb_page = lb_game_page
    sel_rec = lb_game_sel
    list_shown = 0
END

' ---------------------------------------------------------------------------
' lb_fetch_page: read the current page into SC_RECS, set num_rows, and set
' lb_more if there is a page after it. A failure is retried once from page 0:
' the page may be past the end of a list that has shrunk, which the server
' answers with a 404. After two failures num_rows is 0 and #net_err says why
' (NET_NOT_FOUND = the list is empty).
' ---------------------------------------------------------------------------
lb_fetch_page: PROCEDURE
    ' The old list stays up while the new one loads. Its command row starts
    ' with a colour stack advance, so that cell is written in one go.
    #s_src = VARPTR lit_get_games(0)
    IF lb_in_game = 1 THEN #s_src = VARPTR lit_get_tables(0)
    IF lb_up = 1 THEN
        #BACKTAB(screenpos(0, LEGEND_ROW)) = CS_ADVANCE
    ELSE
        GOSUB scr_clear
    END IF
    s_row = LEGEND_ROW : s_col = 1 : s_max = 19 : s_col_color = COL_NORMAL
    GOSUB scr_puts

    lb_size = REC_GAME_SIZE : lb_name_max = GAME_NAME_LEN
    IF lb_in_game = 1 THEN lb_size = REC_TABLE_SIZE : lb_name_max = TABLE_NAME_LEN

    num_rows = 0
    FOR lb_try = 0 TO 1
        GOSUB lb_url_list
        #net_readlen = FETCH_ENTRIES * lb_size + 3
        GOSUB api_call
        IF fn_ok = 1 THEN
            num_rows = PEEK(SC_REPLY) AND 255
            #lb_need = num_rows * lb_size + 3
            IF num_rows > FETCH_ENTRIES OR #net_gotlen < #lb_need THEN num_rows = 0
        END IF
        IF num_rows > 0 THEN EXIT FOR
        lb_page = 0
    NEXT lb_try

    lb_more = 0
    IF num_rows > ENTRIES_PER_PAGE THEN
        num_rows = ENTRIES_PER_PAGE
        IF lb_page < LAST_PAGE THEN lb_more = 1
    END IF
    IF sel_rec >= num_rows THEN sel_rec = 0
END

' ---------------------------------------------------------------------------
' lb_render_list: full redraw.
'   row 0      title and username
'   row 1      heading: GAME / ONLINE, or the game's name / PLAYERS
'   rows 2-9   the entries, columns 1-19
'   row 10     never drawn on: the colour stack's spacer (lb_apply_stack)
'   row 11     the keys
' Column 0 of the entries is a dark green gutter, selected or not. An arrow on
' its first row says there is a page before this one, on its last a page after.
' ---------------------------------------------------------------------------
lb_render_list: PROCEDURE
    GOSUB scr_clear

    s_row = 0 : s_col = 0 : s_max = 8 : s_col_color = COL_NORMAL
    #s_src = VARPTR lit_title(0)
    IF lb_qa = 1 THEN #s_src = VARPTR lit_qa_title(0)
    GOSUB scr_puts

    ls_max = 8 : #fn_src = SC_NAME : GOSUB fn_strlen
    s_col = SCREEN_COLS - fn_len : s_max = fn_len : s_col_color = COL_VALUE
    #s_src = SC_NAME
    IF fn_len > 0 THEN GOSUB scr_puts

    ' A game name too long to share the row with PLAYERS has it to itself.
    s_row = HEADING_ROW : s_col_color = COL_HEADER
    s_col = 0 : s_max = GAME_NAME_LEN
    #s_src = VARPTR lit_game(0)
    IF lb_in_game = 1 THEN #s_src = SC_GAME
    GOSUB scr_puts
    IF lb_in_game = 0 THEN
        s_col = 14 : s_max = 6 : #s_src = VARPTR lit_online(0) : GOSUB scr_puts
    ELSEIF s_len < 13 THEN
        s_col = 13 : s_max = 7 : #s_src = VARPTR lit_players(0) : GOSUB scr_puts
    END IF

    IF num_rows = 0 THEN
        GOSUB lb_say_empty
    ELSE
        FOR lb_i = 0 TO num_rows - 1
            lb_color = COL_NORMAL
            IF lb_i = sel_rec THEN lb_color = COL_SELECT
            GOSUB lb_draw_entry
        NEXT lb_i
        sc_active = 0 : sc_idle = 0
        GOSUB lb_aim_scroll
    END IF

    ' lb_bar_set and lb_bar_clr only touch bit 13 here, so the arrows stay put
    ' as the bar moves past them.
    IF lb_page > 0 THEN #BACKTAB(screenpos(0, LIST_START_ROW)) = GLYPH_UP * 8 + GRAM_SELECT + COL_HILIGHT
    IF lb_more = 1 THEN #BACKTAB(screenpos(0, LIST_END_ROW)) = GLYPH_DOWN * 8 + GRAM_SELECT + COL_HILIGHT

    ' The keys in yellow, what they do in white. PRINT keeps its cursor
    ' across statements, so only the first one needs an AT.
    IF lb_in_game = 1 THEN
        PRINT AT screenpos(0,LEGEND_ROW) COLOR COL_HILIGHT,"CLR"
        PRINT COLOR COL_NORMAL," BACK  "
        PRINT COLOR COL_HILIGHT,"9"
        PRINT COLOR COL_NORMAL,"REFRESH"
    ELSE
        PRINT AT screenpos(0,LEGEND_ROW) COLOR COL_HILIGHT,"1"
        PRINT COLOR COL_NORMAL,"NAME "
        PRINT COLOR COL_HILIGHT,"9"
        PRINT COLOR COL_NORMAL,"REFRESH "
        PRINT COLOR COL_HILIGHT,"0"
        PRINT COLOR COL_NORMAL,"QA"
    END IF

    ' Last, always: PRINT and scr_puts both write a bare card*8+colour word
    ' and wipe bit 13, so the advance bits only survive if they go down
    ' after every other draw on this screen is finished.
    GOSUB lb_apply_stack
    lb_up = 1
END

' lb_say_empty: why there is nothing to list, on the first entry's row.
lb_say_empty: PROCEDURE
    IF fn_ok = 0 AND #net_err <> NET_NOT_FOUND THEN
        PRINT AT screenpos(1,LIST_START_ROW) COLOR COL_NORMAL,"LOBBY ERROR "
        PRINT COLOR COL_HILIGHT,<>#net_err
        RETURN
    END IF
    IF lb_in_game = 1 THEN
        PRINT AT screenpos(1,LIST_START_ROW) COLOR COL_NORMAL,"NO TABLES"
    ELSE
        PRINT AT screenpos(1,LIST_START_ROW) COLOR COL_NORMAL,"NO GAMES ONLINE"
    END IF
END

' ---------------------------------------------------------------------------
' lb_entry_count: point #lb_addr at entry lb_i and write its players
' ("3", or "3/4" for a table) into SC_EDIT, lb_len characters long.
' lb_draw_entry: draw entry lb_i in lb_color, the count flushed right and the
' name in what is left, one space short of it.
' ---------------------------------------------------------------------------
lb_entry_count: PROCEDURE
    #lb_addr = SC_RECS + lb_i * lb_size
    #pn_dst = SC_EDIT
    IF lb_in_game = 1 THEN
        pn_val = PEEK(#lb_addr + REC_TABLE_PLAYERS) AND 255 : GOSUB num_put
        POKE #pn_dst, 47 : #pn_dst = #pn_dst + 1   ' "/"
        pn_val = PEEK(#lb_addr + REC_TABLE_MAX) AND 255 : GOSUB num_put
    ELSE
        pn_val = PEEK(#lb_addr + REC_GAME_PLAYERS) AND 255 : GOSUB num_put
    END IF
    POKE #pn_dst, 0
    lb_len = #pn_dst - SC_EDIT
END

lb_draw_entry: PROCEDURE
    GOSUB lb_entry_count
    s_row = LIST_START_ROW + lb_i : s_col_color = lb_color
    s_col = 1 : s_max = 18 - lb_len
    IF s_max > lb_name_max THEN s_max = lb_name_max
    #s_src = #lb_addr + REC_NAME : GOSUB scr_puts
    s_col = SCREEN_COLS - lb_len : s_max = lb_len
    #s_src = SC_EDIT : GOSUB scr_puts
    ' The cells between the two are blank, but the bar recolours all of
    ' columns 1-19 and a blank has no foreground to show.
END

' lb_aim_scroll: point the scroller at the selected entry's name field.
lb_aim_scroll: PROCEDURE
    lb_i = sel_rec : GOSUB lb_entry_count
    sc_row = LIST_START_ROW + sel_rec : sc_col = 1 : sc_color = COL_SELECT
    sc_max = 18 - lb_len
    IF sc_max > lb_name_max THEN sc_max = lb_name_max
END

' ---------------------------------------------------------------------------
' Colour stack management, the same method as fujinet-config/intv/csbar.bas.
'
' The stack holds four background entries, resets to position 0 at the top of
' every frame, and only advances forward, wrapping 3 -> 0. A cell with bit 13
' (CS_ADVANCE) set advances the stack and then draws with the NEW entry, so
' the cell carrying the bit is the first cell of the new run.
'
' In raster order this screen is five runs, and the fifth wraps back onto
' position 0, which is what scr_video_list programs:
'
'     MODE 0, CS_BLUE, CS_DARKGREEN, CS_TAN, CS_DARKGREEN
'              p0        p1            p2      p3
'
'     p0  row 0                    title + username
'     p1  rows 1..bar-1, and       the heading and the list above the bar
'         column 0 of the bar row
'     p2  bar row, columns 1-19    the selection bar
'     p3  rows bar+1..10           the list below the bar
'     p0  row 11 (wrapped)         the keys
'
' That only holds while the run below the bar is non-empty, which is why row
' 10 is a permanent blank spacer: it is that run when the BOTTOM entry is
' selected.
'
' lb_apply_stack stamps all four bits in one pass, which is only safe because
' lb_render_list's scr_clear zeroed every word first and lb_apply_stack runs
' after the last draw. scr_recolor masks with AND $FFF8 (screen.bas) and
' leaves bit 13 alone, so re-highlighting a row never disturbs them.
' ---------------------------------------------------------------------------
lb_apply_stack: PROCEDURE
    #BACKTAB(screenpos(0, HEADING_ROW)) = #BACKTAB(screenpos(0, HEADING_ROW)) OR CS_ADVANCE
    IF num_rows > 0 THEN
        GOSUB lb_bar_set
    ELSE
        ' Nothing to highlight, but the COUNT of advances matters as much as
        ' their positions: drop the bar's pair and row 11 sits on p2 -- tan --
        ' instead of wrapping onto p0. Park them on the last two cells of the
        ' blank spacer row: the one tan cell, (18,10), is hidden by a solid
        ' block in dark green, and column 19 is dark green already.
        #BACKTAB(screenpos(18, LIST_SPACER_ROW)) = GLYPH_BLOCK * 8 + GRAM_SELECT + CS_DARKGREEN + CS_ADVANCE
        #BACKTAB(screenpos(19, LIST_SPACER_ROW)) = CS_ADVANCE
    END IF
    #BACKTAB(screenpos(0, LEGEND_ROW)) = #BACKTAB(screenpos(0, LEGEND_ROW)) OR CS_ADVANCE
END

' lb_bar_set / lb_bar_clr: add or remove the selection bar's two advance bits
' for the CURRENT sel_rec -- so lb_bar_clr has to run before sel_rec moves.
' The text underneath is untouched; only bit 13 moves.
lb_bar_set: PROCEDURE
    lb_row = LIST_START_ROW + sel_rec
    #BACKTAB(screenpos(1, lb_row)) = #BACKTAB(screenpos(1, lb_row)) OR CS_ADVANCE
    #BACKTAB(screenpos(0, lb_row + 1)) = #BACKTAB(screenpos(0, lb_row + 1)) OR CS_ADVANCE
END

lb_bar_clr: PROCEDURE
    lb_row = LIST_START_ROW + sel_rec
    #BACKTAB(screenpos(1, lb_row)) = #BACKTAB(screenpos(1, lb_row)) AND $DFFF
    #BACKTAB(screenpos(0, lb_row + 1)) = #BACKTAB(screenpos(0, lb_row + 1)) AND $DFFF
END

' ---------------------------------------------------------------------------
' lb_move_up / lb_move_down: main.c's change_selection(). Off the top is the
' page before, or the last entry when this is the only page; off the bottom is
' the next page, or page 0 from the last one, or the first entry. A new page
' always starts at its first entry.
' ---------------------------------------------------------------------------
lb_move_up: PROCEDURE
    IF sel_rec > 0 THEN
        lb_i = sel_rec - 1
    ELSEIF lb_page > 0 THEN
        lb_page = lb_page - 1
        list_shown = 0
        RETURN
    ELSEIF lb_more = 1 THEN
        RETURN
    ELSE
        lb_i = num_rows - 1
    END IF
    GOSUB lb_move_to
END

lb_move_down: PROCEDURE
    lb_i = sel_rec + 1
    IF lb_i >= num_rows THEN
        IF lb_more = 1 OR lb_page > 0 THEN
            IF lb_more = 1 THEN lb_page = lb_page + 1 ELSE lb_page = 0
            sel_rec = 0
            list_shown = 0
            RETURN
        END IF
        lb_i = 0
    END IF
    GOSUB lb_move_to
END

' ---------------------------------------------------------------------------
' lb_move_to: move the bar to entry lb_i on this page. Recolours in place,
' never redraws text: two advance bits plus a foreground swap.
'
' Order is load-bearing. The STIC halts the CPU for the whole active display
' and hands it back at vertical blank, so a procedure that outruns one vblank
' gets frozen mid-update and the partial screen is what gets scanned out --
' for a FULL frame, not a sliver. Between lb_bar_clr and lb_bar_set the screen
' carries two advances instead of four, which puts the command row on p2 (tan)
' and the whole list on p1, and there is no way to move the pair atomically.
' So the pair goes first, back to back, where a vblank is least likely to
' expire between them; the ~40 cells of scr_recolor that follow are safe to be
' interrupted because scr_recolor never touches bit 13.
'
' scroll_reset still has to precede lb_bar_clr: it repaints the name being
' left and scroll_draw re-arms that row's advance bit as it goes, so running
' it afterwards would leave a fifth advance behind.
' ---------------------------------------------------------------------------
lb_move_to: PROCEDURE
    IF lb_i = sel_rec THEN RETURN
    GOSUB scroll_reset

    lb_old = sel_rec
    GOSUB lb_bar_clr
    sel_rec = lb_i
    GOSUB lb_bar_set

    s_row = LIST_START_ROW + lb_old : s_col = 1 : s_max = 19 : s_col_color = COL_NORMAL
    GOSUB scr_recolor
    s_row = LIST_START_ROW + sel_rec : s_col_color = COL_SELECT
    GOSUB scr_recolor
    GOSUB lb_aim_scroll
END

' ---------------------------------------------------------------------------
' lb_load_name: scroll.bas's hook. Copies the selected entry's name into
' SC_ENTRY and sets sc_len.
' ---------------------------------------------------------------------------
lb_load_name: PROCEDURE
    #lb_addr = SC_RECS + sel_rec * lb_size + REC_NAME
    ls_max = lb_name_max : #fn_src = #lb_addr : GOSUB fn_strlen
    sc_len = fn_len
    IF fn_len = 0 THEN RETURN
    FOR lb_j = 0 TO fn_len - 1
        POKE (SC_ENTRY + lb_j), PEEK(#lb_addr + lb_j) AND 255
    NEXT lb_j
END
