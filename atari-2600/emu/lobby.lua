-- lobby.lua -- what every lobby harness shares.
--
-- A harness is one straight-line Lua function run as a coroutine, a step a
-- frame: M.frames(n) and M.press(key) yield, M.wait(fn) yields until fn() is
-- true. M.run(body) installs it and exits MAME when it returns, printing
-- RESULT: PASS or RESULT: FAIL (n).
--
-- The screen is read back from the text the cartridge holds for the 36-column
-- kernel (k36.lua): its glyphs are code operands, with no planes to decode.

package.path = (os.getenv("A2600_EMU") or ".") .. "/?.lua;" .. package.path
local k36 = require("k36")

local M = {}
local T_COLS, T_ROWS = k36.COLS, k36.ROWS

M.fails = 0

-- lbdefs.inc's zero page and screen.
M.CFSEL, M.CFCNT, M.CFPAGE, M.LBGT = 0xAA, 0xAB, 0xAD, 0xAE
M.CFSUB, M.CFFLAG, M.CFFULL, M.LBNLEN = 0xB5, 0xB9, 0xB2, 0xA5
M.FNBBNK, M.FNCLAIM = 0x1F0E, 0x1F10
M.LBF_QA, M.LBF_GAME = 0x01, 0x02
M.LROW0, M.LROWS, M.LSTAT, M.LHINT, M.LHELLO = 3, 9, 12, 13, 6
M.LQNOTE = 11
M.BANKLST, M.BANKPRP, M.LE_SHOW = 0, 2, 3

local sp
function M.sp()
    sp = sp or manager.machine.devices[":maincpu"].spaces["program"]
    return sp
end

function M.ram(a) return M.sp():readv_u8(a) end

-- The console's own bank. NOT the cart's FN_B_BANK readback: while the
-- 36-column kernel draws, that names the kernel's bank ($10 up), so a harness
-- that samples it mid-picture never sees the screen's bank. The bank select is
-- a store to FNRSEL+FH_BANK+bank; the kernel's way back, FN_K36_RET ($0F),
-- returns to the bank it left.
local FHBANK, K36RET = 0x1D80, 0x0F
local bank
function M.bank()
    if not bank then
        bank = M.ram(M.FNBBNK)
        _G._lobbybank = M.sp():install_write_tap(FHBANK, FHBANK + 0x1F, "bank",
            function(off) if off - FHBANK < K36RET then bank = off - FHBANK end end)
    end
    return bank
end

-- The row, upper-cased, without its trailing blanks.
function M.row(row) return (k36.row(row):gsub("%s+$", "")) end

-- Row `row` is exactly `want`, blank to the end.
function M.row_is(row, want)
    return k36.row(row) == (want .. string.rep(" ", T_COLS - #want)):upper()
end

-- `left`, then `right` flushed against the right edge: a list row.
function M.lrow(left, right)
    return left .. string.rep(" ", T_COLS - #left - #right) .. right
end

function M.screen()
    for row = 0, T_ROWS - 1 do
        local text = M.row(row)
        if text ~= "" then print(string.format("  row %2d %q", row, text)) end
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
    return M.bank() == M.BANKPRP and M.row_is(0, "GAME LOBBY")
       and M.row_is(M.LHELLO, "STARTING..")
end

-- The list is up and taking input: the list bank, showing a page.
function M.listed()
    return M.bank() == M.BANKLST and M.ram(M.CFSUB) == M.LE_SHOW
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
    for row = 0, M.LROWS - 1 do
        local marked = k36.row(M.LROW0 + row):sub(1, 1) == ">"
        if (row == i) ~= marked then return false end
    end
    return true
end

-- The row the cartridge draws the selection bar behind, or 0xFF.
function M.bar() return k36.bar() end

-- The cartridge's "FUJI" claim: gone once something else is running.
function M.claimed()
    return M.ram(M.FNCLAIM) == 0x46 and M.ram(M.FNCLAIM + 1) == 0x55
       and M.ram(M.FNCLAIM + 2) == 0x4A and M.ram(M.FNCLAIM + 3) == 0x49
end

-- ---- running -----------------------------------------------------------
function M.run(body)
    M.bank()                    -- the bank tap, from the first frame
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
