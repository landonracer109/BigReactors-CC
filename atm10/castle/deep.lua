-- deep: one turtle of the crew that digs the 5x5 under the castle and finishes it in the castle's look. Runs after the castle is done.
--   deep <number>     first start, on my home spot
--   deep              carry on (startup does this by itself)
-- Four jobs: digging (the ring round the 3x3), drying, building (floors, ceilings, the tall room), finishing (walls, and the old 3x3 from y 4 up).
-- After each one everybody waits for everybody, then the next one starts by itself. Only the walls start while up to 6 turtles still build: what is near their rows waits.
-- In the old 3x3 from y 3 up I swap deepslate tiles, stone bricks and glowstone in floors and ceilings, and dig nothing else. Whatever stands
-- or hangs on a block keeps that block. There I only fly through air, and I never hit anybody.
-- I stand on a wired modem. On the same modems: the ME Bridge. From it I take blocks and coal, and I hand in what I dig.
-- I carry a trash can, if the ME has one (while building and finishing too): stone the ME has plenty of goes in there, so I needn't fly home. Ores never do.
-- Slot 16 holds one furnace: placed, it shows me which way I'm facing. Where I am I know from my fuel: every move costs 1.
-- Never move me by hand; to start over from home: rm deep.*  is NOT enough (it would take deep.lua too): rm deep.state  then deep <number>
local V = "2.3"
if not KEEPER then
  local args, keep, FROM = { ... }, {}, "https://raw.githubusercontent.com/landonracer109/BigReactors-CC/atm10/atm10/castle/deep.lua"
  -- stop: every move, dig and placing waits. home: at the next spot I fly home and rest there. Kept on disk, so a restart changes nothing
  if fs.exists("deep.order") then local q = fs.open("deep.order", "r"); local w = q.readLine(); q.close(); keep.order = (w == "stop" or w == "home") and w or nil end
  if fs.exists("deep.part") then local q = fs.open("deep.part", "r"); keep.part = tonumber(q.readLine()); keep.dry = q.readLine() == "dry"; q.close() end      -- how far we may go: the loaders for this part are in place
  keep.hear = function(o)
    if not keep.n then return end
    local p = tonumber(o.part); if p and (p ~= keep.part or (o.dry == true) ~= keep.dry) then keep.part, keep.dry = p, o.dry == true; pcall(function() local q = fs.open("deep.part", "w"); q.writeLine(("%d"):format(p)); if keep.dry then q.writeLine("dry") end q.close() end) end
    local want = o.act == "stop" and "stop" or o.act == "home" and "home" or nil
    if not want and type(o.on) == "table" then want = "home"; for _, n in pairs(o.on) do if n == keep.n then want = nil end end end
    if want == keep.order then return end
    keep.order = want; pcall(function() if want then local q = fs.open("deep.order", "w"); q.writeLine(want); q.close() elseif fs.exists("deep.order") then fs.delete("deep.order") end end)
  end
  keep.hold = function(what, text, each)
    local at = -1e9
    while keep.order == what do
      if os.clock() - at > 20 then at = os.clock(); if keep.status then keep.status(text) end if each then each() end end
      sleep(1)
    end
  end
  local function listen()
    local timer = os.startTimer(0)
    while true do
      local e, a, ch, _, m = os.pullEvent()
      if e == "timer" and a == timer then
        for _, s in ipairs({ "bottom", "left", "right" }) do if peripheral.getType(s) == "modem" then pcall(peripheral.call, s, "open", 4473) end end
        timer = os.startTimer(10)
      elseif e == "modem_message" and ch == 4473 and type(m) == "table" and type(m.order) == "table" then keep.hear(m.order) end
    end
  end
  local hands = setmetatable({}, { __index = turtle })
  for _, k in ipairs({ "forward", "back", "up", "down", "dig", "digUp", "digDown", "place", "placeUp", "placeDown" }) do
    local act = turtle[k]; hands[k] = function(...) if keep.order == "stop" then keep.hold("stop", "Stopped by the button") end return act(...) end
  end
  local h = fs.open("deep.lua", "r"); local text = h.readAll(); h.close()
  local run = assert(load(text, "@deep.lua", "t", setmetatable({ KEEPER = keep, turtle = hands }, { __index = _ENV }))); text = nil
  local ok, e
  parallel.waitForAny(function() ok, e = xpcall(function() run((table.unpack or unpack)(args)) end, function(e) if e == "" or e == "Terminated" then return e end return tostring(e) .. (debug and debug.traceback and "\n" .. debug.traceback() or "") end) end, listen)
  if ok then return end
  if e == "Terminated" then printError(e); return end
  if e == "" then                      -- I stopped on purpose, stop() has printed why
    while keep.tell and not args[1] do keep.tell(keep.said); sleep(20) end
    return
  end
  local times, now, first = {}, os.epoch("utc") / 1000, e:match("^[^\n]*"); printError(first)
  pcall(function()
    if fs.exists("deep.crash") then local q = fs.open("deep.crash", "r"); for w in (q.readLine() or ""):gmatch("%d+") do if now - w < 3600 then times[#times + 1] = w end end q.close() end
    times[#times + 1] = ("%.0f"):format(now); local q = fs.open("deep.crash", "w"); q.writeLine(table.concat(times, " ")); q.writeLine(e); q.close()
  end)
  if not keep.tell and #times < 3 then sleep(10); os.reboot(); return end
  local much = #times >= 3 and 600 or 10      -- three times in an hour: every 10 minutes one more try, with a newer program if there is one
  for _ = 1, much / 10 do if keep.tell then keep.tell("Crashed" .. (much > 10 and " " .. #times .. " times" or "") .. ": " .. first, e) end sleep(10) end
  if much > 10 then pcall(function()
    local r = http.get(FROM); if not r then return end
    local t = r.readAll(); r.close(); local v = tonumber(t:match('\nlocal V = "([%d.]+)"')); if not v or v <= tonumber(V) or not load(t) then return end
    local q = fs.open("deep.new.lua", "w"); q.write(t); q.close(); if fs.getSize("deep.new.lua") < #t then fs.delete("deep.new.lua"); return end
    fs.delete("deep.lua"); fs.move("deep.new.lua", "deep.lua")
  end) end
  os.reboot(); return
end
local ROOMS, PARTS, OPEN = { 54, 44, 34, 24, 4, -6, -56 }, { 54, 44, 34, 24, 4, -6, -24, -42, -56 }, { [-24] = true, [-42] = true }      -- for the digging the tall room is cut in three; no floor between those parts
local FLOORS, CAP = ROOMS, 63
local own, away, enter, leave                          -- my own plan (plan is the strip I'm working on)
local HOME_Y, HZ, FURN, LANE = CAP + 1, -16, 16, 100        -- home row z -16, see HX; lanes at y 100 (out) and 102 (back)
local STRIPX = -32                                          -- the free column west of the castle
local SH, LOW, WIDE = 79, 0, 80                              -- digging: my shaft is column SH (x -32), column 0 the far end; set from the plan
local CHANNEL = 4471
local DX, DZ = { [0] = -1, 0, 1, 0 }, { [0] = 0, -1, 0, 1 } -- 0 west, 1 north, 2 east, 3 south
local NAMES = { west = 0, north = 1, east = 2, south = 3 }
local JOBS = { "?", "digging", "drying", "building", "finishing" }
local FILL, ROCK, COAL, FLUID, mine, st, x, y, z, f, plan, going, HX, J, wetJob, setFloors, SWAP, swapping, zone, castle, noDig, noPut, pick, save, jn, less, items, note, here, stop, wired, air, modems, told, ops, tally, tallyAt, tell, say, look, dig, put, hit, SIDE, at, face, jl, trouble, sentAt
do
local function set(s, t) t = t or {}; for n in s:gmatch("%S+") do t[n:find(":") and n or "minecraft:" .. n] = true end return t end
FILL = set("cobblestone cobbled_deepslate dirt regions_unexplored:peat_dirt")
ROCK = set("stone deepslate granite diorite andesite tuff calcite dirt coarse_dirt rooted_dirt clay basalt smooth_basalt dripstone_block bedrock cobblestone cobbled_deepslate obsidian sculk grass_block mud mossy_cobblestone stone_bricks deepslate_tiles glowstone create:asurine create:crimsite create:limestone create:ochrum create:scorchia create:scoria create:veridium mekanism:block_salt powah:dry_ice mysticalagriculture:soulstone regions_unexplored:peat_dirt regions_unexplored:peat_grass_block")
COAL = set("coal charcoal")
FLUID = set("water lava")
-- what I never dig: machines, cables, chests, computers, other turtles
local KEEP = { "^ae2:", "^appflux", "^appmek", "^extendedae", "^advanced_ae", "^megacells", "^computercraft:", "^advancedperipherals:", "^mekanism", "^bigreactors", "^pylons:", "^draconicevolution", "^powah:", "^enderio:", "^industrialforegoing:", "^torchmaster:", "^mysticalag", "^elevatorid", "^functionalstorage", "^sophisticated", "^oritech:", "^modern_industrialization", "^ironfurnaces", "^flux", "^xnet", "^pipez", "^laserio", "^immersive", "^create", "^botany", "^farmingforblockheads",
  "chest$", "barrel", "hopper", "shulker", "furnace$", "smoker$", "anvil", "beacon", "enchanting", "crafting_table", "spawner", "_bed$", "cable", "conduit", "pipe", "dispenser", "dropper", "brewing" }
function mine(n)
  if ROCK[n] then return true end
  if n:match("[^c]ore$") or n:match("^ae2:sky_stone_block") or n:match("raw_[%a_]*block$") or n:match("[^c]ore_") then return true end
  for _, p in ipairs(KEEP) do if n:match(p) then return false end end
  return true
end

-- st                            -- saved: n, crew, stage (200 digging, 300.. drying in rounds, 400 building, 500 finishing), room, pass, phase, idx, try, off, skipped ...
-- x, y, z, f                    -- plot coordinates, 0 0 = north-west corner of the old rooms
-- plan                          -- za, rows, far, first, last, wall, near, B
going = false
function HX() return st.n <= 32 and st.n - 1 or 29 - st.n end      -- my home: 1 to 32 at x 0 to 31, 33 to 48 west of the ME Bridge at x -4 to -19
function J() return math.floor(st.stage % 1000 / 100) end
function P() return st and math.floor(st.stage / 1000) or 0 end         -- 0 while digging, then part 1 to 3
EDGE = { { -16, 15 }, { 16, 47 }, { 48, 63 } }              -- the rows of each part
function crewOf(p, n)                                       -- which strip of that part turtle n has, nil: none. The same as in plan.js and on the status page
  if p == 2 then return n <= 16 and n or n >= 33 and n <= 45 and n - 16 or nil end
  return n <= (p == 1 and 32 or p == 3 and 48 or 0) and n or nil
end
function planFile() return P() > 0 and crewOf(P(), st.n) and "deep.plan" .. P() or "deep.plan" end
function wetJob() return J() == 2 or J() == 3 end
function drip(b) local e = P() > 0 and P() < 3 and EDGE[P()][2]; return e and z > e - 10 and b.state and (b.state.level or 0) ~= 0 end
function lowFuel() return P() > 0 and 1300 or 700 end
function setFloors() FLOORS = wetJob() and PARTS or ROOMS end
-- off limits. swapping: only while I exchange one floor or ceiling block of the old rooms
SWAP, swapping = set("deepslate_tiles stone_bricks glowstone"), false
function zone(a, b, c) return a >= 0 and a < 48 and c >= 0 and c < 48 and b > 2 and b < CAP or a >= 0 and a < 48 and c >= 0 and c < 48 and b == 2 and J() < 4 end
function castle(a, b, c) return b >= CAP and a > STRIPX and c > HZ end
function noDig(a, b, c, name) if castle(a, b, c) or b == CAP and c == HZ and a > STRIPX then return true end return zone(a, b, c) and not (swapping and SWAP[name]) end
function noPut(a, b, c) return castle(a, b, c) or zone(a, b, c) and not swapping end

---------------------------------------------------------------- files
local slotNow
function pick(i) if slotNow ~= i then turtle.select(i); slotNow = i end end      -- select takes a game tick, so only when it changes something
function save()
  local h = fs.open("deep.new", "w"); h.write(textutils.serialize(st)); h.close()
  if fs.exists("deep.state") then fs.delete("deep.state") end
  fs.move("deep.new", "deep.state")
end
jl, jn, less = nil, 0, 0
function items() local n = 0; for i = 1, FURN - 1 do local d = turtle.getItemDetail(i); if d then n = n + d.count + (COAL[d.name] and 4 * d.count or 0) end end return n end   -- a kind of fingerprint of what's in me
function note(tag, a, b, c, d)
  if jn > 3000 then
    if jl then jl.close() end
    if fs.exists("deep.log") then if fs.exists("deep.old") then fs.delete("deep.old") end fs.move("deep.log", "deep.old") end
    jl, jn = nil, 0
  end
  jl = jl or fs.open("deep.log", "a")
  jl.writeLine(table.concat({ tag, a, b, c, d, st.stage, st.room + 100 * (st.strip or 0), st.pass, st.phase, st.idx, st.try, items() - less }, " ")); jl.flush(); jn = jn + 1
end
function here() note("P", turtle.getFuelLevel(), x, y, z) end
function stop(t) KEEPER.said = t; printError(t); error("", 0) end

---------------------------------------------------------------- talking
-- wired, air
function modems()
  wired, air = nil, nil
  for _, s in ipairs({ "bottom", "left", "right", "front", "back", "top" }) do
    if peripheral.getType(s) == "modem" then
      local m = peripheral.wrap(s)
      if m.isWireless() then air = m elseif m.getNameLocal() then wired = m end
    end
  end
end
told, trouble, sentAt, ops = nil, nil, -1e9, nil
local function progress()
  if wetJob() then
    local done = (st.room - 1) * 100 + math.min(95, (st.pass - 1) * 100 / 7)
    if st.strip then return 1, 1 end
    return J() < 4 and (st.passN or done), st.passN and (st.passOf or 53) or #FLOORS * 100
  end
  return st.idx, ops and #ops or 1
end
tally, tallyAt = nil, -1e9          -- see further down
function tell(now)
  if not (wired or air) or not now and os.clock() - sentAt < 8 then return end
  sentAt = os.clock()
  local a, b = progress()
  local m = { union = st.union, found = st.found, castle = V, deep = true, n = st.n, crew = st.crew, stage = st.stage, idle = st.idle, done = a, of = b, x = x, y = y, z = z, fuel = turtle.getFuelLevel(), msg = told, bad = trouble, skipped = st.skipped, room = st.room, strip = st.strip, board = st.board, also = st.also, crash = KEEPER.crash, held = KEEPER.order, dug = st.dug, wets = st.wets, late = st.late }
  if tally and sentAt - tallyAt > 45 then tallyAt = sentAt; m.put, m.bag = tally() end
  if air then air.transmit(CHANNEL, CHANNEL, m) end
  if wired and x == HX() and y == HOME_Y and z == HZ then wired.transmit(CHANNEL, CHANNEL, m) end      -- only at home: anywhere else another turtle may be below me
end
KEEPER.status = function(t)             -- says it once, without forgetting what I was saying
  local a, b = told, trouble; told, trouble = t, nil; pcall(tell, true); told, trouble = a, b
end
KEEPER.tell = function(t, all)         -- for the part above that catches my crashes
  pcall(function()
    if not st or not st.n or not st.stage then return end
    modems(); tally, told, trouble, KEEPER.crash = nil, t, true, all or t
    if not x and fs.exists("deep.log") then local h = fs.open("deep.log", "r"); for l in h.readLine do local a, b, c = l:match("^P %S+ (%S+) (%S+) (%S+)"); if a then x, y, z = tonumber(a), tonumber(b), tonumber(c) end end h.close() end
    tell(true)
  end)
end
function say(t, bad)                 -- bad: somebody has to look at me
  trouble = bad or nil
  if t ~= told then told = t; print(t); tell(true) else tell() end
end

---------------------------------------------------------------- moving and digging
look = { f = turtle.inspect, u = turtle.inspectUp, d = turtle.inspectDown }
dig = { f = turtle.dig, u = turtle.digUp, d = turtle.digDown }
put = { f = turtle.place, u = turtle.placeUp, d = turtle.placeDown }
hit = { f = turtle.attack, u = turtle.attackUp, d = turtle.attackDown }
SIDE = { f = "in front of me", u = "above me", d = "below me" }
function at() local h = HX() - x; return (x == HX() and "" or math.abs(h) .. (h > 0 and " west, " or " east, ")) .. (z - HZ) .. " south and " .. math.abs(y - HOME_Y) .. (y >= HOME_Y and " above" or " below") .. " my home spot" end
function face(w)
  while f ~= w do
    if (f + 1) % 4 == w then turtle.turnRight(); f = (f + 1) % 4 else turtle.turnLeft(); f = (f + 3) % 4 end
  end
end
end
local function is(want, name) if type(want) == "table" then return want[name] end return want == name end
local function find(want, keep) for i = 1, FURN - 1 do local d = turtle.getItemDetail(i); if d and is(want, d.name) and d.count > (keep or 0) then return i, d.count end end end
local function have(want) local n = 0; for i = 1, FURN - 1 do local d = turtle.getItemDetail(i); if d and is(want, d.name) then n = n + d.count end end return n end
local function free() local n = 0; for i = 1, FURN - 1 do if turtle.getItemCount(i) == 0 then n = n + 1 end end return n end
local restock
local function roomOf(h) if h > CAP then return 0 end for r, s in ipairs(FLOORS) do if h > s or h == s and OPEN[s] then return r end end return #FLOORS end
local function found(h) local q = roomOf(h or y)
  if q > 0 and st.strip then local w = st.strip .. ":" .. q .. ";"; if not (";" .. (st.also or "")):find(";" .. w, 1, true) then st.also = (st.also or "") .. w; save() end return end
  if q > 0 and not (st.found or ""):find(" " .. q .. " ", 1, true) then st.found = (st.found or " ") .. q .. " "; save(); if os.getenv then print("WET " .. q .. " at " .. x .. " " .. y .. " " .. z) end end end   -- rooms with water, for the drying
local function damp() found(); if not st.damp then st.damp = true; save() end end
local function wetHere() found(); if not st.wet then st.wet = true; st.damp = true; save() end end
local function spot(s) if s == "f" then return x + DX[f], y, z + DZ[f] end return x, y + (s == "u" and 1 or -1), z end
local function fill(s)                -- one filler block on that side
  local i = find(FILL)
  if not i then
    if going or not wetJob() then return false end
    restock("cobblestone"); i = find(FILL)
  end
  if noPut(spot(s)) then return false end
  pick(i); local ok = put[s](); pick(1); return ok
end
-- digs that side empty; false and why when I can't. While digging the rooms, water and lava sources are plugged and dug away.
waited = 0
local function clear(s)
  if P() == 3 and not look[s]() then waited = 0 end
  local plugs = 0
  for _ = 1, 60 do
    local there, b = look[s]()
    if not there then return true end
    local a0, b0, c0 = spot(s); if not b.name:match("turtle") and not FLUID[b.name] and noDig(a0, b0, c0, b.name) then return false, b.name .. " (off limits)" end
    if FLUID[b.name] then
      if drip(b) then return true end
      if J() == 3 then wetHere() end
      if J() == 5 or not (b.state and b.state.level == 0) or y > CAP then return true end
      if wetJob() then wetHere() end; plugs = plugs + 1
      if plugs > 2 or not fill(s) then return true end      -- it keeps coming back: the layer gets packed later
    elseif b.name == "minecraft:bubble_column" then if not wetJob() then return true end wetHere(); if not fill(s) then return true end
    elseif b.name == "trashcans:item_trash_can" and P() == 3 and waited < 60 then waited = waited + 1; return false, "another turtle", true      -- the can of somebody who shares my shaft
    elseif b.name:match("^computercraft:turtle") then return false, "another turtle", true
    elseif not mine(b.name) then return false, b.name
    else
      pick(1); local ok, why = dig[s]()
      if not ok and look[s]() then hit[s](); local _, c = look[s](); if c and c.name == b.name and _ then return false, b.name .. " (" .. tostring(why) .. ")" end end
      if ok and J() == 2 and (s == "d" or s == "u" and st.phase == "dig" and st.pass > 1) then return true end      -- nothing can drop in there
      if s ~= "d" then sleep(0) end      -- gravel may drop in
    end
  end
  return false, "falling blocks"
end
local stays, round, soft            -- see skirting, further down
local function step(s)                -- one block f, u or d; false: something stays in my way
  local go = s == "f" and turtle.forward or s == "u" and turtle.up or turtle.down
  local nx, ny, nz = x, y, z
  if s == "f" then nx, nz = x + DX[f], z + DZ[f] elseif s == "u" then ny = y + 1 else ny = y - 1 end
  note("M", nx, ny, nz, turtle.getFuelLevel())
  local tries, was = 0, nil
  if wetJob() and ny < CAP then local there, b = look[s](); if there and FLUID[b.name] and not drip(b) and (J() == 3 or b.state and b.state.level == 0) then found(ny); if fill(s) then clear(s) end
    elseif there and s == "f" and mine(b.name) and not noDig(nx, ny, nz, b.name) then pick(1); dig[s]() end end   -- I'd fly right through it
  while true do
    local ok, why = go()
    if ok then break end
    tries = tries + 1
    if turtle.getFuelLevel() == 0 then
      local i = find(COAL); if i then pick(i); turtle.refuel(); pick(1); here(); note("M", nx, ny, nz, turtle.getFuelLevel()) else say("Out of fuel: put coal in me.", true); sleep(5) end
    else
      local can, what, crew = clear(s)
      if crew then if polite and tries > 3 then return nil end sleep(0.4)
      elseif not can and stays(what, nx, ny, nz) then if was then say(was) end return false
      elseif not can then was = was or told; say(what .. " is in my way, " .. SIDE[s] .. ". I'm " .. at() .. ". Take it away and I carry on.", true); sleep(3)
      else hit[s]() end
      if tries > 40 then was = was or told; say("I can't move (" .. tostring(why) .. "). I'm " .. at() .. ". Still trying; are the chunks loaded?", true); sleep(3) end
    end
  end
  x, y, z = nx, ny, nz; here()
  if was then say(was) else tell() end
  return true
end
local function toX(tx) while x ~= tx do face(tx < x and 0 or 2); if not step("f") and not round(tx, y, z) and soft then return end end end
local function toZ(tz) while z ~= tz do face(tz < z and 1 or 3); if not step("f") and not round(x, y, tz) and soft then return end end end
local function toY(ty)
  if P() == 3 and x == STRIPX and own and z == own.za and ty > y then
    while y < ty do polite = true; local ok = step("u"); if ok == nil then aside() elseif not ok and not round(x, ty, z) and soft then polite = false; return end polite = false end
    return
  end
  while y ~= ty do if not step(ty > y and "u" or "d") and not round(x, ty, z) and soft then return end end end

---------------------------------------------------------------- underground my piece is 16 deep: u counts away from the old rooms, v along them
local function U() return plan.far - x end
local function VV() return z end
local function toU(t) toX(plan.far - t) end
local function toV(t) toZ(t) end
local function faceF(w) face(({ [0] = 2, 1, 0, 3 })[w]) end   -- 0 to the far end (east), 2 away from it, 1 and 3 along
---------------------------------------------------------------- flying: out at 100, back at 102. In one job everybody goes the same way round, so nobody meets head-on
local function post() return STRIPX, own.za end      -- where my own column is
HIGH = 254
local function flyOut()
  local px, pz = post()
  if x == px and z == pz then return end
  if P() > 1 then
    toY(HIGH); if z ~= pz then toX(0); toZ(pz) end
    toX(px); return
  end
  if z == HZ and x ~= px then toY(LANE); toX(px) end      -- also when a restart caught me on the way home, two higher: only at the west edge is the way south free
  if z ~= pz then toY(LANE); toZ(pz) end
end
local function flyHome()                    -- from my column, or somewhere on the way
  if P() > 1 then
    if not (x == HX() and z == HZ) then toY(HIGH + 2); if z ~= HZ then toX(0); toZ(HZ) end toX(HX()) end
  elseif not (x == HX() and z == HZ) then
    if z ~= HZ then toY(LANE + 2); toZ(HZ) end
    if x ~= HX() then toY(LANE + 2); toX(HX()) end
  end
  toY(HOME_Y)
end
local onWay, bridge, dock, ask, burn, unload, short, take, need, fuelUp, gear, roomTop, passes, B, spotKey
do
function onWay() return y > CAP end

---------------------------------------------------------------- the ME: straight through the modem under me
-- bridge
function dock()
  local try = 0
  while true do
    modems(); bridge = peripheral.find("me_bridge"); try = try + 1
    if not (wired and bridge) and try <= 12 then sleep(0.25)
    elseif not wired then say("I need the wired modem under me, switched on: right-click it so it turns red.", true); sleep(3)
    elseif not bridge then say("I can't see the ME Bridge. Right-click the modem that touches it, so it turns red.", true); sleep(3)
    else return wired.getNameLocal() end
  end
end
function ask(what, ...) local ok, n, why = pcall(bridge[what], ...); return ok and tonumber(n) or 0, ok and why or n end
function burn(limit)            -- only 16 or more at once: my fuel level tells me where I was
  for i = 1, FURN - 1 do
    local d = turtle.getItemDetail(i)
    if d and COAL[d.name] and d.count >= 16 and turtle.getFuelLevel() < limit then
      local n = math.max(16, math.min(d.count, math.ceil((limit - turtle.getFuelLevel()) / 80)))
      pick(i); note("H", turtle.getFuelLevel(), n, 0, 0)
      if turtle.refuel(n) then here() end
    end
  end
  pick(1)
end
function unload(keep)           -- hand in everything that isn't in keep; keep = name -> how many may stay
  local me, miss = dock(), 0
  while true do
    local left, stay = {}, {}
    for i = 1, FURN - 1 do local d = turtle.getItemDetail(i); if d then
      local n = math.max(0, math.min(d.count, (keep[d.name] or 0) - (stay[d.name] or 0))); stay[d.name] = (stay[d.name] or 0) + n
      if d.count > n then left[d.name] = (left[d.name] or 0) + d.count - n end end end
    local name = next(left); if not name then return end
    local moved = 0; for k, n in pairs(left) do moved = moved + ask("importItem", me, { name = k, count = n }) end
    miss = moved == 0 and miss + 1 or 0
    if miss > 4 then say("The ME doesn't take my " .. name:gsub("^.*:", "") .. ". Is it full, or is the ME Bridge without power?", true); sleep(5); me = dock() end
  end
end
function short(k) return k == COAL and "coal" or k == FILL and "cobblestone" or (k:gsub("^.*:", ""):gsub("_", " ")) end
function take(want, n)          -- up to n of it from the ME; how many I have then
  local me, got = dock(), have(want)
  for _, name in ipairs(type(want) == "table" and (want == COAL and { "minecraft:coal", "minecraft:charcoal" } or { "minecraft:cobblestone", "minecraft:cobbled_deepslate" }) or { want }) do
    while got < n do local k = ask("exportItem", me, { name = name, count = math.min(64, n - got) }); if k <= 0 then break end got = got + k end
  end
  return got
end
function need(want, n, least)   -- waits until I have at least that many
  while true do
    local got = take(want, n); if got >= least then return got end
    say("Waiting for " .. short(want) .. ": I have " .. got .. ", I need " .. least .. ".", true); sleep(10)
  end
end
function fuelUp(low, top)
  burn(top or 6000)
  while turtle.getFuelLevel() < low do need(COAL, 64, 16); burn(top or 6000) end
end
function gear()                 -- an ender modem for my free side, when the ME has one
  if air or st.gear then return end
  local MODEM = { ["computercraft:wireless_modem_advanced"] = true, ["computercraft:wireless_modem_normal"] = true }
  local i = find(MODEM); if not i then take("computercraft:wireless_modem_advanced", 1); i = find(MODEM) end
  if not i then return end
  for _, s in ipairs({ "left", "right" }) do
    local equip = s == "left" and turtle.equipLeft or turtle.equipRight
    pick(i); equip()
    if turtle.getItemCount(i) == 0 then break end      -- that side was free
    equip()                                             -- my pickaxe is there: put it back
  end
  pick(1); st.gear = true; save(); modems()
end

---------------------------------------------------------------- job 1: digging, room by room, top to bottom
function roomTop(r) return (r == 1 and CAP or FLOORS[r - 1]) - 1 end
function passes(r)              -- centre layer, dig above, dig below; the last one stands on the floor
  local t, s, out = roomTop(r), FLOORS[r], {}
  if r == 1 then out[1] = plan.za == HZ and { c = t - 1, cap = true } or { c = t, d = true, cap = true }; t = t - 2 end
  while t - s > 2 do
    if t - s >= 5 then out[#out + 1] = { c = t - 1, u = true, d = true }; t = t - 3
    elseif t - s == 4 then out[#out + 1] = { c = t, d = true }; t = t - 2
    else out[#out + 1] = { c = t }; t = t - 1 end
  end
  out[#out + 1] = { c = s + 1, u = true, d = OPEN[s], floor = not OPEN[s] }
  return out
end
-- skirting: what I may not break I remember and go round, inside my own strip and room. A spot I can't get to is left out (soft), anywhere else I wait
B = {}
function spotKey(a, b, c) return ((b + 60) * 100 + c + 20) * 100 + a + 40 end
local function spotOf(k) local a = k % 100 - 40; local r = (k - a - 40) / 100; local c = r % 100 - 20; return a, (r - c - 20) / 100 - 60, c end
local function box()
  if not plan or J() < 2 or J() > 4 or y > CAP then return end
  local r, edge = roomOf(y), st.phase == "pack" and P() == 0
  if wetJob() and FLOORS[st.room] and y >= FLOORS[st.room] and y <= roomTop(st.room) then r = st.room end      -- also right on the line between the parts of the tall room
  if J() == 4 and plan.lo then return plan.lo, plan.hi, FLOORS[r] + (OPEN[FLOORS[r]] and 0 or 1), roomTop(r) end
  return plan.za - (edge and plan.first and 1 or 0), plan.za + plan.rows - 1 + (edge and plan.last and 1 or 0), FLOORS[r] + (OPEN[FLOORS[r]] and 0 or 1), roomTop(r) - (r == 1 and plan.za == HZ and 1 or 0)
end
local function inside(a, b, c, za, zb, lo, hi)
  if a < STRIPX or b < lo or b > hi then return false end
  if J() == 4 then                    -- building: the old wall is mine as well, and the way to it; and never along a ceiling, that may be done already
    if c == plan.wall then return a >= -1 and a <= 48 end
    local r = roomOf(b); local o = ops and ops[st.idx + 1]
    if a ~= -1 and b > (r == 1 and 60 or r == #FLOORS and ((y == -7 or o and o[2] == -7) and -7 or -8) or roomTop(r) - 2) then return false end
    if plan.wall ~= 99 and a >= -1 then za, zb = math.min(za, plan.wall), math.max(zb, plan.wall) end
    return a <= (b < 2 and 47 or plan.far == -2 and -1 or plan.far) and c >= za and c <= zb
  end
  return a <= plan.far and c >= za and c <= zb
end
stays = function(what, a, b, c)
  local za, zb, lo, hi = box(); if not za or what:find("off limits", 1, true) or mine(what:match("^[^ ]+")) and not what:find("nbreakable", 1, true) or what == "falling blocks" then return false end
  if not inside(a, b, c, za, zb, lo, hi) then return false end
  local k = spotKey(a, b, c); if not B[k] then B[k] = what; print("I go round " .. what .. " at " .. a .. " " .. b .. " " .. c) end
  return true
end
local SIX = { { 0, 1, 0, "u" }, { 0, -1, 0, "d" }, { 1, 0, 0, 2 }, { -1, 0, 0, 0 }, { 0, 0, 1, 3 }, { 0, 0, -1, 1 } }
round = function(tx, ty, tz)          -- true: I'm there
  local za, zb, lo, hi = box(); local goal = spotKey(tx, ty, tz)
  for _ = 1, 40 do
    local start = spotKey(x, y, z); if start == goal then return true end
    if not za or B[goal] then break end
    local from, Q, i = { [goal] = goal }, { goal }, 1      -- from the goal to me, so I can just follow it
    while Q[i] and not from[start] do
      local k = Q[i]; i = i + 1; local a, b, c = spotOf(k)
      for _, d in ipairs(SIX) do
        local a2, b2, c2 = a + d[1], b + d[2], c + d[3]; local k2 = spotKey(a2, b2, c2)
        if not from[k2] and not B[k2] and (k2 == start or inside(a2, b2, c2, za, zb, lo, hi)) then from[k2] = k; Q[#Q + 1] = k2 end
      end
    end
    if not from[start] then break end
    local ok = true
    while ok and spotKey(x, y, z) ~= goal do
      local a, b, c = spotOf(from[spotKey(x, y, z)])
      if b ~= y then ok = step(b > y and "u" or "d") else face(a > x and 2 or a < x and 0 or c > z and 3 or 1); ok = step("f") end
    end
  end
  if x == tx and y == ty and z == tz then return true end
  if not soft then say((B[goal] or "Something") .. " is in my way near " .. tx .. " " .. ty .. " " .. tz .. ". I'm " .. at() .. ". Take it away and I carry on.", true); sleep(3); B = {} end
  return false
end
end
local function reach(cu, ty, cv)      -- to that spot of my strip; false: something stands on it, or all around it
  local tx = plan.far - cu; if B[spotKey(tx, ty, cv)] then return false end
  soft = true
  if VV() ~= cv and U() ~= cu then toV(cv) end
  toU(cu); toV(cv); toY(ty)
  local ok = round(tx, ty, cv); soft = false; return ok
end
local function beside(p, cu, cv)      -- something stands on a spot of this layer: dig above and below it all the same
  local px, pz = x, z; soft = true
  if p.u then round(plan.far - cu, p.c + 1, cv) end
  if p.d then round(plan.far - cu, p.c - 1, cv) end
  round(px, p.c, pz); soft = false
end
-- every other layer of a strip with an odd number of rows is dug on the way back, so I never fly back empty
local function flipped() return st.phase == "dig" and plan.rows % 2 == 1 and st.pass % 2 == 0 end
local function cellOf(i)              -- zigzag rows from my shaft
  if flipped() then i = WIDE * plan.rows - 1 - i end
  local r = math.floor(i / WIDE); local k = i % WIDE
  return (r % 2 == 0) and SH - k or LOW + k, plan.za + r, r
end
local function wallList(r)
  local L, lo, hi, za, rows = {}, FLOORS[r] + (OPEN[FLOORS[r]] and 0 or 1), roomTop(r), plan.za, plan.rows
  local function col(cx, cz, w) local hi = plan.za == HZ and r == 1 and cx ~= SH and hi - 1 or hi; local a, b, d = lo, hi, 1; if #L > 0 and L[#L][2] - lo > hi - L[#L][2] then a, b, d = hi, lo, -1 end for yy = a, b, d do L[#L + 1] = { cx, yy, cz, w } end end
  for i = 0, rows - 1 do col(SH, za + i, 2) end
  if plan.last then for cx = SH, LOW, -1 do col(cx, za + rows - 1, 3) end end
  for i = rows - 1, 0, -1 do col(LOW, za + i, 0) end
  if plan.first then for cx = LOW, SH do col(cx, za, 1) end end
  return L
end
local toMine
local function leaveWall()             -- out of the old wall (or a neighbour's strip on the way there), back to my own strip before I do anything else
  if y <= CAP and plan.wall ~= 99 and (z < plan.za or z > plan.za + plan.rows - 1) and x >= -1 then local r = roomOf(y); toY(math.max(FLOORS[r] + 1, math.min(y, r == #FLOORS and -8 or roomTop(r) - 2))); toZ(plan.near) end
end
local function goHome()               -- from anywhere in my own piece
  going = true
  if x == HX() and z == HZ and y > CAP then toY(HOME_Y); going = false; return end
  if not onWay() then
    if J() == 5 then toMine()
    elseif away() then leave()
    elseif y <= CAP then
      if J() == 4 then leaveWall() end
      if wetJob() and flipped() and y == passes(st.room)[st.pass].c then toY(passes(st.room)[st.pass - 1].c)
      elseif wetJob() and st.phase == "dig" and y == passes(st.room)[st.pass].c and U() ~= SH then   -- back through what's already dug
        local _, _, r = cellOf(st.idx)
        if r % 2 == 1 and VV() == plan.za + r then toV(VV() - 1) end
      end
      toU(SH); toV(plan.za); if st.strip and wetJob() then leave() end
    end
  end
  flyHome(); going = false
end
local function toShaft() if away() then if onWay() then flyOut() end enter() end if y > CAP or U() ~= SH or VV() ~= plan.za then if onWay() then flyOut() else toU(SH); toV(plan.za) end end end
---------------------------------------------------------------- the trash can. What goes in: stone the ME already has this much of (I look when I'm home)
local CAN = "trashcans:item_trash_can"
local ENOUGH = { cobblestone = 20000, cobbled_deepslate = 90000, dirt = 1000, ["regions_unexplored:peat_dirt"] = 1000, gravel = 3000, andesite = 6000, diorite = 6000, granite = 6000, tuff = 6000, calcite = 2000, smooth_basalt = 500, basalt = 500, ["create:asurine"] = 3000, ["create:crimsite"] = 3000, ["create:limestone"] = 3000, ["create:ochrum"] = 3000, ["create:scorchia"] = 3000, ["create:scoria"] = 3000, ["create:veridium"] = 3000 }
local drop = { u = turtle.dropUp, d = turtle.dropDown }
local function pickCan()               -- did I leave it standing when the server stopped?
  if find(CAN) then return true end
  for _, s in ipairs({ "d", "u" }) do local there, b = look[s](); if there and b.name == CAN then pick(1); dig[s](); return find(CAN) ~= nil end end
end
local function bins()                  -- at home: get one, and see what there's plenty of
  dock(); if not find(CAN) then take(CAN, 1) end
  if not find(CAN) then st.trash = nil; return false end
  local ok, all = pcall(bridge.getItems); if not ok or type(all) ~= "table" then return st.trash ~= nil end
  local n = {}; for _, i in pairs(all) do if type(i) == "table" and i.name then n[i.name] = (n[i.name] or 0) + (i.count or i.amount or 0) end end
  st.trash = {}; for k, much in pairs(ENOUGH) do k = k:find(":") and k or "minecraft:" .. k; if (n[k] or 0) >= much then st.trash[k] = true end end
  if not wetJob() and plan then for _, k in pairs(plan.B) do if not FILL[k] or k:match("dirt") then st.trash[k] = nil end end end
  save(); return true
end
local carry
function binThere(s) local there, b = look[s](); return there and b.name == CAN end      -- never throw anything on the ground
local function dump()
  if not st.trash or not pickCan() then return end
  local s; for _, q in ipairs({ "d", "u" }) do if not s and not look[q]() and not noPut(spot(q)) then s = q end end
  if not s then return end
  pick(find(CAN)); put[s](); local there, b = look[s]()
  if not there or b.name ~= CAN then pick(1); return end
  local stay = J() == 5 and 0 or J() == 4 and 64 or st.wet and 384 or 128                     -- some filler stays: floors over caves, water
  local mine = { [CAN] = true, ["minecraft:furnace"] = true, ["minecraft:coal_block"] = true, ["minecraft:diamond_pickaxe"] = true }; for _, k in pairs(plan.B) do mine[k] = true end
  local function junk(k) return not wetJob() and not mine[k] and not COAL[k] and not k:find("^computercraft:") end      -- building: all but my own blocks, fuel and tools; ores too
  for i = 1, FURN - 1 do local d = turtle.getItemDetail(i); if d and (st.trash[d.name] or junk(d.name)) then
    if FILL[d.name] and stay > 0 and (wetJob() or d.name == "minecraft:cobblestone") then stay = stay - d.count else pick(i); if not binThere(s) then pick(1); return end less = d.count; here(); less = 0; drop[s](); here() end end end
  if free() < 2 and not wetJob() then local N, sum, L = carry(), {}, {}       -- fullest stacks first: what's over is the odd one
    for i = 1, FURN - 1 do local d = turtle.getItemDetail(i); if d and mine[d.name] and d.name ~= CAN and not d.name:match("coal") and not d.name:match("furnace") and not d.name:match("pickaxe") then L[#L + 1] = { i, d.name, d.count } end end
    table.sort(L, function(p, q) return p[3] > q[3] end)
    for _, q in ipairs(L) do local k = q[2]; if (sum[k] or 0) >= (N[k] or 0) then pick(q[1]); if not binThere(s) then pick(1); return end less = q[3]; here(); less = 0; drop[s](); here() else sum[k] = (sum[k] or 0) + q[3] end end end
  pick(1); pickCan(); here()
end
---------------------------------------------------------------- the UPDATE button of the status screen: only at home, only over the wire. The new program goes on where the old one was
local upgrade, askUpdate
do
  local ME, FROM, tried = "deep", "https://raw.githubusercontent.com/landonracer109/BigReactors-CC/atm10/atm10/castle/", -1e9
  upgrade = function(m)
    local want = type(m) == "table" and m.castle and type(m.update) == "table" and m.update[ME]
    if type(want) ~= "string" or want == V or not (x == HX() and y == HOME_Y and z == HZ) or os.clock() - tried < 30 then return end
    tried = os.clock()
    local r = http.get(FROM .. ME .. ".lua"); if not r then return end
    local t = r.readAll(); r.close()
    if not t:find('local V = "' .. want .. '"', 1, true) or not _G.load(t) then return end      -- GitHub still has the old one, or half a file: next time
    local h = fs.open(ME .. ".new.lua", "w"); if not h then return end
    h.write(t); h.close(); if fs.getSize(ME .. ".new.lua") < #t then fs.delete(ME .. ".new.lua"); return end
    print("Updating to " .. want); save()
    if fs.exists(ME .. ".lua") then fs.delete(ME .. ".lua") end
    fs.move(ME .. ".new.lua", ME .. ".lua"); os.reboot()
  end
  KEEPER.rest = function() if KEEPER.order == "home" then KEEPER.hold("home", "Resting at home", askUpdate) end end
  askUpdate = function()               -- every time I come home: a second to hear whether there's something new
    dock(); wired.open(CHANNEL); local timer = os.startTimer(1.5)
    while true do
      local e, a, _, _, m = os.pullEvent()
      if e == "timer" and a == timer then return elseif e == "modem_message" and type(m) == "table" and m.update and a == peripheral.getName(wired) then upgrade(m); return end
    end
  end
end
local function service(want)
  KEEPER.rest()
  askUpdate()
  local keep = {}
  burn(6000)
  if want or st.phase ~= "dig" or st.wet then keep["minecraft:cobblestone"] = 640 end
  local can = bins(); if can then keep[CAN] = 1 end
  unload(keep); if can then fuelUp(12000, 12000) else fuelUp(2500) end
  if want == "cobblestone" then need(FILL, 384, 32) end
  tell(true)
end
restock = function(want)              -- home and back to exactly this spot and direction
  if onWay() or away() then goHome(); service(want); return end
  local bx, by, bz, bf = x, y, z, f; local bu, bv = U(), VV()
  local r = st.phase == "dig" and select(3, cellOf(st.idx)) or 0
  local up = flipped() and passes(st.room)[st.pass - 1].c
  goHome(); service(want); going = true; if st.strip then toShaft() else flyOut() end toY(up or by)
  if up then toV(bv); toU(bu); toY(by); going = false; face(bf); return end
  if st.phase == "dig" and r % 2 == 1 and bv == plan.za + r and bu ~= SH then toV(bv - 1); toU(bu); toV(bv) else toV(bv); toU(bu) end
  going = false; face(bf)
end
local function check()
  if KEEPER.order == "home" then restock() end
  if free() <= 1 and st.phase ~= "pack" and wetJob() then dump(); if free() < 4 then restock() end end
  if free() <= 1 or turtle.getFuelLevel() < lowFuel() then
    if free() > 1 and find(COAL, 15) then burn(3000) end
    if free() <= 1 or turtle.getFuelLevel() < lowFuel() then restock() end
  end
end
local function solid(s)               -- makes sure that side is solid
  local a0, b0, c0 = spot(s); if noPut(a0, b0, c0) then return true end
  for _ = 1, 40 do
    local there, b = look[s]()
    if there and (ROCK[b.name] or not FLUID[b.name] and noDig(a0, b0, c0, b.name)) then return true end
    if there and FLUID[b.name] and not drip(b) then damp() end
    if there and not FLUID[b.name] then
      if not mine(b.name) then return true end          -- a cable or machine stays
      pick(1)
      if not dig[s]() then local again, c = look[s](); if again and not FLUID[c.name] then st.skipped = (st.skipped or 0) + 1; return false end end
    end
    if fill(s) then local a, c = look[s](); if a and ROCK[c.name] then return true end end
  end
end
local function atLayer(c)
  if y == c and not away() then return end
  if st.phase == "dig" and st.idx == 0 and not away() and y > c and y < c + 5 then local cu, cv = cellOf(0); if U() == cu and VV() == cv then soft = true; toY(c); soft = false; return end end
  toShaft(); toY(c)
end
local function digPass(p)
  while st.idx < WIDE * plan.rows do
    check()
    local cu, cv = cellOf(st.idx)
    atLayer(p.c)
    if reach(cu, p.c, cv) then
      if p.u then clear("u") end
      if p.d then clear("d") end
      if p.cap and not (cu == SH and cv == plan.za) then solid("u") end
      if p.floor then solid("d") end
    else beside(p, cu, cv) end
    st.idx = st.idx + 1; here()
  end
end
-- a flooded pass: pack it solid, from the far row back to my shaft; then it's dug again. The walls next to it too, or the water would come straight back
local function pack(p)
  local za, rows = plan.za, plan.rows
  local function around() if p.u then solid("u") end if p.d then solid("d") end end
  local function backTo(u, v)
    local nx, nz = plan.far - u, v
    if B[spotKey(nx, p.c, nz)] or x == nx and y == p.c and z == nz then return end      -- there already: the end of the row is blocked
    if nx ~= x - 1 or y ~= p.c or z ~= nz then local w = f; soft = true; local ok = round(nx, p.c, nz); soft = false; face(w); if ok then solid("f") end return end
    note("M", nx, y, nz, turtle.getFuelLevel())
    while not turtle.back() do      -- something fell in behind me
      local w = f; face((w + 2) % 4); clear("f"); face(w); note("M", nx, y, nz, turtle.getFuelLevel()); sleep(0.5)
    end
    x, z = nx, nz; here(); solid("f")
  end
  local R = {}
  local e0, e1 = P() == 0 and plan.first and za - 1, P() == 0 and plan.last and za + rows
  if e0 then R[1] = e0 end
  for r = e1 or za + rows - 1, za, -1 do R[#R + 1] = r end
  while st.idx < #R do
    local rz = R[st.idx + 1]
    local edge = rz == e0 or rz == e1
    atLayer(p.c); toU(SH); toV(rz)
    if not edge then
      for _, h in ipairs({ p.u and 1 or 0, p.d and -1 or 0, 0 }) do toY(p.c + h); faceF(2); solid("f") end
    end
    for cu = SH - 1, LOW, -1 do check() if reach(cu, p.c, rz) then around() end end
    faceF(0)
    for cu = LOW + 1, SH do backTo(cu, rz) end
    if rz ~= za then
      around()
      if rz == e0 then toV(za); faceF(1) else toV(rz - 1); faceF(3) end
      solid("f")
    end
    st.idx = st.idx + 1; here()
  end
end
local function wallPass()
  local walls = wallList(st.room)
  if away() or y < FLOORS[st.room] + (OPEN[FLOORS[st.room]] and 0 or 1) or y > roomTop(st.room) then toShaft(); toY(roomTop(st.room)) end
  while st.idx < #walls do
    check()
    local c = walls[st.idx + 1]
    if plan.za == HZ and y == CAP - 1 and c[2] < y then toY(y - 1) end      -- never along the barrels under the row
    if B[spotKey(plan.far - c[1], c[2], c[3])] == nil then
      soft = true; toU(c[1]); toV(c[3]); toY(c[2]); local ok = round(plan.far - c[1], c[2], c[3]); soft = false
      if ok then faceF(c[4]); solid("f") end
    end
    st.idx = st.idx + 1; here()
  end
end
local nextUp, useStrip, helpOut, closeUp, digging
do
local function mopPass(p)             -- after the walls: did water come back along the edges I share with my neighbours?
  while st.idx < 2 * WIDE do
    check()
    local i = st.idx
    atLayer(p.c)
    local cu, cv = i < WIDE and SH - i or LOW + i - WIDE, i < WIDE and plan.za or plan.za + plan.rows - 1
    if reach(cu, p.c, cv) then
      if p.u then clear("u") end
      if p.d then clear("d") end
    end
    st.idx = i + 1; here()
  end
end
function nextUp(phase, pass, room, try) if room or pass then st.passN = 0; for q = 1, (room or st.room) - 1 do if q <= #FLOORS then st.passN = st.passN + #passes(q) + 1 end end st.passN = st.passN + (pass or st.pass); st.passOf = 0; for q = 1, #FLOORS do st.passOf = st.passOf + #passes(q) + 1 end end; st.phase, st.pass, st.room, st.try, st.idx = phase, pass or st.pass, room or st.room, try or 0, 0; save(); here() end
---------------------------------------------------------------- sharing: who is done digging gets the deepest room a slow one hasn't started. The status computer decides, so two never dig in one place
-- the strip of any turtle; the layout is the same for everybody
LAYOUT = "111111111111111233323333233323333111111111111111"
function useStrip()
  if st.strip and wetJob() then
    local z0 = -16; for i = 1, st.strip - 1 do z0 = z0 + tonumber(LAYOUT:sub(i, i)) end
    plan = { crew = own.crew, za = z0, rows = tonumber(LAYOUT:sub(st.strip, st.strip)), far = (st.strip < 16 or st.strip > 33) and 47 or -2, first = st.strip == 1, last = st.strip == #LAYOUT, wall = 99, near = 0, B = own.B }
  else plan = own end
  SH, LOW, WIDE = plan.far - STRIPX, 0, plan.far - STRIPX + 1
end
function askBoard(m)             -- a question to the status computer; nil when it doesn't answer
  local back, ways, base = CHANNEL + 1, {}, x == HX() and y == HOME_Y and z == HZ
  if air then ways[#ways + 1] = air end if wired and base then ways[#ways + 1] = wired end
  if #ways == 0 then return nil end
  m.castle, m.deep, m.n, m.id = V, true, st.n, math.random(1, 1e9); local got
  for _, w in ipairs(ways) do w.open(back) end
  for _ = 1, 3 do
    for _, w in ipairs(ways) do w.transmit(CHANNEL, back, m) end
    local timer = os.startTimer(1.5)
    while not got do
      local e, a, _, _, r = os.pullEvent()
      if e == "timer" and a == timer then break elseif e == "modem_message" and type(r) == "table" and r.answer and r.to == st.n and r.id == m.id then got = r end
    end
    if got then break end
  end
  for _, w in ipairs(ways) do w.close(back) end
  if got and not st.board then st.board = true; save(); tell(true) end
  return got
end
local function surely(m, why)          -- once it has answered it may have given my rooms away: then I wait for it
  while true do
    local r = askBoard(m); if r then return r end
    if not st.board then return nil end
    if not air and not (x == HX() and y == HOME_Y and z == HZ) then say("Going home: I can't reach the status computer without an ender modem"); goHome(); dock(); st.gear = nil; gear()
    else say("Waiting for the status computer: " .. why, true); sleep(5) end
  end
end
local function mayStart(r)
  tell(true); local a = surely({ ask = "start", room = r }, "may I start room " .. r .. "?"); return not a or a.answer ~= "taken"
end
-- the way to somebody else's strip: down my own shaft, then along the west edge through rooms that are dug. x -31 going north, x -30 going south, so nobody ever meets head-on
away = function() local e = st.phase == "pack" and y <= CAP and 1 or 0; return st.strip and wetJob() and (z < plan.za - (plan.first and e or 0) or z >= plan.za + plan.rows + (plan.last and e or 0)) end
local function across() return passes(st.room)[1].c end
local function lane(to) toX(STRIPX + (to > z and 2 or 1)); toZ(to); toX(STRIPX) end
enter = function()
  local was = going; going = true
  if x == STRIPX and z == own.za then toY(across()) end
  lane(plan.za); going = was
end
leave = function()
  local was = going; going = true
  if not away() then toX(STRIPX); toZ(plan.za); toY(across()) end
  if not (x == STRIPX and z == own.za) then lane(own.za) end
  going = was
end
local function roomDone()
  if not st.strip then nextUp("dig", 1, st.room + 1); return end
  toShaft(); leave(); surely({ ask = "done", strip = st.strip, room = st.room }, "I finished a room for turtle " .. st.strip)
  if onWay() then flyOut(); toY(across()) end
  st.strip = nil; useStrip(); st.phase, st.pass, st.room, st.try, st.idx, st.wet, st.damp = "close", 1, #FLOORS + 1, 0, 0, false, false; save(); here()
end
function helpOut()               -- at home, done: is there a room for me? true when I got one
  local r = askBoard({ ask = "want" }); if not r or r.answer ~= "help" then return false end
  st.idle, st.strip, st.wet, st.damp, st.mops = nil, r.strip, false, false, 0; st.phase, st.pass, st.room, st.try, st.idx = "dig", 1, r.room, 0, 0
  save(); here(); useStrip(); say("Helping turtle " .. st.strip .. " with room " .. st.room); tell(true); return true
end
function closeUp()
  st.phase = "close"; toShaft(); say("All dug, closing my shaft behind me")
  local function shut() local slab = y - 1 == CAP; for _, v in ipairs(ROOMS) do slab = slab or v == y - 1 end if slab then solid("d") end end
  if y > CAP then toY(CAP + 1) end; shut()
  while y <= CAP do toY(y + 1); shut() end
  goHome(); unload({})
end
function digging()
  while st.room <= #FLOORS do
    local P = passes(st.room)
    if not st.strip and st.phase == "dig" and st.pass == 1 and st.idx == 0 and st.try == 0 and st.asked ~= st.room and not mayStart(st.room) then nextUp("dig", 1, st.room + 1)
    elseif st.phase == "dig" then
      if not st.strip and st.asked ~= st.room then st.asked = st.room; save() end
      local p = P[st.pass]
      say((st.strip and "Helping turtle " .. st.strip .. ": " or "Digging ") .. ("room %d of %d, layer %d of %d"):format(st.room, #FLOORS, st.pass, #P))
      if st.idx == 0 and st.wet then st.wet = false; save() end
      digPass(p); if plan.rows % 2 == 0 or st.pass == #P or st.wet and st.try < 2 then toShaft() end
      -- found water or lava sources: go over the layer again (1st, 3rd, 5th time) or pack it solid first
      if st.wet and st.try < 2 then nextUp(st.try % 2 == 0 and "dig" or "pack", nil, nil, st.try + 1)
      elseif st.pass < #P then nextUp("dig", st.pass + 1)
      else nextUp("walls") end
    elseif st.phase == "pack" then
      say("Water or lava in room " .. st.room .. ": packing the layer with stone, then digging it again")
      pack(P[st.pass]); toShaft(); nextUp("dig", nil, nil, st.try)
    elseif st.phase == "mop" then
      if st.idx == 0 and st.wet then st.wet = false; save() end
      mopPass(P[st.pass]); toShaft()
      if st.wet and (st.mops or 0) < 1 then st.mops = (st.mops or 0) + 1; nextUp("pack", nil, nil, 1)
      elseif st.pass < #P then nextUp("mop", st.pass + 1)
      else st.mops = 0; st.damp = false; roomDone() end
    else
      say("Room " .. st.room .. ": closing the walls"); wallPass(); toShaft()
      if st.damp then nextUp("mop", 1) else roomDone() end
    end
  end
  closeUp()
end

-- job 3: water found its way back where two of us dug at different times. In rounds, everybody waiting for everybody in between:
-- 0 look at every spot of those rooms, 1 pack the ones that are wet with stone, 2 dig that out again; until round 0 finds nothing
end
function oldStrip(row)            -- whose strip was that while digging?
  local z0 = -16; for i = 1, #LAYOUT do z0 = z0 + tonumber(LAYOUT:sub(i, i)); if row < z0 then return i end end return #LAYOUT
end
local function drying()
  local what, rooms, k0, k1, from = (st.stage % 1000 - 300) % 3, {}, 0, 0, st.union
  if P() == 0 then k0, k1 = st.n, st.n elseif st.stage % 1000 == 300 then from = st.wets; k0, k1 = oldStrip(plan.za), oldStrip(plan.za + plan.rows - 1) else k0 = crewOf(P(), st.n); k1 = k0 end
  for n, l in (from or ""):gmatch("(%d+):([%d ]*)") do n = tonumber(n); if P() > 0 and from ~= st.wets then n = crewOf(P(), n) or -9 end; if P() == 3 and st.n > 16 then n = -9 end; if n >= k0 - 1 and n <= k1 + 1 then for q in l:gmatch("%d+") do rooms[tonumber(q)] = true end end end
  for q = math.max(1, st.room), #FLOORS do if rooms[q] then
    if st.room ~= q then nextUp(what == 1 and "pack" or "dig", 1, q) end
    local P = passes(q)
    while true do
      say((what == 0 and "Checking room %d for water" or what == 1 and "Packing room %d with stone, against water" or "Digging room %d again"):format(q))
      if what == 1 then pack(P[st.pass]) else digPass(P[st.pass]) end
      toShaft()
      if st.pass >= #P then break end
      nextUp(st.phase, st.pass + 1)
    end
    nextUp(q == #FLOORS and "close" or st.phase, 1, q + 1)
  end end
  if st.room > 0 then st.room = #FLOORS + 1; closeUp() else goHome(); unload({}) end
end

---------------------------------------------------------------- jobs 4 and 5: my list of { x, y, z, what, block, facing }
-- what: d, u, f = the block below, above, in front; c = clear above and below; m = just go there
local function kindOf(o) if not o[5] then return nil end return plan.B[o[5]] end
function carry()                -- what the next jobs need, as much as fits
  local N, order, slots = {}, {}, 0
  local list = {}; if J() == 5 and ops[st.idx + 1][4] == "s" then for i in (st.again or ""):gmatch("%d+") do list[#list + 1] = tonumber(i) end end   -- the second tries come first
  local extra = #list
  for j = 1, extra + #ops - st.idx do
    local i = list[j] or st.idx + j - extra
    local k = kindOf(ops[i])
    if k == "rock" then k = "minecraft:cobblestone" end
    if J() == 4 and ops[i][4] == "c" and i < st.idx + 400 and not N["minecraft:cobblestone"] then k = "minecraft:cobblestone" end    -- water may sit behind the old wall
    if k then
      local full = false
      for _ = 1, k == "minecraft:cobblestone" and 8 or 1 do
        local h = N[k] or 0
        if h % 64 == 0 then if slots >= (st.trash and 11 or 11) then full = true break end slots = slots + 1 end
        if h == 0 then order[#order + 1] = k end
        N[k] = h + 1
      end
      if full then break end
    end
  end
  return N, order
end
local function load()
  KEEPER.rest()
  askUpdate()
  local digs = 0; for i = st.idx + 1, math.min(#ops, st.idx + 60) do if ops[i][4] == "c" or ops[i][4] == "D" then digs = digs + 1 end end
  burn(6000); local can = bins(); local N, order = carry()
  if digs > 40 and not can then N, order = {}, {} end       -- clearing without a trash can: come empty
  if can then N[CAN] = 1 end; unload(N)
  for i = 1, FURN - 2 do                -- put split stacks back together
    local a = turtle.getItemDetail(i)
    for j = i + 1, FURN - 1 do local b = a and turtle.getItemCount(i) < 64 and turtle.getItemDetail(j); if b and b.name == a.name then pick(j); turtle.transferTo(i) end end
  end
  if P() > 0 then fuelUp(12000, 12000) else fuelUp(math.max(2500, 1500 + 3 * math.max(0, y))) end
  local first = order[1]
  local function real(k) return k == "minecraft:cobblestone" and FILL or k end
  for _, k in ipairs(order) do take(real(k), N[k]) end
  if first then need(real(first), N[first], math.min(N[first], 16)) end
  if N["minecraft:cobblestone"] then N["minecraft:cobbled_deepslate"] = 0 end
  unload(N); tallyAt = -1e9; tell(true)
end
local function same(want, name) if want == "rock" then return ROCK[name] end return want == name end
local function ensure(s, want)
  if noPut(spot(s)) then return false, "off limits" end
  for try = 1, 30 do
    local there, b = look[s]()
    if there and same(want, b.name) then return true end
    local ok, why, crew = true, nil, false
    if there and not FLUID[b.name] then ok, why, crew = clear(s) end
    if crew then sleep(0.5)
    elseif not ok then return false, why
    else
      local i = find(want == "rock" and FILL or want); if not i then return false, "none left" end
      pick(i); put[s](); pick(1)
      if try > 3 then hit[s](); sleep(0.5) end
    end
  end
  return false, "it doesn't stay"
end
local function goTo(o)
  local tx, ty, tz = o[1], o[2], o[3]
  if onWay() or roomOf(ty) ~= roomOf(y) then
    leaveWall(); toShaft(); toY(ty)
  end
  if tz ~= z or math.abs(tx - x) > 1 then leaveWall() end
  if B[spotKey(tx, ty, tz)] then return false end
  if tz ~= z and tz == plan.wall then soft = true; local r = roomOf(ty); toY(math.max(FLOORS[r] + 1, math.min(ty, r == #FLOORS and -8 or roomTop(r) - 2))); toX(tx); toZ(tz); toY(ty); local ok = round(tx, ty, tz); soft = false; return ok end
  soft = true; toY(ty); if math.abs(tz - z) == 1 then toZ(tz) end toX(tx); toZ(tz); local ok = round(tx, ty, tz); soft = false; return ok
end
function aside()                 -- somebody comes down my shaft: out of it, let them pass, back in
  if y <= CAP then local r = roomOf(y); local low = FLOORS[r] + 1; if y < low or y > (r == #FLOORS and -8 or roomTop(r) - 2) then if y > low or r < #FLOORS then step("d") end sleep(math.random()); return end end      -- between two floors: down into the room first
  if y > CAP then face(z <= 49 and 3 or z >= 62 and 1 or math.random(2) == 1 and 1 or 3) else face(2) end
  if turtle.detect() then sleep(math.random()); return end
  local z0 = z; if not step("f") then return end
  sleep(1.5 + math.random() * 2); polite = false
  if y > CAP then face(z < z0 and 3 or 1) else face(0) end
  step("f")
end
local function part() return "Building room " .. math.max(1, roomOf(ops[st.idx + 1][2])) end
local function building()
  while st.idx < #ops do
    local o = ops[st.idx + 1]; local k = kindOf(o)
    if free() < 2 and not onWay() then dump() end
    local lack = k and not find(k == "rock" and FILL or k)
    if lack or KEEPER.order == "home" or turtle.getFuelLevel() < lowFuel() or free() < (st.trash and 1 or 2) and o[4] ~= "m" or st.fresh then
      if not (x == HX() and z == HZ) then say("Going home for " .. (lack and short(k == "rock" and FILL or k) or "a break")) end
      goHome(); load(); st.fresh = nil; save()
    end
    say(part())
    if onWay() then flyOut() end
    local ok, why = goTo(o), "something stands there"
    if ok and o[6] then face(o[6]) end
    if not ok then k = k or "nothing" elseif o[4] == "c" then clear("u"); clear("d") elseif o[4] == "D" then clear("d")
    elseif o[4] ~= "m" then ok, why = ensure(o[4], k) end
    if ok or why ~= "none left" then
      if not ok then st.skipped = (st.skipped or 0) + 1; save(); print("Left out: " .. k .. " " .. at() .. " (" .. tostring(why) .. ")") end
      st.idx = st.idx + 1; here()
    end
  end
  goHome(); unload({})
end

---------------------------------------------------------------- job 5: walls, and the old rooms. No digging my way: I look before every move, remember what's in the way and go round it
local solidAt, busyAt = {}, {}         -- what stands where (forgotten after a restart), and where I met somebody (for a few seconds)
local way, finishing
do
local function key(a, b, c) return ((b + 60) * 100 + c + 20) * 100 + a + 40 end
local function bounds(h) local r = roomOf(h); return FLOORS[r] + 1, r == #FLOORS and -8 or roomTop(r) - 2 end
function way(tx, ty, tz)         -- path as a string of u d w n e s, nearest first; nil when there is none
  local zlo, zhi = HZ, 63; if P() > 0 then zlo, zhi = EDGE[P()][1], EDGE[P()][2] end
  local lo, hi = bounds(ty); local goal, start = key(tx, ty, tz), key(x, y, z)
  if start == goal then return "" end
  local now, from, seen = os.clock(), { [start] = 0 }, 0
  local function shut(a, b, c, k)
    if a < STRIPX or a > 47 or c < zlo or c > zhi or b < lo or b > hi or solidAt[k] then return true end
    local t = busyAt[k]; return t and t > now
  end
  if solidAt[goal] then return nil end
  local cur, nxt = { start }, {}       -- all steps cost the same: what doesn't lead away from the goal goes first, newest first
  local D = { { 1, 0, 0, 1, "e" }, { -1, 0, 0, -1, "w" }, { 0, 0, 1, 100, "s" }, { 0, 0, -1, -100, "n" }, { 0, 1, 0, 10000, "u" }, { 0, -1, 0, -10000, "d" } }
  local function dist(a, b, c) return math.abs(a - tx) + math.abs(b - ty) + math.abs(c - tz) end
  while true do
    local k = table.remove(cur)
    if not k then if #nxt == 0 then return nil end cur, nxt = nxt, {}; k = table.remove(cur) end
    local a = k % 100 - 40; local r = (k - a - 40) / 100; local c = r % 100 - 20; local b = (r - c - 20) / 100 - 60
    local here0 = dist(a, b, c)
    for i = 1, 6 do local q = D[i]; local n = k + q[4]
      if not from[n] then local a1, b1, c1 = a + q[1], b + q[2], c + q[3]
        if not shut(a1, b1, c1, n) then
          from[n] = i
          if n == goal then
            local out, m = {}, n
            while from[m] ~= 0 do local e = D[from[m]]; out[#out + 1] = e[5]; m = m - e[4] end
            local s = {}; for j = #out, 1, -1 do s[#s + 1] = out[j] end return table.concat(s)
          end
          if dist(a1, b1, c1) < here0 then cur[#cur + 1] = n else nxt[#nxt + 1] = n end
        end
      end
    end
    seen = seen + 1; if seen % 4000 == 0 then sleep(0) end
    if seen > 150000 then return nil end
  end
end
local WAY = { w = 0, n = 1, e = 2, s = 3 }
local function airStep(c)              -- one step through air; false when something is there
  local s = c == "u" and "u" or c == "d" and "d" or "f"
  if s == "f" then face(WAY[c]) end
  local a, b, d = spot(s); local k = key(a, b, d)
  for try = 1, 4 do
    local there, w = look[s](); if there and FLUID[w.name] then there = false end      -- water is no wall
    if there and not w.name:match("^computercraft:turtle") and w.name ~= CAN then solidAt[k] = true; return false end
    if not there then
      note("M", a, b, d, turtle.getFuelLevel())
      if (s == "f" and turtle.forward or s == "u" and turtle.up or turtle.down)() then x, y, z = a, b, d; here(); tell(); return true end
    end
    sleep(0.3 + math.random() * 0.5)
  end
  busyAt[k] = os.clock() + 3 + math.random() * 5; return false       -- a turtle, an animal or a player
end
local function through(tx, ty, tz, most)   -- fly there; false when there's no way (or it takes too long to find one)
  local steps, blind = 0, 0
  while x ~= tx or y ~= ty or z ~= tz do
    local p = way(tx, ty, tz)
    if not p then blind = blind + 1; if blind > (most and 3 or 1e9) or solidAt[key(tx, ty, tz)] then return false end
      if blind % 20 == 0 then say("I can't find a way out. I'm " .. at() .. ". Is something new in the way? I keep trying.", true); solidAt = {} end
      if P() == 3 and x == STRIPX + 1 and z == plan.za and y <= CAP then face(2); if not turtle.detect() then step("f") end end      -- I'm in the doorway of our shaft: back up, so whoever is in there can get out
      sleep(2 + math.random() * 2) end
    for i = 1, p and #p or 0 do
      steps = steps + 1
      if not airStep(p:sub(i, i)) then break end
    end
    if most and steps > most then return false end
  end
  return true
end
toMine = function()                    -- back to my shaft
  if y <= CAP and not (x == STRIPX and z == plan.za) then
    local lo, hi = bounds(y)
    if y > hi and x ~= STRIPX then      -- 2.2 went up through the ceiling when something was in its shaft: down again, and put back the floors I cut
      while y > hi do if not step("d") then sleep(1) end end
      if J() == 5 then st.mend = true; save(); addMend() end
    end
    local h, try = math.max(lo, math.min(hi, y)), 0
    while not through(STRIPX, h, plan.za) do      -- never go up anywhere else than in my shaft
      try = try + 1; solidAt = {}
      if try % 4 == 3 and through(STRIPX + 1, h, plan.za, 400) then face(0); step("f")
      else h = math.random(lo, hi); say("Something is in my shaft. I'm " .. at() .. ". I keep trying.", true); sleep(2) end
    end
  end
end
local function myHole(k) for _, q in ipairs(st.holes or {}) do if q == k then return true end end end      -- the last ones I opened: a crash can bring them back open
local function swap(s, want)           -- one block of the old rooms: only tile, stone brick and glowstone go
  local there, b = look[s](); local a, h, c = spot(s); local k = key(a, h, c)
  if there and b.name == want then return true end
  if there and not SWAP[b.name] or not there and not myHole(k) then return false, there and b.name or "a hole" end
  if there and b.name == "minecraft:glowstone" and st.dark then return false, "the light stays" end
  if there then
    local H = st.holes or {}; st.holes = H; H[#H + 1] = k; if #H > 150 then table.remove(H, 1) end save(); swapping = true; pick(1); dig[s](); swapping = false
  end
  for try = 1, 20 do
    local i = find(want); if not i then return false, "none left" end
    pick(i); swapping = true; local ok = put[s](); swapping = false; pick(1)
    if ok then return true end
    sleep(0.5)
  end
  return false, "it doesn't stay"
end
function finishing()
  if st.redo and ops[st.idx + 1] and ops[st.idx + 1][4] == "s" and (st.idx == 0 or ops[st.idx][4] ~= "s") then st.again, st.redo = st.redo .. " " .. (st.again or ""), nil; save() end
  while st.idx < #ops do
    local o, second = ops[st.idx + 1], nil
    if st.late and not st.sure and st.idx + 1 >= lateAt then      -- from here on: near the rows of those who were still building
      while true do
        local left = notBuilt(); if left and #left == 0 then break end
        if KEEPER.order == "home" and not (x == HX() and z == HZ) then goHome() end KEEPER.rest()
        say(left and "Waiting for turtle " .. table.concat(left, " ") .. " to finish building" or "Waiting for the status computer", true); sleep(10)
      end
      st.sure = true; save()
    end
    if o[4] == "s" and (st.again or ""):match("%d") then      -- before I close my shaft: once more to the spots where somebody was in the way
      second = tonumber(st.again:match("%d+")); o = ops[second]; if not st.round2 then st.round2 = true; solidAt, busyAt = {}, {} end
    end
    if o[4] == "s" and not o[5] then break end
    local k = kindOf(o)
    if free() < 2 and not onWay() then dump() end
    local lack = not find(k)
    if lack or KEEPER.order == "home" or turtle.getFuelLevel() < math.max(900, lowFuel()) or free() < (st.trash and 1 or 2) or st.fresh then
      if not (x == HX() and z == HZ) then say("Going home for " .. (lack and short(k) or "a break")) end
      goHome(); load(); st.fresh = nil; save()
    end
    local r = roomOf(o[2])
    say(o[4] == "s" and "Closing my shaft behind me" or "Finishing room " .. r)
    if o[1] >= 0 and o[1] < 48 and st.lit ~= r then st.lit = r; st.dark = nil; save() end
    local tx, ty, tz = o[1], o[2], o[3]
    if y > CAP then flyOut() end
    local ok, why = true, nil
    if o[4] == "s" then
      while P() == 3 do                -- not while the other two of my shaft are still down here
        local r = askBoard({ ask = "home", part = 3, who = { st.n + 16, st.n + 32 } }); if r and r.answer == "home" and #r.miss == 0 then break end
        if KEEPER.order == "home" and not (x == HX() and z == HZ) then goHome() end KEEPER.rest()
        say(r and "Waiting for turtle " .. table.concat(r.miss or {}, " ") .. " to leave my shaft" or "Waiting for the status computer", true)
        if y <= CAP and x ~= -20 then through(-20, bounds(y) + 4, plan.za, 200) end      -- in the open, not on a spot where somebody still has to stand
        sleep(8)
      end
      toMine(); toY(ty)
      ok, why = ensure("d", k)
    else
      local lo, hi = bounds(ty)            -- a reload can leave me in my shaft between two rooms
      if y > hi or y < lo then toMine(); toY(ty) end
      local z3 = tx >= 0 and tx < 48 and tz >= 0 and tz < 48 and FLOORS[r] > 3
      ok = through(tx, ty, tz, second and 6000 or z3 and 400 or 900)
      for _ = 1, second and 6 or 0 do if ok or not next(busyAt) then break end say("Waiting for somebody to get out of the way", true); sleep(8); solidAt, busyAt = {}, {}; ok = through(tx, ty, tz, 6000) end      -- the last try: wait for whoever stands there
      if not ok then why = "no way there"
      elseif o[4] == "f" then face(o[6]); ok, why = ensure("f", k)
      elseif o.mend then ok, why = ensure(o[4], k)
      else ok, why = swap(o[4], k) end
      if not ok and why ~= "none left" and k == "minecraft:glowstone" and o[4] ~= "f" then st.dark = true end
    end
    if ok or why ~= "none left" then
      if second then st.again = st.again:gsub("^%s*%d+", "", 1); st.redo = ((st.redo or "") .. " " .. second):match("%d[%d ]*$"); while select(2, st.redo:gsub("%d+", "")) > 40 do st.redo = st.redo:gsub("^%s*%d+%s*", "", 1) end save()
      elseif why == "no way there" then st.again = (st.again or "") .. " " .. st.idx + 1; ok = true; save() end
      if not ok then st.skipped = (st.skipped or 0) + 1; save(); if os.getenv then print("Left out: " .. k .. " " .. tx .. " " .. ty .. " " .. tz .. " (" .. tostring(why) .. ")") end end
      if not second then st.idx = st.idx + 1; here() end
    end
  end
  goHome(); unload({})
end

---------------------------------------------------------------- waiting for the others at home
end
function notBuilt()                    -- who of my part isn't done building, says the status computer; nil: no answer
  local who = {}; for i = 1, st.crew do if crewOf(P(), i) then who[#who + 1] = i end end
  local r = askBoard({ ask = "built", part = P(), who = who }); return r and r.answer == "built" and type(r.miss) == "table" and r.miss or nil
end
function rowsOf(list)                  -- their rows, the row beside them, and the old wall when one of them works on it. As text, for st
  local z0, own = EDGE[P()][1], {}
  if plan.all then for k = 1, st.crew do own[k] = { plan.all[9 + 2 * k], plan.all[10 + 2 * k] } end
  else for k = 1, st.crew do local two = z0 == 22 or z0 == 33 or z0 == 46; own[k] = { z0, two and z0 + 1 or z0 }; z0 = z0 + (two and 2 or 1); if z0 > EDGE[P()][2] then break end end end
  local out, has = {}, {}; local function add(z) if not has[z] then has[z] = true; out[#out + 1] = z end end
  for _, n in ipairs(list) do local q = own[crewOf(P(), n)]; for z = q[1] - 1, q[2] + 1 do add(z) end
    if P() == 1 and q[1] < 0 then add(-1); add(0); add(-2) elseif P() == 3 then add(47); add(48); add(49) end end
  return " " .. table.concat(out, " ") .. " "
end
function addMend()                -- the floors and ceilings I cut one beside my shaft go back in, right before I close it
  if not st.mend or J() ~= 5 or not ops or ops.mended then return end
  local _, lists = readPlan(); local at = #ops + 1; for i, o in ipairs(ops) do if o[4] == "s" then at = i; break end end
  if at > st.idx then for _, o in ipairs(lists(4)) do if o[1] == STRIPX + 1 and o[3] == plan.za and (o[4] == "d" or o[4] == "u") then o.mend = true; table.insert(ops, at, o) end end end
  ops.mended = true
end
function lateLast(list)                -- my list with those rows behind the others, my shaft at the very end. st.late stays the same for the whole step, so the numbers do too
  local a, b, c = {}, {}, {}
  for _, o in ipairs(list) do local z = o[3]; if o[4] == "f" then z = z + DZ[o[6]] end
    local q = o[4] == "s" and c or st.late:find(" " .. z .. " ", 1, true) and b or a; q[#q + 1] = o end
  lateAt = #a + 1; for _, q in ipairs({ b, c }) do for _, o in ipairs(q) do a[#a + 1] = o end end
  return a
end
local function waitForAll()           -- everybody of this part finished this step. After the digging and after each part: until the status page says the loaders are in place
  local part, last = P(), P() == 0 or J() == 5
  st.idle = true; if part == 0 then st.idle = nil; st.dug = true end      -- dug, but not "idle": with that the versions before 1.9 would start drying by themselves
  save(); fuelUp(2500); dock(); wired.open(CHANNEL)
  local late; local seen, notes, also, ready, ahead, asked = { [st.n] = true }, { [st.n] = st.found or "" }, { [st.n] = st.also or "" }, 0, nil, -1e9
  local timer = os.startTimer(0)
  while true do
    local e, a, _, _, m = os.pullEvent()
    if e == "timer" and a == timer then
      local miss = {}; if part == 0 or not last then for i = 1, st.crew do if not seen[i] and (part == 0 or crewOf(part, i)) then miss[#miss + 1] = i end end end
      if ahead and J() ~= 4 then break end
      if J() == 4 and os.clock() - asked > 12 then asked = os.clock() + math.random() * 4
        local left = notBuilt()
        if left and #left <= 16 then late = left; break elseif not left and ahead and not ahead.late then break end
      end
      local go = not last or (KEEPER.part or 0) > part
      if #miss == 0 and go then ready = ready + 1 else ready = 0 end
      if part == 0 and #miss > 0 and not KEEPER.order and (KEEPER.part or 0) == 0 and os.clock() - asked > 10 then asked = os.clock() + math.random() * 4; if helpOut() then st.dug = nil; save(); return end end
      if #miss > 0 then say(("My part of the %s is done. Waiting for %s"):format(JOBS[J()], #miss > 12 and #miss .. " turtles" or "turtle " .. table.concat(miss, " ")))
      elseif last and not go then say(part == 0 and "All dug. Waiting for the loaders of part 1" or "Part " .. part .. " is done. Waiting for the loaders of part " .. part + 1) end
      tell(true); timer = os.startTimer(2)
      if ready >= 4 then break end
    elseif e == "modem_message" and type(m) == "table" and m.castle and (m.deep or m.update) and a == peripheral.getName(wired) then
      upgrade(m)
      if m.n and m.stage and (crewOf(part, m.n) or part == 0) then
        if m.stage >= 1000 and m.wets and not st.wets then st.wets = m.wets; save() end
        if m.stage > st.stage and (part == 0 or not last and math.floor(m.stage / 1000) == part) then if part == 0 and not m.wets then elseif not ahead or m.stage < ahead.stage then ahead = m end          -- somebody has gone on already
        elseif m.stage == st.stage and (part == 0 and m.dug or part > 0 and m.idle) then seen[m.n] = true; notes[m.n] = m.found or ""; also[m.n] = m.also or "" elseif m.stage == st.stage then seen[m.n] = nil end
      end
    end
  end
  local union, next = "", nil
  for i = 1, st.crew do if (notes[i] or ""):match("%d") then union = union .. i .. ":" .. notes[i] .. ";" end union = union .. (also[i] or "") end
  if last then
    if part == 0 then st.wets = ahead and ahead.wets or union end
    part = math.max(part + 1, math.min(3, KEEPER.part or 0)); union = ""; next = part * 1000 + (KEEPER.dry and 400 or 300)
    if not crewOf(part, st.n) then next = part * 1000 + 500 end; if part == 3 then st.w3 = true end
  elseif ahead then next, union = ahead.stage, ahead.union or ""
  elseif J() == 3 then local step = (st.stage % 1000 - 300) % 3
    if step == 0 then next = (union == "" or st.stage % 1000 >= 390) and part * 1000 + 400 or st.stage + 1 else next = st.stage + 1; if step == 1 then union = st.union end end
    -- which rooms: found by the check, then packed and dug, then checked again (and where the digging met water)
    if step == 2 then union = (st.union or "") .. union end
  else next = st.stage + 100 end
  st.late, st.sure = late and #late > 0 and rowsOf(late) or nil, nil
  st.idle, st.stage, st.union, st.found, st.idx, st.fresh, st.try, st.wet, st.damp = nil, next, union, nil, 0, true, 0, false, false
  st.also, st.board, st.asked, st.strip, st.dug = nil, nil, nil, nil, nil
  if last then st.again, st.redo, st.round2, st.holes, st.lit, st.dark = nil, nil, nil, nil, nil, nil; if next % 1000 == 500 then st.idle = true end end
  setFloors()
  if J() == 3 then st.room, st.pass, st.phase = 0, 0, "dig" else st.room, st.pass, st.phase = 0, 0, "list" end
  save(); here()
end

---------------------------------------------------------------- where am I
local function tidy()                 -- the furnace belongs in slot 16
  local d = turtle.getItemDetail(FURN)
  if d and d.name == "minecraft:furnace" then return true end
  if d then pick(FURN); for i = 1, FURN - 1 do if turtle.getItemCount(i) == 0 then turtle.transferTo(i); break end end end
  for i = 1, FURN - 1 do local q = turtle.getItemDetail(i); if q and q.name == "minecraft:furnace" then pick(i); turtle.transferTo(FURN); break end end
  pick(1); d = turtle.getItemDetail(FURN); return d and d.name == "minecraft:furnace"
end
local function readFacing()           -- a furnace I place above or below me looks back at me
  local function read(s) local there, b = look[s](); if there and b.name == "minecraft:furnace" then return b.state and NAMES[b.state.facing] end end
  tidy(); local s, d, was
  for _, q in ipairs({ "u", "d" }) do if not d then d = read(q); s = d and q end end
  if not d then
    if turtle.getItemCount(FURN) == 0 then return nil end
    for _, q in ipairs({ "u", "d" }) do if not s then local there, b = look[q](); if not there or FLUID[b.name] then s = q end end end
    if not s then for _, q in ipairs({ "d", "u" }) do if not s then local _, b = look[q](); local a0, b0, c0 = spot(q); if mine(b.name) and (not zone(a0, b0, c0) or SWAP[b.name]) and not castle(a0, b0, c0) and not b.name:match("turtle") then pick(1); if dig[q]() then s = q; was = b.name end end end end end
    if not s then return nil end
    pick(FURN)
    for _ = 1, 20 do if put[s]() then break end sleep(0.3); hit[s](); pick(FURN) end
    d = read(s)
  end
  if d then pick(FURN); dig[s](); tidy() end
  local back = was and (find(was) or ROCK[was] and find(FILL)); if back then pick(back); put[s]() end
  pick(1)
  return d and (d + 2) % 4
end
local function lost() stop("I can't tell where I am. Bring me back to my home spot. Then: rm deep.state   and: deep " .. st.n .. " " .. J()) end
local function resume()
  setFloors()
  turtle.detect(); sleep(1.5)       -- a move I was given just before the restart may still happen: let it finish first
  pickCan()
  local S, cur = {}, turtle.getFuelLevel()
  for _, n in ipairs({ "deep.old", "deep.log" }) do if fs.exists(n) then jn = 0; local h = fs.open(n, "r"); for line in h.readLine do jn = jn + 1; local t = {}; for w in line:gmatch("%S+") do t[#t + 1] = tonumber(w) or w end; if #t == 12 then t[13] = math.floor(t[7] / 100); t[7] = t[7] % 100; S[#S + 1] = t end end h.close() end end
  -- every spot where I had this much fuel; the newest one, unless what's in me says I was put back in time
  local L, C, mine2, base = S[#S], {}, items(), peripheral.getType("bottom") == "modem"
  for i = #S, 1, -1 do
    local t, px, py, pz = S[i], nil, nil, nil
    if t[1] == "P" and t[2] == cur or t[1] == "H" and i == #S and (cur == t[2] or cur == t[2] + 80 * t[3]) then
      local k = i; while k > 0 and S[k][1] ~= "P" do k = k - 1 end; local q = S[k]; if q then px, py, pz = q[3], q[4], q[5]; C[#C + 1] = { k, px, py, pz, math.abs(mine2 - t[12]) } end
    elseif t[1] == "M" and t[5] - 1 == cur then px, py, pz = t[2], t[3], t[4]; C[#C + 1] = { i, px, py, pz, math.abs(mine2 - t[12]) } end
    local c = C[#C]; if c and px and (px == HX() and py == HOME_Y and pz == HZ) ~= base then C[#C] = nil end      -- the modem under me tells whether I'm home
  end
  local best = C[1]
  if best and not base and best[5] > 15 then for _, c in ipairs(C) do if c[5] < best[5] / 3 and S[c[1]][6] == S[C[1][1]][6] then best = c end end end
  local at = best and best[1]
  if not at then lost() end
  local t = S[at]; if t[1] == "M" then x, y, z = t[2], t[3], t[4] else x, y, z = t[3], t[4], t[5] end
  -- a server crash can put me back in time: take the first note I made on this spot, so nothing is skipped
  while at > 1 and S[at - 1][1] == "P" and S[at - 1][2] == cur and S[at - 1][3] == x and S[at - 1][4] == y and S[at - 1][5] == z and S[at - 1][6] == t[6] do at = at - 1; t = S[at] end
  if J() == 2 and ((st.strip or 0) ~= t[13] or st.room ~= t[7] or st.pass ~= t[8] or st.phase ~= t[9] or st.try ~= t[11]) then st.wet = true; st.damp = true end
  if not base or (st.strip or 0) ~= t[13] or st.room ~= t[7] or st.pass ~= t[8] or st.phase ~= t[9] or st.idx ~= t[10] then st.idle = nil; st.dug = nil end      -- put back in time: my part is not done after all
  if st.stage ~= t[6] then st.idle = nil; st.dug = nil; st.found = nil; st.fresh = true end
  st.stage, st.room, st.pass, st.phase, st.idx, st.try = t[6], t[7], t[8], t[9], t[10], t[11]; st.strip = t[13] > 0 and t[13] or nil
  setFloors(); if own then useStrip() end
  f = readFacing(); if not f then stop("I can't tell which way I'm facing. Is the furnace in slot 16? Then run: deep") end
  save(); here()
end

---------------------------------------------------------------- start
function getPlan()               -- the plan of this part, from GitHub; it ends with "end", so half a file doesn't count
  local name, part = planFile(), P(); if name == "deep.plan" then return end
  local function good() if not fs.exists(name) then return false end local h = fs.open(name, "r"); local s = h.readAll(); h.close(); return s:sub(1, 5) == "crew " and s:match("\nend%s*$") ~= nil end
  while not good() do
    local r = http.get("https://raw.githubusercontent.com/landonracer109/BigReactors-CC/atm10/atm10/castle/deepplan/" .. part .. "/" .. st.n .. ".txt"); local s = r and r.readAll(); if r then r.close() end
    if s and s:match("\nend%s*$") then if fs.exists(name) then fs.delete(name) end local h = fs.open(name, "w"); h.write(s); h.close() end
    if not good() then told = nil; say("Waiting for my plan from GitHub"); sleep(8) end
  end
end
function readPlan(name)
  local h = fs.open(name or planFile(), "r"); if not h then return nil end
  local function words() local t = {}; for w in (h.readLine() or ""):gmatch("%S+") do t[#t + 1] = tonumber(w) or w end return t end
  local c, s, b = words(), words(), words()
  if c[1] ~= "crew" or s[1] ~= "strip" or b[1] ~= "blocks" then h.close(); return nil end
  table.remove(b, 1)
  local p = { crew = c[2], za = s[2], rows = s[3], far = s[4], first = s[5] == 1, last = s[6] == 1, wall = s[7], near = s[8], B = b, lo = s[9], hi = s[10], all = s[11] and s }
  return p, function(stage)           -- the list for that job (only one in memory)
    for _, k in ipairs({ 4, 5 }) do
      local n = words()[2]; local L = k == stage and {} or nil
      for i = 1, n do local line = h.readLine(); if L then
        local a, b2, c2, w, r = line:match("^(%-?%d+),(%-?%d+),(%-?%d+),(%a)(.*)$"); local o = { tonumber(a), tonumber(b2), tonumber(c2), w }
        local q, g = r:match("^,(%d*),?(%d*)$"); o[5], o[6] = tonumber(q or ""), tonumber(g or ""); L[i] = o end end
      if L then h.close(); return L end
    end
  end
end
---------------------------------------------------------------- for stockkeep: which blocks of my list are in their place, and what I'm carrying
do
  local base, job, cnt, upto = nil, nil, nil, 0
  local function add(t, o) local k = kindOf(o); if k and k ~= "rock" then t[k] = (t[k] or 0) + 1 end end
  tally = function()
    if not plan or not st then return end
    local j = P() * 10 + (st.done and 6 or st.idle and J() == 5 and 6 or J())
    if job ~= j then                   -- the jobs that are over, once
      base = {}; for p = 1, P() do for _, k in ipairs({ 4, 5 }) do if crewOf(p, st.n) and p * 10 + k < j and fs.exists("deep.plan" .. p) then local _, lists = readPlan("deep.plan" .. p); for _, o in ipairs(lists(k) or {}) do add(base, o) end end end end
      job, cnt, upto = j, {}, 0
    end
    if (j % 10 == 4 or j % 10 == 5) and ops then
      if st.idx < upto then cnt, upto = {}, 0 end
      for i = upto + 1, math.min(st.idx, #ops) do add(cnt, ops[i]) end; upto = math.min(st.idx, #ops)
    end
    local put, bag, mine = {}, {}, {}
    for k, n in pairs(base) do put[k] = n end; for k, n in pairs(cnt) do put[k] = (put[k] or 0) + n end
    for _, k in pairs(plan.B) do mine[k] = true end
    for i = 1, FURN - 1 do local d = turtle.getItemDetail(i); if d and mine[d.name] then bag[d.name] = (bag[d.name] or 0) + d.count end end
    return put, bag
  end
end
local a = { ... }
if fs.exists("deep.state") or fs.exists("deep.new") then
  local h = fs.open(fs.exists("deep.state") and "deep.state" or "deep.new", "r"); st = textutils.unserialize(h.readAll()); h.close()
end
if st and st.n > 16 and st.stage == 3500 and not st.w3 then st.done = nil end
if a[1] and st and not st.done and tonumber(a[1]) == st.n and not a[2] then a = {} end      -- that was me already: carry on
if a[1] and st and not st.done then stop("I'm still busy. To carry on: deep   To start over from my home spot: rm deep.state  then deep " .. a[1]) end
local fresh = a[1]
if fresh then
  local n, stage = tonumber(a[1]), tonumber(a[2] or 2)
  local p = readPlan(); if not p then stop("My plan is missing (deep.plan). Run the install line again.") end
  if not n or n < 1 or n > p.crew or stage < 2 or not JOBS[stage % 10] or stage > 35 then stop("Usage: deep <number>   (1 to " .. p.crew .. ")") end
  local function out(s) local there, b = look[s](); return there and b.name == "minecraft:furnace" end
  if not tidy() and not out("u") and not out("d") then stop("Put one furnace in slot 16.") end
  if turtle.getFuelLevel() == "unlimited" then stop("Fuel is switched off here; I need it to know where I am.") end
  for _, l in ipairs({ "deep.log", "deep.old", "deep.state", "deep.new" }) do if fs.exists(l) then fs.delete(l) end end
  st = { n = n, crew = p.crew, stage = stage * 100, room = stage == 2 and 1 or 0, pass = stage == 2 and 1 or 0, phase = stage == 2 and "dig" or "list", idx = 0, try = 0, fresh = true, stones = true }
  x, y, z = HX(), HOME_Y, HZ
  modems(); if not wired then stop("I must stand on the wired modem of my home spot, and it must be on (red).") end
  local got = readFacing(); if not got then stop("I couldn't place my furnace above me.") end
  f = got; face(1); here(); save()
  local h = fs.open("startup.lua", "w"); h.write('shell.run("deep")'); h.close()
  os.setComputerLabel("castle" .. n)
elseif not st then stop("Usage: deep <number>")
elseif st.done == turtle.getFuelLevel() then print("The 5x5 is finished."); return end
print("deep " .. V .. ", turtle " .. st.n .. " of " .. st.crew)
modems()
getPlan(); own = readPlan(); setFloors(); useStrip(); KEEPER.n = st.n
if not x then resume(); modems() end
if st.n > 16 and st.stage == 3500 and not st.w3 then      -- the version before had no work for me in part 3
  st.stage, st.room, st.pass, st.phase, st.idx, st.try, st.idle, st.done, st.fresh, st.w3 = 3400, 0, 0, "list", 0, 0, nil, nil, true, true; save(); here()
end
if st.stage >= 300 and st.stage < 1000 then
  local mine = st.found or ""; for n, l in (st.union or ""):gmatch("(%d+):([%d ]*)") do if tonumber(n) == st.n then mine = mine .. " " .. l .. " " end end
  st.found = mine:match("%d") and mine or nil
  local shut = st.phase == "close" and x == HX() and y == HOME_Y and z == HZ or nil      -- at home and my shaft is closed: nothing left to do
  st.stage, st.room, st.pass, st.phase, st.idx, st.try, st.idle, st.dug, st.union, st.strip = 200, #FLOORS + 1, 1, "close", 0, 0, nil, shut, nil, nil; useStrip(); save(); here()
end
if not st.stones then
  if J() == 2 then
    local mine, room = st.strip, st.room; st.strip = nil
    for q = 1, mine and #FLOORS or math.min(room, #FLOORS) do found(FLOORS[q] + 1) end
    st.strip = mine; if mine then found(FLOORS[room] + 1) end
  end
  st.stones = true; save()
end
if fresh and st.n > 32 and not a[2] then st.wait = true; save() end
if st.wait then                                 -- the castle may still be going up: I keep quiet till the first 32 start the 5x5
  print("Ready. I start by myself with the 5x5."); wired.open(CHANNEL)
  while true do
    local e, s, _, _, m = os.pullEvent("modem_message")
    if s == peripheral.getName(wired) and type(m) == "table" and m.castle then if m.deep or m.go == "deep" then break end upgrade(m) end
  end
  st.wait = nil; save()
end
while true do
  getPlan(); local lists; own, lists = readPlan(); setFloors(); useStrip(); ops = not wetJob() and planFile() == "deep.plan" .. P() and lists(J()) or nil
  if ops and J() == 5 and P() == 3 and st.n > 16 then ops[#ops + 1] = { STRIPX, 0, plan.za, "s" } end      -- no shaft to close, but the spots where somebody was in the way get their second try too
  if ops and J() == 5 and st.late then ops = lateLast(ops) end; addMend()
  if x == HX() and z == HZ and y == HOME_Y then dock(); gear(); if wetJob() and not st.idle and bins() then fuelUp(12000, 12000) elseif turtle.getFuelLevel() < 2500 then fuelUp(2500) end end
  if not st.idle and not st.dug then
    if x == HX() and z == HZ and y == HOME_Y then KEEPER.rest() end
    if J() == 2 then digging() elseif J() == 3 then drying() elseif J() == 4 then building() else finishing() end
  end
  if st.stage == 3500 then break end
  waitForAll()
end
st.done = turtle.getFuelLevel(); st.idle = true; save(); say("The 5x5 is finished!" .. (st.skipped and " I left " .. st.skipped .. " blocks as they were." or ""))
