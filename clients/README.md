# lobby

The FujiNet Game Lobby/Game board client.

The goal of the Lobby is to make it easy to find and play online games that span multiple platforms.

The FujiNet Game Lobby Client displays a real time list of online game servers.

##  Use
On startup, enter your name (on first run), then pick from a list of available online servers. The Lobby will download and mount and boot the correct client for that server, after storing the server details in an **AppKey**. 

The client will read the **AppKey**, connect to the server, and start the game.

## Lobby Server
Details about implementing a game server or client and working with the Lobby Server can be viewed at https://github.com/FujiNetWIFI/servers/tree/main/lobby.

On line docs are available at: http://lobby.fujinet.online/docs



## ZX Spectrum

`make zxspectrum` builds `r2r/zxspectrum/lobby.rom`, a 16K Interface 2 cartridge for the FujiNet
card, which lives at `apps.irata.online:/zx-spectrum/lobby.rom`. The card boots it from slot 1; it
unpacks the lobby to 8000h and runs it there, so it needs a 48K or bigger Spectrum. The lobby asks
the server for platform `spectrum`.

ENTER picks, BREAK goes back (from the games list, to CONFIG). CAPS SHIFT with 5-8, the same keys
without CAPS SHIFT, or a Kempston stick move. R refreshes, Q switches to the QA lobby, C changes
your name.

The card boots cartridges only, for now. A game whose ZX client is a tape or a snapshot is
refused with a message.

The cartridge unpacks the lobby with Einar Saukas' ZX0 decoder (z88dk's
`dzx0_standard.asm`, BSD 3-Clause, Copyright (c) 2021, Einar Saukas; the notice is in
`src/zxspectrum/cart/dzx0_standard.asm`).
