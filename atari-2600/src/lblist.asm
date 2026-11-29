; lblist.asm -- lobby bank 0: the screen.
;
; The C client (clients/src/main.c) on twelve columns: a list of games with
; how many are playing each, FIRE to see one game's tables, FIRE again to join
; one, LEFT to go back. Pages of fourteen, crossed with the stick the way C's
; change_selection() crosses them.
;
; THE LIST IS DRAWN FROM THE REPLY WINDOW. The fetch bank leaves the page
; there, every record of it, and nothing in this bank sends a transaction --
; so the window is still the page when the cursor moves, when the menu closes,
; and when the keyboard is cancelled. A cursor step is two cell blits and no
; round trip at all.
;
;   row 0       GAME LOBBY | # QA MODE #
;   row 1       the username            (path buffer 1)
;   row 2       GAME  ONLINE | the game (path buffer 2)
;   rows 3-16   '>' name ........ count
;   row 17      what went wrong
;   rows 18-20  the keys

        CPU     6502
        INCLUDE "vcs.inc"

FNLCHK  EQU     1
FNLPATH EQU     1

        INCLUDE "fujinet.inc"
        INCLUDE "lbdefs.inc"

; Scratch, this bank's only.
LPTRL   EQU     LBP0            ; the record being drawn or picked, in the
LPTRH   EQU     LBP1            ;   reply window
LIDX    EQU     LBP2            ; its index on the page
LCNTW   EQU     LBP3            ; the width of its count
LCCOL   EQU     LBP4            ; the column the count starts in
LDECH   EQU     LBP5            ; TDEC's hundreds, and RECPTR's stride
LDECU   EQU     LBP6            ; TDEC's units

HELLOF  EQU     45              ; C's welcome: 45 frames
HOLDF   EQU     180             ; a join error, unless FIRE goes sooner

        ORG     $1000

; The display kernel first, at the same address in every bank: its timing is
; cycle-exact, and a branch that crosses a page costs a cycle.
        jmp     START
        INCLUDE "fujidisp.inc"

START:  lda     #2
        sta     VBLANK
        lda     CFFLAG
        and     #CFF_MENU
        beq     ST1
        lda     CFFLAG
        and     #$FF-CFF_MENU
        sta     CFFLAG
        jmp     MNRES

ST1:    lda     CFSUB
        cmp     #LE_HELLO
        beq     STHELO
        cmp     #LE_CTX
        beq     STCTX
        cmp     #LE_SHOW
        beq     STSHOW
        cmp     #LE_HOLD
        beq     STHOLD

; LE_COLD. With no cartridge answering there is nothing to draw with: the
; text planes ARE the cartridge.
        jsr     FNCHK
        beq     STC1
        lda     #LE_NOCART
        sta     CFSUB
        jmp     RUN
STC1:   lda     #PR_NAME        ; the username first, as C's register_user()
        sta     CFSUB
        lda     #BANKPRP
        jmp     CFGOTO          ; does not return

STHELO: jsr     DRHELO
        lda     #HELLOF
        sta     CFTMR
        jmp     RUN

STCTX:  jmp     GOCTX

STSHOW: jsr     DRAW
        jmp     RUN

STHOLD: jsr     DRHOLD
        lda     #HOLDF
        sta     CFTMR

RUN:    lda     #0
        sta     VBLANK
        jsr     DINIT
        jmp     DLOOP

; ---------------------------------------------------------------------------
APPVBL: jsr     INREPT
        sta     CFKEY
        lda     CFSUB
        cmp     #LE_SHOW
        beq     AVLIST
        cmp     #LE_HELLO
        beq     AVHELO
        cmp     #LE_HOLD
        beq     AVHOLD
AVX:    rts                     ; LE_NOCART: nothing to do

AVHELO: dec     CFTMR
        bne     AVX
        jmp     GOCTX

AVHOLD: lda     CFKEY
        and     #IN_FIRE
        bne     AVH1
        dec     CFTMR
        bne     AVX
AVH1:   jmp     GOCTX

AVLIST: lda     CFKEY
        beq     AVX
        and     #IN_DOWN
        beq     AV1
        jmp     LDOWN
AV1:    lda     CFKEY
        and     #IN_UP
        beq     AV2
        jmp     LUP
AV2:    lda     CFKEY
        and     #IN_FIRE
        beq     AV3
        jmp     LFIRE
AV3:    lda     CFKEY
        and     #IN_LEFT
        beq     AV4
        jmp     LLEFT
AV4:    lda     CFKEY
        and     #IN_SEL
        beq     AV5
        ldx     #MN_GAMES
        lda     CFFLAG
        and     #LBF_GAME
        beq     AV4A
        ldx     #MN_TABLES
AV4A:   stx     CFSUB
        lda     #BANKMNU
        jmp     CFGOTO          ; does not return
AV5:    lda     CFKEY           ; RESET is a switch on this console, and it
        and     #IN_RST         ;   means what C's R means: fetch again
        beq     AVX
        jmp     GOFET

; ---------------------------------------------------------------------------
; LDOWN, LUP -- C's change_selection(): past either end of a page is the next
; or previous page, and past the end of the last one is page 0 again.
LDOWN:  lda     CFSEL
        sta     LIDX            ; the row to clear
        clc
        adc     #1
        cmp     CFCNT
        bcc     LMOVE
        lda     #0
        sta     CFSEL
        lda     CFFULL
        beq     LD1
        inc     CFPAGE          ; a full page: there may be another
        jmp     GOCTX
LD1:    lda     CFPAGE
        beq     LD2
        lda     #0              ; the last page: back to the first
        sta     CFPAGE
        jmp     GOCTX
LD2:    lda     CFCNT           ; one page: wrap to the top
        beq     LDX
        lda     #0
LMOVE:  sta     CFSEL
        lda     LIDX            ; A = the row to clear, X = the row to mark
        clc
        adc     #LROW0
        pha
        lda     CFSEL
        clc
        adc     #LROW0
        tax
        pla
        jmp     UIGUT
LDX:    rts

LUP:    lda     CFSEL
        sta     LIDX
        beq     LU1
        sec
        sbc     #1
        jmp     LMOVE
LU1:    lda     CFPAGE
        beq     LU2
        dec     CFPAGE          ; the previous page, at its top, as C
        jmp     GOCTX
LU2:    lda     CFFULL          ; page 0 of several: stay put
        bne     LDX
        lda     CFCNT           ; one page: wrap to the bottom
        beq     LDX
        sec
        sbc     #1
        jmp     LMOVE

; ---------------------------------------------------------------------------
; LFIRE -- C's select_item(): open the game, or fetch the table's urls.
LFIRE:  lda     CFCNT
        beq     LDX
        lda     CFSEL
        jsr     RECPTR
        lda     CFFLAG
        and     #LBF_GAME
        bne     LFTBL

        ldy     #GDTYPE         ; C's open_game(): a game_type of 0 is no game
        lda     (LPTRL),y
        beq     LDX
        sta     LBGT
        ; The name into buffer 2: the tables screen's heading, and the one
        ; string that has to outlive every reply that comes after this one.
        lda     #PBGAME
        sta     FNRSEL+FH_PATHO
        jsr     FNWRST
        ldy     #GDNAME
LF1:    lda     (LPTRL),y
        beq     LF2
        jsr     FNWCH
        iny
        cpy     #GDNAME+GDNAML-1
        bcc     LF1
LF2:    lda     CFPAGE
        sta     LBGPG
        lda     CFSEL
        sta     LBGSL
        lda     CFFLAG
        ora     #LBF_GAME
        sta     CFFLAG
        lda     #0
        sta     CFPAGE
        sta     CFSEL
        jmp     GOCTX

LFTBL:  ldy     #TDID
        lda     (LPTRL),y
        sta     LBSID
        lda     #2
        sta     VBLANK
        lda     #FT_INST
        sta     CFSUB
        lda     #BANKFET
        jmp     CFGOTO          ; does not return

; LLEFT -- C's ESC: back to the games. From the games there is nowhere to go
; back to but CONFIG, and the only way there is the power switch -- this
; connector has no reset line -- so say so.
LLEFT:  lda     CFFLAG
        and     #LBF_GAME
        bne     CLOSEG
        lda     #LSTAT
        ldx     #(SPOWER)&$FF
        ldy     #(SPOWER)>>8
        jmp     ROWSTR

; CLOSEG -- C's close_game(): the games page and game it left from.
CLOSEG: lda     CFFLAG
        and     #$FF-LBF_GAME
        sta     CFFLAG
        lda     LBGPG
        sta     CFPAGE
        lda     LBGSL
        sta     CFSEL
        ; fall into GOCTX

; GOCTX -- C's refresh_list(true): the screen with no list on it, then fetch.
GOCTX:  lda     #2
        sta     VBLANK
        lda     #0
        sta     CFCNT
        sta     LBLERR
        lda     #LBLOAD
        sta     LBLSTP
        jsr     DRAW
; GOFET -- C's refresh_list(false): fetch, leaving the list up meanwhile.
GOFET:  lda     #2
        sta     VBLANK
        lda     #FT_LIST
        sta     CFSUB
        lda     #BANKFET
        jmp     CFGOTO          ; does not return

; ---------------------------------------------------------------------------
; MNRES -- the menu answered. The window still holds the list: the menu sent
; nothing.
MNRES:  lda     CFSUB
        cmp     #MI_REFR
        bne     MR1
        jsr     DRAW            ; put back what the menu covered
        jmp     GOFET
MR1:    cmp     #MI_QA
        bne     MR2
        lda     CFFLAG          ; C's Q: the other server, from its first page
        eor     #LBF_QA
        and     #$FF-LBF_GAME
        sta     CFFLAG
        lda     #0
        sta     CFPAGE
        sta     CFSEL
        jmp     GOCTX
MR2:    cmp     #MI_NAME
        bne     MR3
        jmp     GONAME
MR3:    cmp     #MI_BACK
        bne     MR4
        jmp     CLOSEG
MR4:    lda     #LE_SHOW        ; cancelled
        sta     CFSUB
        jsr     DRAW
        jmp     RUN

; GONAME -- C's change name: the keyboard, seeded with the name there is, and
; the prep bank to write it.
GONAME: lda     #PBNAME
        sta     FNRSEL+FH_PATHO
        lda     #FP_SEED        ; scratch <- the name
        sta     FNRSEL+FH_PATHO
        lda     #FP_SEL3
        sta     FNRSEL+FH_PATHO
        lda     LBNLEN          ; not FNPLNL, which lags a SEED
        sta     CFELEN
        lda     #ED_NAME
        sta     CFEFLD
        lda     #BANKPRP
        sta     CFRET
        lda     CFFLAG
        ora     #CFF_EDIT
        sta     CFFLAG
        lda     #BANKEDT
        jmp     CFGOTO          ; does not return

; ---------------------------------------------------------------------------
; DRAW -- every row, from the state and the reply window. No FNCLS: each row
; is composed whole, so nothing a menu or the keyboard left can show through.
DRAW:   lda     CFFLAG          ; the title
        and     #LBF_QA
        beq     DRW1
        ldx     #(SQA)&$FF
        ldy     #(SQA)>>8
        bne     DRW2            ; always
DRW1:   ldx     #(STITLE)&$FF
        ldy     #(STITLE)>>8
DRW2:   lda     #LTITLE
        jsr     ROWSTR

        lda     #LNAME          ; the username
        ldx     #PBNAME
        jsr     BLPATH

        lda     CFFLAG          ; the heading: the game, inside one
        and     #LBF_GAME
        beq     DRW3
        lda     #LHEAD
        ldx     #PBGAME
        jsr     BLPATH
        jmp     DRW4
DRW3:   lda     #LHEAD
        ldx     #(SHEAD)&$FF
        ldy     #(SHEAD)>>8
        jsr     ROWSTR

DRW4:   ldx     #0              ; the list rows
DRL1:   stx     LIDX
        cpx     CFCNT
        bcs     DRL2
        jsr     LROW
        jmp     DRL3
DRL2:   txa                     ; past the records: blank, or a message
        clc
        adc     #LROW0
        jsr     FNROWA
        jsr     DRMSG
        jsr     FNENDR
DRL3:   ldx     LIDX
        inx
        cpx     #LROWS
        bcc     DRL1

        lda     #LSTAT          ; the status row: why there is no list
        jsr     FNROWA
        lda     CFCNT
        bne     DRS9
        lda     LBLSTP
        cmp     #LBLOAD
        beq     DRS9
        lda     LBLERR
        beq     DRS9
        lda     #'E'
        sta     FNRSEL+FH_TCHR
        lda     LBLSTP
        jsr     FNHEX
        lda     #' '
        sta     FNRSEL+FH_TCHR
        lda     LBLERR
        jsr     FNHEX
DRS9:   jsr     FNENDR

        lda     #LHINT          ; FIRE, if there is anything to press it on
        jsr     FNROWA
        lda     CFCNT
        beq     DRH1
        ldx     #(SVIEW)&$FF
        ldy     #(SVIEW)>>8
        lda     CFFLAG
        and     #LBF_GAME
        beq     DRH0
        ldx     #(SPLAY)&$FF
        ldy     #(SPLAY)>>8
DRH0:   stx     FNPTRL
        sty     FNPTRH
        jsr     PUTSTR
DRH1:   jsr     FNENDR

        lda     #LHINT+1
        ldx     #(SMENU)&$FF
        ldy     #(SMENU)>>8
        jsr     ROWSTR

        ldx     #(SRST)&$FF
        ldy     #(SRST)>>8
        lda     CFFLAG
        and     #LBF_GAME
        beq     DRH2
        ldx     #(SBACK)&$FF
        ldy     #(SBACK)>>8
DRH2:   lda     #LHINT+2
        jmp     ROWSTR

; DRMSG -- what list row LIDX says when there is no record on it: why the
; list is empty on its first two rows, as C prints it on its first, and QA
; mode's notes under its shorter list.
DRMSG:  lda     LIDX
        cmp     #LQNOT1-LROW0
        bcc     DRM1
        lda     CFFLAG
        and     #LBF_QA
        beq     DRM9
        ldx     #(SQA1)&$FF
        ldy     #(SQA1)>>8
        lda     LIDX
        cmp     #LQNOT1-LROW0
        beq     DRMP
        ldx     #(SQA2)&$FF
        ldy     #(SQA2)>>8
        bne     DRMP            ; always
DRM1:   cmp     #2              ; only the first two rows have anything to say
        bcs     DRM9
        lda     CFCNT
        bne     DRM9
        lda     LBLSTP
        cmp     #LBLOAD
        beq     DRM9            ; still loading: nothing yet
        lda     LIDX            ; 0 or 1, then which message
        ldx     LBLERR
        beq     DRM2
        ora     #4              ; could not query
        bne     DRM3            ; always
DRM2:   tax                     ; nothing listed: games or tables
        lda     CFFLAG
        and     #LBF_GAME
        beq     DRM2A
        txa
        ora     #2
        bne     DRM3            ; always
DRM2A:  txa
DRM3:   tax
        ldy     SMSGH,x
        lda     SMSGL,x
        tax
DRMP:   stx     FNPTRL
        sty     FNPTRH
        jmp     PUTSTR
DRM9:   rts

; LROW -- record LIDX on its row: the gutter, the name, the count.
LROW:   lda     LIDX
        clc
        adc     #LROW0
        jsr     FNROWA
        lda     #' '
        ldx     LIDX
        cpx     CFSEL
        bne     LR0
        lda     #'>'
LR0:    sta     FNRSEL+FH_TCHR
        lda     LIDX
        jsr     RECPTR

        ; The count's width: players for a game, cur/max for a table.
        lda     CFFLAG
        and     #LBF_GAME
        bne     LRT
        ldy     #GDPLR
        lda     (LPTRL),y
        jsr     NDIG
        jmp     LRW
LRT:    ldy     #TDCUR
        lda     (LPTRL),y
        jsr     NDIG
        sta     LCNTW
        ldy     #TDMAX
        lda     (LPTRL),y
        jsr     NDIG
        sec                     ; and the '/'
        adc     LCNTW
LRW:    sta     LCNTW
        lda     #FNTCOL
        sec
        sbc     LCNTW
        sta     LCCOL

        ; The name, from column 1 up to a space before the count. Both
        ; records put it at offset 1.
        ldx     #1
        ldy     #GDNAME
LRN:    txa
        clc
        adc     #1
        cmp     LCCOL
        bcs     LRP
        lda     (LPTRL),y
        beq     LRP
        sta     FNRSEL+FH_TCHR
        iny
        inx
        bne     LRN             ; always
LRP:    cpx     LCCOL
        bcs     LRC
        lda     #' '
        sta     FNRSEL+FH_TCHR
        inx
        bne     LRP             ; always

LRC:    lda     CFFLAG
        and     #LBF_GAME
        bne     LRCT
        ldy     #GDPLR
        lda     (LPTRL),y
        jsr     TDEC
        jmp     FNENDR
LRCT:   ldy     #TDCUR
        lda     (LPTRL),y
        jsr     TDEC
        lda     #'/'
        sta     FNRSEL+FH_TCHR
        ldy     #TDMAX
        lda     (LPTRL),y
        jsr     TDEC
        jmp     FNENDR

; RECPTR -- LPTRL/H = record A of the page in the reply window. Fourteen
; tables reach offset 504, past what an index register can, so it is a
; pointer and the loads are (zp),y -- an indirect LOAD is fine; only an
; indirect store is banned.
RECPTR: tax
        lda     #(FNRPLY)&$FF
        sta     LPTRL
        lda     #(FNRPLY)>>8
        sta     LPTRH
        ldy     #GREC
        lda     CFFLAG
        and     #LBF_GAME
        beq     RP1
        ldy     #TREC
RP1:    sty     LDECH
        cpx     #0
        beq     RP9
RP2:    lda     LPTRL
        clc
        adc     LDECH
        sta     LPTRL
        bcc     RP3
        inc     LPTRH
RP3:    dex
        bne     RP2
RP9:    rts

; NDIG -- how many digits A takes in decimal.
NDIG:   cmp     #10
        bcc     ND1
        cmp     #100
        bcc     ND2
        lda     #3
        rts
ND2:    lda     #2
        rts
ND1:    lda     #1
        rts

; TDEC -- A as decimal, no leading zeros, into the row being composed.
TDEC:   ldx     #0
TD1:    cmp     #100
        bcc     TD2
        sbc     #100            ; carry is set: exactly 100
        inx
        bne     TD1
TD2:    stx     LDECH
        ldx     #0
TD3:    cmp     #10
        bcc     TD4
        sbc     #10
        inx
        bne     TD3
TD4:    sta     LDECU
        lda     LDECH
        beq     TD5
        ora     #'0'
        sta     FNRSEL+FH_TCHR
        txa                     ; a hundreds digit went out: so does the tens
        ora     #'0'
        sta     FNRSEL+FH_TCHR
        jmp     TD6
TD5:    txa
        beq     TD6
        ora     #'0'
        sta     FNRSEL+FH_TCHR
TD6:    lda     LDECU
        ora     #'0'
        sta     FNRSEL+FH_TCHR
        rts

; ---------------------------------------------------------------------------
; DRHELO -- C's "Welcome, NAME." before the first list.
DRHELO: jsr     FNCLS
        lda     #LTITLE
        ldx     #(STITLE)&$FF
        ldy     #(STITLE)>>8
        jsr     ROWSTR
        lda     #LHELLO
        ldx     #(SHELLO)&$FF
        ldy     #(SHELLO)>>8
        jsr     ROWSTR
        lda     #LHELLO+1
        ldx     #PBNAME
        jmp     BLPATH

; DRHOLD -- a join that failed, on the status row, with its error code. The
; rest of the screen is the list it was picked from.
DRHOLD: jsr     SNDERR
        lda     #LSTAT
        jsr     FNROWA
        ldx     CFN
        lda     SHOLDL,x
        sta     FNPTRL
        lda     SHOLDH,x
        sta     FNPTRH
        jsr     PUTSTR
        lda     CFERR
        beq     DRHD9
        lda     #' '
        sta     FNRSEL+FH_TCHR
        lda     CFERR
        jsr     FNHEX
DRHD9:  jmp     FNENDR

; ---------------------------------------------------------------------------
; ROWSTR -- the string at X (low) / Y (high) on row A.
ROWSTR: stx     FNPTRL
        sty     FNPTRH
        jmp     FNRSTR

; PUTSTR -- append the string at FNPTRL/H to the row being composed.
PUTSTR: ldy     #0
PUTS1:  lda     (FNPTRL),y
        beq     PUTS2
        sta     FNRSEL+FH_TCHR
        iny
        cpy     #FNTCOL
        bne     PUTS1
PUTS2:  rts

; BLPATH -- path buffer X (an FP_SEL op) on row A, rendered by the cartridge:
; the only way to show a string that lives behind a write-only page.
BLPATH: stx     FNRSEL+FH_PATHO
        sta     FNRSEL+FH_BLTDL
        lda     #0
        sta     FNRSEL+FH_BLTSL
        sta     FNRSEL+FH_BLTSH
        sta     FNRSEL+FH_BLTDH
        lda     #FNTCOL
        sta     FNRSEL+FH_BLTCN
        lda     #FB_PATH
        jmp     FNBGO

STITLE: DB      "GAME LOBBY",0
SQA:    DB      "# QA MODE #",0
SHEAD:  DB      "GAME  ONLINE",0
SVIEW:  DB      "FIRE=VIEW",0
SPLAY:  DB      "FIRE=PLAY",0
SMENU:  DB      "SEL=MENU",0
SRST:   DB      "RST=REFRESH",0
SBACK:  DB      "LEFT=BACK",0
SPOWER: DB      "POWER=CONFIG",0
SQA1:   DB      "FOR TESTING",0
SQA2:   DB      "NEW GAMES",0
SHELLO: DB      "WELCOME,",0

; Why the list is empty, by (could not query) * 4 + (tables) * 2 + row.
SMSGL:  DB      (SNG1)&$FF,(SNG2)&$FF,(SNT1)&$FF,(SNT2)&$FF
        DB      (SCQ1)&$FF,(SCQ2)&$FF
SMSGH:  DB      (SNG1)>>8,(SNG2)>>8,(SNT1)>>8,(SNT2)>>8
        DB      (SCQ1)>>8,(SCQ2)>>8
SNG1:   DB      "NO GAMES ARE",0
SNG2:   DB      "ONLINE.",0
SNT1:   DB      "NO TABLES",0
SNT2:   DB      "AVAILABLE.",0
SCQ1:   DB      "COULD NOT",0
SCQ2:   DB      "QUERY LOBBY",0

; What a failed join says, by HM_*.
SHOLDL: DB      (SHSRV)&$FF,(SHCLI)&$FF,(SHHST)&$FF,(SHMNT)&$FF
SHOLDH: DB      (SHSRV)>>8,(SHCLI)>>8,(SHHST)>>8,(SHMNT)>>8
SHSRV:  DB      "NO SERVER",0
SHCLI:  DB      "BAD CLIENT",0
SHHST:  DB      "HOST ERR",0
SHMNT:  DB      "MOUNT ERR",0

; Row colours: the status row is where errors go.
        LBRCOLS COLERR

        INCLUDE "ui.inc"
        INCLUDE "fujilib.inc"

        END
