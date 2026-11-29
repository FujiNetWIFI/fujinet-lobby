; lblist.asm -- lobby bank 0: the screen.
;
; The C client (clients/src/main.c) on twelve columns: a list of games with
; how many are playing each, FIRE to see one game's tables, FIRE again to join
; one, LEFT to go back. Pages of fourteen, crossed with the stick the way C's
; change_selection() crosses them.
;
; THE PAGE STAYS IN THE REPLY WINDOW. The paint bank draws it from there and
; nothing in this bank sends a transaction, so a cursor step recomposes two
; rows from the window with no round trip, and a name too long for its row
; scrolls back and forth the same way.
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
SCRLP   EQU     45              ; a long name rests this long at either end...
SCRLT   EQU     8               ; ...and moves a character this often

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

STSHOW: jsr     SCRST           ; the paint bank drew it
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
        bne     AV0
        jmp     SCTICK
AV0:    and     #IN_DOWN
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
        sta     LIDX            ; the row it leaves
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
        jsr     SCRST
        lda     #0              ; the old row, then the new: each draws its
        sta     LOFF            ;   own gutter, and both start their names
        jsr     LROW            ;   from the first character
        lda     CFSEL
        sta     LIDX
        jmp     LROW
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

; GOCTX -- C's refresh_list(true): an empty frame, then fetch.
GOCTX:  lda     #PT_CTX
GOPNT:  sta     CFSUB
        lda     #2
        sta     VBLANK
        lda     #BANKPNT
        jmp     CFGOTO          ; does not return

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
        lda     #PT_REFR        ; put back what the menu covered, then fetch
        jmp     GOPNT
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
MR4:    lda     #PT_SHOW        ; cancelled: put back what it covered
        jmp     GOPNT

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
; SCRST -- a new selection: its name starts at its first character, and rests
; there a while before it moves.
SCRST:  lda     #0
        sta     CFMENU          ; the offset: the menu's byte, idle here
        lda     #1
        sta     CFMLEN          ; the direction: +1, or $FF on the way back
        lda     #SCRLP
        sta     CFTMR
        rts

; SCTICK -- a frame with no key: scroll the selected name if it is cut.
; Back and forth, resting at each end, as CONFIG's browser scrolls a long
; filename; the C client has the columns to show the whole name.
SCTICK: lda     CFCNT
        beq     SC9
        dec     CFTMR
        bne     SC9
        lda     #SCRLT
        sta     CFTMR
        lda     CFSEL
        jsr     LLAY
        ldy     #GDNAME         ; how far it can move: its length less the
SC1:    lda     (LPTRL),y       ;   columns it has, LCCOL - 2
        beq     SC2
        iny
        cpy     #GDNAME+TDCUR-TDNAME-1
        bcc     SC1
SC2:    tya
        sec
        sbc     LCCOL
        bcc     SC9             ; it fits: nothing to scroll
        adc     #1-GDNAME       ; carry set: + 2 - GDNAME
        beq     SC9
        sta     LCNTW
        lda     CFMENU
        clc
        adc     CFMLEN
        sta     CFMENU
        beq     SCEND           ; back at the start
        cmp     LCNTW
        bne     SCROW           ; not at the end yet
SCEND:  lda     CFMLEN          ; turn round, and rest
        eor     #$FE            ; 1 <-> $FF
        sta     CFMLEN
        lda     #SCRLP
        sta     CFTMR
SCROW:  lda     CFMENU
        sta     LOFF
        lda     CFSEL
        sta     LIDX
        jmp     LROW
SC9:    rts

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

        INCLUDE "lbrow.inc"

STITLE: DB      "GAME LOBBY",0
SPOWER: DB      "POWER=CONFIG",0
SHELLO: DB      "WELCOME,",0

; What a failed join says, by HM_*.
SHOLDL: DB      (SHSRV)&$FF,(SHCLI)&$FF,(SHHST)&$FF,(SHMNT)&$FF
SHOLDH: DB      (SHSRV)>>8,(SHCLI)>>8,(SHHST)>>8,(SHMNT)>>8
SHSRV:  DB      "NO SERVER",0
SHCLI:  DB      "BAD CLIENT",0
SHHST:  DB      "HOST ERR",0
SHMNT:  DB      "MOUNT ERR",0

; Row colours: the status row is where errors go.
        LBRCOLS COLERR

        INCLUDE "fujilib.inc"

        END
