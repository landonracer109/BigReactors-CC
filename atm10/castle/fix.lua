-- fix: brings the newest 5x5 program to every turtle in the row over the cable, and starts them. Run it on the dashboard computer:
--   wget run https://raw.githubusercontent.com/landonracer109/BigReactors-CC/atm10/atm10/castle/fix.lua
-- It needs a disk drive with a floppy in it, on any full-block wired modem of the row (red). Not for turtles that are at work: only for turtles that stand at home.
local URL, WANT, MANY = "https://raw.githubusercontent.com/landonracer109/BigReactors-CC/d459cb6476ef898b9a47b883a6cf799e0bd8b428/atm10/castle/deep.lua", "1.5", 48
local BOOT = [[
local n = turtle and (os.getComputerLabel() or ""):match("^castle(%d+)$")
local list = fs.combine(fs.getDir(shell.getRunningProgram()), "repaired")
if n and fs.exists("deep.plan") then
  local t
  for _ = 1, 5 do local r = http.get("URL"); if r then t = r.readAll(); r.close(); if t:find('local V = "WANT"', 1, true) and load(t) then break end t = nil end sleep(2) end
  if t then
    if fs.exists("deep.lua") then fs.delete("deep.lua") end
    local h = fs.open("deep.lua", "w"); h.write(t); h.close()
    if fs.getSize("deep.lua") >= #t then h = fs.open(list, "a"); h.write("WANT " .. n .. ";"); h.close(); print("Repaired.") end
  end
end
if fs.exists("/startup.lua") then shell.run("/startup.lua") end
]]
local function stop(t) printError(t); error("", 0) end
local function put(p, t) local h = fs.open(p, "w"); if not h then stop("I can't write on the floppy.") end h.write(t); h.close() end

local drive
for _, s in ipairs(peripheral.getNames()) do if peripheral.hasType(s, "drive") and disk.hasData(s) then drive = s end end
if not drive then stop("I see no disk drive with a floppy in it. Put the drive on a full-block wired modem of the row, the floppy in the drive, and right-click the modem until it's red. Then run me again.") end
local path = disk.getMountPath(drive)
for _, f in ipairs(fs.list(path)) do if f == "startup.lua" or f == "number" or f == "ok" or f == "castle.lua" or f == "deep.new.lua" then fs.delete(fs.combine(path, f)) end end      -- what the setup turtle left on it

print("Getting the program from GitHub")
local r = http.get(URL); if not r then stop("I can't reach GitHub. Run me again.") end
local text = r.readAll(); r.close()
if not text:find('local V = "' .. WANT .. '"', 1, true) then stop("GitHub still hands out the old version. Run me again in 5 minutes.") end
local ok, why = load(text); if not ok then stop("The program is broken: " .. tostring(why)) end
if fs.getFreeSpace(path) < 4000 then stop("The floppy is full: " .. fs.getFreeSpace(path) .. " free. On it: " .. table.concat(fs.list(path), " ")) end
put(fs.combine(path, "startup.lua"), (BOOT:gsub("URL", function() return URL end):gsub("WANT", WANT)))

local LIST = fs.combine(path, "repaired")
local function isOk(n)
  if not fs.exists(LIST) then return false end
  local h = fs.open(LIST, "r"); local v = h.readAll() or ""; h.close(); return (";" .. v):find(";" .. WANT .. " " .. n .. ";", 1, true) ~= nil
end
local seen, count = {}, 0
for round = 1, 6 do
  for _, s in ipairs(peripheral.getNames()) do
    if peripheral.hasType(s, "turtle") then
      local n = tonumber((peripheral.call(s, "getLabel") or ""):match("^castle(%d+)$") or "")
      if n and n <= MANY then seen[n] = true; if not isOk(n) then peripheral.call(s, peripheral.call(s, "isOn") and "reboot" or "turnOn"); sleep(0.1) end end
    end
  end
  for _ = 1, 45 do
    sleep(1); count = 0; for n = 1, MANY do if isOk(n) then count = count + 1 end end
    if count >= MANY then break end
  end
  print("Repaired: " .. count .. " of " .. MANY); if count >= MANY then break end
end
fs.delete(fs.combine(path, "startup.lua"))
-- the new turtles wait for the start: tell them, a few times
local function call() for _, s in ipairs(peripheral.getNames()) do if peripheral.hasType(s, "modem") and not peripheral.call(s, "isWireless") then peripheral.call(s, "transmit", 4471, 4471, { castle = "fix", go = "deep" }) end end end
print("Starting them"); for _ = 1, 10 do sleep(1); call() end
local left, blind = {}, {}
for n = 1, MANY do if isOk(n) then elseif seen[n] then left[#left + 1] = n else blind[#blind + 1] = n end end
if #left > 0 then printError("Not repaired: " .. table.concat(left, " ") .. ". Run me again.") end
if #blind > 0 then printError("I don't see turtle " .. table.concat(blind, " ") .. ". Right-click the modem under it until it's red, then run me again.") end
if #left + #blind == 0 then fs.delete(LIST); print("ALL " .. MANY .. " REPAIRED. Take the disk drive away. The dashboard comes back by itself."); sleep(8); os.reboot() end
