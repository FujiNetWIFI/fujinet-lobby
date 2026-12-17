; lbpaint.asm -- lobby bank 6: paint the list screen.
;
; Every row, from the state and the reply window, with the display blanked,
; then on to the bank that runs it:
;
;   PT_SHOW   the page is in the window: the list bank runs it
;   PT_CTX    no list yet (C's refresh_list(true)): an empty frame, then fetch
;   PT_REFR   the menu's REFRESH: put back what it covered, then fetch
;
; It is a bank of its own so the list bank has room to scroll a long name.

        CPU     6502
        INCLUDE "vcs.inc"
        INCLUDE "fujinet.inc"
        INCLUDE "lbdefs.inc"

; Scratch, as lbrow.inc wants it.
LPTRL   EQU     LBP0
LPTRH   EQU     LBP1
LIDX    EQU     LBP2
LCNTW   EQU     LBP3
LCCOL   EQU     LBP4
LDECH   EQU     LBP5
LDECU   EQU     LBP6

        ORG     $1000

START:  jsr     K36ON
        lda     CFSUB
        cmp     #PT_CTX
        bne     ST1
        lda     #0              ; nothing listed, and nothing to say yet
        sta     CFCNT
        sta     LBLERR
        lda     #LBLOAD
        sta     LBLSTP
ST1:    jsr     DRAW
        lda     CFSUB
        bne     ST2
        lda     #LE_SHOW
        sta     CFSUB
        lda     #BANKLST
        jmp     CFGOTO          ; does not return
ST2:    lda     #FT_LIST
        sta     CFSUB
        lda     #BANKFET
        jmp     CFGOTO          ; does not return

; APPVBL -- never called: the bank leaves before it runs a frame. It carries
; the display only for FNFCHK, which keeps the frames coming, blank, through
; the paint.
APPVBL: rts

; ---------------------------------------------------------------------------
; DRAW -- every row. No FNCLS: each row is composed whole, so nothing a menu
; or the keyboard left can show through.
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

DRW4:   lda     #0              ; the list rows, every name from its start
        sta     LOFF
        ldx     #0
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

        lda     #LHINT          ; the keys, on one row: FIRE only if there
        jsr     FNROWA          ;   is anything to press it on
        lda     CFCNT
        beq     DRH1
        ldx     #(SVIEW)&$FF
        ldy     #(SVIEW)>>8
        lda     CFFLAG
        and     #LBF_GAME
        beq     DRH0
        ldx     #(SPLAY)&$FF
        ldy     #(SPLAY)>>8
DRH0:   jsr     DRPUT
DRH1:   ldx     #(SMENU)&$FF
        ldy     #(SMENU)>>8
        jsr     DRPUT
        ldx     #(SRST)&$FF
        ldy     #(SRST)>>8
        lda     CFFLAG
        and     #LBF_GAME
        beq     DRH2
        ldx     #(SBACK)&$FF
        ldy     #(SBACK)>>8
DRH2:   jsr     DRPUT
        jmp     FNENDR

; DRPUT -- append the string at X (low) / Y (high) to the row being composed.
DRPUT:  stx     FNPTRL
        sty     FNPTRH
        jmp     PUTSTR

; DRMSG -- what list row LIDX says when there is no record on it: why the
; list is empty on its first row, as C prints it, and QA mode's note under its
; shorter list.
DRMSG:  lda     LIDX
        beq     DRM1
        cmp     #LQNOTE-LROW0
        bne     DRM9
        lda     CFFLAG
        and     #LBF_QA
        beq     DRM9
        ldx     #(SQANOT)&$FF
        ldy     #(SQANOT)>>8
        bne     DRPUT           ; always
DRM1:   lda     CFCNT
        bne     DRM9
        lda     LBLSTP
        cmp     #LBLOAD
        beq     DRM9            ; still loading: nothing yet
        ldx     #2              ; could not query
        lda     LBLERR
        bne     DRM3
        ldx     #0              ; nothing listed: games, or tables
        lda     CFFLAG
        and     #LBF_GAME
        beq     DRM3
        inx
DRM3:   ldy     SMSGH,x
        lda     SMSGL,x
        tax
        jmp     DRPUT
DRM9:   rts

        INCLUDE "lbrow.inc"

; Row colours. Each row takes its colour with it, and what this bank writes on
; the status row is why there is no list.
        LBRCOLS COLERR

STITLE: DB      "GAME LOBBY",0
SQA:    DB      "# QA MODE #",0
SHEAD:  DB      "GAME                          ONLINE",0
SVIEW:  DB      "FIRE=VIEW  ",0
SPLAY:  DB      "FIRE=PLAY  ",0
SMENU:  DB      "SEL=MENU  ",0
SRST:   DB      "RST=REFRESH",0
SBACK:  DB      "LEFT=BACK",0
SQANOT: DB      "QA MODE IS FOR TESTING NEW GAMES",0

; Why the list is empty: no games, no tables, or could not query.
SMSGL:  DB      (SNOG)&$FF,(SNOT)&$FF,(SCNQ)&$FF
SMSGH:  DB      (SNOG)>>8,(SNOT)>>8,(SCNQ)>>8
SNOG:   DB      "NO GAMES ARE ONLINE.",0
SNOT:   DB      "NO TABLES AVAILABLE.",0
SCNQ:   DB      "COULD NOT QUERY LOBBY",0

        INCLUDE "fujilib.inc"
        INCLUDE "fujidisp36.inc"

        END
