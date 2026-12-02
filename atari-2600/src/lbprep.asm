; lbprep.asm -- lobby bank 2: the FUJI device, everything but the boot.
;
;   PR_NAME    read the username appkey; the keyboard if there is none
;   CFF_EDIT   the keyboard answered: write the name, or ask again
;   PR_JOIN    the table's urls are in the window: join it
;
; PR_NAME has a screen. It is the first thing after a cold start, and a cold
; start can find a request from before it still out: the Go desktop's Stella
; runs a booted client ahead for its frame layout and then rolls the console
; back, but not the cart. That request's reply lands on top of ours, ours was
; dropped, and a blanked FNGO would wait out its twelve seconds on a black
; screen. So the read runs a step a frame with "STARTING.." up, and a reply
; that is not ours launches the step again.
;
; The rest runs blanked between two screens: the name write and the join are
; FUJI commands the FujiNet answers itself, in milliseconds.
;
; THE JOIN IS C's mount(), and joining a table sends nothing to the lobby
; server. It is a local write and a reboot:
;
;   1. split client_url into a host and a path, while it is in the window
;   2. appkey(creator 1, app 1, key game_type) = the table's server url --
;      THE HANDOFF: the game about to boot reads that same key and learns
;      where its server is
;   3. a host slot naming that host, or the last one rewritten to name it
;   4. MOUNT_HOST, then the boot bank: SET_DEVICE_FULLPATH, MOUNT_IMAGE
;
; EVERY TRANSACTION ZERO-FILLS THE WHOLE REPLY WINDOW, so all three strings
; the join needs are copied out of it before the first one goes: the host
; into buffer 3, the path into buffer 0, the url into buffer 1. Path buffers
; are write-only, so a string parked in one can never be read back -- which is
; why the host is hashed on its way in: the hash is what the host slots are
; compared against. Buffer 1 is the username's home, and gets it back from
; its appkey once the url has been written.

        CPU     6502
        INCLUDE "vcs.inc"

FNLPATH EQU     1
FNLTX   EQU     1
FNLGO   EQU     1               ; the write and the join wait for their answers
FNLSEND EQU     1               ; the start-up read is watched a frame at a time

        INCLUDE "fujinet.inc"
        INCLUDE "lbdefs.inc"

; Scratch, this bank's only. The join's...
PHASHL  EQU     LBP0            ; the host's hash...
PHASHH  EQU     LBP1
PHLEN   EQU     LBP2            ; ...and its length
PSLOT   EQU     LBP3            ; the host slot being compared
PHS     EQU     LBP4            ; where the host starts in the window
PPS     EQU     LBP5            ; where the path starts: the '/' after it
PTMP    EQU     LBP6
PSHL    EQU     LBQ0            ; a slot's hash, to compare
PSHH    EQU     LBQ1
; ...and the start-up read's, never live at the same time.
SSTEP   EQU     LBP0            ; SU_* below
SPRE    EQU     LBP1            ; ACKSEQ before the launch
SDOGL   EQU     LBP2            ; frames left for the answer
SDOGH   EQU     LBP3
SRELA   EQU     LBP4            ; launches left

SU_OPEN EQU     0
SU_READ EQU     1
SU_CLOSE EQU    2
SUWAIT  EQU     12*60           ; frames: past the cart's own 5s budget, so
                                ;   its error is what normally shows
SURELA  EQU     8               ; launches after a reply not ours, in all

        ORG     $1000

; The display kernel first, at the same address in every bank: its timing is
; cycle-exact, and a branch that crosses a page costs a cycle.
        jmp     START
        INCLUDE "fujidisp.inc"

START:  lda     #2
        sta     VBLANK

        lda     CFFLAG
        and     #CFF_EDIT
        beq     ST1
        lda     CFFLAG
        and     #$FF-CFF_EDIT
        sta     CFFLAG
        jmp     EDRES

ST1:    lda     CFSUB
        cmp     #PR_JOIN
        bne     ST2
        jmp     JOIN

; PR_NAME: C's register_user(), with the screen up. Every row is composed
; before the first launch: the cart defers rows while a transaction is out.
ST2:    jsr     NAMEMT
        jsr     FNCLS           ; CONFIG's boot screen is still on the planes
        lda     #(STITLE)&$FF
        sta     FNPTRL
        lda     #(STITLE)>>8
        sta     FNPTRH
        lda     #LTITLE
        jsr     FNRSTR
        lda     #(SSTART)&$FF
        sta     FNPTRL
        lda     #(SSTART)>>8
        sta     FNPTRH
        lda     #LHELLO         ; where WELCOME comes next
        jsr     FNRSTR
        lda     #SU_OPEN
        sta     SSTEP
        lda     #SURELA
        sta     SRELA
        jsr     SUGO
        lda     #0
        sta     VBLANK
        jsr     DINIT
        jmp     DLOOP

; ---------------------------------------------------------------------------
; APPVBL -- the start-up read, a step a frame: OPEN, READ, CLOSE.
;
; The input is scanned and thrown away, so INPREV keeps up: a FIRE held down
; through the read must not press a key on the keyboard it may land on.
APPVBL: jsr     INSCAN
        lda     FNACKS
        cmp     FNSEQ
        beq     AVANS
        cmp     SPRE
        beq     AVDOG

; ACKSEQ moved, and not to ours: a request from before the console restarted
; was still out, ours went while the cart was busy with it and was dropped,
; and that is its reply. Launch ours again, after it.
        dec     SRELA
        beq     SUDONE
        jmp     SUGO

; Still out. A launch that is never answered ends here, as a failed read.
AVDOG:  lda     SDOGL
        bne     AVD1
        dec     SDOGH
AVD1:   dec     SDOGL
        lda     SDOGL
        ora     SDOGH
        beq     SUDONE
        rts

; Answered. The CLOSE's answer is not worth judging; a failed OPEN or READ
; still closes, as NAMERD does.
AVANS:  lda     SSTEP
        cmp     #SU_CLOSE
        beq     SUDONE
        lda     FNERR
        bne     AVBAD
        jsr     FNACK
        bne     AVBAD
        lda     SSTEP
        beq     AVNEXT          ; the OPEN took: READ
        jsr     NAMEPK          ; the READ: the name, if there is one
AVBAD:  lda     #SU_CLOSE-1
        sta     SSTEP
AVNEXT: inc     SSTEP
        ; fall into SUGO

; SUGO -- launch step SSTEP, and give it SUWAIT frames.
SUGO:   lda     FNACKS
        sta     SPRE
        lda     #(SUWAIT)&$FF
        sta     SDOGL
        lda     #(SUWAIT)>>8
        sta     SDOGH
        lda     SSTEP
        bne     SUG1
        lda     #AKKEY
        ldx     #AKMRD
        jsr     AKOBEG
        jmp     FNSEND
SUG1:   cmp     #SU_READ
        bne     SUG2
        jsr     AKRBEG
        jmp     FNSEND
SUG2:   jsr     AKCBEG
        jmp     FNSEND

; SUDONE -- the welcome, or the keyboard: nothing there, and it cannot be
; cancelled until there is a name.
SUDONE: lda     LBNLEN
        beq     SUNONE
        lda     #LE_HELLO
        jmp     GOLIST
SUNONE: lda     CFFLAG
        ora     #LBF_1ST
        sta     CFFLAG
        lda     #FP_SEL3
        sta     FNRSEL+FH_PATHO
        lda     #FP_RST
        sta     FNRSEL+FH_PATHO
        lda     #0
        sta     CFELEN
        jmp     GOEDIT

; ---------------------------------------------------------------------------
; EDRES -- the keyboard answered.
EDRES:  lda     CFSUB
        cmp     #ED_OK
        beq     ER1
        lda     CFFLAG          ; cancelled: on the first run there is no
        and     #LBF_1ST        ;   name to go back to, so ask again
        bne     GOEDIT
        lda     #PT_SHOW        ; the list is still in the window: paint it
        sta     CFSUB
        lda     #BANKPNT
        jmp     CFGOTO          ; does not return

; Accepted: the keyboard committed it into buffer 1 already. C writes the
; appkey and fetches the list again.
ER1:    lda     CFELEN
        sta     LBNLEN
        jsr     NAMEWR
        lda     CFFLAG
        and     #LBF_1ST
        beq     ER2
        lda     CFFLAG
        and     #$FF-LBF_1ST
        sta     CFFLAG
        lda     #LE_HELLO
        jmp     GOLIST
ER2:    lda     #LE_CTX
        jmp     GOLIST

GOEDIT: lda     #ED_NAME
        sta     CFEFLD
        lda     #BANKPRP
        sta     CFRET
        lda     CFFLAG
        ora     #CFF_EDIT
        sta     CFFLAG
        lda     #BANKEDT
        jmp     CFGOTO          ; does not return

; GOLIST -- the list bank, entered as A says.
GOLIST: sta     CFSUB
        lda     #BANKLST
        jmp     CFGOTO          ; does not return

; ---------------------------------------------------------------------------
; JOIN -- C's mount(), with the table's urls in the window.
;
; 1. Split client_url. "tnfs://ec.tnfs.io/a2600/game.bin" is host
;    "ec.tnfs.io" and path "/a2600/game.bin"; with no scheme the host starts
;    at once, as C's strstr() leaves it. No '/', an empty host or file, or a
;    host too long for a slot is C's "Invalid client file" -- checked before
;    anything is staged, so buffer 1 still holds the name.
JOIN:   ldx     #ICLI
JS1:    lda     FNRPLY,x
        beq     JS3             ; no "://" at all
        cmp     #':'
        bne     JS2
        lda     FNRPLY+1,x
        cmp     #'/'
        bne     JS2
        lda     FNRPLY+2,x
        cmp     #'/'
        bne     JS2
        inx
        inx
        inx
        bne     JS4             ; always
JS2:    inx
        cpx     #ICLI+ICLIL-3
        bcc     JS1
JS3:    ldx     #ICLI
JS4:    stx     PHS
JS5:    lda     FNRPLY,x        ; the host runs to the first '/'
        beq     JBAD
        cmp     #'/'
        beq     JS6
        inx
        cpx     #ICLI+ICLIL
        bcc     JS5
        bcs     JBAD
JS6:    stx     PPS
        txa
        sec
        sbc     PHS
        beq     JBAD            ; no host
        cmp     #HOSTSLN
        bcs     JBAD            ; longer than a slot holds with its NUL
        sta     PHLEN
        lda     FNRPLY+1,x
        bne     JSTAGE          ; and a file after the '/'
JBAD:   lda     #HM_CLI
        ldx     #0
        jmp     HOLD

; 2. Stage all three, the host with its hash.
JSTAGE: lda     #PBHOST
        sta     FNRSEL+FH_PATHO
        jsr     FNWRST
        lda     #0
        sta     PHASHL
        sta     PHASHH
        ldx     PHS
JT1:    lda     FNRPLY,x
        jsr     FNWCH           ; as it is spelled: C writes it as-is
        jsr     HASH
        inx
        cpx     PPS
        bne     JT1

        lda     #PBBOOT         ; the path, '/' and all: SET_DEVICE_FULLPATH
        sta     FNRSEL+FH_PATHO ;   wants it from the host's root
        jsr     FNWRST
        ldx     PPS
JT2:    lda     FNRPLY,x
        beq     JT3
        jsr     FNWCH
        inx
        cpx     #ICLI+ICLIL
        bcc     JT2

JT3:    lda     #PBNAME         ; the server url, counted as it goes
        sta     FNRSEL+FH_PATHO
        jsr     FNWRST
        ldx     #IURL
JT4:    lda     FNRPLY,x
        beq     JT5
        jsr     FNWCH
        inx
        cpx     #IURL+IURLL-1
        bcc     JT4
JT5:    stx     LBULEN          ; IURL is 0, so the index is the length

; 3. The handoff. Best effort, as in C: a game that cannot find its server
;    says so better than this screen could, and refusing to boot over it
;    would strand the player on a list with nothing to do.
        lda     LBGT
        ldx     #AKMWR
        jsr     AKOPEN
        bne     JT6
        lda     #FNDEVF
        sta     FNDEV
        lda     #FNCAKWR
        sta     FNCMD
        lda     #1
        sta     FNNPR
        jsr     FNBEG
        lda     LBULEN
        jsr     FNPB
        lda     #PBNAME
        sta     FNRSEL+FH_PATHO
        lda     #FP_TXRAW       ; the cart emits it: it never crosses the bus
        sta     FNRSEL+FH_PATHO
        jsr     FNGO
        jsr     AKCLOSE
JT6:    jsr     NAMERD          ; and the name back into buffer 1

; 4. A host slot. C reuses one that already names the host, case aside, and
;    otherwise rewrites the last. The host is behind a write-only page, so it
;    is its hash and length that are compared.
        jsr     RDHOST
        bne     JHOST
        lda     #0
        sta     PSLOT
JH1:    jsr     SLOTHS
        cmp     PHLEN
        bne     JH2
        lda     PSHL
        cmp     PHASHL
        bne     JH2
        lda     PSHH
        cmp     PHASHH
        beq     JH3
JH2:    inc     PSLOT
        lda     PSLOT
        cmp     #NHOSTS
        bcc     JH1
        jsr     WRHOST          ; none: the last slot names it now
        bne     JHOST
        lda     #NHOSTS-1
        sta     PSLOT
JH3:    lda     PSLOT
        sta     CFHOST

; 5. Mount the host, and hand over to the boot bank: buffer 0 holds the path.
        jsr     MHOST
        bne     JMNT
        lda     #BT_GO
        sta     CFSUB
        lda     #BANKBOT
        jmp     CFGOTO          ; does not return

JHOST:  lda     #HM_HOST
        ldx     CFERR
        jmp     HOLD
JMNT:   lda     #HM_MNT
        ldx     CFERR

; HOLD -- the list bank holds message A, with error X, then fetches again.
HOLD:   sta     CFN
        stx     CFERR
        lda     #LE_HOLD
        jmp     GOLIST

; HASH -- fold A into PHASHL/H: rotate left one, then xor in the character,
; lowercased, because C compares hosts with stricmp(). Keeps X and Y.
HASH:   cmp     #'A'
        bcc     HA1
        cmp     #'Z'+1
        bcs     HA1
        ora     #$20
HA1:    sta     PTMP
        lda     PHASHH
        asl     a               ; bit 15 into the carry...
        rol     PHASHL          ; ...and round into bit 0
        rol     PHASHH
        lda     PHASHL
        eor     PTMP
        sta     PHASHL
        rts

; SLOTHS -- hash slot PSLOT's name into PSHL/H; A = its length.
SLOTHS: lda     PHASHL          ; HASH works on PHASH: park the host's
        pha
        lda     PHASHH
        pha
        lda     #0
        sta     PHASHL
        sta     PHASHH
        lda     PSLOT
        asl     a
        asl     a
        asl     a
        asl     a
        asl     a               ; * HOSTSLN
        tax
        ldy     #0
SH1:    lda     FNRPLY,x
        beq     SH2
        jsr     HASH
        inx
        iny
        cpy     #HOSTSLN
        bcc     SH1
SH2:    lda     PHASHL
        sta     PSHL
        lda     PHASHH
        sta     PSHH
        pla
        sta     PHASHH
        pla
        sta     PHASHL
        tya
        rts

; ---------------------------------------------------------------------------
; NAMERD -- the username appkey into buffer 1 and its length into LBNLEN,
; waiting for each answer. The join's, to put the name back.
NAMERD: jsr     NAMEMT
        lda     #AKKEY
        ldx     #AKMRD
        jsr     AKOPEN
        bne     NR9
        jsr     AKRBEG
        jsr     AKGO
        bne     NR9
        jsr     NAMEPK
NR9:    jmp     AKCLOSE

; NAMEMT -- buffer 1 selected and emptied, LBNLEN 0: a failed read leaves a
; blank name rather than whatever it held.
NAMEMT: lda     #PBNAME
        sta     FNRSEL+FH_PATHO
        jsr     FNWRST
        lda     #0
        sta     LBNLEN
        rts

; NAMEPK -- a READ_APPKEY reply into buffer 1, after NAMEMT. The reply is a
; length word, then the value. C takes any nonzero strlen() as a name; a NUL
; inside it ends it, as strlen() would.
NAMEPK: lda     FNRPLY+1
        bne     NP9             ; longer than an appkey can be
        ldx     #2
        ldy     FNRPLY
        beq     NP9
NP1:    lda     FNRPLY,x
        beq     NP2
        jsr     FNWCH
        inx
        dey
        bne     NP1
NP2:    dex
        dex
        stx     LBNLEN
NP9:    rts

; NAMEWR -- buffer 1, LBNLEN long, into the username appkey. Best effort.
NAMEWR: lda     #AKKEY
        ldx     #AKMWR
        jsr     AKOPEN
        bne     NW9
        lda     #FNDEVF
        sta     FNDEV
        lda     #FNCAKWR
        sta     FNCMD
        lda     #1
        sta     FNNPR
        jsr     FNBEG
        lda     LBNLEN
        jsr     FNPB
        lda     #PBNAME
        sta     FNRSEL+FH_PATHO
        lda     #FP_TXRAW
        sta     FNRSEL+FH_PATHO
        jsr     FNGO
        jsr     AKCLOSE
NW9:    rts

; AKOPEN -- open appkey (AKCREAT, AKAPP) key A, mode X. 0 if it took.
AKOPEN: jsr     AKOBEG
        ; fall into AKGO

; AKGO -- launch and judge: 0 (Z set) if it completed and was ACKed.
AKGO:   jsr     FNGO
        bne     AKG9
        jsr     FNACK
AKG9:   cmp     #0
        rts

; AKOBEG -- set up OPEN_APPKEY for key A, mode X, unlaunched.
;
; THE PAYLOAD IS SIX BYTES AND THE SIXTH IS RESERVED. Sending five leaves the
; firmware's transaction_get() blocked waiting for a byte that never arrives,
; which reads back as a timeout rather than a protocol error.
AKOBEG: sta     PTMP
        txa
        pha
        lda     #FNDEVF
        sta     FNDEV
        lda     #FNCAKOP
        sta     FNCMD
        lda     #0
        sta     FNNPR
        jsr     FNBEG
        lda     #AKCREAT
        sta     FNTX
        lda     #0
        sta     FNTX            ; creator, high
        lda     #AKAPP
        sta     FNTX
        lda     PTMP
        sta     FNTX
        pla
        sta     FNTX            ; the mode
        lda     #0
        sta     FNTX            ; reserved, and not optional
        rts

AKCLOSE: jsr    AKCBEG
        jmp     FNGO            ; a close that failed is not worth a screen

; AKRBEG, AKCBEG -- set up READ_APPKEY or CLOSE_APPKEY, unlaunched.
AKRBEG: lda     #FNCAKRD
        bne     AKB1            ; always
AKCBEG: lda     #FNCAKCL
AKB1:   sta     FNCMD
        lda     #FNDEVF
        sta     FNDEV
        lda     #0
        sta     FNNPR
        jmp     FNBEG

; ---------------------------------------------------------------------------
; RDHOST -- READ_HOST_SLOTS: eight names of 32 bytes, 256 in all, the first
; half of the window. 0 (Z set) on success.
RDHOST: lda     #FNDEVF
        sta     FNDEV
        lda     #FNCRHST
        sta     FNCMD
        lda     #0
        sta     FNNPR
        jsr     FNBEG
        jmp     FINISH

; WRHOST -- WRITE_HOST_SLOTS with the last slot replaced by the host. All
; eight, 256 bytes, because there is no single-slot write: seven straight back
; out of the window READ_HOST_SLOTS filled, and the eighth emitted by the
; cartridge out of buffer 3, then padded by the length counted on the way in.
WRHOST: lda     #FNDEVF
        sta     FNDEV
        lda     #FNCWHST
        sta     FNCMD
        lda     #0
        sta     FNNPR
        jsr     FNBEG
        ldx     #0
WRH1:   lda     FNRPLY,x
        sta     FNTX
        inx
        cpx     #(NHOSTS-1)*HOSTSLN
        bne     WRH1
        lda     #PBHOST
        sta     FNRSEL+FH_PATHO
        lda     #FP_TXRAW
        sta     FNRSEL+FH_PATHO
        lda     #HOSTSLN
        sec
        sbc     PHLEN
        tay                     ; at least 1: the host is under HOSTSLN
        lda     #0
WRH2:   sta     FNTX
        dey
        bne     WRH2
        ; fall into FINISH

; FINISH -- launch and judge; CFERR is the failure. 0 (Z set) on success.
FINISH: jsr     FNGO
        sta     CFERR
        bne     FIN9
        jsr     FNACK
        sta     CFERR
FIN9:   lda     CFERR
        rts

; MHOST -- MOUNT_HOST(CFHOST).
MHOST:  lda     #FNDEVF
        sta     FNDEV
        lda     #FNCMHST
        sta     FNCMD
        lda     #1
        sta     FNNPR
        jsr     FNBEG
        lda     CFHOST
        jsr     FNPB
        jmp     FINISH

STITLE: DB      "GAME LOBBY",0
SSTART: DB      "STARTING..",0

; Row colours: the list screen's, so WELCOME comes up in the same colours.
        LBRCOLS COLPTH

        INCLUDE "fujilib.inc"

        END
