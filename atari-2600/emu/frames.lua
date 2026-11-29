-- frames.lua -- every frame is 262 lines, on every screen.
--
-- The failure this exists for is silent: a kernel or an APPVBL that runs long
-- does not glitch, it quietly adds a scanline, and the picture rolls on any
-- TV that cares. MAME's own screen does not show it. So the program's VSYNC
-- is tapped and the gap between two of them measured.
--
-- A frame in which the bank changed is excused: a bank switch is a blanked
-- screen change -- the list drawn, the fetch begun -- and draws with the
-- display off by design. Every steady frame is judged: the list idle and
-- moving, a long name scrolling, the menu, the keyboard, a fetch in progress.

local L = dofile((os.getenv("A2600_EMU") or ".") .. "/lobby.lua")

local LINE = (1 / 59.92) / 262
local hist, n, bad = {}, 0, 0
local last, lastbank, prevbank

local sp = L.sp()
_G._frames = sp:install_write_tap(0x00, 0x00, "vsync", function(off, data, mask)
    if (data & 0x02) == 0 then return end           -- VSYNC going on only
    local t = manager.machine.time:as_double()
    local bank = sp:readv_u8(L.FNBBNK)
    if last then
        local lines = math.floor((t - last) / LINE + 0.5)
        n = n + 1
        hist[lines] = (hist[lines] or 0) + 1
        local excused = n < 30 or bank ~= lastbank or lastbank ~= prevbank
        if lines ~= 262 and not excused then
            bad = bad + 1
            if bad <= 10 then
                print(string.format("BAD FRAME: %d lines in bank %d, state %d",
                                    lines, bank, sp:readv_u8(L.CFSUB)))
            end
        end
    end
    last, prevbank, lastbank = t, lastbank, bank
end)

L.run(function()
    L.wait_list("the games")
    L.frames(200)               -- FujiBlast's cut name scrolling
    L.press("down")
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
    L.press("down", 14)         -- page 1
    L.wait_list("page 1")
    L.frames(30)
    L.press("sel")              -- the keyboard, by way of the menu
    L.frames(4)
    L.press("down", 2)
    L.press("fire")
    L.wait(function() return L.ram(L.FNBBNK) == 3 end, 300, "the keyboard")
    L.frames(30)
    L.press("right", 3)
    L.press("down", 2)
    L.press("sel")
    L.frames(30)
    L.press("down")
    L.press("fire")             -- CANCEL
    L.wait_list("the list after CANCEL")
    L.frames(30)

    local keys, out = {}, {}
    for k in pairs(hist) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do out[#out + 1] = k .. ":" .. hist[k] end
    print("LINES " .. table.concat(out, " "))
    L.check(n > 300 and bad == 0,
            string.format("%d frames, %d not 262 lines outside a bank switch",
                          n, bad))
end)
