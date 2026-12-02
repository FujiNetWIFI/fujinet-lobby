-- lobby.lua -- what every lobby harness shares.
--
-- A harness is one straight-line Lua function run as a coroutine, a step a
-- frame: M.frames(n) and M.press(key) yield, M.wait(fn) yields until fn() is
-- true. M.run(body) installs it and exits MAME when it returns, printing
-- RESULT: PASS or RESULT: FAIL (n).
--
-- The screen is read back out of the RENDERED TEXT PLANES, and rows are
-- compared by GLYPH FORM, not decoded text: at 3x5, 'S' and '5' are the same
-- picture, so decoding is the lossy direction.

package.path = (os.getenv("A2600_EMU") or ".") .. "/?.lua;" .. package.path
local font = require("vcsfont")

local M = {}
local T_BASE, T_PLANE_LEN, T_CELL_H, T_COLS = 0x1800, 0x80, 6, 12

M.fails = 0

-- lbdefs.inc's zero page and screen.
M.CFSEL, M.CFCNT, M.CFPAGE, M.LBGT = 0xAA, 0xAB, 0xAD, 0xAE
M.CFSUB, M.CFFLAG, M.CFFULL, M.LBNLEN = 0xB5, 0xB9, 0xB2, 0xA5
M.FNBBNK, M.FNCLAIM = 0x1F0E, 0x1F10
M.LBF_QA, M.LBF_GAME = 0x01, 0x02
M.LROW0, M.LSTAT, M.LHINT = 3, 17, 18
M.BANKLST, M.BANKPRP, M.LE_SHOW = 0, 2, 3

local sp
function M.sp()
    sp = sp or manager.machine.devices[":maincpu"].spaces["program"]
    return sp
end

function M.ram(a) return M.sp():readv_u8(a) end

function M.keys(row)
    local out = {}
    for col = 0, T_COLS - 1 do
        local plane, left, key = col // 2, (col % 2) == 0, 0
        for line = 0, 4 do
            local b = M.ram(T_BASE + plane * T_PLANE_LEN + row * T_CELL_H + line)
            local ink = left and ((b >> 5) & 7) or ((b >> 1) & 7)
            key = (key << 3) | ink
        end
        out[col] = key
    end
    return out
end

-- The row decoded, for messages only: never compare with this.
function M.row(row)
    local keys, s = M.keys(row), ""
    for col = 0, T_COLS - 1 do s = s .. (font.glyph[keys[col]] or "?") end
    return (s:gsub("%s+$", ""))
end

-- Row `row` is exactly `want`, by glyph form, blank to the end.
function M.row_is(row, want)
    local keys = M.keys(row)
    for i = 1, T_COLS do
        local ch = want:sub(i, i)
        if ch == "" then ch = " " end
        local k = font.key[ch:upper()] or font.key[ch] or font.key["?"]
        if keys[i - 1] ~= k then return false end
    end
    return true
end

function M.screen()
    for r = 0, 20 do
        local s = M.row(r)
        if s ~= "" then print(string.format("  row %2d %q", r, s)) end
    end
end

function M.fail(what)
    print("FAIL: " .. what .. "; the screen reads:")
    M.screen()
    M.fails = M.fails + 1
end

function M.check(ok, what)
    if ok then print("PASS: " .. what) else M.fail(what) end
    return ok
end

-- Row `row` reads `want`, as a check.
function M.expect(row, want)
    return M.check(M.row_is(row, want),
                   string.format("row %d reads %q", row, want))
end

-- ---- time and input ------------------------------------------------------
function M.frames(n) for _ = 1, n do coroutine.yield() end end

function M.wait(fn, limit, what)
    for _ = 1, limit or 1800 do
        if fn() then return true end
        coroutine.yield()
    end
    M.fail("timed out waiting for " .. (what or "a condition"))
    return false
end

local KEYS = {
    up = {":joyport1:joy:JOY", "P1 Up"},
    down = {":joyport1:joy:JOY", "P1 Down"},
    left = {":joyport1:joy:JOY", "P1 Left"},
    right = {":joyport1:joy:JOY", "P1 Right"},
    fire = {":joyport1:joy:JOY", "P1 Button 1"},
    sel = {":SWB", "Select Game"},
    rst = {":SWB", "Reset Game"},
}

-- set_value(1) is a PRESS, console switches included: MAME applies SWCHB's
-- active-low inversion itself.
function M.hold(k, on)
    local p = KEYS[k]
    manager.machine.ioport.ports[p[1]].fields[p[2]]:set_value(on and 1 or 0)
end

-- The client edge-detects, so every press is released again.
function M.press(k, n)
    for _ = 1, n or 1 do
        M.hold(k, true)
        M.frames(4)
        M.hold(k, false)
        M.frames(6)
    end
end

-- ---- the lobby's own state -------------------------------------------------
-- The start-up screen: the prep bank reading the name, with the picture up.
function M.starting()
    return M.ram(M.FNBBNK) == M.BANKPRP and M.row_is(0, "GAME LOBBY")
       and M.row_is(9, "STARTING..")
end

-- The list is up and taking input: the list bank, showing a page.
function M.listed()
    return M.ram(M.FNBBNK) == M.BANKLST and M.ram(M.CFSUB) == M.LE_SHOW
end

function M.wait_list(what)
    local ok = M.wait(M.listed, 1800, what or "the list")
    M.frames(8)
    return ok
end

function M.sel() return M.ram(M.CFSEL) end
function M.cnt() return M.ram(M.CFCNT) end
function M.page() return M.ram(M.CFPAGE) end
function M.in_game() return (M.ram(M.CFFLAG) & M.LBF_GAME) ~= 0 end
function M.qa() return (M.ram(M.CFFLAG) & M.LBF_QA) ~= 0 end

-- The '>' gutter is on list row `i` and no other.
function M.gutter_at(i)
    local gt, sp_ = font.key[">"], font.key[" "]
    for r = 0, 13 do
        local k = M.keys(M.LROW0 + r)[0]
        if r == i and k ~= gt then return false end
        if r ~= i and k == gt then return false end
    end
    return true
end

-- The cartridge's "FUJI" claim: gone once something else is running.
function M.claimed()
    return M.ram(M.FNCLAIM) == 0x46 and M.ram(M.FNCLAIM + 1) == 0x55
       and M.ram(M.FNCLAIM + 2) == 0x4A and M.ram(M.FNCLAIM + 3) == 0x49
end

-- ---- running -----------------------------------------------------------
function M.run(body)
    local co = coroutine.create(body)
    _G._lobbyh = emu.add_machine_frame_notifier(function()
        if coroutine.status(co) == "dead" then return end
        local ok, err = coroutine.resume(co)
        if not ok then
            print("ERROR: " .. tostring(err))
            M.fails = M.fails + 1
        end
        if coroutine.status(co) == "dead" then
            print(M.fails == 0 and "RESULT: PASS"
                  or string.format("RESULT: FAIL (%d)", M.fails))
            manager.machine:exit()
        end
    end)
end

return M
