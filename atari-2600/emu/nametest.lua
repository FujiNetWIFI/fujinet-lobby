-- nametest.lua -- the username: first run, the keyboard, the appkey.
--
-- The rig starts with NO username key (SD/FujiNet/00010100.key removed), so
-- the keyboard comes up before any list, as C's register_user() prompts. A
-- one-character name is refused, as C's get_username() refuses it; "VCS" is
-- accepted, welcomed, and shown over the list. Then NAME from the menu,
-- CLEAR, "AB", ACCEPT. The rig checks the key file afterwards: it must say AB.

local L = dofile((os.getenv("A2600_EMU") or ".") .. "/lobby.lua")
local EDCOL, EDROW = 0x8F, 0x90

local function on_keyboard() return L.bank() == 3 end

-- The grid is ASCII 32-127 at 32 a row: the cursor IS the character.
local function type_ch(ch)
    local n = string.byte(ch) - 32
    local row, col = n // 32, n % 32
    while L.ram(EDROW) < row do L.press("down") end
    while L.ram(EDROW) > row do L.press("up") end
    while L.ram(EDCOL) < col do L.press("right") end
    while L.ram(EDCOL) > col do L.press("left") end
    L.press("fire")
end

local function type_str(s) for i = 1, #s do type_ch(s:sub(i, i)) end end

-- The keyboard's menu: ACCEPT, CANCEL, CLEAR.
local function kmenu(n)
    L.press("sel")
    L.frames(4)
    L.press("down", n)
    L.press("fire")
    L.frames(10)
end

L.run(function()
    L.check(L.wait(L.starting, 600, "the start screen"),
            "STARTING.. is up while the name is looked for")
    L.wait(on_keyboard, 600, "the keyboard on a first run")
    L.frames(10)
    L.expect(0, "YOUR NAME")
    L.expect(1, "")
    L.expect(4, " !\"#$%&'()*+,-./0123456789:;<=>?")
    L.expect(6, "@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_")

    type_str("V")
    L.expect(1, "V")
    kmenu(0)
    L.check(on_keyboard() and L.row_is(1, "V"),
            "ACCEPT refuses a one-character name and stays on the keyboard")
    kmenu(1)
    L.check(on_keyboard(), "CANCEL on a first run comes back to the keyboard")
    L.wait(function() return on_keyboard() and L.row_is(0, "YOUR NAME") end,
           120, "the keyboard again")
    L.frames(10)
    L.expect(1, "V")

    type_str("CS")
    L.expect(1, "VCS")
    kmenu(0)
    L.wait(function() return L.row_is(L.LHELLO, "WELCOME,") end, 300, "the welcome")
    L.expect(L.LHELLO + 1, "VCS")
    L.wait_list("the games, after the welcome")
    L.expect(1, "VCS")

    -- NAME: seeded with VCS; CLEAR, AB, ACCEPT.
    L.press("sel")
    L.frames(4)
    L.press("down", 2)
    L.press("fire")
    L.wait(on_keyboard, 300, "the keyboard from the menu")
    L.frames(10)
    L.expect(1, "VCS")
    kmenu(2)
    L.expect(1, "")
    type_str("AB")
    kmenu(0)
    L.wait_list("the games, renamed")
    L.expect(1, "AB")
    L.check(L.ram(L.LBNLEN) == 2, "the name's length is 2")
end)
