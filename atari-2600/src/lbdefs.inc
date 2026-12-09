; lbdefs.inc -- what every lobby bank agrees on.
;
; Equates only, so this is included BEFORE the ORG, next to fujinet.inc.
;
; The engine under this lobby is fujinet-config/atari-2600 (be99dd5): its
; transport, its framed kernel and selection bar, its keyboard, its SELECT
; menu, its sounds and its boot bank. This file is that port's cfgdefs.inc
; with the browser, copy and wifi equates taken out and the lobby's put in.
;
; The banks do not share code, they share ZERO PAGE. A bank switch replaces
; every byte of $1000-$17FF -- the high 2K is the mailbox in its entirety -- so
; each bank carries its own copy of fujilib and fujidisp, and the only things
; that cross are these variables and what the cartridge is holding: the text
; planes, the reply window and the four path buffers.

; The bank trampoline and the rest of the tail's entry points, at FIXED
; addresses because the banks are assembled separately. lbtail.asm ORGs each
; one at its equate and fails the build if the routine before runs into it.
CFGOTO  EQU     FNTAIL
SNDTIK  EQU     $1F2A           ; one frame of sound
SNDERR  EQU     $1F49           ; play the error beep
SNDMNU  EQU     $1F4D           ; play the menu's two-tone
SNDCUE  EQU     $1F4F           ; play cue A
SNDKEY  EQU     $1F63           ; a click for input mask A; A is preserved
VBTAIL  EQU     $1F75           ; the frame's blanking work, then VBLANK off

; Cue offsets into the tail's SNDTAB, checked there.
CUETIK  EQU     1               ; a stick step
CUEBLP  EQU     4               ; FIRE
CUEMNU  EQU     7               ; SELECT opens a menu
CUEERR  EQU     11              ; an error line
CUEUP   EQU     15              ; a boot begins
CUEOK   EQU     21              ; the image is in

; ---------------- the display ----------------
TP0     EQU     $1800
TP1     EQU     $1880
TP2     EQU     $1900
TP3     EQU     $1980
TP4     EQU     $1A00
TP5     EQU     $1A80

TROWS   EQU     21              ; FN_T_ROWS
TCELLH  EQU     6               ; FN_T_CELL_H; the sixth line is always blank
TLINES  EQU     TROWS*TCELLH    ; 126 scanlines of text

; NTSC colours. The frame and the bar share COLUPF, so a bar row's stretch of
; the frame sides takes the bar colour.
        IFDEF   MONO
COLFRM  EQU     $01             ; black on screen, nonzero for the kernel
COLBAR  EQU     $01
COLTTL  EQU     $0E
COLPTH  EQU     $0E
COLTXT  EQU     $0E
COLERR  EQU     $0E
COLHNT  EQU     $0E
COLHI   EQU     $0E
        ELSE
COLFRM  EQU     $9A             ; light blue
COLBAR  EQU     $84             ; blue: the selection bar and the title strip
COLTTL  EQU     $1E             ; gold
COLPTH  EQU     $9C             ; light blue
COLTXT  EQU     $0E             ; white
COLERR  EQU     $46             ; red
COLHNT  EQU     $08             ; grey
COLHI   EQU     $C8             ; green: the progress bar, the keyboard caret
        ENDIF

; ---------------- the lobby screen ----------------
;
;   row 0       GAME LOBBY | # QA MODE #     the title strip
;   row 1       THOMC                        the username, path buffer 1
;   row 2       GAME  ONLINE | <game name>   the heading, buffer 2 in a game
;   rows 3-16   the list: '>' gutter, name, count right-flushed
;   row 17      status: what is being fetched, or what went wrong
;   rows 18-20  the keys
LTITLE  EQU     0
LNAME   EQU     1
LHEAD   EQU     2
LROW0   EQU     3               ; the first list row
LROWS   EQU     14              ; list rows, and the page size asked for
LROWQA  EQU     11              ; the page size in QA mode, as C's "- 3"
LQNOT1  EQU     15              ; QA mode's two notes, under its shorter list
LQNOT2  EQU     16
LSTAT   EQU     17
LHINT   EQU     18              ; rows 18-20
LHELLO  EQU     9               ; the welcome: "WELCOME," and the name below

        IF      LROW0+LROWS<>LSTAT
        FATAL   "the list does not end on the status row"
        ENDIF
        IF      LROW0+LROWQA>=LQNOT1
        FATAL   "QA mode's notes overlap its list"
        ENDIF

; LBRCOLS -- a list bank's row colour table, RCOLTB. ONE macro, so the list,
; the fetch and the menu banks -- which all show the same screen -- cannot
; drift apart; only the status row's colour is the caller's.
LBRCOLS MACRO   ST,{GLOBALSYMBOLS}
RCOLTB: DB      COLTTL,COLPTH,COLTTL
        REPT    LROWS
        DB      COLTXT
        ENDM
        DB      ST
        DB      COLHNT,COLHNT,COLHNT
        IF      *-RCOLTB<>TROWS
        FATAL   "RCOLTB is not one byte per row"
        ENDIF
        ENDM

; ---------------- the server's records ----------------
; bin=1, from server/model.go. A list reply is [count][0][0] then count
; records; the instance has no header at all.
LBHDR   EQU     3
GREC    EQU     19              ; /games: game_type, game[17], players
GDTYPE  EQU     0
GDNAME  EQU     1
GDNAML  EQU     17
GDPLR   EQU     18
TREC    EQU     36              ; /games/{t}: id, server[33], max, cur
TDID    EQU     0
TDNAME  EQU     1
TDMAX   EQU     34
TDCUR   EQU     35
IURL    EQU     0               ; /games/{t}/{id}: url[65], client_url[65]
IURLL   EQU     65
ICLI    EQU     65
ICLIL   EQU     65
ILEN    EQU     130

        IF      LBHDR+LROWS*TREC>512
        FATAL   "a page of tables no longer fits one reply slice"
        ENDIF

; ---------------- banks ----------------
BANKLST EQU     0               ; the screen: list, cursor, menu results
BANKFET EQU     1               ; all N: traffic, a frame at a time
BANKPRP EQU     2               ; the username appkey, and the join
BANKEDT EQU     3               ; the on-screen keyboard
BANKBOT EQU     4               ; mount and boot, with a progress bar
BANKMNU EQU     5               ; the SELECT action menu
BANKPNT EQU     6               ; paint the list screen, then go on

; CFSUB on entry to the paint bank: where to go once the screen is painted.
PT_SHOW EQU     0               ; the list is in the window: run it
PT_CTX  EQU     1               ; no list yet: an empty frame, then fetch
PT_REFR EQU     2               ; repaint what the menu covered, then fetch

; CFSUB on entry to the list bank, when neither CFF flag is set. LE_COLD MUST
; be 0: it is what CFCOLD's zeroed RAM says.
LE_COLD EQU     0               ; power-on: check the cart, get the name
LE_HELLO EQU    1               ; the welcome, then LE_CTX
LE_CTX  EQU     2               ; draw the frame and fetch the list
LE_SHOW EQU     3               ; the list is painted: run it
LE_HOLD EQU     4               ; a join failed: hold the error, then LE_CTX
LE_NOCART EQU   5               ; no cartridge answering: nothing can be drawn

; What LE_HOLD says, in CFN, with CFERR after it when it is not zero.
HM_SRV  EQU     0               ; the table's urls could not be fetched
HM_CLI  EQU     1               ; its client_url names no host and file
HM_HOST EQU     2               ; reading or writing the host slots failed
HM_MNT  EQU     3               ; MOUNT_HOST failed

; ... to the fetch bank.
FT_LIST EQU     0               ; a page of games, or of one game's tables
FT_INST EQU     1               ; the selected table's urls, then the join

; ... to the prep bank, when CFF_EDIT is not set.
PR_NAME EQU     0               ; read the username appkey
PR_JOIN EQU     1               ; the instance is in the window: join it

; The boot bank's sub-states. On entry PATH BUFFER 0 HOLDS THE FULL PATH of
; the image and CFHOST the mounted host slot; the bank takes no argument.
BT_GO   EQU     0               ; MOUNT_IMAGE answered: judge the boot state
BT_FAIL EQU     1
BT_JING EQU     2               ; the image is in; its cue is playing
BT_WAIT EQU     3               ; MOUNT_IMAGE out: the image is arriving

; The keyboard's one field, in CFEFLD, and what it reports back in CFSUB.
ED_NAME EQU     0
ED_NO   EQU     0               ; cancelled
ED_OK   EQU     1               ; accepted
NAMEMIN EQU     2               ; C's get_username(): 2 to 8 characters
NAMEMAX EQU     8

; The action menu: a bank enters it with CFSUB = which menu and CFGOTO
; BANKMNU; it comes back with CFF_MENU set and CFSUB = the item, or MNNONE.
MN_GAMES EQU    0               ; REFRESH, QA MODE, NAME
MN_TABLES EQU   1               ; ... and BACK
MN_EDIT EQU     2               ; ACCEPT, CANCEL, CLEAR
MNNONE  EQU     $FF
MI_REFR EQU     0
MI_QA   EQU     1
MI_NAME EQU     2
MI_BACK EQU     3

; CFFLAG bits.
LBF_QA  EQU     $01             ; QA mode: the other endpoint
LBF_GAME EQU    $02             ; in a game: the list is its tables
CFF_EDIT EQU    $04             ; an edit is outstanding; CFSUB has its verdict
CFF_MENU EQU    $08             ; the menu answered; CFSUB has the item or MNNONE
LBF_1ST EQU     $20             ; no username yet: the keyboard cannot cancel

; ---------------- zero page ----------------
; $80-$A6 is the swap stub's landing ground and the transport's scratch, so
; nothing there may hold anything a boot needs. The stack runs down from $FF
; and must stay above $C0.
LBGEN   EQU     $81             ; FNENDR/UICELL: the generation before the store
LBGCNT  EQU     $82             ;   ... and the bound on the wait for its change
FRMPH   EQU     $85             ; 1 while a blank frame runs out (FNFCHK)

CFTMPA  EQU     $8C
CFTMPB  EQU     $8D

; The keyboard's grid cursor, NOT the action menu's CFMENU/CFMLEN: the menu is
; modal over the grid, so both cursors are live at once.
EDCOL   EQU     $8F
EDROW   EQU     $90

; The display kernel's and the sound engine's.
ROWN    EQU     $91             ; the text row the kernel is on
ROWEND  EQU     $92             ; the scanline that row's ink ends at
BARY    EQU     $93             ; 6 * the row with a '>' in column 0, or $FF
SNDPTR  EQU     $94             ; the next note in SNDTAB; 0 is idle
SNDDUR  EQU     $95             ; frames left on this note, minus one
SNDVOL  EQU     $96             ; AUDV0 for this cue; 0 when nothing plays
SAVSP   EQU     $97             ; the stack pointer, while the kernel uses S
BTPF    EQU     $98             ; the boot bar's PF2; only the boot bank's
                                ;   kernel reads it

; Per-bank scratch, $99-$9B and $9C-$A2. No byte here is live in two banks at
; once and none is needed after a bank switch.
LBQ0    EQU     $99
LBQ1    EQU     $9A
LBQ2    EQU     $9B
LBP0    EQU     $9C
LBP1    EQU     $9D
LBP2    EQU     $9E
LBP3    EQU     $9F
LBP4    EQU     $A0
LBP5    EQU     $A1
LBP6    EQU     $A2

; Lobby state that crosses banks.
LBLERR  EQU     $A3             ; the last list fetch's failure, 0 = none
LBLSTP  EQU     $A4             ;   ... and where it happened; LBLOAD while
                                ;   the list is being fetched
LBNLEN  EQU     $A5             ; the username's length: what is in buffer 1
LBULEN  EQU     $A6             ; the server url's length, during a join
LBLOAD  EQU     $FF             ; LBLSTP: no list yet, say nothing
LOFF    EQU     $A7             ; LROW: where in the name the row starts

CFSEL   EQU     $AA             ; the selected row, 0-based within the page
CFCNT   EQU     $AB             ; records on this page
CFHOST  EQU     $AC             ; the host slot the join mounted
CFPAGE  EQU     $AD             ; the page, 0-based
LBGT    EQU     $AE             ; the game_type whose tables are listed
CFERR   EQU     $AF             ; the last FNE*
CFSTEP  EQU     $B0             ; where it went wrong, for the error line
LBSID   EQU     $B1             ; the selected table's id, for its urls
CFFULL  EQU     $B2             ; the page was full: there may be a next one
CFKEY   EQU     $B3             ; this frame's newly-pressed input
CFMOPN  EQU     $B4             ; the menu bank's: nonzero until an item is chosen
CFSUB   EQU     $B5             ; sub-state within the current bank
CFRET   EQU     $B6             ; bank to return to from a modal screen
LBGPG   EQU     $B7             ; the games page to go back to
LBGSL   EQU     $B8             ;   ... and the game that was selected on it
CFFLAG  EQU     $B9             ; LBF_* and CFF_* above
CFTMR   EQU     $BA             ; holds, waits, polls
CFN     EQU     $BB             ; the boot bank's last percentage
CFMENU  EQU     $BC             ; action-menu cursor  | the boot bar's cells
CFMLEN  EQU     $BD             ; action-menu length  | the boot watchdog
CFELEN  EQU     $BE             ; characters typed so far
CFEFLD  EQU     $BF             ; which field is being edited

; Path buffers. Four, and every one is spoken for:
;   0  the boot path, "/atari2600/x.a26" -- what the boot bank boots
;   1  the username; during a join, briefly, the server url
;   2  the game name, the tables screen's heading
;   3  the keyboard's scratch; during a join, the host
PBBOOT  EQU     FP_SEL0
PBNAME  EQU     FP_SEL1
PBGAME  EQU     FP_SEL2
PBHOST  EQU     FP_SEL3

HOSTSLN EQU     32              ; MAX_HOSTNAME_LEN: the stride in the reply
NHOSTS  EQU     8               ; MAX_HOST_SLOTS
DEVSLOT EQU     0               ; this console has one thing to mount into
