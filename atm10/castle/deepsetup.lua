-- deepsetup: turns a turtle of the castle crew into one of the 5x5 crew, on its home spot, once the castle is finished. The castle program runs it by itself.
-- by hand:  wget run <this file> <number>
local WEB = "https://raw.githubusercontent.com/landonracer109/BigReactors-CC/atm10/atm10/castle/"
local function stop(t) printError(t); error("", 0) end
local function read(n) if not fs.exists(n) then return nil end local h = fs.open(n, "r"); local t = h.readAll(); h.close(); return t end
local old, n = textutils.unserialize(read("castle.state") or read("castle.new") or ""), tonumber((...) or "")
if old and not old.done then stop("The castle isn't finished: castle") end
n = n or old and old.n or tonumber(((os.getComputerLabel() or ""):match("^castle(%d+)$")) or "")
if not n or n < 1 or n > 48 then stop("Which turtle am I? Run me with my number.") end
if not fs.exists("deep.state") then
  local new = {}
  for _, q in ipairs({ { "deep.lua", "deep.lua" }, { "deepplan/" .. n .. ".txt", "deep.plan" } }) do
    local t
    while not t do
      local r = http.get(WEB .. q[1]); if r then t = r.readAll(); r.close(); if #t < 1000 then t = nil end end
      if not t then print("I can't get " .. q[1] .. " from GitHub. Trying again."); sleep(10) end
    end
    new[q[2]] = t
  end
  for _, f in ipairs({ "castle.plan", "castle.five", "castle.log", "castle.old" }) do if fs.exists(f) then fs.delete(f) end end
  for f, t in pairs(new) do local h = fs.open(f, "w"); h.write(t); h.close(); if fs.getSize(f) < #t then stop("Not enough room on my disk for " .. f) end end
end
local h = fs.open("startup.lua", "w"); h.write('shell.run("deep", "' .. n .. '")'); h.close()
for _, f in ipairs({ "castle.state", "castle.new", "castle.lua" }) do if fs.exists(f) then fs.delete(f) end end
os.reboot()
