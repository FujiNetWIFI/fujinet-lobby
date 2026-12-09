-- menutest.lua -- SELECT's menu: refresh, QA mode, name, and back.
--
-- C reaches these with R, Q, C and ESC; this console has SELECT, and a menu
-- that names each one. QA mode is the other server (the rig's :8091, with
-- one game), a page two rows shorter and a note under it.

local L = dofile((os.getenv("A2600_EMU") or ".") .. "/lobby.lua")
local lrow = L.lrow
local MNROW = 6                    -- the first item row; "ACTIONS" is above it

local function menu(items)
    L.press("sel")
    L.frames(4)
    local shown = L.row_is(MNROW - 1, "ACTIONS")
    for idx, item in ipairs(items) do
        shown = shown and L.row_is(MNROW + idx - 1, (idx == 1 and ">" or " ") .. item)
    end
    shown = shown and L.row_is(MNROW + #items, "") and L.bar() == MNROW
    return L.check(shown, "SELECT opens the menu: " .. table.concat(items, ", "))
end

-- Open the menu, step to item n (0-based) and pick it.
local function pick(n)
    L.press("sel")
    L.frames(4)
    L.press("down", n)
    L.press("fire")
end

L.run(function()
    L.wait_list("the games")

    menu({"REFRESH", "QA MODE", "NAME"})
    L.press("sel")
    L.frames(6)
    L.check(L.listed() and L.row_is(MNROW - 1, "") and L.row_is(MNROW, "")
            and L.row_is(3, lrow(">FUJIBLAST", "16")) and L.bar() == 3,
            "SELECT again closes it, and the list is repainted from the window")

    pick(0)
    L.wait_list("the refreshed games")
    L.expect(3, lrow(">FUJIBLAST", "16"))

    pick(1)
    L.wait_list("the QA games")
    L.check(L.qa(), "QA MODE is on")
    L.expect(0, "# QA MODE #")
    L.expect(3, lrow(">QA BLASTER", "1"))
    L.expect(L.LQNOTE, "QA MODE IS FOR TESTING NEW GAMES")

    L.press("fire")
    L.wait_list("the QA game's tables")
    L.expect(2, "QA BLASTER")
    L.expect(3, lrow(">QA ONE", "1/2"))

    menu({"REFRESH", "QA MODE", "NAME", "BACK"})
    L.press("down", 3)
    L.press("fire")
    L.wait_list("BACK to the QA games")
    L.check(not L.in_game() and L.qa(), "BACK closes the game and stays in QA")

    pick(1)
    L.wait_list("the games, QA off")
    L.check(not L.qa(), "QA MODE again turns it off")
    L.expect(0, "GAME LOBBY")
    L.expect(3, lrow(">FUJIBLAST", "16"))
    L.expect(L.LQNOTE, "")

    -- NAME: the keyboard, seeded with the name; CANCEL leaves it as it was
    -- and the list comes back from the window with no fetch.
    pick(2)
    L.wait(function() return L.bank() == 3 end, 300, "the keyboard")
    L.frames(10)
    L.expect(0, "YOUR NAME")
    L.expect(1, "THOMC")
    pick(1)                     -- the keyboard's menu: CANCEL
    L.wait_list("the games after CANCEL")
    L.expect(1, "THOMC")
    L.expect(3, lrow(">FUJIBLAST", "16"))
end)
