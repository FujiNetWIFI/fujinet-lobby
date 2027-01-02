# FujiNet Game Lobby for the ColecoVision

A standalone client for the FujiNet Game Lobby: a 32K Z80 assembly program that
fujinet-config's ColecoVision CONFIG boots from `ec.tnfs.io:/coleco/lobby.rom`. It lists the
lobby's games for platform `coleco`, then the chosen game's tables, and boots the chosen
table's game client through the FujiNet cartridge. The flow and the `/games` requests are
those of `../clients/src/main.c` and `../nes`.

The look is CONFIG's: windows with rounded frames, a blinking pointer, a COMMAND menu, a
progress window, long names that scroll, and the same sounds.

```
+- FUJINET LOBBY ------ THOMC -+    +- 5 Card Stud -------- THOMC -+
|5 Card Stud                  7|    |High Rollers               5/6|
|                              |    |                              |
>Battleship                   1|    >Bot Table 1                2/8|
|                              |    |                              |
|Fujitzee                     0v    |                              |
+------------------------------+    +------------------------------+
+------------------------------+    +------------------------------+
|SELECT A GAME.                |    |SELECT A TABLE.               |
|L OPEN  R NAME  <> PAGE  *MENU|    |L JOIN  R BACK  <> PAGE  *MENU|
+------------------------------+    +------------------------------+
```

The numbers are the players online, and for a table its seats too. An arrow in the right edge
means there are more entries above or below.

## Controls

| | Games | Tables |
|---|---|---|
| stick up, down | move the pointer, crossing pages | the same |
| stick left, right | page back, forward | the same |
| left button | list the game's tables | join the table |
| right button | edit your name | back to the games |
| `*` | menu: reload, change name, QA or main lobby | the same |
| `1`-`8` | open that row | join that row |
| `9` | edit your name | the same |
| `0` | switch between the main and QA lobbies | the same |
| `#` | reload | the same |

On the keyboard the right button rubs out, `*` or `#` ends, and ESC cancels.

## Layout

CONFIG's `coleco/` in fujinet-config is the home of these; fix them there and copy them here:

| file | changed here |
|---|---|
| `vdp.inc` `sound.inc` `sfx.inc` `splash.inc` `logo.inc` `mailbox.inc` `tools/checkrom.py` | nothing |
| `disp.inc` `font.txt` `tools/mkfont.py` | the two arrow tiles, `u8_str` |
| `input.inc` | a longer settle after each strobe, and it rests on the stick |
| `edit.inc` | a comment |
| `boot.inc` | no booting from the file browser |
| `fujicmd.inc` | only what the lobby uses, and the appkeys |
| `emu/drive.lua` | the arrows |

These are the lobby's own:

| file | purpose |
|---|---|
| `lobby.asm` | header, start, the RAM map, shared helpers, the COMMAND menu |
| `list.inc` | the games and the tables: paging, the name scroll, the event loop |
| `net.inc` | requests to the lobby over the network device |
| `name.inc` | the player's name, appkey 1/1/0 |
| `join.inc` | the table's urls, the host slot, the game's appkey |
| `strings.inc` | every word on screen |

The console has 1K of RAM. A page of eight entries and the joined table's two urls are all
that is copied out of the cartridge's reply window. The assembler fails if the RAM map grows
into the stack.

## Build

    make            # build/lobby.rom: 32768 bytes, claim stamped, checked

Needs zmac 1.3 (`ZMAC=`, else `zmac` on PATH, else `~/Workspace/zmac-1.3/zmac`), python3 and
xxd. defoogi 1.4.9 has them all.

For another lobby server:

    make LOBBY_URL='N:http://127.0.0.1:8096/games' QA_URL='N:http://127.0.0.1:8098/games'

`BARTEST=1` makes a join run the progress bar without a mount. Never ship a test build.

## Test in MAME

Needs a MAME with the cartridge device applied (fujinet-firmware's
`pico/coleco/emu/apply.sh`) and a fujinet-pc listening for BoIP.

    make run FUJINET_TCP=127.0.0.1:9995
    make drive FUJINET_TCP=... STEPS='t:PRESS FIRE;k:fire;t:SELECT A GAME.;d;q'

`emu/drive.lua` lists the step language. Run `../server` with tables for platform `coleco`; a
client url of `tnfs://SD/game.rom` boots from the fujinet-pc's own SD folder.

## Notes

- Joining overwrites host slot 8 and device slot 1 on the FujiNet, and writes the table's
  server to appkey 1/1/*game type*, where the game looks for it.
- After a game boots, only a power cycle brings CONFIG back.
- No chat QR code yet.
