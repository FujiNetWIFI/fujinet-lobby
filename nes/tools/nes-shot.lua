-- nes-shot.lua -- MAME autoboot script for tools/nes-shot.sh. Adapted from
-- fujinet-google-calendar's tools/nes-shot.lua; this client draws through
-- cc65's conio on the one name table at $2000, so there is no flip to follow.
--
-- Presses pad buttons on a schedule, then prints the screen as text and
-- saves a snapshot.
--
--   SHOT_PRESS    "secs:Button secs:Button ..."  (Button: A B Select Start
--                 Up Down Left Right, pressed for 6 frames)
--   SHOT_AT       seconds before the capture (default 8)
--   SHOT_EVERY    also print the screen at each press (debugging a script)

local shot_at = tonumber(os.getenv("SHOT_AT") or "8")
local every = os.getenv("SHOT_EVERY")
local presses = {}

for secs, button in string.gmatch(os.getenv("SHOT_PRESS") or "", "([%d%.]+):(%w+)") do
  presses[#presses + 1] = { time = tonumber(secs), button = button, state = 0 }
end

local port = manager.machine.ioport.ports[":ctrl1:joypad:JOYPAD"]
local ppu = manager.machine.devices[":ppu"].spaces["videoram"]

-- font.txt's tiles below $20, as something readable. Reverse video ($80-$FF)
-- marks the row with '*' and reads as the plain character.
local tiles = {
  [0x01] = "=", [0x02] = "|", [0x03] = "+", [0x04] = "+", [0x05] = "+",
  [0x06] = "+", [0x07] = "#", [0x08] = "A", [0x09] = "B", [0x0B] = "<",
  [0x0C] = ">", [0x0E] = "+", [0x0F] = "+", [0x19] = "-",
  [0x1A] = "^", [0x1B] = "v",
}

local function glyph(val)
  local code = val & 0x7F
  if tiles[code] then return tiles[code] end
  if code >= 0x10 and code <= 0x18 then return code == 0x10 and "." or "#" end
  if code >= 0x20 and code < 0x7F then return string.char(code) end
  return " "
end

local function screen()
  local out = {}
  for row = 0, 27 do
    local cells, lit = {}, false
    for col = 0, 31 do
      local val = ppu:readv_u8(0x2000 + row * 32 + col)
      if val >= 0xA0 then lit = true end
      cells[#cells + 1] = glyph(val)
    end
    out[#out + 1] = string.format("%2d%s|%s|", row, lit and "*" or " ", table.concat(cells))
  end
  return table.concat(out, "\n")
end

local done = false
_G.__shot_sub = emu.add_machine_frame_notifier(function()
  if done then return end
  local now = manager.machine.time:as_double()
  for idx = 1, #presses do
    local press = presses[idx]
    if press.state == 0 and now >= press.time then
      if every then print(string.format("-- %.2fs before %s\n%s", now, press.button, screen())) end
      port.fields["P1 " .. press.button]:set_value(1)
      press.state = 1
      press.frames = 6
    elseif press.state == 1 then
      press.frames = press.frames - 1
      if press.frames <= 0 then
        port.fields["P1 " .. press.button]:set_value(0)
        press.state = 2
      end
    end
  end
  if now >= shot_at then
    done = true
    print(screen())
    local scr = manager.machine.screens[":screen"]
    if scr then scr:snapshot() end
    manager.machine:exit()
  end
end)
