-- listtest.lua -- the games list, a game's tables, and C's paging rules.
--
-- Rooms (the rig's populate.sh): FujiBlast (16) with tables T01-T16, one
-- player each, and M.U.L.E. (17) with HUMANS ONLY (1/4) and Planet IRATA
-- (0/4). A page is fourteen rows, so FujiBlast's tables are two pages.
--
-- With LIST14=1 the rig posts exactly fourteen games instead (populate14.sh):
-- a full page, so DOWN past the end asks for page 1, the server 404s it, and
-- C's refresh_list() goes back to page 0.

local L = dofile((os.getenv("A2600_EMU") or ".") .. "/lobby.lua")

local function state(sel, cnt, page, what)
    return L.check(L.sel() == sel and L.cnt() == cnt and L.page() == page
                   and L.gutter_at(sel),
                   string.format("%s: sel %d cnt %d page %d (got %d %d %d)",
                                 what, sel, cnt, page, L.sel(), L.cnt(), L.page()))
end

local function list14()
    L.wait_list("fourteen games")
    state(0, 14, 0, "a full page of games")
    L.check(L.ram(L.CFFULL) ~= 0, "a full page says there may be more")
    L.press("up")
    L.frames(4)
    state(0, 14, 0, "UP at the top of page 0 of a full page stays put, as C")
    L.press("down", 13)
    state(13, 14, 0, "DOWN walks to the last row")
    L.press("down")
    L.wait_list("page 1 refused, page 0 again")
    state(0, 14, 0, "page 1 is a 404: the client is back on page 0")
    L.expect(3, ">GAME01    1")
    L.expect(17, "")
end

-- DOWN=1: built against a server that is not there. C says it could not
-- query the lobby; so does this, with the step and the error under it.
local function down()
    L.wait_list("the failed games list")
    L.check(L.cnt() == 0, "no games")
    L.expect(3, "COULD NOT")
    L.expect(4, "QUERY LOBBY")
    L.check(L.row(17):sub(1, 2) == "E0", "the error code: " .. L.row(17))
    L.expect(18, "")
    L.expect(19, "SEL=MENU")
end

local function main()
    L.wait_list("the games")
    L.expect(0, "GAME LOBBY")
    L.expect(1, "THOMC")
    L.expect(2, "GAME  ONLINE")
    L.expect(3, ">FUJIBLAS 16")
    L.expect(4, " M.U.L.E.  1")
    L.expect(5, "")
    L.expect(18, "FIRE=VIEW")
    L.expect(19, "SEL=MENU")
    L.expect(20, "RST=REFRESH")
    state(0, 2, 0, "two games")

    -- One page: the cursor wraps both ways.
    L.press("down")
    state(1, 2, 0, "DOWN")
    L.press("down")
    state(0, 2, 0, "DOWN past the end of the only page wraps to the top")
    L.press("up")
    state(1, 2, 0, "UP past the top wraps to the bottom")

    -- M.U.L.E.'s tables: the heading is the game.
    L.press("fire")
    L.wait_list("M.U.L.E.'s tables")
    L.check(L.in_game(), "FIRE opens the game")
    L.expect(2, "M.U.L.E.")
    L.expect(3, ">HUMANS  1/4")
    L.expect(4, " PLANET  0/4")
    L.expect(18, "FIRE=PLAY")
    L.expect(20, "LEFT=BACK")
    state(0, 2, 0, "M.U.L.E. has two tables")

    -- A name cut to fit scrolls, after a rest: to its end, then back.
    L.wait(function() return L.row_is(3, ">NS ONLY 1/4") end, 300,
           "HUMANS ONLY to scroll to its end")
    L.expect(3, ">NS ONLY 1/4")
    L.wait(function() return L.row_is(3, ">HUMANS  1/4") end, 300,
           "it to scroll back")
    L.expect(3, ">HUMANS  1/4")
    L.wait(function() return L.row_is(3, ">UMANS O 1/4") end, 300,
           "it to start again")
    L.press("down")
    L.check(L.row_is(3, " HUMANS  1/4") and L.row_is(4, ">PLANET  0/4"),
            "a cursor move puts the old name back at its start")
    L.wait(function() return L.row_is(4, ">T IRATA 0/4") end, 300,
           "PLANET IRATA to scroll")
    L.expect(4, ">T IRATA 0/4")
    L.press("up")

    -- LEFT is C's ESC: back to the games, on the game it left from.
    L.press("left")
    L.wait_list("the games again")
    L.check(not L.in_game(), "LEFT closes the game")
    state(1, 2, 0, "the games list comes back on M.U.L.E.")

    -- FujiBlast: two pages of tables.
    L.press("up")
    L.press("fire")
    L.wait_list("FujiBlast's tables")
    L.expect(2, "FUJIBLAST")
    L.expect(3, ">T01     1/4")
    L.expect(16, " T14     1/4")
    state(0, 14, 0, "page 0 is fourteen tables")
    L.press("up")
    L.frames(4)
    state(0, 14, 0, "UP at the top of page 0, with more pages, stays put")
    L.press("down", 13)
    state(13, 14, 0, "DOWN to the last row of page 0")
    L.press("down")
    L.wait_list("page 1")
    state(0, 2, 1, "DOWN past it is page 1, at its top")
    L.expect(3, ">T15     1/4")
    L.expect(4, " T16     1/4")
    L.expect(5, "")
    L.press("down")
    state(1, 2, 1, "DOWN on page 1")
    L.press("down")
    L.wait_list("page 0 again")
    state(0, 14, 0, "DOWN past the last page is page 0 again")
    L.press("up")
    L.frames(4)
    L.press("down", 14)
    L.wait_list("page 1 again")
    L.press("down")
    L.press("up")
    state(0, 2, 1, "UP on page 1")
    L.press("up")
    L.wait_list("page 0 from page 1")
    state(0, 14, 0, "UP past the top of page 1 is page 0, at its top, as C")

    -- Back to the games, from page 0 of the tables: FujiBlast is still the
    -- game the cursor is on.
    L.press("left")
    L.wait_list("the games, from FujiBlast")
    state(0, 2, 0, "back on FujiBlast")

    -- LEFT on the games: the only way back to CONFIG is the power switch.
    L.press("left")
    L.frames(4)
    L.expect(17, "POWER=CONFIG")

    -- RESET refreshes in place.
    L.press("rst")
    L.wait_list("the refreshed list")
    state(0, 2, 0, "RESET fetches the same page again")
    L.expect(17, "")
end

L.run(function()
    L.check(L.wait(L.starting, 600, "the start screen"),
            "STARTING.. is up while the name is read")
    if os.getenv("LIST14") then list14()
    elseif os.getenv("DOWN") then down()
    else main() end
end)
