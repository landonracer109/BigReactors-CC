-- castlesetup: one turtle that puts up the whole crew of 32 by itself, then starts them.
-- My spot: standing on a full-block wired modem that is switched on (red), with the ME Bridge touching that modem on the WEST side.
-- The row of the crew goes EAST from there. Everything I need I take out of the ME myself: the list is on my screen.
-- If I get stopped (restart, broken by hand): put me back on my spot and run me again, I skip what is already there.
--   castlesetup          the first 32
--   castlesetup update   gives the first 32 the newest castle program, one after the other, while they wait at home. From my first spot, on the EAST
--                        side of the ME Bridge. They keep their place in the job. Not at home = skipped: run me again later.
--   castlesetup more     16 more for the 5x5: turtles 33 to 48. Then my spot is on the WEST side of the ME Bridge, also on a full-block wired
--                        modem touching it, and the row goes WEST. That modem must be joined to the first row's (wired modem blocks or cable under
--                        or round the ME Bridge). They wait and start by themselves with the 5x5.
--   castlesetup crew     gives all 48 the new program for the rebuild, one after the other, while they stand at home with the 5x5 finished. From my
--                        first spot, on the EAST side of the ME Bridge. Takes about 25 minutes. Not at home = skipped: run me again later.
local V = "1.3"
local CREWUP = (...) == "crew"
local UPDATE = (...) == "update" or CREWUP
local MORE = (...) == "more" or not UPDATE and not (...) and fs.exists("setup.more")
local CREW, FIRST, DIR = MORE and 16 or 32, MORE and 32 or 0, MORE and -1 or 1       -- slot k is at x k * DIR, turtle FIRST + k stands there
if (...) == "more" and not fs.exists("setup.more") then for _, f in ipairs(fs.list("")) do if f:match("^setup%.") then fs.delete(f) end end local h = fs.open("setup.more", "w"); h.write("yes"); h.close() end
local WEB = "https://raw.githubusercontent.com/landonracer109/BigReactors-CC/atm10/atm10/castle/"
local DX, DZ = { [0] = -1, 0, 1, 0 }, { [0] = 0, -1, 0, 1 }   -- 0 west, 1 north, 2 east, 3 south
local NAMES = { west = 0, north = 1, east = 2, south = 3 }
local x, y, z, f = 0, 0, 0, nil                 -- 0 0 0 = my spot; turtle n belongs at x n, on a modem at y -1 with a barrel under it at y -2
local UP = 1                                    -- the height I travel at
local function stop(t) printError(t); error("", 0) end
local function is(p) return function(n) return n:match(p) ~= nil end end
local TURTLE, FURNACE, BARREL, MODEM = is("^computercraft:turtle"), is("^minecraft:furnace$"), is("^minecraft:barrel$"), is("^computercraft:wired_modem_full$")
local DRIVE, DISK, PICK = is("^computercraft:disk_drive$"), is("^computercraft:disk$"), is("^minecraft:diamond_pickaxe$")
local COAL = function(n) return n == "minecraft:coal" or n == "minecraft:charcoal" end
local function mine(n) return not (n:match("^ae2") or n:match("^computercraft") or n:match("^advanced") or n:match("^mekanism") or n:match("chest") or n:match("barrel") or n:match("^mysticalag")) end

---------------------------------------------------------------- moving
local look = { f = turtle.inspect, u = turtle.inspectUp, d = turtle.inspectDown }
local dig = { f = turtle.dig, u = turtle.digUp, d = turtle.digDown }
local put = { f = turtle.place, u = turtle.placeUp, d = turtle.placeDown }
local hit = { f = turtle.attack, u = turtle.attackUp, d = turtle.attackDown }
local go = { f = turtle.forward, u = turtle.up, d = turtle.down }
local function face(w) while f ~= w do if (f + 1) % 4 == w then turtle.turnRight(); f = (f + 1) % 4 else turtle.turnLeft(); f = (f + 3) % 4 end end end
local function where() return x .. " east, " .. (z < 0 and -z .. " north" or z .. " south") .. " and " .. (y < 0 and -y .. " below" or y .. " above") .. " my spot" end
local function find(m) for i = 1, 16 do local d = turtle.getItemDetail(i); if d and m(d.name) then return i, d.count end end end
local function have(m) local n = 0; for i = 1, 16 do local d = turtle.getItemDetail(i); if d and m(d.name) then n = n + d.count end end return n end
local function clear(s)
  for _ = 1, 40 do
    local there, b = look[s]()
    if not there or b.name == "minecraft:water" or b.name == "minecraft:lava" then return true end
    if not mine(b.name) then return false, b.name end
    dig[s](); if s ~= "d" then sleep(0.1) end
  end
  return false, "something I can't dig"
end
local AGAIN = " Put me back on my spot and run castlesetup again."
local function step(s)
  local tries = 0
  while true do
    local ok, what = clear(s)
    if not ok then stop("There's " .. what .. " in my way, next to " .. where() .. ". Take it away." .. AGAIN) end
    if go[s]() then break end
    if turtle.getFuelLevel() == 0 then
      if find(COAL) then turtle.select(find(COAL)); turtle.refuel(16); turtle.select(1) else stop("Out of fuel." .. AGAIN) end
    end
    hit[s](); tries = tries + 1; if tries > 6 then sleep(1) end
    if tries == 20 then print("I can't move at " .. where() .. ". Does the claim allow turtles? (/fakeplayer)") end
  end
  if s == "f" then x, z = x + DX[f], z + DZ[f] elseif s == "u" then y = y + 1 else y = y - 1 end
end
local function toX(t) while x ~= t do face(t < x and 0 or 2); step("f") end end
local function toZ(t) while z ~= t do face(t < z and 1 or 3); step("f") end end
local function toY(t) while y ~= t do step(t > y and "u" or "d") end end
local function home() if x == 0 and y == 0 and z == 0 then return end toY(UP); toZ(0); toX(0); toY(0) end
local function waitKey() while true do local e, _, held = os.pullEvent(); if e == "key" and not held or e == "mouse_click" then return end end end

---------------------------------------------------------------- the ME, only from my spot
local bridge, me
local function dock()
  local m = peripheral.getType("bottom") == "modem" and peripheral.wrap("bottom")
  me = m and m.getNameLocal and m.getNameLocal(); bridge = peripheral.find("me_bridge")
  return me and bridge
end
local function call(what, ...) local ok, a, b = pcall(bridge[what], ...); if ok then return a, b end return nil, a end
local function stock(m) local n = 0; for _, i in pairs(call("getItems") or {}) do if type(i) == "table" and i.name and m(i.name) then n = n + (i.count or i.amount or 0) end end return n end
local function take(m, names, n)                -- until I have n of it
  for _, name in ipairs(names) do while have(m) < n do local k = tonumber((call("exportItem", me, { name = name, count = math.min(64, n - have(m)) }))) or 0; if k <= 0 then break end end end
  return have(m)
end
local function putBack(keep)                    -- everything but these goes into the ME
  for i = 1, 16 do
    local d = turtle.getItemDetail(i); local stay = false
    if d then for _, m in ipairs(keep) do stay = stay or m(d.name) end if not stay then call("importItem", me, { name = d.name, count = d.count }) end end
  end
end
local TURTLES, asked = { "computercraft:turtle_advanced", "computercraft:turtle_normal" }, {}
local function shopping(list)                   -- { match, names, how many, what }: waits until the ME and I have all of it
  while true do
    local miss, busy = {}, false
    for _, w in ipairs(list) do
      local n = w[3] - have(w[1]) - stock(w[1])
      if n > 0 then
        if not asked[w[4]] then asked[w[4]] = true; local job = call("craftItem", { name = w[2][1], count = n }); w.job = type(job) == "table" end
        busy = busy or w.job; miss[#miss + 1] = "  " .. n .. " more " .. w[4] .. (w.job and " (I asked the ME to craft them)" or "")
      end
    end
    if #miss == 0 then return end
    print("The ME still needs:"); for _, t in ipairs(miss) do print(t) end
    print("Put them in the ME, then press a key.")
    if busy then sleep(15) else waitKey(); asked = {} end
  end
end
local function get(m, names, n, what)           -- into me, waiting for it if it has to
  while take(m, names, n) < n do print("Waiting for " .. n - have(m) .. " more " .. what .. " in the ME"); sleep(8) end
end
local function fuel(n) while turtle.getFuelLevel() < n do get(COAL, { "minecraft:coal", "minecraft:charcoal" }, 32, "coal"); turtle.select(find(COAL)); turtle.refuel(32); turtle.select(1) end end

---------------------------------------------------------------- which way am I facing: a furnace above me looks back at me
local function compass()
  get(FURNACE, { "minecraft:furnace" }, 1, "furnace")
  for _ = 1, 5 do
    clear("u"); turtle.select(find(FURNACE)); turtle.placeUp(); local there, b = turtle.inspectUp(); local d = there and b.state and NAMES[b.state.facing]
    if there and FURNACE(b.name) then turtle.digUp() end turtle.select(1)
    if d then f = (d + 2) % 4; return end
  end
  stop("I couldn't place a furnace above me. Is there something in the way? Does the claim allow turtles?")
end

---------------------------------------------------------------- 1: barrels and modems
local function under(m) local there, b = turtle.inspectDown(); return there and m(b.name) end
local function lay(m, what)
  for _ = 1, 10 do if under(m) then return end clear("d"); turtle.select(find(m) or 1); turtle.placeDown(); turtle.select(1); if under(m) then return end sleep(0.5) end
  stop("I can't place the " .. what .. " " .. where() .. ". Does the claim allow turtles? (/fakeplayer)")
end
local ROW = MORE and CREW or CREW + 1              -- the first row has one more, for the status computer
local function strip()
  local todo = {}
  for n = 1, ROW do todo[n] = true end
  print("Clearing the row and placing the modems")
  get(BARREL, { "minecraft:barrel" }, math.min(ROW, stock(BARREL) + have(BARREL)), "barrels"); get(MODEM, { "computercraft:wired_modem_full" }, math.min(ROW, stock(MODEM) + have(MODEM)), "modems")
  toY(UP)
  for n = 1, ROW do
    toX(n * DIR)
    local there, b = turtle.inspectDown()
    if not (there and TURTLE(b.name)) then
      clear("u"); toY(0)
      if not under(MODEM) then
        clear("d"); toY(-1)
        if not under(BARREL) then if not find(BARREL) then stop("I'm out of barrels: put some in the ME." .. AGAIN) end lay(BARREL, "barrel") end
        toY(0); if not find(MODEM) then stop("I'm out of modems: put some in the ME." .. AGAIN) end lay(MODEM, "modem")
      end
      toY(UP)
    end
  end
  -- the lane on the north side, that's where I walk when I start them
  toZ(-1); toY(0); toX(DIR); toY(UP); home()
end
local function modemsOn()                       -- I can't press them, but I can tell which ones are still off
  while true do
    local off = {}
    toY(UP)
    for n = 1, ROW do
      toX(n * DIR); local there, b = turtle.inspectDown()
      if not (there and TURTLE(b.name)) and n <= ROW then
        if there and b.name:match("^computercraft") and not MODEM(b.name) then      -- the status computer
        else toY(0); sleep(0.15); local m = peripheral.getType("bottom") == "modem" and peripheral.wrap("bottom"); if not (m and m.getNameLocal and m.getNameLocal()) then off[#off + 1] = n end toY(UP) end
      end
    end
    home()
    if #off == 0 then return end
    print(#off >= ROW and "RIGHT-CLICK every modem in the row (walk over them and click down), so they all turn RED. Then press a key." or "Still off: modem " .. table.concat(off, " ") .. ", counted from me. Right-click them so they turn RED, then press a key.")
    waitKey()
  end
end

---------------------------------------------------------------- 2: the turtles. Each one gets the program and its own plan from GitHub, by way of a floppy
local INSTALL = [[
if fs.exists("castlesetup.lua") or fs.exists("castlesetup") then return end
local d = fs.getDir(shell.getRunningProgram())
local function p(n) return fs.combine(d, n) end
local h = fs.open(p("number"), "r"); local n = h.readAll(); h.close()
local function done(t) local o = fs.open(p("ok"), "w"); o.write(t); o.close(); os.shutdown() end
if not turtle then return end
for _, v in ipairs(fs.list("")) do if not fs.isReadOnly(v) and not fs.isDir(v) and (v:match("%.state$") or v:match("%.new$") or v:match("%.log$") or v:match("%.old$") or v:match("^startup") or v:match("^base%a+%.lua$") or v:match("^castle") or v:match("^deep") or v:match("^fieldbuild")) then fs.delete(v) end end
local _, why = turtle.dig()
if type(why) == "string" and why:match("[Nn]o tool") then
  for i = 1, 16 do local q = turtle.getItemDetail(i); if q and q.name:match("_pickaxe$") then turtle.select(i); turtle.equipLeft(); turtle.select(1); why = nil; break end end
  if why then done(n .. " pick") return end
end
for _, q in ipairs({ { "PROG.lua", "PROG.lua" }, { "PLAN/" .. n .. ".txt", "PROG.plan" } }) do
  local text
  for _ = 1, 5 do local r = http.get("WEB" .. q[1]); if r then text = r.readAll(); r.close(); if #text > 1000 then break end end sleep(2) end
  if not text or #text <= 1000 then done(n .. " web") return end
  local o = fs.open(q[2], "w"); o.write(text); o.close()
  if fs.getSize(q[2]) < #text then done(n .. " full") return end
end
h = fs.open("startup.lua", "w"); h.write('shell.run("PROG", "' .. n .. '")'); h.close()
os.setComputerLabel("castle" .. n)
done(n .. " ok")
]]
local RENEW = [[
if fs.exists("castlesetup.lua") or fs.exists("castlesetup") then return end
local d = fs.getDir(shell.getRunningProgram())
local h = fs.open(fs.combine(d, "number"), "r"); local n = h.readAll(); h.close()
local function done(t) local o = fs.open(fs.combine(d, "ok"), "w"); o.write(t); o.close(); os.shutdown() end
if not turtle then return end
if not (fs.exists("castle.state") or fs.exists("castle.new")) then done(n .. " other") return end
local h2 = fs.open(fs.combine(d, "castle.lua"), "r"); local text = h2.readAll(); h2.close()
if fs.exists("castle.lua") then fs.delete("castle.lua") end
local o = fs.open("castle.lua", "w"); o.write(text); o.close()
done(n .. (fs.getSize("castle.lua") < #text and " full" or " ok"))
]]
local RECREW = [[
if fs.exists("castlesetup.lua") or fs.exists("castlesetup") then return end
local d = fs.getDir(shell.getRunningProgram())
local h = fs.open(fs.combine(d, "number"), "r"); local n = h.readAll(); h.close()
local function done(t) local o = fs.open(fs.combine(d, "ok"), "w"); o.write(t); o.close(); os.shutdown() end
if not turtle then return end
local h2 = fs.open(fs.combine(d, "crew.lua"), "r"); local text = h2.readAll(); h2.close()
for _, v in ipairs(fs.list("")) do if not fs.isReadOnly(v) and not fs.isDir(v) and (v:match("^startup") or v:match("^castle") or v:match("^deep")) then fs.delete(v) end end
if fs.exists("crew.lua") then fs.delete("crew.lua") end
local o = fs.open("crew.lua", "w"); o.write(text); o.close()
if fs.getSize("crew.lua") < #text then done(n .. " full") return end
o = fs.open("startup.lua", "w"); o.write('shell.run("crew", "' .. n .. '")'); o.close()
os.setComputerLabel("castle" .. n)
done(n .. " ok")
]]
local FILE = CREWUP and "crew.lua" or "castle.lua"
local program                                   -- the new program, for castlesetup update and castlesetup crew
local function writeDisk(n)
  local path
  for _ = 1, 40 do path = disk.isPresent("bottom") and disk.hasData("bottom") and disk.getMountPath("bottom"); if path then break end sleep(0.25) end
  if not path then stop("The floppy in the drive under me doesn't open." .. AGAIN) end
  for _, q in ipairs({ { "startup.lua", ((CREWUP and RECREW or UPDATE and RENEW or INSTALL):gsub("WEB", function() return WEB end):gsub("PROG", MORE and "deep" or "castle"):gsub("PLAN", MORE and "deepplan" or "plan")) }, { "number", tostring(n) }, UPDATE and { FILE, program } or nil }) do local h = fs.open(fs.combine(path, q[1]), "w"); h.write(q[2]); h.close() end
  if fs.exists(fs.combine(path, "ok")) then fs.delete(fs.combine(path, "ok")) end
end
local function diskOk(n)
  local path = disk.getMountPath("bottom"); local p = path and fs.combine(path, "ok")
  if not p or not fs.exists(p) then return end
  local h = fs.open(p, "r"); local t = h.readAll(); h.close(); if t:match("^%d+") == tostring(n) then return t:match("%a+") end
end
local function flag(n) return fs.exists("setup." .. n) end
local function mark(n) local h = fs.open("setup." .. n, "w"); h.write("yes"); h.close() end
local function packUp()                         -- the drive comes along; the floppy falls out of it into me
  if under(DRIVE) then turtle.select(1); turtle.digDown() end
  if fs.exists("setup.drive") then fs.delete("setup.drive") end
end
local function slotX(n) if CREWUP and n > 32 then return 30 - n end return n * DIR end      -- 33 to 48 stand on the other side of the ME Bridge
local function fetchDrive()                     -- I was stopped while the drive stood in the row: get it first
  if not fs.exists("setup.drive") then return end
  local h = fs.open("setup.drive", "r"); local n, side = h.readAll():match("^(%d+) ?(%-?%d*)"); h.close(); n, side = tonumber(n), tonumber(side) or 1
  toY(UP); toX(slotX(n)); toZ(side); packUp(); home()
end
local function station(n)                       -- I'm at travel height with everything in me
  print("Turtle " .. FIRST + n .. " of " .. FIRST + CREW)
  toX(n * DIR)
  local fresh = not under(TURTLE)
  if fresh then
    if not find(TURTLE) then if flag("put" .. n) then fs.delete("setup.put" .. n) end home(); return end      -- not there after all: next round
    clear("d"); mark("put" .. n); turtle.select(find(TURTLE)); for _ = 1, 10 do if turtle.placeDown() then break end sleep(0.5) end turtle.select(1); if not under(TURTLE) then stop("I can't place turtle " .. FIRST + n .. "." .. AGAIN) end end
  if fresh or not flag("fed" .. n) then turtle.select(find(FURNACE)); turtle.dropDown(1); turtle.select(1); mark("fed" .. n) end
  toZ(1); if not under(DRIVE) then clear("d"); local h = fs.open("setup.drive", "w"); h.write(tostring(n)); h.close(); lay(DRIVE, "disk drive") end
  if not disk.isPresent("bottom") then turtle.select(find(DISK) or 1); turtle.dropDown(1); turtle.select(1) end
  local how
  for _ = 1, 5 do
    writeDisk(FIRST + n); toZ(0)
    peripheral.call("bottom", "shutdown"); sleep(0.5); peripheral.call("bottom", "turnOn"); sleep(2)
    for _ = 1, 120 do sleep(0.5); if not peripheral.call("bottom", "isOn") then break end end
    toZ(1); how = diskOk(FIRST + n)
    if how == "ok" then break end
    if how == "pick" then
      local i = find(PICK); if not i then toZ(1); packUp(); home(); stop("Turtle " .. FIRST + n .. " has no pickaxe. Put diamond pickaxes in the ME, one for each turtle without." .. AGAIN) end
      toZ(0); turtle.select(i); turtle.dropDown(1); turtle.select(1); toZ(1)
    end
  end
  packUp(); toZ(0)
  if how ~= "ok" then home(); stop("Turtle " .. FIRST + n .. (how == "web" and " can't download from GitHub." or how == "full" and " has too little room on its disk." or " didn't take the program.") .. " Send me a screenshot." .. AGAIN) end
  mark("turtle" .. n)
end
local function crew()
  fetchDrive()
  while true do
    local todo = {}; for n = 1, CREW do if not flag("turtle" .. n) then todo[#todo + 1] = n end end
    if #todo == 0 then return end
    -- six at a time: they don't stack
    home(); putBack({ TURTLE, FURNACE, DRIVE, DISK, PICK, COAL }); fuel(600)
    local batch = math.min(6, #todo)
    get(DRIVE, { "computercraft:disk_drive" }, 1, "disk drive"); get(DISK, { "computercraft:disk" }, 1, "floppy disk"); get(FURNACE, { "minecraft:furnace" }, batch, "furnaces")
    local new = 0; for i = 1, batch do if not flag("put" .. todo[i]) then new = new + 1 end end
    take(PICK, { "minecraft:diamond_pickaxe" }, 3); get(TURTLE, TURTLES, new, "turtles")
    toY(UP); for i = 1, batch do toY(UP); station(todo[i]) end
  end
end

---------------------------------------------------------------- 3: starting them, from the north side, the far end first, so nobody bumps into me
local function start()
  fuel(300); toY(UP); toX((CREW + 1) * DIR); toZ(-1); toY(0)
  local odd = {}
  for n = CREW, 1, -1 do
    toX(n * DIR); face(3); local there, b = turtle.inspect()
    if there and TURTLE(b.name) then peripheral.call("front", "turnOn") else odd[#odd + 1] = FIRST + n end
  end
  toX(0); toZ(0); mark("started")
  if #odd > 0 then print("Not on its spot: turtle " .. table.concat(odd, " ") .. " (maybe it's working already).") end
  print("All started. I'm done; you can take me away.")
end

---------------------------------------------------------------- castlesetup update
local function renew()
  for _ = 1, 10 do local r = http.get(WEB .. FILE); if r then program = r.readAll(); r.close(); if #program > 20000 then break end program = nil end print("I can't get " .. FILE .. " from GitHub. Trying again."); sleep(5) end
  if not program then stop("No " .. FILE .. " from GitHub. Try again later.") end
  local v = program:match('local V = "([%d.]+)"') or "?"
  local ALL = CREWUP and 48 or CREW; print("Giving the crew " .. FILE .. " " .. v .. ". About " .. (CREWUP and 25 or 15) .. " minutes.")
  fetchDrive(); home(); putBack({ FURNACE, DRIVE, DISK, COAL }); fuel(900)
  get(DRIVE, { "computercraft:disk_drive" }, 1, "disk drive"); get(DISK, { "computercraft:disk" }, 1, "floppy disk")
  local away, odd, side = {}, {}, -1           -- the drive goes on the pickaxe's side: a turtle can't see a block where its ender modem sits
  toY(UP)
  for n = 1, ALL do if not flag("new" .. v .. "-" .. n) then
    toY(UP); toZ(0); toX(slotX(n))
    if not under(TURTLE) then away[#away + 1] = n
    else
      print("Turtle " .. n)
      local how
      for try = 1, 6 do
        if try == 3 or try == 5 then toZ(side); packUp(); toZ(0); side = -side end
        toZ(side); if not under(DRIVE) then clear("d"); local h = fs.open("setup.drive", "w"); h.write(n .. " " .. side); h.close(); lay(DRIVE, "disk drive") end
        if not disk.isPresent("bottom") then turtle.select(find(DISK) or 1); turtle.dropDown(1); turtle.select(1) end
        writeDisk(n); toZ(0)
        peripheral.call("bottom", "shutdown"); sleep(0.5); peripheral.call("bottom", "turnOn"); sleep(1)
        for _ = 1, 60 do sleep(0.5); if not peripheral.call("bottom", "isOn") then break end end
        toZ(side); how = diskOk(n); if how then break end
      end
      packUp(); toZ(0)
      if under(TURTLE) then peripheral.call("bottom", "shutdown"); sleep(0.5); peripheral.call("bottom", "turnOn") end      -- without the floppy it starts its own program and carries on
      if how == "ok" then mark("new" .. v .. "-" .. n) else odd[#odd + 1] = n end
    end
  end end
  home(); putBack({})
  if #away > 0 then print("Not at home: turtle " .. table.concat(away, " ") .. ". Run me again when they are.") end
  if #odd > 0 then print("Didn't take it: turtle " .. table.concat(odd, " ") .. ". Look at its screen, or run me again.") end
  if #away + #odd == 0 then
    for _, f in ipairs(fs.list("")) do if f:match("^setup%.new") then fs.delete(f) end end
    print("All " .. ALL .. " have " .. FILE .. " " .. v .. ".")
  end
end

---------------------------------------------------------------- go
print("castlesetup " .. V)
if turtle.getFuelLevel() == "unlimited" then stop("Fuel is switched off here; the crew can't work without it.") end
if os.setComputerLabel then os.setComputerLabel("setup") end
while not dock() do
  print(me and "I can't see the ME Bridge. It belongs right beside the modem under me." or "I must stand on a full-block wired modem that is switched on: right-click it so it turns RED."); print("Then press a key."); waitKey()
end
if MORE then                                      -- is my modem joined to the first row?
  while true do
    local others = 0; for _, n in ipairs(peripheral.wrap("bottom").getNamesRemote()) do if n:match("^turtle_") then others = others + 1 end end
    if others >= 20 then break end
    print("I only see " .. others .. " turtles over the cable. The crew must be home, and my modem must be joined to the first row: put wired modem blocks or networking cable under or round the ME Bridge. Then press a key."); waitKey()
  end
end
if UPDATE then fuel(300); compass(); renew(); return end
if flag("started") then print("The crew has been started already. To set up again from scratch: rm setup.*  and run me again."); return end
putBack({ TURTLE, FURNACE, DRIVE, DISK, PICK, COAL, BARREL, MODEM })
if not flag("list") then
  local n = ROW
  shopping({ { TURTLE, TURTLES, CREW, "turtles" }, { MODEM, { "computercraft:wired_modem_full" }, n, "full-block wired modems" }, { BARREL, { "minecraft:barrel" }, n, "barrels" }, { FURNACE, { "minecraft:furnace" }, n, "furnaces" },
    { DRIVE, { "computercraft:disk_drive" }, 1, "disk drive" }, { DISK, { "computercraft:disk" }, 1, "floppy disk" }, { COAL, { "minecraft:coal" }, 500, "coal" } })
  mark("list")
end
fuel(600); compass()
if not flag("strip") then strip(); putBack({ FURNACE, DRIVE, DISK, COAL }); mark("strip") end
if not flag("modems") then modemsOn(); mark("modems") end
crew(); home(); putBack({})
print(MORE and "TURTLES 33 TO 48 READY. Press a key: they switch on and wait for the 5x5." or "ALL " .. CREW .. " READY. Press a key to START.")
waitKey(); start()
