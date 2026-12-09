; lbrow.inc -- one list row, and the small text helpers the screens share.
;
; Included by the list bank, which recomposes the selected row as its name
; scrolls, and by the paint bank, which draws every row.
;
; Needs, in the including bank's scratch: LPTRL/LPTRH (the record), LIDX (its
; index on the page), LCCOL (the column its count starts in), LCNTW, LDECH and
; LDECU. LOFF (lbdefs.inc) is where in the name to start.

; LLAY -- point LPTRL/H at record A and set LCCOL: the count is players for a
; game, cur/max for a table, flushed right.
LLAY:   jsr     RECPTR
        lda     CFFLAG
        and     #LBF_GAME
        bne     LLT
        ldy     #GDPLR
        lda     (LPTRL),y
        jsr     NDIG
        jmp     LLW
LLT:    ldy     #TDCUR
        lda     (LPTRL),y
        jsr     NDIG
        sta     LCCOL
        ldy     #TDMAX
        lda     (LPTRL),y
        jsr     NDIG
        sec                     ; and the '/'
        adc     LCCOL
LLW:    eor     #$FF            ; TCOLS - the width
        sec
        adc     #TCOLS
        sta     LCCOL
        rts

; LROW -- record LIDX on its row: the gutter, the name from LOFF, the count.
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
        jsr     LLAY

        ; The name, from column 1 up to a space before the count. Both
        ; records put it at offset 1.
        ;
        ; Both loops look at the frame timer every column: a 36-column row
        ; takes ten lines or more, and a blank frame that ends inside one
        ; must still end on time (FNFCHK keeps X and Y).
        lda     #GDNAME
        clc
        adc     LOFF
        tay
        ldx     #1
LRN:    bit     TIMINT
        bpl     LRN1
        jsr     FNFCHK
LRN1:   txa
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
LRP:    bit     TIMINT
        bpl     LRP1
        jsr     FNFCHK
LRP1:   cpx     LCCOL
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

; RECPTR -- LPTRL/H = record A of the page in the reply window. Nine tables
; reach offset 327, past what an index register can, so it is a
; pointer and the loads are (zp),y: an indirect LOAD is fine, only an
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
        cpy     #TCOLS
        bne     PUTS1
PUTS2:  rts

; BLPATH -- path buffer X (an FP_SEL op) on row A, rendered by the cartridge:
; the only way to show a string that lives behind a write-only page. FB_PATH
; keeps the row's colour, which may be another bank's, so an empty row goes
; first to give it this bank's.
BLPATH: jsr     FNROWA
        jsr     FNENDR
        stx     FNRSEL+FH_PATHO
        lda     KTROW
        sta     FNRSEL+FH_BLTDL
        lda     #0
        sta     FNRSEL+FH_BLTSL
        sta     FNRSEL+FH_BLTSH
        sta     FNRSEL+FH_BLTDH
        lda     #TCOLS
        sta     FNRSEL+FH_BLTCN
        lda     #FB_PATH
        jmp     FNBGO
