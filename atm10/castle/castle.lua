-- castle: one turtle of the crew that digs the bigger rooms, finishes them and builds the castle on top.
--   castle <number>     first start, on my home spot (the setup turtle does this)
--   castle              carry on (startup does this by itself)
-- Five jobs: 1 filling the river where the new rooms come, 2 digging, 3 drying (rooms where water came back), 4 the rooms, 5 the castle. After each one everybody waits for
-- everybody, then the next one starts by itself.
-- The castle takes down the house on top, so that starts only when somebody presses Y on a turtle (or taps the status page).
-- I stand on a wired modem. On the same modems: the ME Bridge. From it I take blocks and coal, and I hand in what I dig.
-- With an ender modem on my free side the status page sees me everywhere, without one only when I'm home.
-- Slot 16 holds one furnace: placed, it shows me which way I'm facing. Where I am I know from my fuel: every move costs 1.
-- Never move me by hand; to start over from home: rm castle.*  then castle <number>
local V = "1.4"
local FLOORS, CAP = { 54, 44, 34, 24, 4, -6, -16, -26, -36, -56 }, 63
local HOME_Y, HZ, FURN, LANE = CAP + 1, -16, 16, 100        -- home row z -16, turtle 1 at x 0; lanes at y 100 (out) and 102 (back)
local STRIPX = -32                                          -- the free column west of the castle
local SH, LOW, WIDE = 15, 1, 15                             -- digging: my shaft is the outermost column; column 0 is the old wall, it stays till the rooms
local WEB = "https://raw.githubusercontent.com/landonracer109/BigReactors-CC/atm10/atm10/castle/"
local CHANNEL = 4471
local DX, DZ = { [0] = -1, 0, 1, 0 }, { [0] = 0, -1, 0, 1 } -- 0 west, 1 north, 2 east, 3 south
local NAMES = { west = 0, north = 1, east = 2, south = 3 }
local JOBS = { "river", "digging", "drying", "rooms", "castle" }
local function set(s, t) t = t or {}; for n in s:gmatch("%S+") do t[n:find(":") and n or "minecraft:" .. n] = true end return t end
local FILL = set("cobblestone cobbled_deepslate dirt regions_unexplored:peat_dirt")
local ROCK = set("stone deepslate granite diorite andesite tuff calcite dirt coarse_dirt rooted_dirt clay basalt smooth_basalt dripstone_block bedrock cobblestone cobbled_deepslate obsidian sculk grass_block mud mossy_cobblestone stone_bricks deepslate_tiles glowstone regions_unexplored:peat_dirt regions_unexplored:peat_grass_block")
local COAL = set("coal charcoal")
local FLUID = set("water lava")
-- what I never dig: machines, cables, chests, computers, other turtles
local KEEP = { "^ae2:", "^appflux", "^appmek", "^extendedae", "^advanced_ae", "^megacells", "^computercraft:", "^advancedperipherals:", "^mekanism", "^bigreactors", "^pylons:", "^draconicevolution", "^powah:", "^enderio:", "^industrialforegoing:", "^torchmaster:", "^mysticalag", "^elevatorid", "^functionalstorage", "^sophisticated", "^oritech:", "^modern_industrialization", "^ironfurnaces", "^flux", "^xnet", "^pipez", "^laserio", "^immersive", "^create", "^botany", "^farmingforblockheads",
  "chest$", "barrel", "hopper", "shulker", "furnace$", "smoker$", "anvil", "beacon", "enchanting", "crafting_table", "spawner", "_bed$", "cable", "conduit", "pipe", "dispenser", "dropper", "brewing" }
local function mine(n)
  if n:match("[^c]ore$") or n:match("^ae2:sky_stone_block") or n:match("raw_[%a_]*block$") or n:match("[^c]ore_") then return true end
  for _, p in ipairs(KEEP) do if n:match(p) then return false end end
  return true
end

local st                            -- saved: n, crew, stage (100 river, 200 digging, 300.. drying in rounds, 400 rooms, 500 castle), room, pass, phase, idx, try, off, skipped ...
local x, y, z, f                    -- plot coordinates, 0 0 = north-west corner of the old rooms
local plan                          -- south, za, rows, len, zc, clear, B, ops
local going = false
local function J() return math.floor(st.stage / 100) end
local function wetJob() return J() == 2 or J() == 3 end

---------------------------------------------------------------- files
local function save()
  local h = fs.open("castle.new", "w"); h.write(textutils.serialize(st)); h.close()
  if fs.exists("castle.state") then fs.delete("castle.state") end
  fs.move("castle.new", "castle.state")
end
local jl, jn = nil, 0
local function items() local n = 0; for i = 1, FURN - 1 do local d = turtle.getItemDetail(i); if d then n = n + d.count + (COAL[d.name] and 4 * d.count or 0) end end return n end   -- a kind of fingerprint of what's in me
local function note(tag, a, b, c, d)
  if jn > 3000 then
    if jl then jl.close() end
    if fs.exists("castle.log") then if fs.exists("castle.old") then fs.delete("castle.old") end fs.move("castle.log", "castle.old") end
    jl, jn = nil, 0
  end
  jl = jl or fs.open("castle.log", "a")
  jl.writeLine(table.concat({ tag, a, b, c, d, st.stage, st.room, st.pass, st.phase, st.idx, st.try, items() }, " ")); jl.flush(); jn = jn + 1
end
local function here() note("P", turtle.getFuelLevel(), x, y, z) end
local function stop(t) printError(t); error("", 0) end

---------------------------------------------------------------- talking
local wired, air
local function modems()
  wired, air = nil, nil
  for _, s in ipairs({ "bottom", "left", "right", "front", "back", "top" }) do
    if peripheral.getType(s) == "modem" then
      local m = peripheral.wrap(s)
      if m.isWireless() then air = m elseif m.getNameLocal() then wired = m end
    end
  end
end
local told, trouble, sentAt, ops = nil, nil, -1e9, nil
local function progress()
  if wetJob() then
    local done = (st.room - 1) * 100 + math.min(95, (st.pass - 1) * 100 / 7)
    return done, #FLOORS * 100
  end
  return st.idx, ops and #ops or 1
end
local tally, tallyAt = nil, -1e9          -- see further down
local function tell(now)
  if not (wired or air) or not now and os.clock() - sentAt < 8 then return end
  sentAt = os.clock()
  local a, b = progress()
  local m = { union = st.union, found = st.found, castle = V, n = st.n, crew = st.crew, stage = st.stage, idle = st.idle, done = a, of = b, x = x, y = y, z = z, fuel = turtle.getFuelLevel(), msg = told, bad = trouble, skipped = st.skipped }
  if tally and sentAt - tallyAt > 45 then tallyAt = sentAt; m.put, m.bag = tally() end
  if air then air.transmit(CHANNEL, CHANNEL, m) end
  if wired and x == st.n - 1 and y == HOME_Y and z == HZ then wired.transmit(CHANNEL, CHANNEL, m) end      -- only at home: anywhere else another turtle may be below me
end
local function say(t, bad)                 -- bad: somebody has to look at me
  trouble = bad or nil
  if t ~= told then told = t; print(t); tell(true) else tell() end
end

---------------------------------------------------------------- moving and digging
local look = { f = turtle.inspect, u = turtle.inspectUp, d = turtle.inspectDown }
local dig = { f = turtle.dig, u = turtle.digUp, d = turtle.digDown }
local put = { f = turtle.place, u = turtle.placeUp, d = turtle.placeDown }
local hit = { f = turtle.attack, u = turtle.attackUp, d = turtle.attackDown }
local SIDE = { f = "in front of me", u = "above me", d = "below me" }
local function at() local h = st.n - 1 - x; return (x == st.n - 1 and "" or math.abs(h) .. (h > 0 and " west, " or " east, ")) .. (z - HZ) .. " south and " .. math.abs(y - HOME_Y) .. (y >= HOME_Y and " above" or " below") .. " my home spot" end
local function face(w)
  while f ~= w do
    if (f + 1) % 4 == w then turtle.turnRight(); f = (f + 1) % 4 else turtle.turnLeft(); f = (f + 3) % 4 end
  end
end
local function is(want, name) if type(want) == "table" then return want[name] end return want == name end
local function find(want, keep) for i = 1, FURN - 1 do local d = turtle.getItemDetail(i); if d and is(want, d.name) and d.count > (keep or 0) then return i, d.count end end end
local function have(want) local n = 0; for i = 1, FURN - 1 do local d = turtle.getItemDetail(i); if d and is(want, d.name) then n = n + d.count end end return n end
local function free() local n = 0; for i = 1, FURN - 1 do if turtle.getItemCount(i) == 0 then n = n + 1 end end return n end
local restock
local function roomOf(h) if h > CAP then return 0 end for r, s in ipairs(FLOORS) do if h > s then return r end end return #FLOORS end
local function found(h) local q = roomOf(h or y); if q > 0 and not (st.found or ""):find(" " .. q .. " ", 1, true) then st.found = (st.found or " ") .. q .. " "; save(); if os.getenv then print("WET " .. q .. " at " .. x .. " " .. y .. " " .. z) end end end   -- rooms with water, for the drying
local function damp() found(); if not st.damp then st.damp = true; save() end end
local function wetHere() found(); if not st.wet then st.wet = true; st.damp = true; save() end end
-- the old 2x2 below ground is off limits: I never dig or place anything in there, whatever my list says
local function old(s)
  local a, b, c = x, y, z; if s == "f" then a, c = x + DX[f], z + DZ[f] elseif s == "u" then b = y + 1 else b = y - 1 end
  return a >= 0 and a < 32 and c >= 0 and c < 32 and b < CAP
end
local function fill(s)                -- one filler block on that side
  local i = find(FILL)
  if not i then
    if going or not wetJob() then return false end
    restock("cobblestone"); i = find(FILL)
  end
  if old(s) then return false end
  turtle.select(i); local ok = put[s](); turtle.select(1); return ok
end
-- digs that side empty; false and why when I can't. While digging the rooms, water and lava sources are plugged and dug away.
local function clear(s)
  local plugs = 0
  for _ = 1, 60 do
    local there, b = look[s]()
    if not there then return true end
    if old(s) then return false, "the old base (" .. b.name .. ")" end
    if FLUID[b.name] then
      if J() == 3 then wetHere() end
      if J() == 1 or J() == 5 or not (b.state and b.state.level == 0) or y > CAP then return true end
      if wetJob() then wetHere() end; plugs = plugs + 1
      if plugs > 2 or not fill(s) then return true end      -- it keeps coming back: the layer gets packed later
    elseif b.name == "minecraft:bubble_column" then if not wetJob() then return true end wetHere(); if not fill(s) then return true end
    elseif b.name:match("^computercraft:turtle") then return false, "another turtle", true
    elseif not mine(b.name) then return false, b.name
    else
      turtle.select(1); local ok, why = dig[s]()
      if not ok and look[s]() then hit[s](); local _, c = look[s](); if c and c.name == b.name and _ then return false, b.name .. " (" .. tostring(why) .. ")" end end
      if s ~= "d" then sleep(0) end      -- gravel may drop in
    end
  end
  return false, "falling blocks"
end
local function step(s)                -- one block f, u or d
  local go = s == "f" and turtle.forward or s == "u" and turtle.up or turtle.down
  local nx, ny, nz = x, y, z
  if s == "f" then nx, nz = x + DX[f], z + DZ[f] elseif s == "u" then ny = y + 1 else ny = y - 1 end
  note("M", nx, ny, nz, turtle.getFuelLevel())
  local tries, was = 0, nil
  if wetJob() and ny < CAP and nz ~= HZ then local there, b = look[s](); if there and FLUID[b.name] and (J() == 3 or b.state and b.state.level == 0) then found(ny); if fill(s) then clear(s) end end end   -- I'd fly right through it
  while true do
    local ok, why = go()
    if ok then break end
    tries = tries + 1
    if turtle.getFuelLevel() == 0 then
      local i = find(COAL); if i then turtle.select(i); turtle.refuel(); turtle.select(1); here(); note("M", nx, ny, nz, turtle.getFuelLevel()) else say("Out of fuel: put coal in me.", true); sleep(5) end
    else
      local can, what, crew = clear(s)
      if crew then sleep(0.4)
      elseif not can then was = was or told; say(what .. " is in my way, " .. SIDE[s] .. ". I'm " .. at() .. ". Take it away and I carry on.", true); sleep(3)
      else hit[s]() end
      if tries > 40 then was = was or told; say("I can't move (" .. tostring(why) .. "). I'm " .. at() .. ". Still trying; are the chunks loaded?", true); sleep(3) end
    end
  end
  x, y, z = nx, ny, nz; here()
  if was then say(was) else tell() end
end
local function toX(tx) while x ~= tx do face(tx < x and 0 or 2); step("f") end end
local function toZ(tz) while z ~= tz do face(tz < z and 1 or 3); step("f") end end
local function toY(ty) while y ~= ty do step(ty > y and "u" or "d") end end

---------------------------------------------------------------- underground my piece is 16 deep: u counts away from the old rooms, v along them
local function U() if plan.south then return z - 32 end return x - 32 end
local function VV() if plan.south then return x end return z end
local function toU(t) if plan.south then toZ(t + 32) else toX(t + 32) end end
local function toV(t) if plan.south then toX(t) else toZ(t) end end
local function faceF(w) if plan.south then w = ({ [0] = 1, 0, 3, 2 })[w] end face(w) end   -- 0 to the old rooms, 2 away from them, 1 and 3 along
local function shaftXZ() if plan.south then return plan.za, 32 + SH end return 32 + SH, plan.za end

---------------------------------------------------------------- flying: out at 100, back at 102. In one job everybody goes the same way round, so nobody meets head-on
local function post() if J() == 5 then return STRIPX, plan.zc end return shaftXZ() end      -- where my own column is
local function flyOut()
  local px, pz = post()
  if x == px and z == pz then return end
  if z == HZ and x ~= px then toY(LANE); toX(px) end      -- also when a restart caught me on the way home, two higher
  if z ~= pz then toY(LANE); toZ(pz) end
end
local function flyHome()                    -- from my column, or somewhere on the way
  if not (x == st.n - 1 and z == HZ) then
    if z ~= HZ then toY(LANE + 2); toZ(HZ) end
    if x ~= st.n - 1 then toY(LANE + 2); toX(st.n - 1) end
  end
  toY(HOME_Y)
end
local function onWay() return y >= LANE and (z == HZ or x == (post())) or z == HZ end

---------------------------------------------------------------- the ME: straight through the modem under me
local bridge
local function dock()
  while true do
    modems(); bridge = peripheral.find("me_bridge")
    if not wired then say("I need the wired modem under me, switched on: right-click it so it turns red.", true); sleep(3)
    elseif not bridge then say("I can't see the ME Bridge. Right-click the modem that touches it, so it turns red.", true); sleep(3)
    else return wired.getNameLocal() end
  end
end
local function ask(what, ...) local ok, n, why = pcall(bridge[what], ...); return ok and tonumber(n) or 0, ok and why or n end
local function burn(limit)            -- only 16 or more at once: my fuel level tells me where I was
  for i = 1, FURN - 1 do
    local d = turtle.getItemDetail(i)
    if d and COAL[d.name] and d.count >= 16 and turtle.getFuelLevel() < limit then
      local n = math.max(16, math.min(d.count, math.ceil((limit - turtle.getFuelLevel()) / 80)))
      turtle.select(i); note("H", turtle.getFuelLevel(), n, 0, 0)
      if turtle.refuel(n) then here() end
    end
  end
  turtle.select(1)
end
local function unload(keep)           -- hand in everything that isn't in keep; keep = name -> how many may stay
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
local function short(k) return k == COAL and "coal" or k == FILL and "cobblestone" or (k:gsub("^.*:", ""):gsub("_", " ")) end
local function take(want, n)          -- up to n of it from the ME; how many I have then
  local me, got = dock(), have(want)
  for _, name in ipairs(type(want) == "table" and (want == COAL and { "minecraft:coal", "minecraft:charcoal" } or { "minecraft:cobblestone", "minecraft:cobbled_deepslate" }) or { want }) do
    while got < n do local k = ask("exportItem", me, { name = name, count = math.min(64, n - got) }); if k <= 0 then break end got = got + k end
  end
  return got
end
local function need(want, n, least)   -- waits until I have at least that many
  while true do
    local got = take(want, n); if got >= least then return got end
    say("Waiting for " .. short(want) .. ": I have " .. got .. ", I need " .. least .. ".", true); sleep(10)
  end
end
local function fuelUp(low)
  burn(6000)
  while turtle.getFuelLevel() < low do need(COAL, 64, 16); burn(6000) end
end
local function gear()                 -- an ender modem for my free side, when the ME has one
  if air or st.gear then return end
  local MODEM = { ["computercraft:wireless_modem_advanced"] = true, ["computercraft:wireless_modem_normal"] = true }
  local i = find(MODEM); if not i then take("computercraft:wireless_modem_advanced", 1); i = find(MODEM) end
  if not i then return end
  for _, s in ipairs({ "left", "right" }) do
    local equip = s == "left" and turtle.equipLeft or turtle.equipRight
    turtle.select(i); equip()
    if turtle.getItemCount(i) == 0 then break end      -- that side was free
    equip()                                             -- my pickaxe is there: put it back
  end
  turtle.select(1); st.gear = true; save(); modems()
end

---------------------------------------------------------------- job 1: digging, room by room, top to bottom
local function roomTop(r) return (r == 1 and CAP or FLOORS[r - 1]) - 1 end
local function passes(r)              -- centre layer, dig above, dig below; the last one stands on the floor
  local t, s, out = roomTop(r), FLOORS[r], {}
  if r == 1 then out[1] = { c = t, d = true, cap = true }; t = t - 2 end
  while t - s > 2 do
    if t - s >= 5 then out[#out + 1] = { c = t - 1, u = true, d = true }; t = t - 3
    elseif t - s == 4 then out[#out + 1] = { c = t, d = true }; t = t - 2
    else out[#out + 1] = { c = t }; t = t - 1 end
  end
  out[#out + 1] = { c = s + 1, u = true, floor = true }
  return out
end
local function cellOf(i)              -- zigzag rows from my shaft
  local r = math.floor(i / WIDE); local k = i % WIDE
  return (r % 2 == 0) and SH - k or LOW + k, plan.za + r, r
end
local function wallList(r)
  local L, lo, hi, za, rows = {}, FLOORS[r] + 1, roomTop(r), plan.za, plan.rows
  local function col(cx, cz, w) local a, b, d = lo, hi, 1; if #L > 0 and L[#L][2] - lo > hi - L[#L][2] then a, b, d = hi, lo, -1 end for yy = a, b, d do L[#L + 1] = { cx, yy, cz, w } end end
  for i = 0, rows - 1 do col(SH, za + i, 2) end
  if za + rows == plan.len then for cx = SH, LOW, -1 do col(cx, plan.len - 1, 3) end end
  for i = rows - 1, 0, -1 do col(LOW, za + i, 0) end
  if za == 0 then for cx = LOW, SH do col(cx, 0, 1) end end
  return L
end
local function goHome()               -- from anywhere in my own piece
  going = true
  if x == st.n - 1 and z == HZ then toY(HOME_Y); going = false; return end
  if not onWay() then
    if (J() == 1 or J() == 5) and y < HOME_Y then toY(HOME_Y) end      -- up out of the hole I was filling
    if J() == 5 then
      if ops[st.idx + 1] and (ops[st.idx + 1][4] == "f" or ops[st.idx] and ops[st.idx][4] == "f") then toY(y + 1) end
      local up = math.max(ops[st.idx] and ops[st.idx][7] or 0, ops[st.idx + 1] and ops[st.idx + 1][7] or 0); if y < up then toY(up) end
      toZ(plan.zc); toX(STRIPX)
    elseif y <= CAP then
      if wetJob() and st.phase == "dig" and y == passes(st.room)[st.pass].c and U() ~= SH then   -- back through what's already dug
        local _, _, r = cellOf(st.idx)
        if r % 2 == 1 and VV() == plan.za + r then toV(VV() - 1) end
      end
      toU(SH); toV(plan.za)
    end
  end
  flyHome(); going = false
end
local function toShaft() if y > CAP or U() ~= SH or VV() ~= plan.za then if onWay() then flyOut() else toU(SH); toV(plan.za) end end end
---------------------------------------------------------------- the UPDATE button of the status screen: only at home, only over the wire. The new program goes on where the old one was
local upgrade, askUpdate
do
  local ME, FROM, tried = "castle", "https://raw.githubusercontent.com/landonracer109/BigReactors-CC/atm10/atm10/castle/", -1e9
  upgrade = function(m)
    local want = type(m) == "table" and m.castle and type(m.update) == "table" and m.update[ME]
    if type(want) ~= "string" or want == V or not (x == st.n - 1 and y == HOME_Y and z == HZ) or os.clock() - tried < 30 then return end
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
  askUpdate = function()               -- every time I come home: a second to hear whether there's something new
    if not wired then return end
    wired.open(CHANNEL); local timer = os.startTimer(1)
    while true do
      local e, a, _, _, m = os.pullEvent()
      if e == "timer" and a == timer then return elseif e == "modem_message" and type(m) == "table" and m.update and a == peripheral.getName(wired) then upgrade(m); return end
    end
  end
end
local function service(want)
  askUpdate()
  local keep = {}
  burn(6000)
  if want or st.phase ~= "dig" or st.wet then keep["minecraft:cobblestone"] = 640 end
  unload(keep); fuelUp(2500)
  if want == "cobblestone" then need(FILL, 384, 32) end
  tell(true)
end
restock = function(want)              -- home and back to exactly this spot and direction
  local bx, by, bz, bf = x, y, z, f; local bu, bv = U(), VV()
  local r = st.phase == "dig" and select(3, cellOf(st.idx)) or 0
  goHome(); service(want); going = true; flyOut(); toY(by)
  if st.phase == "dig" and r % 2 == 1 and bv == plan.za + r and bu ~= SH then toV(bv - 1); toU(bu); toV(bv) else toV(bv); toU(bu) end
  going = false; face(bf)
end
local function check()
  if free() <= 1 or turtle.getFuelLevel() < 700 then
    if free() > 1 and find(COAL, 15) then burn(3000) end
    if free() <= 1 or turtle.getFuelLevel() < 700 then restock() end
  end
end
local function solid(s)               -- makes sure that side is solid
  if old(s) then return true end
  for _ = 1, 40 do
    local there, b = look[s]()
    if there and ROCK[b.name] then return true end
    if there and FLUID[b.name] then damp() end
    if there and not FLUID[b.name] then
      if not mine(b.name) then return true end          -- a cable or machine stays
      turtle.select(1)
      if not dig[s]() then local again, c = look[s](); if again and not FLUID[c.name] then st.skipped = (st.skipped or 0) + 1; return false end end
    end
    if fill(s) then local a, c = look[s](); if a and ROCK[c.name] then return true end end
  end
end
local function atLayer(c) if y ~= c then toShaft(); toY(c) end end
local function digPass(p)
  while st.idx < WIDE * plan.rows do
    check()
    local cu, cv = cellOf(st.idx)
    atLayer(p.c)
    if VV() ~= cv and U() ~= cu then toV(cv) end
    toU(cu); toV(cv)
    if p.u then clear("u") end
    if p.d then clear("d") end
    if p.cap and not (cu == SH and cv == plan.za) then solid("u") end
    if p.floor then solid("d") end
    st.idx = st.idx + 1; here()
  end
end
-- a flooded pass: pack it solid, from the far row back to my shaft; then it's dug again. The walls next to it too, or the water would come straight back
local function pack(p)
  local za, rows = plan.za, plan.rows
  local function around() if p.u then solid("u") end if p.d then solid("d") end end
  local function backTo(u, v)
    local nx, nz = u + 32, v; if plan.south then nx, nz = v, u + 32 end
    note("M", nx, y, nz, turtle.getFuelLevel())
    while not turtle.back() do      -- something fell in behind me
      local w = f; face((w + 2) % 4); clear("f"); face(w); note("M", nx, y, nz, turtle.getFuelLevel()); sleep(0.5)
    end
    x, z = nx, nz; here(); solid("f")
  end
  local R = {}
  if za == 0 then R[1] = -1 end
  for r = za + rows == plan.len and plan.len or za + rows - 1, za, -1 do R[#R + 1] = r end
  while st.idx < #R do
    local rz = R[st.idx + 1]
    local edge = rz == -1 or rz == plan.len
    atLayer(p.c); toU(SH); toV(rz)
    if not edge then toU(SH + 1); around(); toU(SH); faceF(2); solid("f") end
    for cu = SH - 1, LOW, -1 do check() toU(cu); around() end
    faceF(0)
    for cu = LOW + 1, SH do backTo(cu, rz) end
    if rz ~= za then
      around()
      if rz == -1 then toV(0); faceF(1) else toV(rz - 1); faceF(3) end
      solid("f")
    end
    st.idx = st.idx + 1; here()
  end
end
local function wallPass()
  local walls = wallList(st.room)
  if y <= FLOORS[st.room] or y > roomTop(st.room) then toShaft(); toY(roomTop(st.room)) end
  while st.idx < #walls do
    check()
    local c = walls[st.idx + 1]
    toU(c[1]); toV(c[3]); toY(c[2]); faceF(c[4]); solid("f")
    st.idx = st.idx + 1; here()
  end
end
local function mopPass(p)             -- after the walls: did water come back along the edges I share with my neighbours?
  while st.idx < 2 * WIDE do
    check()
    local i = st.idx
    atLayer(p.c)
    local cu, cv = i < WIDE and SH - i or LOW + i - WIDE, i < WIDE and plan.za or plan.za + plan.rows - 1
    if VV() ~= cv then toU(cu); toV(cv) end
    toU(cu)
    if p.u then clear("u") end
    if p.d then clear("d") end
    st.idx = i + 1; here()
  end
end
local function nextUp(phase, pass, room, try) st.phase, st.pass, st.room, st.try, st.idx = phase, pass or st.pass, room or st.room, try or 0, 0; save(); here() end
local function closeUp()
  st.phase = "close"; toShaft(); say("All dug, closing my shaft behind me")
  while y <= CAP do
    toY(y + 1)
    local slab = y - 1 == CAP; for _, v in ipairs(FLOORS) do slab = slab or v == y - 1 end
    if slab then solid("d") end
  end
  goHome(); unload({})
end
local function digging()
  while st.room <= #FLOORS do
    local P = passes(st.room)
    if st.phase == "dig" then
      local p = P[st.pass]
      say(("Digging room %d of %d, layer %d of %d"):format(st.room, #FLOORS, st.pass, #P))
      if st.idx == 0 and st.wet then st.wet = false; save() end
      digPass(p); toShaft()
      -- found water or lava sources: go over the layer again (1st, 3rd, 5th time) or pack it solid first
      if st.wet and st.try < 6 then nextUp(st.try % 2 == 0 and "dig" or "pack", nil, nil, st.try + 1)
      elseif st.pass < #P then nextUp("dig", st.pass + 1)
      else nextUp("walls") end
    elseif st.phase == "pack" then
      say("Water or lava in room " .. st.room .. ": packing the layer with stone, then digging it again")
      pack(P[st.pass]); toShaft(); nextUp("dig", nil, nil, st.try)
    elseif st.phase == "mop" then
      if st.idx == 0 and st.wet then st.wet = false; save() end
      mopPass(P[st.pass]); toShaft()
      if st.wet and (st.mops or 0) < 4 then st.mops = (st.mops or 0) + 1; nextUp("pack", nil, nil, 1)
      elseif st.pass < #P then nextUp("mop", st.pass + 1)
      else st.mops = 0; st.damp = false; nextUp("dig", 1, st.room + 1) end
    else
      say("Room " .. st.room .. ": closing the walls"); wallPass(); toShaft()
      if st.damp then nextUp("mop", 1) else nextUp("dig", 1, st.room + 1) end
    end
  end
  closeUp()
end

-- job 3: water found its way back where two of us dug at different times. In rounds, everybody waiting for everybody in between:
-- 0 look at every spot of those rooms, 1 pack the ones that are wet with stone, 2 dig that out again; until round 0 finds nothing
local function drying()
  local what, rooms = (st.stage - 300) % 3, {}
  for n, l in (st.union or ""):gmatch("(%d+):([%d ]*)") do if math.abs(tonumber(n) - st.n) <= 1 then for q in l:gmatch("%d+") do rooms[tonumber(q)] = true end end end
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
local function kindOf(o) if o[4] == "w" then return "rock" end if not o[5] then return nil end return plan.B[o[5]] or "rock" end
local function carry()                -- what the next jobs need, as much as fits
  local N, order, slots = {}, {}, 0
  local most = J() == 5 and ops[st.idx + 1] and ops[st.idx + 1][7] and ops[st.idx + 1][2] > 65 and 14 or 11      -- above the ground there's nothing left to dig
  for i = st.idx + 1, #ops do
    local k = kindOf(ops[i])
    if k == "rock" then k = "minecraft:cobblestone" end
    if J() == 4 and ops[i][4] == "c" and not N["minecraft:cobblestone"] then k = "minecraft:cobblestone" end    -- water may sit behind the old wall
    if k then
      local full = false
      for _ = 1, k == "minecraft:cobblestone" and 8 or 1 do
        local h = N[k] or 0
        if h % 64 == 0 then if slots >= most then full = true break end slots = slots + 1 end
        if h == 0 then order[#order + 1] = k end
        N[k] = h + 1
      end
      if full then break end
    end
  end
  return N, order
end
local function load()
  askUpdate()
  local digs = 0; for i = st.idx + 1, math.min(#ops, st.idx + 60) do if ops[i][4] == "c" then digs = digs + 1 end end
  local N, order = carry()
  if digs > 40 then N, order = {}, {} end       -- clearing: come empty
  burn(6000); unload(N)
  for i = 1, FURN - 2 do                -- put split stacks back together
    local a = turtle.getItemDetail(i)
    for j = i + 1, FURN - 1 do local b = a and turtle.getItemCount(i) < 64 and turtle.getItemDetail(j); if b and b.name == a.name then turtle.select(j); turtle.transferTo(i) end end
  end
  fuelUp(math.max(2500, 1500 + 3 * math.max(0, y)))
  local first = order[1]
  local function real(k) return k == "minecraft:cobblestone" and FILL or k end
  for _, k in ipairs(order) do take(real(k), N[k]) end
  if first then need(real(first), N[first], math.min(N[first], 16)) end
  if N["minecraft:cobblestone"] then N["minecraft:cobbled_deepslate"] = 640 end
  unload(N); tallyAt = -1e9; tell(true)
end
local function same(want, name) if want == "rock" then return ROCK[name] end return want == name end
local function ensure(s, want)
  if old(s) then return false, "that is the old base" end
  for try = 1, 30 do
    local there, b = look[s]()
    if there and same(want, b.name) then return true end
    local ok, why, crew = true, nil, false
    if there and not FLUID[b.name] then ok, why, crew = clear(s) end
    if crew then sleep(0.5)
    elseif not ok then return false, why
    else
      local i = find(want == "rock" and FILL or want); if not i then return false, "none left" end
      turtle.select(i); put[s](); turtle.select(1)
      if try > 3 then hit[s](); sleep(0.5) end
    end
  end
  return false, "it doesn't stay"
end
local function goTo(o)
  local tx, ty, tz, what = o[1], o[2], o[3], o[4]
  if x == tx and y == ty and z == tz then return end
  if J() == 1 then if y < HOME_Y then toY(HOME_Y) end if y > HOME_Y and (x ~= tx or z ~= tz) then toY(HOME_Y) end toU(tx > 31 and tz < 48 and not plan.south and tx - 32 or tz - 32); toX(tx); toZ(tz); toY(ty); return end
  if J() == 4 then
    local col = st.idx > 0 and ty ~= y and roomOf(ty) ~= roomOf(y)
    if y > CAP or onWay() or col then toShaft(); toY(ty) end
    if y ~= ty and (x ~= tx or z ~= tz) and ty > y then toX(tx); toZ(tz) end
    toY(ty); if plan.south then toZ(tz) else toX(tx) end toX(tx); toZ(tz)
    return
  end
  if o[7] and (x ~= tx or z ~= tz) and y > (what == "f" and ty + 1 or ty) and y >= o[7] then toX(tx); toZ(tz) end      -- high up: first across, then down
  if what == "m" then toY(ty); toX(tx); toZ(tz); return end
  if what == "f" and y == ty and z == tz and tx > x and st.idx > 0 and ops[st.idx][4] == "f" then toX(tx); return end      -- slabs go from west to east
  local over = what == "f" and ty + 1 or ty
  if y < over then toY(over) end
  if what ~= "f" and y > over then toY(over) end
  if z ~= tz and x ~= tx and math.abs(z - tz) == 1 and what == "c" then toZ(tz) end
  toX(tx); toZ(tz); toY(ty)
end
local function part() if J() == 1 then return "Filling the river" end if J() == 4 then return "Finishing room " .. math.max(1, roomOf(ops[st.idx + 1][2] - 1)) end
  local o = ops[st.idx + 1]; return o[4] == "c" and "Clearing the land" or o[4] == "w" and "Filling holes under the castle" or "Building the castle, height " .. (o[4] == "f" and o[2] or o[2] - 1) end
-- a better order for the castle: a few layers of one wall at a time, not every layer across all of it. What's done stays done.
local function key(o) return table.concat({ o[1], o[2], o[3], o[4], o[5] or "", o[6] or "" }, ",") end
local function betterOrder()
  if J() ~= 5 or fs.exists("castle.five") or not http or st.idx >= #ops then return end
  local r = http.get(WEB .. "order/" .. st.n .. ".txt"); if not r then return end
  local t = r.readAll(); r.close(); local L, n = {}, tonumber(t:match("^castle (%d+)"))
  if not n or not t:match("\nend%s*$") then return end
  local done, have, all = {}, {}, 0; for i = 1, #ops do if ops[i][4] ~= "m" then local q = key(ops[i]); if i <= st.idx then done[q] = true end have[q] = true; all = all + 1 end end
  local new, five, count = {}, {}, 0
  for a, b, c, w, r2 in t:gmatch("\n(%-?%d+),(%-?%d+),(%-?%d+),(%a)([^\n\r]*)") do
    local q, g, s = r2:match("^,?(%d*),?(%d*),?(%d*)$"); new[#new + 1] = { tonumber(a), tonumber(b), tonumber(c), w, tonumber(q or ""), tonumber(g or ""), tonumber(s or "") } end
  if #new ~= n then return end
  for _, o in ipairs(new) do if o[4] ~= "m" then if not have[key(o)] then return end count = count + 1 end end
  if count ~= all then return end                              -- not exactly my blocks: leave it
  for i = 1, st.idx do five[i] = ops[i] end
  local i, hop = 1, {}                                      -- hop: the way over to the next piece, only when something is left to do there
  local function put5(o) for _, q in ipairs(hop) do if q[7] == o[7] then five[#five + 1] = q end end; hop = {}; five[#five + 1] = o end
  while i <= n do local o = new[i]
    if o[4] == "m" and new[i + 2] and new[i + 2][4] == "u" then      -- a stair with its way there and back
      if not done[key(new[i + 2])] then for j = i, i + 4 do put5(new[j]) end end
      i = i + 5
    elseif o[4] == "m" then hop = { o, new[i + 1] }; i = i + 2
    else if not done[key(o)] then put5(o) end i = i + 1 end
    if i % 500 == 0 then sleep(0) end
  end
  local h = fs.open("castle.five.new", "w"); if not h then return end
  h.writeLine("castle " .. #five); for _, o in ipairs(five) do h.writeLine((("%d,%d,%d,%s,%s,%s,%s"):format(o[1], o[2], o[3], o[4], o[5] or "", o[6] or "", o[7] or ""):gsub(",+$", ""))) end; h.writeLine("end"); h.close()
  fs.move("castle.five.new", "castle.five"); ops = five; print("New building order: fewer long flights")
  load()                                                    -- the bag was packed for the old one
end
local function building()
  while st.idx < #ops do
    local o = ops[st.idx + 1]; local k = kindOf(o)
    local lack = k and not find(k == "rock" and FILL or k)
    local inStair = false
    if o[7] then
      local function is2(j, w) local q = ops[st.idx + 1 + j]; return q and q[4] == w end
      inStair = o[4] == "u" or o[4] == "m" and (is2(1, "u") or is2(-1, "u") or is2(-1, "m") and is2(-2, "u"))
      if o[4] == "m" and not inStair then for j = 2, 5 do local q = ops[st.idx + j]; if not q then break end if q[4] ~= "m" then if q[4] == "u" then k = kindOf(q); lack = k and not find(k) end break end end end
    end
    if lack or not inStair and turtle.getFuelLevel() < 700 or not (o[7] and o[2] > 65) and not inStair and free() < 2 and o[4] ~= "m" or st.fresh then
      if not (x == st.n - 1 and z == HZ) then say("Going home for " .. (lack and short(k == "rock" and FILL or k) or "a break")) end
      goHome(); load(); betterOrder(); if st.fresh then st.fresh = nil; save() end
      o = ops[st.idx + 1]; k = kindOf(o)
    end
    say(part())
    if z == HZ or onWay() and not (J() == 5 and x == STRIPX and z == plan.zc) then
      flyOut()
      if J() == 5 then toY(o[7] or (o[4] == "c" or o[4] == "w") and o[2] or o[2] + 1); toZ(o[3]); if o[7] then toX(o[1]) end end
    end
    if J() == 5 and o[7] and x == STRIPX then if y < o[7] then toY(o[7]) end toZ(o[3]); toX(o[1]) end      -- a restart caught me on the way up beside the castle: first above what stands
    goTo(o)
    if o[6] then face(o[6]) end
    local ok, why = true, nil
    if o[4] == "w" then                -- down through water and air to firm ground, then up again with stone under me, up to y 62
      while y > (o[5] or 30) + 1 do local there, b = look.d(); if there and ROCK[b.name] then break end if there and not mine(b.name) then break end toY(y - 1) end
      while y < HOME_Y do toY(y + 1); if y < HOME_Y then ok, why = ensure("d", "rock"); if not ok then break end end end
      if why == "none left" then toY(HOME_Y) end
    elseif o[4] == "c" then clear("u"); clear("d")
    elseif o[4] ~= "m" then ok, why = ensure(o[4], k) end
    if ok or why ~= "none left" then
      if not ok then st.skipped = (st.skipped or 0) + 1; save(); print("Left out: " .. k .. " " .. at() .. " (" .. tostring(why) .. ")") end
      st.idx = st.idx + 1; here()
    end
  end
  goHome(); unload({})
end

---------------------------------------------------------------- waiting for the others at home
local function waitForAll()           -- everybody finished this step, and for the castle somebody said yes
  st.idle = true; save(); fuelUp(2500); dock(); wired.open(CHANNEL)
  local seen, notes, ready, yes, ahead = { [st.n] = true }, { [st.n] = st.found or "" }, 0, false, nil
  local timer = os.startTimer(0)
  while true do
    local e, a, _, _, m = os.pullEvent()
    if e == "timer" and a == timer then
      local miss = {}; for i = 1, st.crew do if not seen[i] then miss[#miss + 1] = i end end
      if ahead then break end
      if #miss == 0 then ready = ready + 1 end
      if #miss > 0 then say(("My part of the %s is done. Waiting for %s"):format(JOBS[J()], #miss > 12 and #miss .. " turtles" or "turtle " .. table.concat(miss, " ")))
      elseif J() == 4 and not yes then say("All rooms are done! Empty the house on top first: it goes. Then press Y on any turtle to start the castle.") end
      tell(true); timer = os.startTimer(2)
      if ready >= 4 and (J() ~= 4 or yes) then break end
    elseif e == "modem_message" and type(m) == "table" and m.castle and a == peripheral.getName(wired) then
      upgrade(m)
      if m.go == J() + 1 then yes = true
      elseif m.n and m.stage then
        if m.stage > st.stage then if not ahead or m.stage < ahead.stage then ahead = m end          -- somebody has gone on already
        elseif m.stage == st.stage and m.idle then seen[m.n] = true; notes[m.n] = m.found or "" end
      end
    elseif e == "char" and a:lower() == "y" and J() == 4 and ready > 0 then yes = true; for _ = 1, 3 do wired.transmit(CHANNEL, CHANNEL, { castle = V, go = 5 }) end end
  end
  local union, next = "", nil
  if ahead then next, union = ahead.stage, ahead.union or ""
  else
    for i = 1, st.crew do if (notes[i] or ""):match("%d") then union = union .. i .. ":" .. notes[i] end end
    if J() == 2 then next = union ~= "" and 300 or 400
    elseif J() == 3 then local step = (st.stage - 300) % 3
      if step == 0 then next = (union == "" or st.stage >= 390) and 400 or st.stage + 1 else next = st.stage + 1; if step == 1 then union = st.union end end
    else next = st.stage + 100 end
  end
  -- which rooms: found by the check, then packed and dug, then checked again (and where the digging met water)
  if J() == 3 and (st.stage - 300) % 3 == 2 and not ahead then union = (st.union or "") .. union end
  st.idle, st.stage, st.union, st.found, st.idx, st.fresh, st.try, st.wet, st.damp = nil, next, union, nil, 0, true, 0, false, false
  if J() == 2 then st.room, st.pass, st.phase = 1, 1, "dig" elseif J() == 3 then st.room, st.pass, st.phase = 0, 0, "dig" else st.room, st.pass, st.phase = 0, 0, "list" end
  save(); here()
end

---------------------------------------------------------------- where am I
local function tidy()                 -- the furnace belongs in slot 16
  local d = turtle.getItemDetail(FURN)
  if d and d.name == "minecraft:furnace" then return true end
  if d then turtle.select(FURN); for i = 1, FURN - 1 do if turtle.getItemCount(i) == 0 then turtle.transferTo(i); break end end end
  for i = 1, FURN - 1 do local q = turtle.getItemDetail(i); if q and q.name == "minecraft:furnace" then turtle.select(i); turtle.transferTo(FURN); break end end
  turtle.select(1); d = turtle.getItemDetail(FURN); return d and d.name == "minecraft:furnace"
end
local function readFacing()           -- a furnace I place above or below me looks back at me
  local function read(s) local there, b = look[s](); if there and b.name == "minecraft:furnace" then return b.state and NAMES[b.state.facing] end end
  tidy(); local s, d, was
  for _, q in ipairs({ "u", "d" }) do if not d then d = read(q); s = d and q end end
  if not d then
    if turtle.getItemCount(FURN) == 0 then return nil end
    for _, q in ipairs({ "u", "d" }) do if not s then local there, b = look[q](); if not there or FLUID[b.name] then s = q end end end
    if not s then for _, q in ipairs({ "u", "d" }) do if not s then local _, b = look[q](); if mine(b.name) and not b.name:match("turtle") then turtle.select(1); if dig[q]() then s = q; was = b.name end end end end end
    if not s then return nil end
    turtle.select(FURN)
    for _ = 1, 20 do if put[s]() then break end sleep(0.3); hit[s](); turtle.select(FURN) end
    d = read(s)
  end
  if d then turtle.select(FURN); dig[s](); tidy() end
  local back = was and (find(was) or ROCK[was] and find(FILL)); if back then turtle.select(back); put[s]() end
  turtle.select(1)
  return d and (d + 2) % 4
end
local function lost() stop("I can't tell where I am. Bring me back to my home spot. Then: rm castle.*   and: castle " .. st.n .. " " .. J()) end
local function resume()
  turtle.detect(); sleep(1.5)       -- a move I was given just before the restart may still happen: let it finish first
  local S, cur = {}, turtle.getFuelLevel()
  for _, n in ipairs({ "castle.old", "castle.log" }) do if fs.exists(n) then jn = 0; local h = fs.open(n, "r"); for line in h.readLine do jn = jn + 1; local t = {}; for w in line:gmatch("%S+") do t[#t + 1] = tonumber(w) or w end; if #t == 12 then S[#S + 1] = t end end h.close() end end
  -- every spot where I had this much fuel; the newest one, unless what's in me says I was put back in time
  local L, C, mine2, base = S[#S], {}, items(), peripheral.getType("bottom") == "modem"
  for i = #S, 1, -1 do
    local t, px, py, pz = S[i], nil, nil, nil
    if t[1] == "P" and t[2] == cur or t[1] == "H" and i == #S and (cur == t[2] or cur == t[2] + 80 * t[3]) then
      local k = i; while k > 0 and S[k][1] ~= "P" do k = k - 1 end; local q = S[k]; if q then px, py, pz = q[3], q[4], q[5]; C[#C + 1] = { k, px, py, pz, math.abs(mine2 - t[12]) } end
    elseif t[1] == "M" and t[5] - 1 == cur then px, py, pz = t[2], t[3], t[4]; C[#C + 1] = { i, px, py, pz, math.abs(mine2 - t[12]) } end
    local c = C[#C]; if c and px and (px == st.n - 1 and py == HOME_Y and pz == HZ) ~= base then C[#C] = nil end      -- the modem under me tells whether I'm home
  end
  local best = C[1]
  if best and not base and best[5] > 15 then for _, c in ipairs(C) do if c[5] < best[5] / 3 then best = c end end end
  local at = best and best[1]
  if not at then lost() end
  local t = S[at]; if t[1] == "M" then x, y, z = t[2], t[3], t[4] else x, y, z = t[3], t[4], t[5] end
  -- a server crash can put me back in time: take the first note I made on this spot, so nothing is skipped
  while at > 1 and S[at - 1][1] == "P" and S[at - 1][2] == cur and S[at - 1][3] == x and S[at - 1][4] == y and S[at - 1][5] == z do at = at - 1; t = S[at] end
  if J() == 2 and (st.room ~= t[7] or st.pass ~= t[8] or st.phase ~= t[9] or st.try ~= t[11]) then st.wet = true; st.damp = true end
  if not base or st.room ~= t[7] or st.pass ~= t[8] or st.phase ~= t[9] or st.idx ~= t[10] then st.idle = nil end      -- put back in time: my part is not done after all
  if st.stage ~= t[6] then st.idle = nil; st.found = nil; st.fresh = true end
  st.stage, st.room, st.pass, st.phase, st.idx, st.try = t[6], t[7], t[8], t[9], t[10], t[11]
  f = readFacing(); if not f then stop("I can't tell which way I'm facing. Is the furnace in slot 16? Then run: castle") end
  save(); here()
end

---------------------------------------------------------------- start
local function readPlan()
  local h = fs.open("castle.plan", "r"); if not h then return nil end
  local function words() local t = {}; for w in (h.readLine() or ""):gmatch("%S+") do t[#t + 1] = tonumber(w) or w end return t end
  local c, d, s, b = words(), words(), words(), words()
  if c[1] ~= "crew" or d[1] ~= "dig" or b[1] ~= "blocks" then h.close(); return nil end
  table.remove(b, 1); b[0] = "rock"
  local p = { crew = c[2], south = d[2] == 1, za = d[3], rows = d[4], len = d[5], zc = s[2], clear = s[3], B = b }
  local function op(line)
    local a, b2, c2, w, r = line:match("^(%-?%d+),(%-?%d+),(%-?%d+),(%a)(.*)$"); if not a then return nil end
    local q, g, u = r:match("^,?(%d*),?(%d*),?(%d*)$"); return { tonumber(a), tonumber(b2), tonumber(c2), w, tonumber(q or ""), tonumber(g or ""), tonumber(u or "") }
  end
  return p, function(stage)           -- the list for that job (only one in memory)
    if stage == 5 and fs.exists("castle.five") then      -- the better order
      h.close(); local g, L = fs.open("castle.five", "r"), {}; g.readLine()
      for line in g.readLine do local o = op(line); if o then L[#L + 1] = o end end
      g.close(); return L
    end
    for _, k in ipairs({ 1, 4, 5 }) do
      local n = words()[2]; local L = k == stage and {} or nil
      for i = 1, n do local line = h.readLine(); if L then
        L[i] = op(line) end end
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
    local j = st.done and 6 or J()
    if job ~= j then                   -- the jobs that are over, once
      base = {}; for _, k in ipairs({ 4, 5 }) do if k < j then local _, lists = readPlan(); for _, o in ipairs(lists(k) or {}) do add(base, o) end end end
      job, cnt, upto = j, {}, 0
    end
    if (j == 4 or j == 5) and ops then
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
if fs.exists("castle.state") or fs.exists("castle.new") then
  local h = fs.open(fs.exists("castle.state") and "castle.state" or "castle.new", "r"); st = textutils.unserialize(h.readAll()); h.close()
end
if a[1] and st and not st.done and tonumber(a[1]) == st.n and not a[2] then a = {} end      -- that was me already: carry on
if a[1] and st and not st.done then stop("I'm still busy. To carry on: castle   To start over from my home spot: rm castle.*  then castle " .. a[1]) end
local fresh = a[1]
if fresh then
  local n, stage = tonumber(a[1]), tonumber(a[2] or 1)
  local p = readPlan(); if not p then stop("My plan is missing (castle.plan). Run the install line again.") end
  if not n or n < 1 or n > p.crew or not JOBS[stage] then stop("Usage: castle <number>   (1 to " .. p.crew .. ")") end
  if not tidy() then stop("Put one furnace in slot 16.") end
  if turtle.getFuelLevel() == "unlimited" then stop("Fuel is switched off here; I need it to know where I am.") end
  for _, l in ipairs({ "castle.log", "castle.old", "castle.state", "castle.new", "castle.five" }) do if fs.exists(l) then fs.delete(l) end end
  st = { n = n, crew = p.crew, stage = stage * 100, room = stage == 2 and 1 or 0, pass = stage == 2 and 1 or 0, phase = stage == 2 and "dig" or "list", idx = 0, try = 0, fresh = true }
  x, y, z = n - 1, HOME_Y, HZ
  modems(); if not wired then stop("I must stand on the wired modem of my home spot, and it must be on (red).") end
  local got = readFacing(); if not got then stop("I couldn't place my furnace above me.") end
  f = got; face(1); here(); save()
  local h = fs.open("startup.lua", "w"); h.write('shell.run("castle")'); h.close()
  os.setComputerLabel("castle" .. n)
elseif not st then stop("Usage: castle <number>")
end
local over = not fresh and st.done == turtle.getFuelLevel()
print("castle " .. V .. ", turtle " .. st.n .. " of " .. st.crew)
modems()
if over then x, y, z, f, ops = st.n - 1, HOME_Y, HZ, 1, {} elseif not x then resume(); modems() end
while not over do
  local lists; plan, lists = readPlan(); ops = not wetJob() and lists(J()) or nil
  if x == st.n - 1 and z == HZ and y == HOME_Y then dock(); gear(); if turtle.getFuelLevel() < 2500 then fuelUp(2500) end end
  if not st.idle then
    if J() == 2 then digging() elseif J() == 3 then drying() else building() end
    if J() == 5 then break end
  end
  waitForAll()
end
st.done = turtle.getFuelLevel(); st.idle = true; if not over then save() end
say("The castle is finished!" .. (st.skipped and " I left out " .. st.skipped .. " blocks." or "") .. " For the 5x5 under it: press Y on any turtle, or the button on the status screen.")
-- I stay on and wait for the 5x5. Then deepsetup gets the new program and starts it
if wired then wired.open(CHANNEL) end
local timer = os.startTimer(5)
while true do
  local e, a1, _, _, m = os.pullEvent()
  if e == "modem_message" and wired and a1 == peripheral.getName(wired) then upgrade(m) end
  if e == "timer" and a1 == timer then tell(true); timer = os.startTimer(10)
  elseif e == "char" and a1:lower() == "y" or e == "modem_message" and type(m) == "table" and m.castle and m.go == "deep" and wired and a1 == peripheral.getName(wired) then
    if e == "char" and wired then for _ = 1, 3 do wired.transmit(CHANNEL, CHANNEL, { castle = V, go = "deep" }) end end
    local r; for _ = 1, 20 do r = http.get(WEB .. "deepsetup.lua"); if r then break end say("I can't reach GitHub. I keep trying."); sleep(10) end
    if r then local go = _G.load(r.readAll(), "=deepsetup", nil, _ENV or getfenv()); r.close(); ops = {}; if go then return go(tostring(st.n)) end end
  end
end
