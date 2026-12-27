' constants.bas -- screen/color/input constants and the shared scratch-RAM
' map. Screen/color/disc/keypad/grid constants are the standard IntyBASIC
' set already used throughout the FujiNet Intellivision tree (verbatim from
' fujinet-config/intv/constants.bas); trimmed and extended with the lobby's
' own wire-record layout and scratch map.
'
' *** RAM BUDGET RULE (relaxed from fujinet-config's) ***
' Unlike fujinet-config's directory browser -- which draws straight out of
' the mailbox RX window because nothing is cached -- this client copies each
' reply into cart RAM at SC_REPLY, since the next transaction overwrites the
' window. IntyBASIC's 228 8-bit / 47 16-bit scratchpad vars are still
' off-limits for anything list-shaped -- only SC_* cart RAM holds tabular data.

    CONST BACKTAB_ADDR       = $0200   ' Start of the BACKtab in RAM.
    CONST SCREEN_ROWS        = 12
    CONST SCREEN_COLS        = 20

    DEF FN screenpos(aColumn, aRow)  = (((aRow)*SCREEN_COLS)+(aColumn))
    DEF FN screenaddr(aColumn, aRow) = (BACKTAB_ADDR+(((aRow)*SCREEN_COLS)+(aColumn)))

    ' Color-stack mode colors (foreground; also usable as background via CS_ADVANCE).
    CONST CS_BLACK      = $0000
    CONST CS_BLUE       = $0001
    CONST CS_RED        = $0002
    CONST CS_TAN        = $0003
    CONST CS_DARKGREEN  = $0004
    CONST CS_GREEN      = $0005
    CONST CS_YELLOW     = $0006
    CONST CS_WHITE      = $0007
    ' 8-15 are BACKGROUND ONLY: a GROM card's foreground is bits 0-2 plus bit 12,
    ' and bit 12 doubles as the Colored Squares selector, so the STIC requires
    ' foreground bit 3 to be 0 for GROM cards. Color stack REGISTERS take the full
    ' 0-15 though, which is how CS_PURPLE reaches the screen -- input.bas's
    ' grid_video only ever uses it as a register, never as a foreground.
    CONST CS_PURPLE     = $000F
    CONST CS_ADVANCE    = $2000   ' Advance the color stack by one position.

    ' -------------------------------------------------------------------
    ' GRAM cards and MOB (sprite) register bits.
    ' -------------------------------------------------------------------
    ' GLYPH_BLOCK is shared: input.bas parks it behind the character grid's
    ' selected cell as an inverse-video MOB, and st_boot.bas draws it straight
    ' into BACKTAB for the boot progress bar.
    ' GLYPH_UP and GLYPH_DOWN are the list's "more this way" arrows (st_list.bas).
    ' The bitmaps and the DEFINE live in screen.bas, but the CONSTs have to be
    ' here: constants.bas is INCLUDEd first and input.bas fifth, and IntyBASIC
    ' silently treats a not-yet-declared CONST as an unassigned variable reading
    ' 0, with no diagnostic (fujinet-config/intv/csbar.bas:31-35 learned this the
    ' hard way).
    CONST GLYPH_BLOCK   = 0
    CONST GLYPH_UP      = 1
    CONST GLYPH_DOWN    = 2
    CONST GRAM_SELECT   = $0800   ' bit 11: take the card from GRAM, not GROM

    ' *** SPR_BEHIND is bit 13 of the ATTRIBUTE register and means PRIORITY. ***
    ' The IntyBASIC manual (manual.txt:944) calls it "Change color stack", which
    ' is the BACKTAB meaning copy-pasted into the SPRITE section by mistake. The
    ' STIC's own documentation is unambiguous -- jzintv/doc/programming/
    ' stic.txt:247, "PRIO: if set, the MOB appears behind background cards".
    CONST SPR_VISIBLE   = $0200   ' X reg
    CONST SPR_ZOOMY2    = $0100   ' Y reg: 1x card-pixel tall (MOBs are half-pixel by default)
    CONST SPR_BEHIND    = $2000   ' A reg bit 13 = PRIO

    ' Disc directions (8-way, used for menu/grid navigation).
    CONST DISC_UP     = $0004
    CONST DISC_RIGHT  = $0002
    CONST DISC_DOWN   = $0001
    CONST DISC_LEFT   = $0008

    ' Action buttons.
    CONST BUTTON_1     = $A0   ' Top left or top right.
    CONST BUTTON_2     = $60   ' Bottom left.
    CONST BUTTON_3     = $C0   ' Bottom right.
    CONST BUTTON_MASK  = $E0

    ' Keypad, as DECODED by CONT.KEY (manual: "0-9 for numbers, 10-Clear,
    ' 11-Enter, 12-Not pressed").
    CONST KEYPAD_0      = 0
    CONST KEYPAD_1      = 1
    CONST KEYPAD_2      = 2
    CONST KEYPAD_3      = 3
    CONST KEYPAD_4      = 4
    CONST KEYPAD_5      = 5
    CONST KEYPAD_6      = 6
    CONST KEYPAD_7      = 7
    CONST KEYPAD_8      = 8
    CONST KEYPAD_9      = 9
    CONST KEYPAD_CLEAR  = 10
    CONST KEYPAD_ENTER  = 11
    CONST KEYPAD_NONE   = 12

    ' -------------------------------------------------------------------
    ' Application-level state machine.
    ' -------------------------------------------------------------------
    ' 0-based: `ON state GOSUB label1,...,labelN` in IntyBASIC uses `state`
    ' directly as the jump-table index -- see fujinet-config/intv/config.bas.
    ' Username entry is NOT a state: it's a blocking GOSUB called directly
    ' from do_list (matching st_hosts.bas's hosts_edit_selected pattern),
    ' since grid_entry already blocks in its own internal WAIT loop.
    CONST ST_LIST = 0
    CONST ST_BOOT = 1

    ' -------------------------------------------------------------------
    ' Character-grid text entry layout (input.bas's grid_entry). All 95
    ' printable ASCII characters (32-126) fit in 6 rows x 16 columns.
    ' -------------------------------------------------------------------
    ' Rows 0-2 sit on color stack p0 (blue), 3-10 on p1 (dark green), 11 on p2
    ' (purple) -- grid_entry stamps the two advance cells, grid_video programs
    ' the palette. Row 3 is blank padding so the dark green run starts cleanly
    ' above the charset, and row 10 is a blank spacer above the action row.
    CONST GRID_VALUE_ROW  = 1
    CONST GRID_PANEL_ROW  = 3    ' dark green starts here: a blank row of padding
    CONST GRID_ROW0       = 4
    CONST GRID_COL0       = 2
    CONST GRID_ROWS       = 6
    CONST GRID_COLS       = 16
    CONST GRID_ACTION_ROW = 11
    CONST GRID_ACT_COL0   = 2    ' SPC
    CONST GRID_ACT_COL1   = 7    ' DEL
    CONST GRID_ACT_COL2   = 12   ' OK
    CONST GRID_ACT_COL3   = 17   ' ESC

    ' Pixel offset from background card (0,0) to MOB coordinates, for the
    ' inverse-video cursor. Measured against the emulator by pinning the cursor
    ' on a known cell and reading back where the block landed: both axes are
    ' offset by 8, i.e. MOB (8,8) is the top-left card. Don't infer this from
    ' the IntyBASIC manual's coordinate ranges (X 0-168, Y 0-95) -- they imply
    ' an asymmetry that isn't there.
    CONST GRID_MOB_X0     = 8
    CONST GRID_MOB_Y0     = 8

    ' -------------------------------------------------------------------
    ' Wire record layouts (server/model.go). Lists have a 3-byte header
    ' (count, 2 reserved); the urls of a table have none.
    ' -------------------------------------------------------------------
    CONST REC_NAME          = 1    '  a game's or table's name, after its id
    ' /games: appkey, name (16+NUL), players online
    CONST REC_GAME_PLAYERS  = 18
    CONST REC_GAME_SIZE     = 19
    CONST GAME_NAME_LEN     = 17
    ' /games/{type}: server id, name (32+NUL), seats, players
    CONST REC_TABLE_MAX     = 34
    CONST REC_TABLE_PLAYERS = 35
    CONST REC_TABLE_SIZE    = 36
    CONST TABLE_NAME_LEN    = 33
    ' /games/{type}/{id}: server url (64+NUL), client url (64+NUL)
    CONST URL_SERVER        = 0    '  written to appkey[game type]
    CONST URL_CLIENT        = 65   '  TNFS host+path to mount
    CONST URLS_SIZE         = 130

    ' Row 10 is a permanent blank spacer because of the colour stack: the tan
    ' selection bar needs a non-empty dark green run beneath it (st_list.bas's
    ' lb_apply_stack).
    CONST ENTRIES_PER_PAGE = 8
    CONST FETCH_ENTRIES    = 9    ' one more, never drawn: is there a next page?
    CONST LAST_PAGE        = 31   ' its offset, 248, is the last to fit 8 bits
    CONST HEADING_ROW      = 1
    CONST LIST_START_ROW   = 2
    CONST LIST_END_ROW     = 9
    CONST LIST_SPACER_ROW  = 10
    CONST LEGEND_ROW       = 11

    CONST DEVICE_SLOT = 0
    CONST NUM_HOST_SLOTS = 8
    CONST HOST_NAME_LEN  = 32

    DIM host_slot

    ' -------------------------------------------------------------------
    ' Scratch RAM ($8000-$9BFF) -- ours, outside the mailbox proper ($9C00+).
    ' -------------------------------------------------------------------
    CONST SC_REPLY      = $8000 '  327  the last network reply (api_call)
    CONST SC_RECS       = $8003 '       its records, after the 3-byte header
    CONST SC_NAME       = $8700 '    9  username, NUL-terminated
    CONST SC_EDIT       = $8710 '   16  grid-entry accumulator / numeral scratch
    CONST SC_GAME       = $8720 '   17  name of the game whose tables are listed
    CONST SC_HOSTS      = $8800 '  256  8 x 32, verbatim READ_HOST_SLOTS mirror
    CONST SC_BOOTPATH   = $8900 '  256  full path for SET_DEVICE_FULLPATH
    CONST SC_ENTRY      = $8A30 '  128  selected entry's name, bounce-scroll source
    ' $8AB0-$9BFF free
