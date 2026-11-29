-- menutest.lua -- SELECT's menu: refresh, QA mode, name, and back.
--
-- C reaches these with R, Q, C and ESC; this console has SELECT, and a menu
-- that names each one. QA mode is the other server (the rig's :8091, with
-- one game), a page three rows shorter and two notes under it.

local L = dofile((os.getenv("A2600_EMU") or ".") .. "/lobby.lua")
local MN = 12                   -- the first item row; "ACTIONS" is above it

local function menu(items)
    L.press("sel")
    L.frames(4)
    local ok = L.row_is(MN - 1, "ACTIONS")
    for i, s in ipairs(items) do
        ok = ok and L.row_is(MN + i - 1, (i == 1 and ">" or " ") .. s)
    end
    ok = ok and L.row_is(MN + #items, "")
    return L.check(ok, "SELECT opens the menu: " .. table.concat(items, ", "))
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
    L.check(L.listed() and L.row_is(MN - 1, "") and L.row_is(MN, "")
            and L.row_is(3, ">FUJIBLAS 16"),
            "SELECT again closes it, and the list is repainted from the window")

    pick(0)
    L.wait_list("the refreshed games")
    L.expect(3, ">FUJIBLAS 16")

    pick(1)
    L.wait_list("the QA games")
    L.check(L.qa(), "QA MODE is on")
    L.expect(0, "# QA MODE #")
    L.expect(3, ">QA BLASTE 1")
    L.expect(15, "FOR TESTING")
    L.expect(16, "NEW GAMES")

    L.press("fire")
    L.wait_list("the QA game's tables")
    L.expect(2, "QA BLASTER")
    L.expect(3, ">QA ONE  1/2")

    menu({"REFRESH", "QA MODE", "NAME", "BACK"})
    L.press("down", 3)
    L.press("fire")
    L.wait_list("BACK to the QA games")
    L.check(not L.in_game() and L.qa(), "BACK closes the game and stays in QA")

    pick(1)
    L.wait_list("the games, QA off")
    L.check(not L.qa(), "QA MODE again turns it off")
    L.expect(0, "GAME LOBBY")
    L.expect(3, ">FUJIBLAS 16")
    L.expect(15, "")

    -- NAME: the keyboard, seeded with the name; CANCEL leaves it as it was
    -- and the list comes back from the window with no fetch.
    pick(2)
    L.wait(function() return L.ram(L.FNBBNK) == 3 end, 300, "the keyboard")
    L.frames(10)
    L.expect(0, "YOUR NAME")
    L.expect(1, "THOMC")
    pick(1)                     -- the keyboard's menu: CANCEL
    L.wait_list("the games after CANCEL")
    L.expect(1, "THOMC")
    L.expect(3, ">FUJIBLAS 16")
end)
