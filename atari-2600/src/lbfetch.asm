; lbfetch.asm -- lobby bank 1: every request to the lobby server.
;
; Three requests, the C client's three (clients/src/main.c):
;
;   games    N:<ep>?bin=1&platform=a2600&pagesize=14&page=P
;   tables   N:<ep>/<game_type>?bin=1&platform=a2600&pagesize=14&page=P
;   join     N:<ep>/<game_type>/<id>?bin=1&platform=a2600
;
; A list reply is [count][0][0] then count records of 19 (a game) or 36 bytes
; (a table), and a page of fourteen tables is 507 bytes: the whole page lands
; in ONE 512-byte reply slice and stays there, so the list bank draws it, moves
; its cursor and picks from it without another round trip. The join reply is
; two 65-byte urls and no header at all.
;
; THE ROUND TRIP RUNS A STEP A FRAME. Each transaction is launched with FNSEND
; and judged on a later frame, so the screen stays up -- the old list, and
; "GET GAMES.." on the status row -- instead of going dark for the second or
; two an HTTPS request takes. Nothing here may compose a row or write a
; register while a transaction is out: the cart drops the writes, and defers
; the rows until it is idle.
;
; The N: rules every port in the family learned somewhere and none of which
; is optional:
;  * The CLOSE comes at the START of a request, never after the READ: every
;    transaction repaints the whole reply window, and the list is read from it.
;  * The HTTP GET happens on the first STATUS, and the fourth STATUS byte is
;    the only place its failure shows. The server 404s an EMPTY page.
;  * Read exact counts: STATUS until that many bytes are waiting, then READ
;    exactly that many. Unsigned compares through the carry, never the sign.
;
; Failing a list request is retried once, as C's refresh_list() does, going
; back to page 0 if the request itself failed: paging past the last page is
; a 404, and that is how the list wraps.

        CPU     6502
        INCLUDE "vcs.inc"

FNLSEND EQU     1               ; launched, then watched a frame at a time
FNLTX   EQU     1

        INCLUDE "fujinet.inc"
        INCLUDE "lbdefs.inc"

; Scratch, this bank's only.
FREQ    EQU     LBP0            ; FT_LIST or FT_INST
FSTATE  EQU     LBP1            ; FS_* below
FWANTL  EQU     LBP2            ; the bytes the next READ asks for
FWANTH  EQU     LBP3
FTRIES  EQU     LBP4            ; STATUS polls left
FDECH   EQU     LBP5            ; UDEC's hundreds
FDECU   EQU     LBP6            ; ...and units
FDOGL   EQU     LBQ0            ; frames left for this transaction's answer
FDOGH   EQU     LBQ1
FPHASE  EQU     LBQ2            ; bit 0: the records, not the header;
                                ;   bit 7: this request has been retried

FS_CLOSE EQU    0               ; launch CLOSE
FS_OPEN EQU     1               ; CLOSE answered: launch OPEN
FS_OPND EQU     2               ; OPEN answered: launch STATUS
FS_STAT EQU     3               ; STATUS answered: READ, or wait and poll
FS_DLAY EQU     4               ; between polls
FS_READ EQU     5               ; READ answered

NSTRIES EQU     40              ; STATUS polls before giving up...
NSDELAY EQU     3               ; ...this many frames apart: two seconds
FWAITS  EQU     12              ; seconds to wait for any one answer: past the
                                ;   cart's own budget, so its error shows

        ORG     $1000

; The display kernel first, at the same address in every bank: its timing is
; cycle-exact, and a branch that crosses a page costs a cycle.
        jmp     START
        INCLUDE "fujidisp.inc"

START:  lda     #2
        sta     VBLANK
        lda     CFSUB
        sta     FREQ
        lda     #0
        sta     FPHASE

        ; What is being fetched, on the status row. The list above it stays
        ; as it was: the planes are the cart's and outlive the bank switch.
        ldx     FREQ
        bne     ST1             ; FT_INST
        lda     CFFLAG
        and     #LBF_GAME
        beq     ST2
        inx                     ; tables
ST1:    inx
ST2:    lda     SGETL,x
        sta     FNPTRL
        lda     SGETH,x
        sta     FNPTRH
        lda     #LSTAT
        jsr     FNRSTR

        jsr     FBEGIN
        lda     #0
        sta     VBLANK
        jsr     DINIT
        jmp     DLOOP

; FBEGIN -- (re)start the request.
FBEGIN: lda     #FS_CLOSE
        sta     FSTATE
        lda     FPHASE
        and     #$80            ; keep the retried bit, drop the phase
        sta     FPHASE
        rts

; ---------------------------------------------------------------------------
; APPVBL -- one step.
;
; The input is scanned and thrown away, so INPREV keeps up: a FIRE held down
; through the fetch must not read as a new press on the list it lands on.
APPVBL: jsr     INSCAN
        lda     FNACKS
        cmp     FNSEQ
        beq     AVRDY

        ; Still out. A transaction that never answers ends here, not in a
        ; screen that waits for ever.
        lda     FDOGL
        bne     AVDOG1
        dec     FDOGH
AVDOG1: dec     FDOGL
        lda     FDOGL
        ora     FDOGH
        bne     AVDONE
        lda     #FNEWAIT
        ldx     FSTATE          ; the step it hung on
        jmp     FFAIL

AVRDY:  lda     FSTATE
        cmp     #FS_CLOSE
        bne     AV1
        jsr     NLCLOS
        lda     #FS_OPEN
        sta     FSTATE
AVDONE: rts

AV1:    cmp     #FS_OPEN
        bne     AV2
        ; The CLOSE's answer is ignored on purpose: the first one has nothing
        ; to close and earns a NAK.
        jsr     NLOPEN
        lda     #FS_OPND
        sta     FSTATE
        rts

AV2:    cmp     #FS_OPND
        bne     AV3
        jsr     FJUDGE
        beq     AV2OK
        ldx     #1
        jmp     FFAIL
AV2OK:  lda     #LBHDR          ; a list starts with its header...
        ldx     #0
        ldy     FREQ
        beq     AV2W
        lda     #ILEN           ; ...the urls are all there is
AV2W:   sta     FWANTL
        stx     FWANTH
        jmp     FPOLL

AV3:    cmp     #FS_STAT
        bne     AV4
        jsr     FJUDGE
        bne     AV3BAD
        lda     FNRPLY+NSDEVST
        cmp     #1
        beq     AV3OK
AV3BAD: ldx     #2              ; the GET failed: what the server said is the
        jmp     FFAIL           ;   error, a 404 for an empty page included
AV3OK:  lda     FNRPLY+NSAVHI   ; waiting >= wanted, through the CARRY
        cmp     FWANTH
        bcc     AV3W
        bne     AV3RD
        lda     FNRPLY+NSAVLO
        cmp     FWANTL
        bcc     AV3W
AV3RD:  jsr     NLREAD
        lda     #FS_READ
        sta     FSTATE
        rts
AV3W:   dec     FTRIES
        bne     AV3D
        lda     #FNEWAIT
        ldx     #2
        jmp     FFAIL
AV3D:   lda     #NSDELAY
        sta     CFTMR
        lda     #FS_DLAY
        sta     FSTATE
        rts

AV4:    cmp     #FS_DLAY
        bne     AV5
        dec     CFTMR
        bne     AV4X
        jsr     NLSTAT
        lda     #FS_STAT
        sta     FSTATE
AV4X:   rts

; FS_READ.
AV5:    jsr     FJUDGE
        beq     AV5OK
        ldx     #3
        jmp     FFAIL
AV5OK:  lda     FNRXHI          ; a short read is not a page
        cmp     FWANTH
        bcc     AV5S
        bne     AV5A
        lda     FNRXLO
        cmp     FWANTL
        bcs     AV5A
AV5S:   jmp     AVSHRT
AV5A:   lda     FREQ
        bne     AVJOIN          ; the urls: all there was to read
        lda     FPHASE
        and     #1
        bne     AVLIST          ; the records: the page is in

        ; The header. C's test: no records, or more than were asked for, is
        ; no list at all.
        jsr     FPGSZ
        sta     FDECH           ; the page size, for the compare
        lda     FNRPLY
        beq     AVSHRT
        cmp     FDECH
        beq     AV5B
        bcs     AVSHRT
AV5B:   sta     CFCNT
        ; count * the record size: no multiply, and count <= 14
        tax
        ldy     #GREC
        lda     CFFLAG
        and     #LBF_GAME
        beq     AV5G
        ldy     #TREC
AV5G:   sty     FDECU
        lda     #0
        sta     FWANTL
        sta     FWANTH
AV5M:   lda     FWANTL
        clc
        adc     FDECU
        sta     FWANTL
        bcc     AV5N
        inc     FWANTH
AV5N:   dex
        bne     AV5M
        lda     FPHASE
        ora     #1
        sta     FPHASE
        jmp     FPOLL

; The page is in, its records at the start of the window.
AVLIST: lda     #0
        sta     LBLERR
        sta     LBLSTP
        sta     CFFULL
        jsr     FPGSZ
        cmp     CFCNT
        bne     AVL1
        inc     CFFULL          ; a full page: there may be another
AVL1:   lda     CFSEL
        cmp     CFCNT
        bcc     AVL2
        lda     #0              ; C: a selection past the end goes to the top
        sta     CFSEL
AVL2:   lda     #PT_SHOW        ; painted, then run by the list bank
        sta     CFSUB
        lda     #2
        sta     VBLANK
        lda     #BANKPNT
        jmp     CFGOTO          ; does not return

; The urls are in: the prep bank joins.
AVJOIN: lda     #PR_JOIN
        sta     CFSUB
        lda     #2
        sta     VBLANK
        lda     #BANKPRP
        jmp     CFGOTO          ; does not return

; A reply that read back fine but is no list: C retries it once, then says
; there is nothing to show.
AVSHRT: lda     #0
        ldx     #0

; FFAIL -- the request failed with error A at step X (0 for "no list").
FFAIL:  sta     CFERR
        stx     CFSTEP
        lda     FREQ
        bne     FFINST

        lda     FPHASE
        bmi     FFLAST          ; already retried
        ora     #$80
        sta     FPHASE
        lda     CFERR
        beq     FFRTRY          ; an empty reply: the same page again
        lda     #0              ; the request failed: as C, from page 0
        sta     CFPAGE
FFRTRY: jmp     FBEGIN

FFLAST: lda     #0
        sta     CFCNT
        sta     CFFULL
        sta     CFSEL
        lda     CFERR
        sta     LBLERR
        lda     CFSTEP
        sta     LBLSTP
        jmp     AVL2

; The urls could not be fetched: no retry, as C's mount() makes none.
FFINST: lda     #HM_SRV
        sta     CFN
        lda     #LE_HOLD
        sta     CFSUB
        lda     #2
        sta     VBLANK
        lda     #BANKLST
        jmp     CFGOTO          ; does not return

; FPOLL -- start polling STATUS for FWANT bytes.
FPOLL:  lda     #NSTRIES
        sta     FTRIES
        jsr     NLSTAT
        lda     #FS_STAT
        sta     FSTATE
        rts

; FJUDGE -- the answer just in: 0 (Z set) if it completed and was ACKed.
FJUDGE: lda     FNERR
        bne     FJ9
        jsr     FNACK
FJ9:    cmp     #0
        rts

; ---------------------------------------------------------------------------
; The launches. Each streams its parameters into the TX page and returns with
; the transaction out; APPVBL judges it on a later frame.
NLCLOS: lda     #NCCLOSE
        ldx     #0
        jsr     NLBEG
        jmp     NLGO

NLOPEN: lda     #NCOPEN
        ldx     #2
        jsr     NLBEG
        lda     #NMHTTPG
        jsr     FNPB
        lda     #NTRNONE
        jsr     FNPB
        jsr     BLDURL
        jmp     NLGO

NLSTAT: lda     #NCSTAT
        ldx     #2
        jsr     NLBEG
        lda     #0
        jsr     FNPB
        lda     #0
        jsr     FNPB
        jmp     NLGO

NLREAD: lda     #NCREAD
        ldx     #1
        jsr     NLBEG
        lda     FWANTL
        ldx     FWANTH
        jsr     FNPW            ; ONE parameter of TWO bytes, not two of one
        ; fall through

; NLGO -- launch, and give the answer FWAITS seconds.
NLGO:   lda     #(FWAITS*60)&$FF
        sta     FDOGL
        lda     #(FWAITS*60)>>8
        sta     FDOGH
        jmp     FNSEND

; NLBEG -- an N: transaction with command A and X parameters.
NLBEG:  sta     FNCMD
        stx     FNNPR
        lda     #FNDEVN
        sta     FNDEV
        jmp     FNBEG

; ---------------------------------------------------------------------------
; BLDURL -- stream the devicespec straight into the TX page. Nothing is
; assembled in console RAM, because there is no RAM to assemble it in, and
; the cart counts the payload itself.
BLDURL: lda     #'N'
        sta     FNTX
        lda     #':'
        sta     FNTX
        ldx     #0
        lda     CFFLAG
        and     #LBF_QA
        beq     BU1
        inx
BU1:    lda     UEPL,x
        sta     FNPTRL
        lda     UEPH,x
        sta     FNPTRH
        jsr     UTXS

        lda     CFFLAG          ; in a game: /<game_type>
        and     #LBF_GAME
        beq     BU2
        lda     #'/'
        sta     FNTX
        lda     LBGT
        jsr     UDEC
        lda     FREQ            ; joining: /<id>
        beq     BU2
        lda     #'/'
        sta     FNTX
        lda     LBSID
        jsr     UDEC

BU2:    lda     #(UQRY)&$FF
        sta     FNPTRL
        lda     #(UQRY)>>8
        sta     FNPTRH
        jsr     UTXS
        lda     FREQ
        bne     BU9             ; the urls are not paged

        lda     #(UPGSZ)&$FF
        sta     FNPTRL
        lda     #(UPGSZ)>>8
        sta     FNPTRH
        jsr     UTXS
        jsr     FPGSZ
        jsr     UDEC
        lda     #(UPAGE)&$FF
        sta     FNPTRL
        lda     #(UPAGE)>>8
        sta     FNPTRH
        jsr     UTXS
        lda     CFPAGE
        jmp     UDEC
BU9:    rts

; UTXS -- the NUL-terminated string at FNPTRL/H into the TX stream. An
; indirect LOAD is fine; an indirect STORE is not, anywhere.
UTXS:   ldy     #0
UTXS1:  lda     (FNPTRL),y
        beq     UTXS2
        sta     FNTX
        iny
        bne     UTXS1
UTXS2:  rts

; UDEC -- A as decimal, 0-255, no leading zeros, into the TX stream. Once a
; hundreds digit has gone out the tens digit goes out too, zero or not.
UDEC:   ldx     #0
UDEC1:  cmp     #100
        bcc     UDEC2
        sbc     #100            ; carry is set: this subtracts exactly 100
        inx
        bne     UDEC1
UDEC2:  stx     FDECH
        ldx     #0
UDEC3:  cmp     #10
        bcc     UDEC4
        sbc     #10
        inx
        bne     UDEC3
UDEC4:  sta     FDECU
        lda     FDECH
        beq     UDEC5
        ora     #'0'
        sta     FNTX
        txa
        ora     #'0'
        sta     FNTX
        jmp     UDEC6
UDEC5:  txa
        beq     UDEC6
        ora     #'0'
        sta     FNTX
UDEC6:  lda     FDECU
        ora     #'0'
        sta     FNTX
        rts

; FPGSZ -- A = the page size: C's MAX_PAGE_SIZE, three less in QA mode.
FPGSZ:  lda     CFFLAG
        and     #LBF_QA
        beq     FPG1
        lda     #LROWQA
        rts
FPG1:   lda     #LROWS
        rts

UEPL:   DB      (UEP)&$FF,(UEPQA)&$FF
UEPH:   DB      (UEP)>>8,(UEPQA)>>8
UPGSZ:  DB      "&pagesize=",0
UPAGE:  DB      "&page=",0
        INCLUDE "lobbyurl.inc"

; The status row, by request: games, tables, a table's urls.
SGETL:  DB      (SGAMES)&$FF,(STABLS)&$FF,(SSERV)&$FF
SGETH:  DB      (SGAMES)>>8,(STABLS)>>8,(SSERV)>>8
SGAMES: DB      "GET GAMES..",0
STABLS: DB      "GET TABLES..",0
SSERV:  DB      "GET SERVER..",0

; Row colours: the list screen's, with the status row in the path colour.
        LBRCOLS COLPTH

        INCLUDE "fujilib.inc"

        END
