-- frames.lua -- every picture starts on line 40 of a 262-line frame, on every
-- screen, and VSYNC keeps its rhythm while the lobby talks to the FujiNet.
--
-- The failure this exists for is silent: work that outlasts the vertical
-- blank delays the picture, or stops VSYNC, and the TV shows a jump or a
-- roll. MAME's own screen does not. So the program's VSYNC and VBLANK writes
-- are timed. Work may leave a frame blank, but a blank frame must still be
-- within BLANKSLACK lines of 262.
--
-- MAME's cart answers inside the store that launches a transaction, so a
-- wait would never wait. A real cart, or the desktop, takes a round trip:
-- ACKSEQ is held back for LAG seconds after each launch.
--
-- It ends by joining a table on page 1, which boots the rig's boot.bin.
-- Judging stops when the swap stub runs from RAM: the next frame is the game's.

local L = dofile((os.getenv("A2600_EMU") or ".") .. "/lobby.lua")

local LINES, PICTURE, BLANKSLACK = 262, 40, 6
local LINE = 76 / 1193182               -- seconds per scanline, NTSC
local LAG = 0.02                        -- seconds per round trip
local FNRSEL, FR_SEQ, FNCMT, FNACKS = 0x1D00, 0x10, 0x1DFF, 0x1F00

local sp = L.sp()
local cpu = manager.machine.devices[":maincpu"]
local function now() return manager.machine.time:as_double() end
local last, pic, swapped = nil, false, false
local n, nblank, bad = 0, 0, 0

local function judge(what)
    bad = bad + 1
    if bad <= 10 then
        print(string.format("BAD FRAME: %s in bank %d, state %d", what,
                            L.bank(), sp:readv_u8(L.CFSUB)))
    end
end

_G._frames = sp:install_write_tap(0x00, 0x00, "vsync", function(_, data)
    if (data & 0x02) == 0 or swapped then return end   -- VSYNC going on only
    if cpu.state["PC"].value < 0x1000 then swapped = true return end
    local t = now()
    if last then
        local lines = math.floor((t - last) / LINE + 0.5)
        n = n + 1
        if pic then
            if lines ~= LINES then judge(string.format("%d lines with a picture", lines)) end
        else
            nblank = nblank + 1
            if math.abs(lines - LINES) > BLANKSLACK then
                judge(string.format("%d lines, blank", lines))
            end
        end
    end
    last, pic = t, false
end)

_G._framesvb = sp:install_write_tap(0x01, 0x01, "vblank", function(_, data)
    if (data & 0x02) ~= 0 or not last or swapped then return end
    pic = true
    local line = math.floor((now() - last) / LINE + 0.5)
    if line ~= PICTURE then judge(string.format("a picture starting on line %d", line)) end
end)

-- The launch is FR_SEQ armed, then the commit carrying the sequence. Until
-- LAG has passed, FNACKS reads as the sequence before it.
local armed, held, until_t = false, nil, 0
_G._framesarm = sp:install_write_tap(FNRSEL, FNCMT, "launch", function(off, data)
    if off == FNCMT then
        if armed then held, until_t = (data - 1) & 0xFF, now() + LAG end
        armed = false
    else
        armed = off == FNRSEL + FR_SEQ
    end
end)
_G._framesack = sp:install_read_tap(FNACKS, FNACKS, "ackseq", function(_, data)
    if held and now() < until_t then return held end
    held = nil
end)

L.run(function()
    L.wait_list("the games")
    L.press("down")
    L.press("fire")             -- M.U.L.E.'s tables
    L.wait_list("M.U.L.E.'s tables")
    L.frames(200)               -- its cut name scrolling
    L.press("left")
    L.wait_list("the games, on M.U.L.E.")
    L.press("up")
    L.press("left")             -- POWER=CONFIG, drawn in APPVBL
    L.press("sel")              -- the menu
    L.frames(30)
    L.press("down", 2)
    L.press("up", 2)
    L.press("sel")
    L.wait_list("the games again")
    L.press("fire")             -- a fetch, watched a frame at a time
    L.wait_list("the tables")
    L.press("down", 9)          -- page 1
    L.wait_list("page 1")
    L.frames(30)
    L.press("sel")              -- the keyboard, by way of the menu
    L.frames(4)
    L.press("down", 2)
    L.press("fire")
    L.wait(function() return L.bank() == 3 end, 300, "the keyboard")
    L.frames(30)
    L.press("right", 3)
    L.press("down", 2)
    L.press("sel")
    L.frames(30)
    L.press("down")
    L.press("fire")             -- CANCEL
    L.wait_list("the list after CANCEL")
    L.frames(30)
    L.press("fire")             -- join: the prep bank, then the boot bank
    L.wait(function() return swapped end, 1500, "the game to boot")

    print(string.format("FRAMES %d, %d blank", n, nblank))
    L.check(n > 300 and bad == 0,
            string.format("%d frames, %d with a late picture, a short frame or a blank one "
                          .. "more than %d lines from 262", n, bad, BLANKSLACK))
end)
