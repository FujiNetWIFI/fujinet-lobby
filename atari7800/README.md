# FujiNet Game Lobby for the Atari 7800

A standalone 7800 client for the FujiNet Game Lobby: [`../nes`](../nes)'s
screens and flow on the 7800. It resolves the shared username, lists the
lobby's games for platform `atari7800`, then the chosen game's tables, and
boots the chosen table's game client through the FujiNet 7800 cartridge.
Before booting, it hands the game its server URL through `appkey[game_type]`.

It is a 32K image that uses the cartridge's 16K of RAM at `$4000`. It replaces
the `atari7800` build that was in `../clients`.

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
 |PAUSE--RELOAD  SELECT--QA   |    |PAUSE--RELOAD  SELECT--QA   |
 + (1)VIEW (2)NAME <>PAGE ====+    + (1)JOIN (2)BACK <>PAGE ====+
```

The two lines under the list give the selected name in full. An arrow in the
frame's right side means there are more entries above or below.

## Controls

| Control | Games | Tables |
|---|---|---|
| Up/Down | Move the selection; moving past either end changes page or wraps | The same |
| Left/Right | Page back / forward | The same |
| Button 1 | List the game's tables | Join the table |
| Button 2 | Edit your name | Back to the games |
| RESET | Exit to CONFIG | Back to the games |
| PAUSE | Reload the list | The same |
| SELECT | Switch between the normal and QA lobbies | The same |

A 2600 joystick's button is button 1. It has no button 2, so it can set the
name only on the first run, when the lobby asks for it.

## Where the code comes from

- `lobby.c`, `st_*.c`, `netraw.c` and `fujiraw.c` are `../nes`'s, retargeted.
- `maria`, `fujidisp`, `fujiin`, `fujiedit`, `sfx`, `font.txt` and
  `tools/mktiles.py` are fujinet-config `atari7800/`'s. Fix them there first.
  The lobby adds `in_was_reset()` and its own tiles.

Rules for 7800 FujiNet programs, such as never storing to `$00-$1F`, are in
fujinet-config's `atari7800/README.md`. The build checks them.

## Build

```
make                      build/lobby.a78 and build/lobby.bin
make LOBBY_URL='N:http://127.0.0.1:8094/games'   a local lobby server (QA_URL= likewise)
make run                  MAME against a live fujinet-pc
```

It needs cc65 2.19 and Python 3. The FujiNet library's `atari7800` target is
not in a release yet, so the Makefile clones a pinned commit of it into
`_cache/`. Set `FNLIB` to use a checkout instead.

Joining a table overwrites host slot 8 and the device slot 0 path on the
FujiNet, and writes `SD/FujiNet/000101<game_type>.key`.

## Deployment

CONFIG's PLAY GAME LOBBY boots `ec.tnfs.io:/atari7800/lobby.a78`, so that is
where `build/lobby.a78` goes.
