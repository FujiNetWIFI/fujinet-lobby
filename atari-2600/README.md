# The FujiNet Game Lobby on the Atari 2600

The C client's lobby (`../clients/src/main.c`) on a console with a joystick,
three buttons, twelve columns and 128 bytes of RAM: a list of games and how
many are playing, FIRE to see a game's tables, FIRE again to join one.

Built on 2600 CONFIG's engine, `fujinet-config/atari-2600` at `be99dd5`: its
transport, framed kernel and selection bar, keyboard, SELECT menu, sounds and
boot bank. The lobby's own banks follow `main.c`.

## Building

    make                         # build/lobby.bin, 16384 bytes
    make ENDPOINT=http://127.0.0.1:8090/games QA_ENDPOINT=http://127.0.0.1:8091/games

Needs [Macroassembler AS](http://john.ccac.rwth-aachen.de:8000/as/) (`asl`
and `p2bin`, on `PATH` or in `~/asl`). `$FN2600` (default
`~/Workspace/fujinet-firmware/pico/atari-2600`) is the cartridge tree: when
it is there, `tools/checkdefs.py` checks `src/fujinet.inc` against its
`fuji_mailbox.h`.

fujinet-config's LOBBY menu item boots `ec.tnfs.io:/atari2600/lobby.a26`
(`fujinet-config/atari-2600/src/hosts.asm`).

## Controls

| | |
|---|---|
| ↑ ↓ | move; past either end of a page is the next or previous page |
| FIRE | open the game, or join the table |
| ← | back to the games (C's ESC) |
| SELECT | the menu: REFRESH, QA MODE, NAME, and BACK in a game |
| RESET | refresh (it is a switch on this console, not a reset) |

There is no way back to CONFIG but the power switch: the connector has no
reset line. ← on the games list says so.

## What it does, as C does

- **Username**: appkey 0x0001/0x01/0x00, read under "STARTING..". None on
  the first run: the keyboard comes up and will not cancel. 2 to 8
  characters. Then "WELCOME," for 45 frames.
- **Games**: `/games?bin=1&platform=atari2600&pagesize=14&page=P`, 19-byte
  records. **Tables**: `/games/<type>?...`, 36-byte records. Fourteen rows a
  page, eleven in QA mode with two notes under them.
- **Paging** is C's `change_selection()`: a full page means there may be
  another; paging past the last is a 404, retried once from page 0.
- **QA mode** is `https://qalobby.fujinet.online/games`.
- **Joining** is C's `mount()`: `/games/<type>/<id>?bin=1&platform=atari2600`
  gives the server and client urls. The client url is split into host and
  path; a host slot already naming the host is reused, otherwise slot 8 is
  rewritten. Then MOUNT_HOST, the appkey `(1, 1, type)` = the server url, and
  the boot bank's SET_DEVICE_FULLPATH + MOUNT_IMAGE with a progress bar.
- **Errors** are C's: COULD NOT QUERY LOBBY, NO GAMES / NO TABLES, NO SERVER,
  BAD CLIENT, HOST ERR, MOUNT ERR, each with its error code.

## The screen

```
row 0       GAME LOBBY | # QA MODE #
row 1       the username                       path buffer 1
row 2       GAME  ONLINE | the game's name     path buffer 2
rows 3-16   >NAME....... count                 players, or cur/max
row 17      what went wrong
rows 18-20  the keys
```

A name too long for its row (seven columns beside a table's `1/4`) scrolls
on the selected row, back and forth, resting at each end, as CONFIG's browser
scrolls a long filename.

## The banks

| | | |
|---|---|---|
| 0 | `lblist` | input, the cursor and the scroll; menu results |
| 1 | `lbfetch` | every lobby request, a step a frame, the screen up meanwhile |
| 2 | `lbprep` | the username appkey, under "STARTING..", and the join |
| 3 | `edit` | the keyboard (CONFIG's) |
| 4 | `boot` | mount, the bar, the swap (CONFIG's) |
| 5 | `menu` | the SELECT menu (CONFIG's) |
| 6 | `lbpaint` | paint the whole list screen from the reply window |

**A whole page fits one 512-byte reply slice** (fourteen tables are 507
bytes) and nothing in the list bank sends a transaction, so the page stays in
the window: cursor moves, the scroll, the menu and a cancelled keyboard
redraw from it with no round trip.

**Every transaction zero-fills the window.** So the join copies the host, the
path and the server url into path buffers 3, 0 and 1 before its first
transaction. Path buffers are write-only, so the host is hashed on its way
in, and the host slots are compared by hash and length.

## Changes from CONFIG's engine

- `FNENDR` and `FNBGO` wait, bounded, for `FN_B_TEXTGEN` / `FN_B_BLITGEN`:
  the real cart has one row slot and one blit slot, and a second request
  before core0 serves the first loses it. MAME renders inline and cannot show
  this. The waits are skipped while a transaction is out.
- `CFGOTO` resets the stack. A bank switch from inside APPVBL otherwise
  leaves its return addresses behind, and enough of them walk the stack into
  the variables.
- The kernel is the first thing in every bank, at `$1003`, so its timing is
  the same everywhere. `lbpaint` never shows a frame, but its paint needs the
  kernel's `FNFCHK`.
- `FNBGO` calls `FNFCHK`, as `FNENDR` does: the boot bar's twelve cell blits
  outlast the blanking.
- Banks that send nothing assemble none of the transport (`FNLTX`, `FNLGO`).
- Lengths come from RAM (`LBNLEN`, `CFELEN`), not `FN_B_PATHLEN`, which lags
  a deferred SEED or COMMIT since fujinet-firmware #2541.
- The first request after a cold start is watched a frame at a time, and a
  reply that is not its own launches it again. A request from before the
  start can still be out: the Go 2600 desktop's Stella runs a booted client
  ahead to detect its frame layout, then rolls the console back but not the
  cart. Its reply lands on ours, and ours, launched while the cart was busy,
  was dropped.

## Tests

`emu/*.lua` drive MAME against a live fujinet-pc and lobby server, and read
the screen back from the text planes by glyph form, not decoded text: at 3x5
`S` and `5` are the same picture.

| | |
|---|---|
| `listtest` | STARTING.., games, tables, paging and wrap, LEFT, RESET; `LIST14=1` a 404 on page 1; `DOWN=1` an unreachable server |
| `menutest` | the menu, QA mode, NAME and CANCEL |
| `nametest` | first run: STARTING.., then the keyboard; the 2-character minimum, ACCEPT, CLEAR; the key file |
| `boottest` | `BOOT=1..5`: SD slot reused, slot 8 over TNFS, bad client url, missing file, table gone |
| `frames` | every picture on line 40, VSYNC steady through fetches and a join, with 20 ms round trips |
| `shots` | a snapshot of every screen |

They need a private rig, never the shared fujinet-pc on 9995 or production:
a copy of `fujinet-pc-rs232/build/dist` (cloud sections stripped from
`fnconfig.ini`), `go build` of `../server` with a fresh
`sqlite3 db/lobby.sqlite3 < lobby_schema.sql` on 8090 and another on 8091 for
QA, `tnfsd` on the copy's `SD/`, all in one `unshare -rn` with `lo` up. POST
rooms with `{"platform":"atari2600","url":"tnfs://sd/a2600/boot.bin"}` clients,
build with the test endpoints, then

    FUJINET_TCP=127.0.0.1:9995 SECS=120 ./run.sh listtest

`run.sh` runs `~/Workspace/mame-a2600/a2600` by default (`MAME_DIR`,
`MAME_EXE`); its cartridge device is grafted from `$FN2600/emu`.

## Notes for anyone changing this

- **A bank past `$17FF` is silently truncated** by `p2bin -r`. `build.sh`
  fails the build, and `tools/checkbanks.py` prints each bank's real
  headroom. `lblist` has the least.
- **Equates go before `ORG`, code inside it.** The other order assembles the
  transport at `$0000` and every `jsr` becomes `20 00 00`.
- **`IF` conditions must resolve in AS's first pass.**
- **Never read the write-only pages** (`$1D00`, `$1E00`), never an RMW or an
  indirect store on them. `tools/checkrom.py` scans every bank; each bank's
  `RCOLTB` is passed as data, since `$1E,$9C,$1E` reads as `ASL $1E9C,X`.
- **The sequence number comes from the cartridge** (ACKSEQ + 1), and
  **path buffers survive a console reset**: the cold start empties all four.
- **In a MAME harness, `set_value(1)` is a press**, console switches too.
