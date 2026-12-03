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

; The display kernel, as in every bank, though this one never shows a frame:
; its FNFCHK keeps the frames coming, blank, through the paint.
        jmp     START
        INCLUDE "fujidisp.inc"

; APPVBL -- never called: the bank leaves before it runs a frame.
APPVBL: rts

START:  lda     CFSUB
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

        INCLUDE "lbrow.inc"

; Row colours, for the kernel: unused, as the bank shows no frame.
        LBRCOLS COLTXT

STITLE: DB      "GAME LOBBY",0
SQA:    DB      "# QA MODE #",0
SHEAD:  DB      "GAME  ONLINE",0
SVIEW:  DB      "FIRE=VIEW",0
SPLAY:  DB      "FIRE=PLAY",0
SMENU:  DB      "SEL=MENU",0
SRST:   DB      "RST=REFRESH",0
SBACK:  DB      "LEFT=BACK",0
SQA1:   DB      "FOR TESTING",0
SQA2:   DB      "NEW GAMES",0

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

        INCLUDE "fujilib.inc"

        END
