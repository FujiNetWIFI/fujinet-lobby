; list.inc -- the games, and a game's tables.
;
; A page is read in one go and kept in `entries`, so moving the pointer
; costs no traffic. The lobby is asked for one entry more than is drawn;
; getting it is what says there is a page after this one.
;
; Let the pointer rest on a name too long for its row and the whole of it
; bounces through the row. Every event puts the row back first.

SC_IDLE         EQU     45              ; rest this long before scrolling,
SC_STEP         EQU     6               ; step a character this often,
SC_HOLD         EQU     30              ; and pause this long at each end

; by_level: A = C for the games, B for a game's tables.
by_level:
        LD      A,(in_game)
        OR      A
        LD      A,C
        RET     Z
        LD      A,B
        RET

; by_level_ptr: HL for the games, DE for a game's tables, in HL.
by_level_ptr:
        LD      A,(in_game)
        OR      A
        RET     Z
        EX      DE,HL
        RET

; entry_off: HL = the size of A entries. Preserves C.
entry_off:
        PUSH    BC
        LD      HL,0
        OR      A
        JR      Z,eo_done
        PUSH    AF
        LD      BC,TABLE_STRIDE*256+GAME_STRIDE
        CALL    by_level
        LD      E,A
        LD      D,0
        POP     BC
eo_add: ADD     HL,DE
        DJNZ    eo_add
eo_done:
        POP     BC
        RET

; entry_addr: HL = entry A. Preserves C.
entry_addr:
        CALL    entry_off
        LD      DE,entries
        ADD     HL,DE
        RET

; page_fetch: the page `pageno` into `entries`. Carry set if the lobby
; could not be asked; an empty list is not that.
page_fetch:
        XOR     A
        LD      (nrows),A
        LD      (have_more),A
        LD      A,NET_LIST
        CALL    net_open
        JR      C,pf_close
        LD      HL,LIST_HEADER
        CALL    net_read
        LD      A,L
        CP      LIST_HEADER
        JR      C,pf_short
        LD      A,(FN_REPLY)
        CP      FETCH_ROWS
        JR      C,pf_rows
        LD      A,FETCH_ROWS
pf_rows:
        LD      (tmp_a),A
        OR      A
        JR      Z,pf_good
        CALL    entry_off
        LD      (tmp_w),HL
        CALL    net_read
        LD      DE,(tmp_w)
        OR      A
        SBC     HL,DE
        JR      C,pf_short
        LD      A,(tmp_a)
        CP      FETCH_ROWS
        JR      C,pf_copy
        LD      (have_more),A
        DEC     A
pf_copy:
        LD      (nrows),A
        CALL    entry_off
        LD      B,H
        LD      C,L
        LD      HL,FN_REPLY
        LD      DE,entries
        LDIR
        LD      A,(nrows)               ; end every name, come what may
pf_end: DEC     A
        PUSH    AF
        CALL    entry_addr
        LD      BC,TABLE_FIELD*256+GAME_FIELD
        CALL    by_level
        LD      E,A
        LD      D,0
        ADD     HL,DE
        LD      (HL),0
        POP     AF
        JR      NZ,pf_end
pf_good:
        XOR     A                       ; a poll may have noted something
        LD      (net_fault),A
        JR      pf_close
pf_short:
        LD      A,NET_EOF
        CALL    net_fail
pf_close:
        CALL    net_close
        LD      A,(net_fault)
        OR      A
        RET     Z
        SCF
        RET

; count_str: HL = "7", or "3/8" for a table: entry HL's players and seats.
count_str:
        PUSH    HL
        LD      BC,TABLE_PLAYERS*256+GAME_PLAYERS
        CALL    by_level
        LD      E,A
        LD      D,0
        ADD     HL,DE
        LD      A,(HL)
        CALL    u8_str
        LD      DE,rowbuf
        CALL    str_copy
        POP     HL
        LD      A,(in_game)
        OR      A
        JR      Z,ct_done
        LD      A,'/'
        LD      (DE),A
        INC     DE
        LD      BC,TABLE_SEATS
        ADD     HL,BC
        LD      A,(HL)
        CALL    u8_str
        CALL    str_copy
ct_done:
        LD      HL,rowbuf
        RET

; entry_draw: entry A on its row: the name, and the players at the right.
entry_draw:
        PUSH    AF
        CALL    entry_addr
        POP     AF
        CALL    list_row
        PUSH    HL
        PUSH    DE
        INC     HL
        LD      E,TEXT_L
        LD      B,NAME_WIDTH
        CALL    disp_strn
        POP     DE
        POP     HL
        PUSH    DE
        CALL    count_str
        POP     DE
        CALL    str_len
        LD      A,TEXT_R+1
        SUB     B
        LD      E,A
        JP      disp_str

; ---- the long-name scroll ------------------------------------------------

; cur_name: HL = the selected name.
cur_name:
        LD      A,(cur)
        CALL    entry_addr
        INC     HL
        RET

; scroll_row: the selected name from sc_off on.
scroll_row:
        CALL    cur_name
        LD      A,(sc_off)
        LD      E,A
        LD      D,0
        ADD     HL,DE
        LD      A,(cur)
        CALL    list_row
        LD      E,TEXT_L
        LD      B,NAME_WIDTH
        JP      disp_strn

; scroll_stop: the row back as listed, and the rest counted again from
; now.
scroll_stop:
        LD      A,(sc_off)
        OR      A
        JR      Z,scroll_reset
        XOR     A
        LD      (sc_off),A
        CALL    scroll_row
scroll_reset:
        XOR     A
        LD      (sc_off),A
        INC     A
        LD      (sc_dir),A
        LD      A,SC_IDLE
        LD      (sc_wait),A
        CALL    in_frames
        LD      (sc_frame),A
        RET

; scroll_tick: between events, at most once a frame.
scroll_tick:
        LD      A,(nrows)
        OR      A
        RET     Z
        CALL    in_frames
        LD      HL,sc_frame
        CP      (HL)
        RET     Z
        LD      (HL),A
        LD      HL,sc_wait
        DEC     (HL)
        RET     NZ
        LD      (HL),SC_HOLD
        CALL    cur_name
        CALL    str_len
        LD      A,B
        SUB     NAME_WIDTH
        RET     C
        RET     Z                       ; it fits
        LD      B,A                     ; B = the last offset
        LD      HL,sc_off
        LD      A,(sc_dir)
        ADD     A,(HL)
        LD      (HL),A
        JR      Z,sct_turn
        CP      B
        JR      Z,sct_turn
        LD      A,SC_STEP
        LD      (sc_wait),A
        JP      scroll_row
sct_turn:
        LD      A,(sc_dir)
        NEG
        LD      (sc_dir),A
        JP      scroll_row

; ---- drawing -----------------------------------------------------------------

; list_frame: the windows, titled with what is listed.
list_frame:
        LD      HL,str_t_lobby
        LD      A,(qa_mode)
        OR      A
        JR      Z,lf_level
        LD      HL,str_t_qa
lf_level:
        LD      DE,game_name
        CALL    by_level_ptr
        JP      draw_frame

list_legend:
        LD      HL,str_leg_games
        LD      DE,str_leg_tables
        CALL    by_level_ptr
        JP      legend_line

; list_show: `entries`, the arrows, the pointer, and what to do next.
list_show:
        CALL    cur_hide
        XOR     A
ls_row: LD      (tmp_b),A
        CALL    list_row
        CALL    disp_row_blank
        LD      A,(nrows)
        LD      B,A
        LD      A,(tmp_b)
        CP      B
        CALL    C,entry_draw
        LD      A,(tmp_b)
        INC     A
        CP      LIST_ROWS
        JR      C,ls_row
        LD      B,T_MORE_UP             ; in the right edge
        LD      A,(pageno)
        LD      D,LIST_TOP
        CALL    more_arrow
        LD      B,T_MORE_DN
        LD      A,(have_more)
        LD      D,LIST_LAST
        CALL    more_arrow
        CALL    list_legend
        CALL    scroll_reset
        LD      A,(nrows)
        OR      A
        JR      Z,ls_none
        CALL    select_cur
        LD      HL,str_select_game
        LD      DE,str_select_table
        CALL    by_level_ptr
        JP      status_line
ls_none:
        LD      A,(net_fault)
        OR      A
        JR      NZ,lobby_down
        LD      HL,str_no_games
        LD      DE,str_no_tables
        CALL    by_level_ptr
        LD      DE,LIST_TOP*256+TEXT_L
        CALL    disp_str
        LD      HL,str_reload_hint
        JP      status_line

; lobby_down: say the lobby failed, with the code.
lobby_down:
        LD      HL,str_unreachable
        LD      A,(net_err)
        JP      fail_code

; more_arrow: tile B in the right edge on row D if A is nonzero.
more_arrow:
        OR      A
        LD      A,B
        JR      NZ,ma_put
        LD      A,T_RIGHT
ma_put: LD      E,DISP_COLS-1
        JP      disp_tile

; list_page: fetch the page and show it. The old one stays up while it
; loads.
list_page:
        LD      HL,str_get_games
        LD      DE,str_get_tables
        CALL    by_level_ptr
        CALL    status_now
        CALL    page_fetch
        JR      C,lp_show
        LD      A,(nrows)
        OR      A
        JR      NZ,lp_cur
        LD      A,(pageno)              ; past the end of a list that has
        OR      A                       ; shrunk: start over
        JR      Z,lp_show
        XOR     A
        LD      (pageno),A
        LD      (cur),A
        CALL    page_fetch
        JR      C,lp_show
lp_cur: LD      A,(nrows)
        LD      B,A
        LD      A,(cur)
        CP      B
        JR      C,lp_show
        LD      A,B
        OR      A
        JR      Z,lp_set
        DEC     A
lp_set: LD      (cur),A
lp_show:
        JP      list_show

list_draw:
        CALL    list_frame
        JR      list_page

; ---- moving --------------------------------------------------------------------

; page_go: page A, the pointer on row C.
page_go:
        LD      (pageno),A
        LD      A,C
        LD      (cur),A
        LD      A,SND_MOVE
        CALL    snd_play
        JR      list_page

; row_go: the pointer onto row A.
row_go: PUSH    AF
        CALL    cur_hide
        POP     AF
        LD      (cur),A
        CALL    select_cur
        LD      A,SND_MOVE
        JP      snd_play

; list_up / list_down: the pointer, crossing pages. Down goes from the last
; page to the first; a list of one page wraps in place.
list_up:
        LD      A,(nrows)
        OR      A
        RET     Z
        LD      B,A
        LD      A,(cur)
        DEC     A
        CP      B
        JR      C,row_go
        LD      C,LIST_ROWS-1
        LD      A,(pageno)
        OR      A
        JR      NZ,lu_page
        LD      A,(have_more)           ; where the last page is, is not
        OR      A                       ; known
        RET     NZ
        LD      A,B
        DEC     A
        JR      row_go
lu_page:
        DEC     A
        JR      page_go

list_down:
        LD      A,(nrows)
        OR      A
        RET     Z
        LD      B,A
        LD      A,(cur)
        INC     A
        CP      B
        JR      C,row_go
        LD      C,0
        LD      A,(have_more)
        OR      A
        LD      A,(pageno)
        JR      NZ,ld_next
        OR      A
        JR      Z,row_go                ; A = 0: the first row
        XOR     A
        JR      page_go
ld_next:
        INC     A
        JR      page_go

list_left:
        LD      A,(pageno)
        OR      A
        RET     Z
        DEC     A
        LD      C,0
        JR      page_go

list_right:
        LD      A,(have_more)
        OR      A
        RET     Z
        LD      A,(pageno)
        INC     A
        LD      C,0
        JR      page_go

; ---- games and tables --------------------------------------------------------

; list_pick: the selected game's tables, or the join. A game without an
; appkey has nowhere to hand its server over.
list_pick:
        LD      A,(nrows)
        OR      A
        RET     Z
        LD      A,(cur)
        CALL    entry_addr
        LD      A,(in_game)
        OR      A
        LD      A,(HL)
        JP      NZ,table_join
        OR      A
        JR      NZ,lk_open
        LD      A,SND_ERROR
        JP      snd_play
lk_open:
        LD      (game_type),A
        INC     HL
        LD      DE,game_name
        CALL    str_copy
        LD      A,(pageno)
        LD      (game_page),A
        LD      A,(cur)
        LD      (game_cur),A
        XOR     A
        LD      (pageno),A
        LD      (cur),A
        INC     A
        LD      (in_game),A
        LD      A,SND_OK
        CALL    snd_play
        JP      list_draw

; list_back: to the games, where they were left; from the games, the name.
list_back:
        LD      A,(in_game)
        OR      A
        JR      Z,list_name
        LD      A,SND_BACK
        CALL    snd_play
        LD      A,(game_page)
        LD      (pageno),A
        LD      A,(game_cur)
        LD      (cur),A
        XOR     A
        LD      (in_game),A
        JP      list_draw

; list_name: edit the name; the list comes back as it was.
list_name:
        LD      A,SND_OK
        CALL    snd_play
        CALL    name_edit
        CALL    list_frame
        JP      list_show

; list_lobby: the other lobby's games.
list_lobby:
        LD      A,SND_OK
        CALL    snd_play
        LD      A,(qa_mode)
        XOR     1
        LD      (qa_mode),A
        XOR     A
        LD      (in_game),A
        LD      (pageno),A
        LD      (cur),A
        JP      list_draw

list_reload:
        LD      A,SND_OK
        CALL    snd_play
        JP      list_page

menu_main:
        DW      str_m_reload,str_m_name,str_m_qa
menu_qa:
        DW      str_m_reload,str_m_name,str_m_main
menu_events:
        DB      EV_HASH,EV_KEY0+9,EV_KEY0

list_menu:
        LD      HL,menu_main
        LD      A,(qa_mode)
        OR      A
        JR      Z,lm_pick
        LD      HL,menu_qa
lm_pick:
        LD      DE,menu_events
        LD      B,3
        JP      menu_pick

; what each event does
list_acts:
        DB      EV_UP
        DW      list_up
        DB      EV_DOWN
        DW      list_down
        DB      EV_LEFT
        DW      list_left
        DB      EV_RIGHT
        DW      list_right
        DB      EV_FIRE
        DW      list_pick
        DB      EV_BACK
        DW      list_back
        DB      EV_HASH
        DW      list_reload
        DB      EV_KEY0
        DW      list_lobby
        DB      EV_KEY0+9
        DW      list_name
        DB      EV_NONE

; list_run: the event loop. Only a booted game leaves it.
list_run:
        CALL    list_draw
lr_loop:
        LD      HL,lr_loop
        PUSH    HL
        CALL    in_read
        OR      A
        JP      Z,scroll_tick
        PUSH    AF
        CALL    scroll_stop
        POP     AF
        CP      EV_MENU
        CALL    Z,list_menu
        LD      C,A
        LD      HL,list_acts
lr_act: LD      A,(HL)
        OR      A
        JR      Z,lr_keys
        INC     HL
        LD      E,(HL)
        INC     HL
        LD      D,(HL)
        INC     HL
        CP      C
        JR      NZ,lr_act
        EX      DE,HL
        JP      (HL)
lr_keys:
        LD      A,C                     ; 1-8: that row, picked
        SUB     EV_KEY0+1
        LD      HL,nrows
        CP      (HL)
        RET     NC
        CALL    row_go
        JP      list_pick
