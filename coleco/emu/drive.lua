-- drive.lua -- a scripted lobby session in MAME (make drive STEPS=...).
--
-- DRIVE_STEPS is a ';'-separated list:
--   w:N      wait N frames
--   k:KEY    hold KEY 6 frames, then 10 off: up down left right fire back
--            star hash 0-9 (fire is the left button, back the right)
--   t:TEXT   wait up to 1800 frames for TEXT on screen; fail if it never
--            shows
--   n:TEXT   fail if TEXT is on screen now
--   p:ADDR   print the byte at hex ADDR
--   d        print the screen as text
--   s:NAME   save the screen as NAME.png in the snapshot directory
--   r        soft reset (the cart keeps its state)
--   q        quit
-- The screen is read from the name table at VRAM 1800H: the font is
-- ASCII, frame tiles read as + - |, the pointer as >, the arrows as ^ v, the bar
-- as [ . = # ].
-- A dump's header gives the level (0 games, 1 tables) and the pointer's row
-- from RAM 7000H-7002H (lobby.asm keeps them there). Time is counted in frames.

-- MAME runs this script again after a soft reset; the first run carries on.
if _G.DRIVE_SUB then return end

local cpu = manager.machine.devices[":maincpu"]
local mem = cpu.spaces["program"]
local vdp = manager.machine.devices[":tms9928a"]
local vram = vdp.spaces["vram"]

local function find_port(suffix)
    for tag, port in pairs(manager.machine.ioport.ports) do
        if tag:sub(-#suffix) == suffix then return port end
    end
    error("drive.lua: no input port ending in " .. suffix)
end
local joy = find_port("STD_JOY1")
local pad = find_port("STD_KEYPAD1")

local KEYS = {
    up = {joy, 0x01}, right = {joy, 0x02}, down = {joy, 0x04},
    left = {joy, 0x08}, fire = {joy, 0x40}, back = {pad, 0x4000},
    hash = {pad, 0x0400}, star = {pad, 0x0800},
}
for num = 0, 9 do KEYS[tostring(num)] = {pad, 1 << num} end

local function glyph(code)
    if code >= 0x20 and code < 0x7F then return string.char(code) end
    if code == 0 then return " " end
    if code >= 0x01 and code <= 0x04 then return "+" end
    if code == 0x05 or code == 0x06 then return "-" end
    if code == 0x07 or code == 0x08 then return "|" end
    if code == 0x09 or code == 0x18 then return ">" end
    if code == 0x15 then return "^" end
    if code == 0x16 then return "v" end
    if code == 0x0A then return "[" end
    if code == 0x0B then return "]" end
    if code == 0x0C then return "." end
    if code == 0x14 then return "#" end
    if code > 0x0C and code < 0x14 then return "=" end
    if code >= 0x80 and code < 0xE0 then return "@" end
    return "?"
end

local function screen()
    local rows = {}
    for row = 0, 23 do
        local cells = {}
        for col = 0, 31 do
            cells[#cells + 1] = glyph(vram:read_u8(0x1800 + row * 32 + col))
        end
        rows[#rows + 1] = table.concat(cells)
    end
    return rows
end

local function dump()
    print(string.format("drive: level %d, pointer %s", mem:read_u8(0x7002),
        mem:read_u8(0x7000) ~= 0 and ("on row " .. mem:read_u8(0x7001)) or "off"))
    for num, text in ipairs(screen()) do print(string.format("%2d %s", num - 1, text)) end
end

local function contains(text)
    return table.concat(screen(), "\n"):find(text, 1, true) ~= nil
end

local steps = {}
for step in string.gmatch(os.getenv("DRIVE_STEPS") or "t:SELECT;d;q", "[^;]+") do
    steps[#steps + 1] = step
end

local frame, idx, waitn, held, phase, deadline = 0, 1, 0, nil, 0, 0
local function finish(code)
    if code ~= 0 then dump() end
    print("drive: " .. (code == 0 and "PASS" or "FAIL") .. " at frame " .. frame)
    manager.machine:exit()
end

_G.DRIVE_SUB = emu.add_machine_frame_notifier(function()
    frame = frame + 1
    if frame < 30 then return end
    if waitn > 0 then waitn = waitn - 1; return end
    if held then
        phase = phase + 1
        if phase == 6 then held:clear_value() end
        if phase < 16 then return end
        held = nil
    end
    local step = steps[idx]
    if not step then return finish(0) end
    local verb, arg = step:match("^(%a):?(.*)$")
    if verb == "w" then
        waitn = tonumber(arg); idx = idx + 1
    elseif verb == "k" then
        local key = KEYS[arg]
        if not key then error("drive.lua: unknown key " .. arg) end
        held = key[1]:field(key[2]); held:set_value(1); phase = 0; idx = idx + 1
    elseif verb == "t" then
        if deadline == 0 then deadline = frame + 1800 end
        if contains(arg) then deadline = 0; idx = idx + 1
        elseif frame > deadline then
            print("drive: timed out waiting for '" .. arg .. "'")
            return finish(1)
        end
    elseif verb == "n" then
        if contains(arg) then
            print("drive: unexpected '" .. arg .. "'")
            return finish(1)
        end
        idx = idx + 1
    elseif verb == "p" then
        local addr = tonumber(arg, 16)
        print(string.format("drive: [%04X] = %02X", addr, mem:read_u8(addr)))
        idx = idx + 1
    elseif verb == "r" then manager.machine:soft_reset(); idx = idx + 1
    elseif verb == "d" then dump(); idx = idx + 1
    elseif verb == "s" then
        manager.machine.screens[":screen"]:snapshot(arg .. ".png"); idx = idx + 1
    elseif verb == "q" then return finish(0)
    else error("drive.lua: bad step " .. step) end
end)
