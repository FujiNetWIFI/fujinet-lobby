-- listtest.lua -- the games list, a game's tables, and C's paging rules.
--
-- Rooms (the rig's populate.sh): FujiBlast (16) with tables T01-T16, one
-- player each, and M.U.L.E. (17) with HUMANS ONLY - NO MECHTRONS HERE!
-- (12/16), a name of 32 characters, and Planet IRATA (0/4). A page is nine
-- rows, so FujiBlast's tables are two pages.
--
-- With LISTFULL=1 the rig posts exactly nine games instead
-- (populatefull.sh): a full page, so DOWN past the end asks for page 1, the
-- server 404s it, and C's refresh_list() goes back to page 0.

local L = dofile((os.getenv("A2600_EMU") or ".") .. "/lobby.lua")
local lrow = L.lrow

local function state(sel, cnt, page, what)
    return L.check(L.sel() == sel and L.cnt() == cnt and L.page() == page
                   and L.gutter_at(sel) and L.bar() == L.LROW0 + sel,
                   string.format("%s: sel %d cnt %d page %d (got %d %d %d, bar %d)",
                                 what, sel, cnt, page, L.sel(), L.cnt(), L.page(),
                                 L.bar()))
end

local function listfull()
    L.wait_list("nine games")
    state(0, 9, 0, "a full page of games")
    L.check(L.ram(L.CFFULL) ~= 0, "a full page says there may be more")
    L.press("up")
    L.frames(4)
    state(0, 9, 0, "UP at the top of page 0 of a full page stays put, as C")
    L.press("down", 8)
    state(8, 9, 0, "DOWN walks to the last row")
    L.press("down")
    L.wait_list("page 1 refused, page 0 again")
    state(0, 9, 0, "page 1 is a 404: the client is back on page 0")
    L.expect(3, lrow(">GAME01", "1"))
    L.expect(L.LSTAT, "")
end

-- DOWN=1: built against a server that is not there. C says it could not
-- query the lobby; so does this, with the step and the error under it.
local function down()
    L.wait_list("the failed games list")
    L.check(L.cnt() == 0, "no games")
    L.expect(3, "COULD NOT QUERY LOBBY")
    L.expect(4, "")
    L.check(L.row(L.LSTAT):sub(1, 2) == "E0", "the error code: " .. L.row(L.LSTAT))
    L.expect(L.LHINT, "SEL=MENU  RST=REFRESH")
end

local function main()
    L.wait_list("the games")
    L.expect(0, "GAME LOBBY")
    L.expect(1, "THOMC")
    L.expect(2, lrow("GAME", "ONLINE"))
    L.expect(3, lrow(">FUJIBLAST", "16"))
    L.expect(4, lrow(" M.U.L.E.", "12"))
    L.expect(5, "")
    L.expect(L.LSTAT, "")
    L.expect(L.LHINT, "FIRE=VIEW  SEL=MENU  RST=REFRESH")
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
    L.expect(3, lrow(">HUMANS ONLY - NO MECHTRONS HE", "12/16"))
    L.expect(4, lrow(" PLANET IRATA", "0/4"))
    L.expect(L.LHINT, "FIRE=PLAY  SEL=MENU  LEFT=BACK")
    state(0, 2, 0, "M.U.L.E. has two tables")

    -- A name cut to fit scrolls, after a rest: to its end, then back.
    L.wait(function() return L.row_is(3, lrow(">ANS ONLY - NO MECHTRONS HERE!", "12/16")) end,
           300, "HUMANS ONLY to scroll to its end")
    L.expect(3, lrow(">ANS ONLY - NO MECHTRONS HERE!", "12/16"))
    L.wait(function() return L.row_is(3, lrow(">HUMANS ONLY - NO MECHTRONS HE", "12/16")) end,
           300, "it to scroll back")
    L.wait(function() return L.row_is(3, lrow(">UMANS ONLY - NO MECHTRONS HER", "12/16")) end,
           300, "it to start again")
    L.press("down")
    L.check(L.row_is(3, lrow(" HUMANS ONLY - NO MECHTRONS HE", "12/16"))
            and L.row_is(4, lrow(">PLANET IRATA", "0/4")),
            "a cursor move puts the old name back at its start")
    L.frames(120)
    L.expect(4, lrow(">PLANET IRATA", "0/4"))     -- it fits: it never moves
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
    L.expect(3, lrow(">T01", "1/4"))
    L.expect(11, lrow(" T09", "1/4"))
    state(0, 9, 0, "page 0 is nine tables")
    L.press("up")
    L.frames(4)
    state(0, 9, 0, "UP at the top of page 0, with more pages, stays put")
    L.press("down", 8)
    state(8, 9, 0, "DOWN to the last row of page 0")
    L.press("down")
    L.wait_list("page 1")
    state(0, 7, 1, "DOWN past it is page 1, at its top")
    L.expect(3, lrow(">T10", "1/4"))
    L.expect(9, lrow(" T16", "1/4"))
    L.expect(10, "")
    L.press("down")
    state(1, 7, 1, "DOWN on page 1")
    L.press("down", 5)
    state(6, 7, 1, "DOWN to the last row of page 1")
    L.press("down")
    L.wait_list("page 0 again")
    state(0, 9, 0, "DOWN past the last page is page 0 again")
    L.press("up")
    L.frames(4)
    L.press("down", 9)
    L.wait_list("page 1 again")
    L.press("down")
    L.press("up")
    state(0, 7, 1, "UP on page 1")
    L.press("up")
    L.wait_list("page 0 from page 1")
    state(0, 9, 0, "UP past the top of page 1 is page 0, at its top, as C")

    -- Back to the games, from page 0 of the tables: FujiBlast is still the
    -- game the cursor is on.
    L.press("left")
    L.wait_list("the games, from FujiBlast")
    state(0, 2, 0, "back on FujiBlast")

    -- LEFT on the games: the only way back to CONFIG is the power switch.
    L.press("left")
    L.frames(4)
    L.expect(L.LSTAT, "POWER=CONFIG")

    -- RESET refreshes in place.
    L.press("rst")
    L.wait_list("the refreshed list")
    state(0, 2, 0, "RESET fetches the same page again")
    L.expect(L.LSTAT, "")
end

L.run(function()
    L.check(L.wait(L.starting, 600, "the start screen"),
            "STARTING.. is up while the name is read")
    if os.getenv("LISTFULL") then listfull()
    elseif os.getenv("DOWN") then down()
    else main() end
end)
