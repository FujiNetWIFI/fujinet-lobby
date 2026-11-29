-- boottest.lua -- FIRE on a table joins it: C's mount().
--
-- BOOT=n picks FujiBlast's table n (1-based) from the rig's populate.sh:
--   1  tnfs://sd/a2600/boot.bin        reuses host slot 1, "SD"
--   2  tnfs://127.0.0.1/a2600/boot.bin claims slot 8, served by tnfsd
--   3  tnfs://nohost                   no file: BAD CLIENT, then the list
--   4  tnfs://sd/a2600/missing.bin     the boot fails, then the list
--   5  T05, deleted after it is listed  NO SERVER, then the list (the rig's
--                                      populate-gone.sh deletes it at +6s)
--
-- A boot is proven by the cartridge's FUJI claim going away: the lobby
-- carries it and keeps the mailbox live, boot.bin does not. The rig checks
-- the appkey and the host slots on disk afterwards.

local L = dofile((os.getenv("A2600_EMU") or ".") .. "/lobby.lua")
local n = tonumber(os.getenv("BOOT") or "1")

L.run(function()
    L.wait_list("the games")
    L.press("fire")
    L.wait_list("FujiBlast's tables")
    L.press("down", n - 1)
    if n == 5 then L.frames(600) end    -- for populate-gone.sh's DELETE
    L.check(L.sel() == n - 1, "table " .. n .. " is selected")
    L.press("fire")

    if n <= 2 then
        L.wait(function() return not L.claimed() end, 1200,
               "the game to boot: the FUJI claim to go")
        L.check(not L.claimed(), "table " .. n .. " booted its game")
    elseif n == 3 then
        L.wait(function() return L.row_is(17, "BAD CLIENT") end, 600,
               "BAD CLIENT")
        L.check(L.row_is(17, "BAD CLIENT") and L.row_is(1, "THOMC"),
                "a client url with no file is refused, the name intact")
        L.press("fire")
        L.wait_list("the tables again")
        L.check(L.in_game() and L.sel() == 2, "FIRE goes back to the tables")
        L.expect(17, "")
    elseif n == 5 then
        L.wait(function() return L.keys(17)[0] ~= L.keys(17)[11]
                                 and L.row(17):sub(1, 9) == "NO SERVER" end,
               600, "NO SERVER")
        L.check(L.row(17):sub(1, 9) == "NO SERVER", "a table gone by the join says so: "
                .. L.row(17))
        L.press("fire")
        L.wait_list("the tables again")
        L.check(L.in_game() and L.cnt() == 14, "and the tables come back, T05 gone")
        L.expect(7, ">T06     1/4")   -- the cursor stays where it was, as C
    else
        L.wait(function() return L.row_is(0, "BOOT FAILED") end, 900,
               "the boot to fail")
        L.check(L.claimed(), "nothing was booted")
        L.wait_list("the tables after the failure")
        L.check(L.in_game(), "a failed boot comes back to the tables")
        L.expect(1, "THOMC")
    end
end)
