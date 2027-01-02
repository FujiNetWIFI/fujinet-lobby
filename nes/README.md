# FujiNet Game Lobby for the NES

A standalone NES client for the FujiNet Game Lobby, in the shape of
[`../coleco`](../coleco). It resolves the shared username, lists the lobby's
games for platform `nes`, then the chosen game's tables, and boots the chosen
table's game client through the FujiNet NES cartridge. Before booting, it hands
the game its server URL through `appkey[game_type]`. The flow and the
`/games` requests are those of `../clients/src/main.c`.

It is a 32K NROM image with 8K CHR-ROM and uses the cartridge's 8K of WRAM. It
is built with cc65 and `fujinet-lib`'s `nes` target.

## Look

- **From fujinet-config's `nes/` port (branch `nes-family-basic`):** the Family
  BASIC skin and the whole platform layer. That means the light-blue double
  frame, the 7x7 font, "?xx ERROR" with a BEEP, a click on every press, and
  the on-screen keyboard. `fujidisp`, `fujiin`, `fujiedit` and `sfx` are synced
  copies; fix them there.
- **From the Google Calendar NES client:** the layout. A header sits in the
  frame's top edge, rules fence the list off from a two-line panel that
  spells out the selected name, and the pad's buttons appear as buttons in a
  legend along the bottom edge.

```
 + FUJINET LOBBY ======= THOM +    + FUJINET LOBBY ======= THOM +
 |GAME                  ONLINE|    |5 Card Stud          PLAYERS|
 +----------------------------+    +----------------------------+
 |5 Card Stud                7|    | High Rollers            5/6|
 |Battleship                 1|    | Bot Table 1             2/8|
 |Fujitzee                   0|    |                            |
 |                            v    |                            |
 +----------------------------+    +----------------------------+
 |5 Card Stud                 |    |High Rollers                |
 |                            |    |                            |
 +----------------------------+    +----------------------------+
 |START--RELOAD  SELECT--QA   |    |START--RELOAD  SELECT--QA   |
 + (A)VIEW (B)NAME <>PAGE ====+    + (A)JOIN (B)BACK <>PAGE ====+
```

The two lines under the list give the selected name in full. An arrow in the
frame's right side means there are more entries above or below.

**Controls:**

| Button | Games | Tables |
|---|---|---|
| Up/Down | Move the selection; moving past either end changes page or wraps | The same |
| Left/Right | Page back / forward | The same |
| A | List the game's tables | Join the table |
| B | Edit your name | Back to the games |
| START | Reload the list | The same |
| SELECT | Switch between the normal and QA lobbies | The same |

A Family BASIC or Subor keyboard works too: arrows, RETURN, and typing in the
name editor.

## Build

```
make                      build/lobby.nes against lobby.fujinet.online
make LOBBY_URL='N:http://127.0.0.1:8094/games'   a local lobby server (QA_URL= likewise)
make install              copy into the pico bring-up tree (PICO_NES)
make run                  install, then MAME against a live fujinet-pc
make shot PRESS="12:Down 13:A" AT=20   headless capture: screen text + PNG
```

| Variable | Default | Use |
|---|---|---|
| `FNLIB` | `~/Workspace/fujinet-lib` | A checkout, v5.1.1 or later: the client uses headers the release zips leave out. |
| `PICO_NES` | `~/Workspace/fn-nes/pico/nes` | Optional. Supplies `checkrom.py`, `run.sh` and the MAME device. |

## Testing against a live FujiNet

`tools/nes-shot.sh` needs three things:

- a MAME tree with the FujiNet NES slot (`$PICO_NES/emu/apply.sh`);
- an RS232 fujinet-pc listening for BoIP on `127.0.0.1:9995`;
- a lobby server, either the real one or `../server` run locally with tables
  seeded for platform `nes`.

Only one MAME can hold the BoIP link at a time.

Joining a table overwrites host slot 8 and the device slot 0 path on that
fujinet-pc, and writes `SD/FujiNet/000101<game_type>.key`.

A fujinet-pc older than fujinet-firmware `da3973c10` does not treat `.nes` as
cartridge ROM media. It mounts the image as a disk, and LOADING stays at 0%.
On such a build, test with the image renamed to `.bin`.

## Deployment

5 Card Stud's "back to lobby" boots `ec.tnfs.io:/nes/lobby.nes`, so that is
where `build/lobby.nes` goes.
