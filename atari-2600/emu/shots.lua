-- shots.lua -- a snapshot of every screen, into build/snap/a2600/: starting,
-- the games, a game's tables, the menu, the keyboard, a failed join, a failed
-- boot.
local L = dofile((os.getenv("A2600_EMU") or ".") .. "/lobby.lua")
local function snap(what)
    L.frames(6)
    manager.machine.video:snapshot()
    print("SNAP: " .. what)
    L.frames(2)
end
L.run(function()
    -- Up for a few frames only, while the name is read: the frame it is
    -- painted in is still the blanked one, and MAME's snapshot is a frame
    -- behind, so take the third.
    L.wait(L.starting, 600, "the start screen")
    L.frames(3)
    manager.machine.video:snapshot()
    print("SNAP: starting" .. (L.starting() and "" or " (gone already)"))
    L.wait_list("the games")
    snap("games")
    L.press("fire")
    L.wait_list("the tables")
    snap("tables")
    L.press("sel")
    snap("menu")
    L.press("sel")
    L.wait_list("the tables")
    L.press("down", 2)          -- T03: no file
    L.press("fire")
    L.wait(function() return L.row_is(L.LSTAT, "BAD CLIENT") end, 600, "BAD CLIENT")
    snap("bad client")
    L.press("fire")
    L.wait_list("the tables")
    L.press("down")             -- T04: no such file
    L.press("fire")
    L.wait(function() return L.row_is(0, "BOOT FAILED") end, 900, "the boot to fail")
    snap("boot failed")
    L.wait_list("the tables")
    L.press("sel")
    L.frames(4)
    L.press("down", 2)
    L.press("fire")
    L.wait(function() return L.bank() == 3 end, 300, "the keyboard")
    snap("keyboard")
end)
