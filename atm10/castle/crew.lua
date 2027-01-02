-- crew: one turtle of the castle crew. It takes small jobs from the status computer (crewboard), any turtle can do any job.
--   crew <number>     first start, on my home spot
--   crew              carry on (startup does this by itself)
-- A job is a list of blocks to change, made by plan.js: where I stand, which block, what should be there and what is there now. Anything else I find
-- in a spot stays (a machine, a cable, a chest), and I tell the status computer. I only fly through air. The one thing I open for myself is my own
-- shaft on the west edge, straight down through the floors, and I close it again with the same blocks when all the work is done.
-- I stand on a wired modem. On the same modems: the ME Bridge. From it I take blocks and coal, and I hand in what I dig.
-- Slot 16 holds one furnace: placed, it shows me which way I'm facing. Where I am I know from my fuel: every move costs 1.
-- Never move me by hand; to start over from home: rm crew.state  then crew <number>
local V = "1.2"
if not KEEPER then
  local args, keep, FROM = { ... }, {}, "https://raw.githubusercontent.com/landonracer109/BigReactors-CC/atm10/atm10/castle/crew.lua"
  -- stop: every move, dig and placing waits. home: at the next spot I fly home and rest there. Kept on disk, so a restart changes nothing
  if fs.exists("crew.order") then local q = fs.open("crew.order", "r"); local w = q.readLine(); q.close(); keep.order = (w == "stop" or w == "home") and w or nil end
  if fs.exists("crew.part") then local q = fs.open("crew.part", "r"); keep.part = tonumber(q.readLine()); keep.dry = q.readLine() == "dry"; q.close() end      -- how far we may go: the loaders for this part are in place
  keep.hear = function(o)
    if not keep.n then return end
    local p = tonumber(o.part); if p and (p ~= keep.part or (o.dry == true) ~= keep.dry) then keep.part, keep.dry = p, o.dry == true; pcall(function() local q = fs.open("crew.part", "w"); q.writeLine(("%d"):format(p)); if keep.dry then q.writeLine("dry") end q.close() end) end
    local want = o.act == "stop" and "stop" or o.act == "home" and "home" or nil
    if not want and type(o.on) == "table" then want = "home"; for _, n in pairs(o.on) do if n == keep.n then want = nil end end end
    if want == keep.order then return end
    keep.order = want; pcall(function() if want then local q = fs.open("crew.order", "w"); q.writeLine(want); q.close() elseif fs.exists("crew.order") then fs.delete("crew.order") end end)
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
  local h = fs.open("crew.lua", "r"); local text = h.readAll(); h.close()
  local run = assert(load(text, "@crew.lua", "t", setmetatable({ KEEPER = keep, turtle = hands }, { __index = _ENV }))); text = nil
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
    if fs.exists("crew.crash") then local q = fs.open("crew.crash", "r"); for w in (q.readLine() or ""):gmatch("%d+") do if now - w < 3600 then times[#times + 1] = w end end q.close() end
    times[#times + 1] = ("%.0f"):format(now); local q = fs.open("crew.crash", "w"); q.writeLine(table.concat(times, " ")); q.writeLine(e); q.close()
  end)
  if not keep.tell and #times < 3 then sleep(10); os.reboot(); return end
  local much = #times >= 3 and 600 or 10      -- three times in an hour: every 10 minutes one more try, with a newer program if there is one
  for _ = 1, much / 10 do if keep.tell then keep.tell("Crashed" .. (much > 10 and " " .. #times .. " times" or "") .. ": " .. first, e) end sleep(10) end
  if much > 10 then pcall(function()
    local r = http.get(FROM); if not r then return end
    local t = r.readAll(); r.close(); local v = tonumber(t:match('\nlocal V = "([%d.]+)"')); if not v or v <= tonumber(V) or not load(t) then return end
    local q = fs.open("crew.new.lua", "w"); q.write(t); q.close(); if fs.getSize("crew.new.lua") < #t then fs.delete("crew.new.lua"); return end
    fs.delete("crew.lua"); fs.move("crew.new.lua", "crew.lua")
  end) end
  os.reboot(); return
end
local FURN, CAP, CHANNEL, WEST, LANE = 16, 63, 4471, -32, 80      -- lanes from y 80 up: one height for each direction, so nobody meets head-on
local DX, DZ = { [0] = -1, 0, 1, 0 }, { [0] = 0, -1, 0, 1 }        -- 0 west, 1 north, 2 east, 3 south
local NAMES = { west = 0, north = 1, east = 2, south = 3 }
local ROOMS = { { 55, 61 }, { 45, 51 }, { 35, 41 }, { 25, 31 }, { 5, 21 }, { -5, 1 }, { -55, -8 }, { 53, 53 }, { 43, 43 }, { 33, 33 }, { 23, 23 }, { 3, 3 } }      -- where I may fly under the castle: the rooms, and the empty layers between them
local FILL = { ["minecraft:cobblestone"] = true, ["minecraft:cobbled_deepslate"] = true, ["minecraft:dirt"] = true, ["regions_unexplored:peat_dirt"] = true }
local COAL, FLUID = { ["minecraft:coal"] = true, ["minecraft:charcoal"] = true }, { ["minecraft:water"] = true, ["minecraft:lava"] = true }
-- st: n, sx and sz (my shaft), b (number of my batch), batch (its jobs), k (which one of them), idx (how far in it), phase (home, work, close), holes, old (the batches before), unsent, left
-- x, y, z, f: plot coordinates
function rock(n) return FILL[n] or n:match("^minecraft:[%a_]*stone$") or n:match("^minecraft:[%a_]*deepslate$") or n:match("^minecraft:[%a_]*dirt$") or n == "minecraft:gravel" end
function HX() return st.n <= 32 and st.n - 1 or st.n <= 48 and 29 - st.n or st.n - 49 end      -- my home: 1 to 32 at x 0 to 31, 33 to 48 at x -4 to -19, 49 to 64 in a second row north of them
function HZ() return st.n <= 48 and -16 or -17 end
function isHome() return x == HX() and y == 64 and z == HZ() end
function roomOf(h) for i, r in ipairs(ROOMS) do if h >= r[1] and h <= r[2] then return i end end end

---------------------------------------------------------------- files
local slotNow, jl
function pick(i) if slotNow ~= i then turtle.select(i); slotNow = i end end
function write(name, text) local h = fs.open(name .. ".new", "w"); h.write(text); h.close(); if fs.exists(name) then fs.delete(name) end fs.move(name .. ".new", name) end
function save() write("crew.state", textutils.serialize(st)) end
jn, less = 0, 0
function items() local n = 0; for i = 1, FURN - 1 do local d = turtle.getItemDetail(i); if d then n = n + d.count + (COAL[d.name] and 4 * d.count or 0) end end return n end      -- a kind of fingerprint of what's in me
function note(tag, a, b, c, d)
  if jn > 4000 then
    if jl then jl.close() end
    if fs.exists("crew.log") then if fs.exists("crew.old") then fs.delete("crew.old") end fs.move("crew.log", "crew.old") end
    jl, jn = nil, 0
  end
  jl = jl or fs.open("crew.log", "a")
  jl.writeLine(table.concat({ tag, a, b, c, d, st.b, st.k, st.idx, items() - less }, " ")); jl.flush(); jn = jn + 1
end
function fetch(u)                      -- GitHub; when it has had enough of us: a mirror of it
  for _, a in ipairs({ u, (u:gsub("^https://raw%.githubusercontent%.com/([^/]+/[^/]+)/([^/]+)/", "https://cdn.jsdelivr.net/gh/%1@%2/")) }) do
    local r = http.get(a); local t = r and r.readAll(); if r then r.close() end
    if t and t:match("\nend%s*$") then return t end
  end
end
function here() note("P", turtle.getFuelLevel(), x, y, z) end
function stop(t) KEEPER.said = t; printError(t); error("", 0) end

---------------------------------------------------------------- talking
sentAt = -1e9
function modems()
  wired, air = nil, nil
  for _, s in ipairs({ "bottom", "left", "right", "front", "back", "top" }) do
    if peripheral.getType(s) == "modem" then
      local m = peripheral.wrap(s)
      if m.isWireless() then air = m elseif m.getNameLocal() then wired = m end
    end
  end
end
function tell(now)
  if not (wired or air) or not now and os.clock() - sentAt < 8 then return end
  sentAt = os.clock()
  local m = { castle = V, jobs = true, n = st.n, back = wentBack and os.clock() - wentBack < 120 or nil, idle = st.phase == "home" and not st.batch or nil, phase = st.phase, run = st.run, job = st.batch and st.batch[st.k], left = st.batch and #st.batch - st.k + 1 or 0, done = st.idx, of = ops and #ops or 1, x = x, y = y, z = z, fuel = turtle.getFuelLevel(), msg = told, bad = trouble, crash = K }
  if air then air.transmit(CHANNEL, CHANNEL, m) end
  if wired and isHome() then wired.transmit(CHANNEL, CHANNEL, m) end      -- only at home: anywhere else another turtle may be below me
end
KEEPER.status = function(t) local a, b = told, trouble; told, trouble = t, nil; pcall(tell, true); told, trouble = a, b end
KEEPER.tell = function(t, all)         -- for the part above that catches my crashes
  pcall(function()
    if not st or not st.n then return end
    modems(); told, trouble, K = t, true, all or t; ops = nil
    if not x and fs.exists("crew.log") then local h = fs.open("crew.log", "r"); for l in h.readLine do local a, b, c = l:match("^P %S+ (%S+) (%S+) (%S+)"); if a then x, y, z = tonumber(a), tonumber(b), tonumber(c) end end h.close() end
    tell(true)
  end)
end
function say(t, bad) trouble = bad or nil; if t ~= told then told = t; print(t); tell(true) else tell() end end      -- bad: somebody has to look at me
function askBoard(m, tries)      -- a question to the status computer; nil when it doesn't answer
  local back, ways, got = CHANNEL + 1, {}, nil
  if air then ways[#ways + 1] = air end if wired and isHome() then ways[#ways + 1] = wired end
  if #ways == 0 then return nil end
  m.castle, m.jobs, m.n, m.run, m.id, m.back = V, true, st.n, st.run, math.random(1, 1e9), wentBack and os.clock() - wentBack < 120 or nil
  for _, w in ipairs(ways) do w.open(back) end
  for _ = 1, tries or 3 do
    for _, w in ipairs(ways) do w.transmit(CHANNEL, back, m) end
    local timer = os.startTimer(1.5)
    while not got do
      local e, a, _, _, r = os.pullEvent()
      if e == "timer" and a == timer then break elseif e == "modem_message" and type(r) == "table" and r.answer and r.to == st.n and r.id == m.id then got = r end
    end
    if got then break end
  end
  for _, w in ipairs(ways) do w.close(back) end
  return got
end

---------------------------------------------------------------- moving: only through air. I look before every move, remember what's in the way and go round it
look = { f = turtle.inspect, u = turtle.inspectUp, d = turtle.inspectDown }
dig = { f = turtle.dig, u = turtle.digUp, d = turtle.digDown }
put = { f = turtle.place, u = turtle.placeUp, d = turtle.placeDown }
function spot(s) if s == "f" then return x + DX[f], y, z + DZ[f] end return x, y + (s == "u" and 1 or -1), z end
function at() return "x " .. x + 0 .. ", y " .. y .. ", z " .. z .. " on the plot" end
function face(w)
  while f ~= w do
    if (f + 1) % 4 == w then turtle.turnRight(); f = (f + 1) % 4 else turtle.turnLeft(); f = (f + 3) % 4 end
  end
end
local function key(a, b, c) return ((b + 60) * 100 + c + 20) * 100 + a + 40 end
local solidAt, busyAt, D6 = {}, {}, { { 1, 0, 0, 1, "e" }, { -1, 0, 0, -1, "w" }, { 0, 0, 1, 100, "s" }, { 0, 0, -1, -100, "n" }, { 0, 1, 0, 10000, "u" }, { 0, -1, 0, -10000, "d" } }
local WAY = { w = 0, n = 1, e = 2, s = 3 }
function way(tx, ty, tz, Q)             -- path as a string of u d w n e s, nearest first; nil when there is none. Q: x0 x1 y0 y1 z0 z1, not beyond
  local goal, start = key(tx, ty, tz), key(x, y, z); if start == goal then return "" end
  local now = os.clock(); local function wall(k) local t = solidAt[k]; return t and now - t < 240 end      -- others change things too: what I saw is good for a few minutes
  if wall(goal) then return nil end
  local from, seen, cur, nxt = { [start] = 0 }, 0, { start }, {}
  local function dist(a, b, c) return math.abs(a - tx) + math.abs(b - ty) + math.abs(c - tz) end
  while true do                        -- all steps cost the same: what doesn't lead away from the goal goes first, newest first
    local k = table.remove(cur)
    if not k then if #nxt == 0 then return nil end cur, nxt = nxt, {}; k = table.remove(cur) end
    local a = k % 100 - 40; local r = (k - a - 40) / 100; local c = r % 100 - 20; local b = (r - c - 20) / 100 - 60
    local d0 = dist(a, b, c)
    for i = 1, 6 do local q = D6[i]; local n = k + q[4]
      if not from[n] then local a1, b1, c1 = a + q[1], b + q[2], c + q[3]
        if a1 >= Q[1] and a1 <= Q[2] and b1 >= Q[3] and b1 <= Q[4] and c1 >= Q[5] and c1 <= Q[6] and not wall(n) and not (busyAt[n] and busyAt[n] > now) then
          from[n] = i
          if n == goal then
            local out, m = {}, n
            while from[m] ~= 0 do local e = D6[from[m]]; out[#out + 1] = e[5]; m = m - e[4] end
            local s = {}; for j = #out, 1, -1 do s[#s + 1] = out[j] end return table.concat(s)
          end
          if dist(a1, b1, c1) < d0 then cur[#cur + 1] = n else nxt[#nxt + 1] = n end
        end
      end
    end
    seen = seen + 1; if seen % 4000 == 0 then sleep(0) end
    if seen > 60000 then return nil end
  end
end
function airStep(c)                    -- one step through air; false when something is there
  local s = c == "u" and "u" or c == "d" and "d" or "f"
  if s == "f" then face(WAY[c]) end
  local a, b, d = spot(s); local k = key(a, b, d)
  for try = 1, 4 do
    note("M", a, b, d, turtle.getFuelLevel())
    if (s == "f" and turtle.forward or s == "u" and turtle.up or turtle.down)() then x, y, z = a, b, d; here(); tell(); return true end
    if turtle.getFuelLevel() == 0 then local i = find(COAL); if i then pick(i); note("H", 0, 1, 0, 0); turtle.refuel(1); here() else say("Out of fuel: put coal in me.", true); sleep(5) end end
    local there, w = look[s]()
    if there and not FLUID[w.name] and not w.name:match("^computercraft:turtle") then solidAt[k] = os.clock(); return false end
    sleep(0.3 + math.random() * 0.5)
  end
  busyAt[k] = os.clock() + 3 + math.random() * 5; return false       -- a turtle, an animal or a player
end
local function giveWay(Q)               -- we stand in each other's way: a few steps aside, so the one in the middle gets out
  for _ = 1, math.random(1, 4) do
    local D = { "u", "u", "n", "e", "s", "w", "d" }
    for _ = 1, 4 do local c = D[math.random(#D)]; local q; for i = 1, 6 do if D6[i][5] == c then q = D6[i] end end
      local a, b, d = x + q[1], y + q[2], z + q[3]
      if a >= Q[1] and a <= Q[2] and b >= Q[3] and b <= Q[4] and d >= Q[5] and d <= Q[6] then
        local s = c == "u" and "u" or c == "d" and "d" or "f"; if s == "f" then face(WAY[c]) end
        if not look[s]() and airStep(c) then break end end end
  end
end
local function crowd() local t = os.clock(); for k, u in pairs(busyAt) do if u > t - 8 then return true end busyAt[k] = nil end return false end      -- was somebody in my way just now? Then waiting helps
missed = 0                              -- spots in a row I couldn't get to
function through(tx, ty, tz, Q, most, loose)   -- fly there; false when there's no way (or it takes too long to find one). loose: a corner on the way, close by is good enough when somebody is on it
  local steps, blind = 0, 0; if most then most = math.min(most, 50 + 3 * (math.abs(x - tx) + math.abs(y - ty) + math.abs(z - tz))) end
  while x ~= tx or y ~= ty or z ~= tz do
    local g = key(tx, ty, tz); local taken = busyAt[g] and busyAt[g] > os.clock()
    if loose and taken and math.abs(x - tx) + math.abs(y - ty) + math.abs(z - tz) <= 3 then return true end
    local p = way(tx, ty, tz, Q)
    if not p and blind % 3 == 2 and not solidAt[g] then giveWay(Q) end
    if not p then blind = blind + 1; if solidAt[key(tx, ty, tz)] and most or blind > (most and ((missed > 3 or not crowd()) and 1 or 6) or 1e9) then return false end
      tell(); if blind % 20 == 0 then say("I can't find a way to " .. tx .. " " .. ty .. " " .. tz .. ". I'm at " .. at() .. ". Is something new in the way? I keep trying.", true); solidAt = {} end
      sleep(1 + math.random() * 2) end
    for i = 1, p and #p or 0 do steps = steps + 1; if not airStep(p:sub(i, i)) then break end end
    if most and steps > most then return false end
  end
  return true
end
local function room(r) return { WEST, 47, ROOMS[r][1], ROOMS[r][2], -16, 63 } end
local function around(a, b, c, m) return { math.max(WEST, math.min(x, a) - m), math.min(47, math.max(x, a) + m), math.max(64, math.min(y, b) - m), math.min(318, math.max(y, b) + m), math.max(-17, math.min(z, c) - m), math.min(63, math.max(z, c) + m) } end

---------------------------------------------------------------- above the ground: a map tells how high the castle is everywhere (in steps of 8)
local MAP
function high(a, c)
  if not MAP then MAP = {}; local h = fs.open("crew.map", "r"); for l in h.readLine do if l ~= "end" then MAP[#MAP + 1] = l end end h.close() end
  local l = MAP[c + 19]; return l and a >= WEST and a <= 47 and 63 + 8 * (l:byte(a + 33) - 48) or 63
end
local TURN = { [0] = 0, 2, 3, 1 }        -- which lane each direction has: west 0, south 1, north 2, east 3
local function course(tx, tz, top)        -- the shortest way from here to there where nothing is higher than top; few corners. As a list of corners
  local function k(a, c) return (c + 17) * 80 + a + 32 end
  local goal, start = k(tx, tz), k(x, z); if goal == start then return {}, 0 end
  for _, flip in ipairs({ true, false }) do           -- mostly one corner will do
    local a, c, ok, n = x, z, true, 0; local L = {}
    for leg = 1, 2 do
      local along = (leg == 1) == flip
      while ok and (along and a ~= tx or not along and c ~= tz) do if along then a = a + (tx > a and 1 or -1) else c = c + (tz > c and 1 or -1) end n = n + 1; ok = high(a, c) < top end
      L[#L + 1] = { a, c }
    end
    if ok then return L, n end
  end
  local from, cur, far = { [start] = -1 }, { start }, 0
  while #cur > 0 do
    local nxt = {}; far = far + 1
    for _, q in ipairs(cur) do local a, c = q % 80 - 32, math.floor(q / 80) - 17
      for w = 0, 3 do local a1, c1 = a + DX[w], c + DZ[w]
        if a1 >= WEST and a1 <= 47 and c1 >= -17 and c1 <= 63 then local n = k(a1, c1)
          if not from[n] and high(a1, c1) < top then from[n] = w; nxt[#nxt + 1] = n
            if n == goal then local L, was = {}, nil
              while n ~= start do local v = from[n]; local a2, c2 = n % 80 - 32, math.floor(n / 80) - 17; if v ~= was then table.insert(L, 1, { a2, c2 }); was = v end n = k(a2 - DX[v], c2 - DZ[v]) end
              return L, far end end end end end
    cur = nxt
  end
end
function fly(tx, ty, tz)                -- from open sky to open sky
  if x == tx and z == tz then through(tx, ty, tz, around(tx, ty, tz, 5)); return end
  local best, much, tops = nil, 1e9, nil
  for top = LANE, 312, 8 do
    local L, n; if high(x, z) < top then L, n = course(tx, tz, top) end      -- what's under me right here counts too: I go down to the lane first
    if L then local c = n + math.abs(top - y) + math.abs(top - ty); if c < much then best, much, tops = L, c, top end end
    if best and top - y > 0 and top - ty > 0 and 2 * top - y - ty + math.abs(x - tx) + math.abs(z - tz) >= much then break end
    if top % 32 == 0 then sleep(0) end
  end
  for _, q in ipairs(best) do
    local w = q[1] < x and 0 or q[1] > x and 2 or q[2] < z and 1 or 3
    if q[1] ~= x or q[2] ~= z then local h = tops + TURN[w]      -- between the corners never below the lanes: down there I'd find my way into the castle, but not out again
      local function lane(a, c) local Q = around(a, h, c, 6); if y >= tops then Q[3] = tops; Q[4] = math.min(318, math.max(y, tops + 14)) end return Q end
      if y < tops then local Q = around(x, h, z, 2); Q[3] = y; through(x, h, z, Q) else through(x, h, z, lane(x, z), nil, true) end
      through(q[1], h, q[2], lane(q[1], q[2]), nil, q ~= best[#best]) end
  end
  local Q = around(tx, ty, tz, 2); Q[3] = math.max(64, math.min(y, ty)); through(tx, ty, tz, Q)
end
---------------------------------------------------------------- my shaft
function shaft(ty)                      -- up or down in it. In the floors I dig, and remember what was there
  while y ~= ty do
    local s = ty > y and "u" or "d"; local ny = y + (s == "u" and 1 or -1)
    if not airStep(s) then
      local there, b = look[s]()
      if there and not FLUID[b.name] and not b.name:match("^computercraft:turtle") then
        if ny <= CAP and (not roomOf(ny) or ny == 61 or roomOf(ny) > 7) and (rock(b.name) or b.name:match("quartz") or b.name:match("deepslate") or b.name:match("gold_block$") or b.name:match("glowstone$") or b.name:match("brick") or b.name:match("grass_block$")) then
          if ny ~= 61 then st.holes[tostring(ny)] = b.name; save() end      -- 61: the old ceiling, it goes anyway
          pick(1); dig[s](); solidAt[key(x, ny, z)] = nil
        else local was = told; say(b.name .. " is in my shaft, " .. (s == "u" and "above" or "below") .. " me. I'm at " .. at() .. ". Take it away and I carry on.", true); sleep(4); solidAt = {}; say(was or "") end
      else sleep(0.5) end
    end
  end
end
function toShaft() if not (x == st.sx and z == st.sz) then local r = roomOf(y); through(st.sx, y, st.sz, room(r)) end end
function myShaft()                      -- the map has a list of columns on the edge that stay open: one for each turtle. Never another one while there are holes in mine
  if next(st.holes) then return end
  local h = fs.open("crew.map", "r"); local i = 0; for l in h.readLine do if l:match("^shafts") then for a, c in l:gmatch("(%-?%d+),(%-?%d+)") do i = i + 1; if i == st.n then st.sx, st.sz = tonumber(a), tonumber(c) end end end end h.close()
end
function openSky() return y > high(x, z) end
local function roofWay()                -- corners from my home to the open sky, when there's a roof above it
  local L = {}; if fs.exists("crew.map") then local h = fs.open("crew.map", "r"); for l in h.readLine do local n, t = l:match("^out (%d+) (.*)$"); if tonumber(n or 0) == st.n then for a, b, c in t:gmatch("(%-?%d+),(%-?%d+),(%-?%d+)") do L[#L + 1] = { tonumber(a), tonumber(b), tonumber(c) } end end end h.close() end
  return L
end
local function corner(a, b, c) local Q = { math.min(x, a), math.max(x, a), math.min(y, b), math.max(y, b), math.min(z, c), math.max(z, c) }; for i = 1, 5, 2 do Q[i] = Q[i] - 1; Q[i + 1] = Q[i + 1] + 1 end; Q[3] = math.max(64, Q[3]); Q[1] = math.max(WEST, Q[1]); Q[2] = math.min(47, Q[2]); through(a, b, c, Q) end
function leaveHome()                    -- also from halfway, after a restart
  local L = roofWay(); local a, b, c = HX(), 64, HZ()
  for i, q in ipairs(L) do
    if x >= math.min(a, q[1]) and x <= math.max(a, q[1]) and y >= math.min(b, q[2]) and y <= math.max(b, q[2]) and z >= math.min(c, q[3]) and z <= math.max(c, q[3]) then for j = i, #L do corner(L[j][1], L[j][2], L[j][3]) end return end
    a, b, c = q[1], q[2], q[3]
  end
end
local PLAIN = { ["minecraft:deepslate_tiles"] = true, ["minecraft:deepslate_bricks"] = true, ["minecraft:quartz_bricks"] = true, ["minecraft:quartz_block"] = true, ["minecraft:smooth_quartz"] = true, ["minecraft:quartz_pillar"] = true, ["minecraft:gold_block"] = true, ["rechiseled:gold_block_small_bricks"] = true, ["minecraft:polished_deepslate"] = true, ["minecraft:stone_bricks"] = true }
function breakOut()                     -- shut in, others have closed the way: straight up, and every block I take out on the way goes back in below me
  if openSky() and not st.plug then return end
  say("Shut in: I open a way up and close it behind me"); local tries = 0
  while (not openSky() or st.plug) and y < 316 do
    local there, b = look.u(); local p = st.plug; local under = p and p[1] == x and p[2] == y and p[3] == z and p[4] or nil      -- the block that belongs where I am now
    if p and not under and not (p[1] == x and p[2] == y + 1 and p[3] == z) then if p[1] == x and p[2] == y - 1 and p[3] == z then local i = find(p[4]); if i and not look.d() then pick(i); put.d() end end st.plug = nil; save(); p = nil end
    local name = there and not FLUID[b.name] and b.name or nil
    if name and name:match("^computercraft:turtle") then sleep(1); tries = tries + 1
    elseif name and (name:match("glass$") or name:match("glowstone$")) and tries > 12 then      -- these break: I bring a new one later
      pick(1); if dig.u() then solidAt[key(x, y + 1, z)] = nil; st.mend = st.mend or {}; st.mend[#st.mend + 1] = { x, y + 1, z, name }; save(); airStep("u") end
    elseif name and (not PLAIN[name] or b.state and b.state.axis and b.state.axis ~= "y" or free() == 0 and not find(name)) then      -- not this one: a bit further on
      if under and tries % 15 == 14 and airStep("d") then local i = find(under); if i and not look.u() then pick(i); put.u() end st.plug = nil; save(); giveWay({ WEST, 47, 64, 318, -16, 63 })      -- no way on above: back down, and try next to it
      elseif under then sleep(2) else giveWay({ WEST, 47, 64, 318, -16, 63 }) end tries = tries + 1
    else
      if name then if not under then st.plug = { x, y + 1, z, name }; save() end
        pick(1); if dig.u() then solidAt[key(x, y + 1, z)] = nil end
      elseif p and not under then name = p[4] end
      if airStep("u") then
        if under then local i = find(under); if i and not look.d() then pick(i); put.d() end end
        st.plug = name and { x, y, z, name } or nil; if name or under then save() end
      else tries = tries + 1 end
    end
    if tries > 200 then say("I'm shut in and can't get out by myself. I'm at " .. at() .. ".", true); sleep(10); tries = 100 end
  end
end
function getOut()                       -- from wherever I am to the open sky
  if st.plug then breakOut() end
  if y <= CAP then toShaft(); shaft(64); return end
  if not openSky() then leaveHome() end
  if openSky() then return end if not ops then breakOut(); return end
  local bad, from = 0, turtle.getFuelLevel(); missed = 0; local q, tries = math.min(#ops, st.idx), 0           -- back along the spots of my job
  while not openSky() and q >= 1 do tries = tries + 1; if tries > 60 and turtle.getFuelLevel() < 2500 or from - turtle.getFuelLevel() > 900 then break end local o = ops[q]; if through(o[1], o[2], o[3], around(o[1], o[2], o[3], 8), 400) then bad = 0 else bad = bad + 1; if bad > 3 then break end end q = q - 1 end
  bad = 0; q = st.idx + 1; while not openSky() and q <= #ops and turtle.getFuelLevel() > 500 and from - turtle.getFuelLevel() < 1800 do local o = ops[q]; if through(o[1], o[2], o[3], around(o[1], o[2], o[3], 8), 400) then bad = 0 else bad = bad + 1; if bad > 3 then break end end q = q + 1 end      -- closed behind me: then on, the way this job ends
  if not openSky() then breakOut() end
end
function goHome() if isHome() then return end if x == HX() and z == HZ() and y > 64 and openSky() then else getOut() end
  local L = roofWay(); if #L == 0 then fly(HX(), 64, HZ()) else local q = L[#L]; fly(q[1], q[2], q[3]); for i = #L - 1, 1, -1 do corner(L[i][1], L[i][2], L[i][3]) end corner(HX(), 64, HZ()) end end

---------------------------------------------------------------- what's in me, and the ME: straight through the modem under me
function is(want, name) if type(want) == "table" then return want[name] end return want == name end
function find(want) for i = 1, FURN - 1 do local d = turtle.getItemDetail(i); if d and is(want, d.name) then return i, d.count end end end
function have(want) local n = 0; for i = 1, FURN - 1 do local d = turtle.getItemDetail(i); if d and is(want, d.name) then n = n + d.count end end return n end
function free() local n = 0; for i = 1, FURN - 1 do if turtle.getItemCount(i) == 0 then n = n + 1 end end return n end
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
function ask(what, ...) local ok, n = pcall(bridge[what], ...); return ok and tonumber(n) or 0 end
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
function tight()                -- half stacks of the same thing together: every one of them takes a slot
  for i = 2, FURN - 1 do local d = turtle.getItemDetail(i)
    for j = 1, i - 1 do if d and turtle.getItemCount(i) > 0 then local q = turtle.getItemDetail(j); if q and q.name == d.name and q.count < 64 then pick(i); turtle.transferTo(j) end end end end
  pick(1)
end
function unload(keep)           -- hand in everything that isn't in keep; keep = name -> how many may stay
  local me, miss = dock(), 0
  while true do
    local left, stay = {}, {}
    for i = 1, FURN - 1 do local d = turtle.getItemDetail(i); if d then
      local n = math.max(0, math.min(d.count, (keep[d.name] or 0) - (stay[d.name] or 0))); stay[d.name] = (stay[d.name] or 0) + n
      if d.count > n then left[d.name] = (left[d.name] or 0) + d.count - n end end end
    local name = next(left); if not name then tight(); return end
    local moved = 0; for k, n in pairs(left) do moved = moved + ask("importItem", me, { name = k, count = n }) end
    miss = moved == 0 and miss + 1 or 0
    if miss > 4 then say("The ME doesn't take my " .. name:gsub("^.*:", "") .. ". Is it full, or is the ME Bridge without power?", true); sleep(5); me = dock() end
  end
end
function short(k) return k == COAL and "coal" or (k:gsub("^.*:", ""):gsub("_", " ")) end
function take(want, n)          -- up to n of it from the ME; how many I have then
  local me, got = dock(), have(want)
  for _, name in ipairs(want == COAL and { "minecraft:coal", "minecraft:charcoal" } or { want }) do
    while got < n do local k = ask("exportItem", me, { name = name, count = math.min(64, n - got) }); if k <= 0 then break end got = got + k end
  end
  return got
end
function need(want, n, least, again)   -- waits until I have at least that many. again: nothing when my bag is full
  while true do
    local got = take(want, n); if got >= least then return got end
    if free() == 0 then tight(); if free() == 0 and again then return end if free() > 0 then got = take(want, n); if got >= least then return got end end end      -- the ME has it, but I have no room
    KEEPER.rest(); say("Waiting for " .. short(want) .. ": I have " .. got .. ", I need " .. least .. ".", true); askUpdate(); sleep(8)
  end
end
function fuelUp(low, top) burn(top); while turtle.getFuelLevel() < low do need(COAL, 64, 16); burn(top) end end
function gear()                 -- an ender modem for my free side, when the ME has one
  if air or st.gear then return end
  local i; for _, k in ipairs({ "computercraft:wireless_modem_advanced", "computercraft:wireless_modem_normal" }) do i = i or find(k) end
  if not i then take("computercraft:wireless_modem_advanced", 1); i = find("computercraft:wireless_modem_advanced") end
  if not i then return end
  for _, s in ipairs({ "left", "right" }) do
    local equip = s == "left" and turtle.equipLeft or turtle.equipRight
    pick(i); equip(); if turtle.getItemCount(i) == 0 then break end      -- that side was free
    equip()                                                              -- my pickaxe is there: put it back
  end
  pick(1); st.gear = true; save(); modems()
end
do      -- the UPDATE button of the status screen: only at home, only over the wire. The new program goes on where the old one was
  local ME, FROM, tried = "crew", "https://raw.githubusercontent.com/landonracer109/BigReactors-CC/atm10/atm10/castle/", -1e9
  upgrade = function(m)
    local want = type(m) == "table" and m.castle and type(m.update) == "table" and m.update[ME]
    if type(want) ~= "string" or want == V or not isHome() or os.clock() - tried < 30 then return end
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
  askUpdate = function(secs)               -- every time I come home: a second to hear whether there's something new
    dock(); wired.open(CHANNEL); local timer = os.startTimer(secs or 0.7)
    while true do
      local e, a, _, _, m = os.pullEvent()
      if e == "timer" and a == timer then return elseif e == "modem_message" and type(m) == "table" and m.update and a == peripheral.getName(wired) then upgrade(m); return end
    end
  end
end

---------------------------------------------------------------- the jobs
function getJob(id)                     -- reads job <id> into ops, names, kind and Q (where I may fly)
  local name = "jobs/" .. id
  while true do
    local good = false
    if fs.exists(name) then local h = fs.open(name, "r"); local t = h.readAll(); h.close(); good = t:match("^job " .. id .. " ") and t:match("\nend%s*$") end
    if good then break end
    local t = fetch(st.from .. "j/" .. id .. ".txt")
    if t and t:match("^job " .. id .. " ") and t:match("\nend%s*$") then local h = fs.open(name, "w"); h.write(t); h.close() else say("Waiting for my job from GitHub"); sleep(3 + math.random() * 5) end
  end
  local h = fs.open(name, "r"); local k, lo, hi = h.readLine():match("^job %d+ (%a) (%-?%d+) (%-?%d+)"); local B, L = {}, {}
  for w in h.readLine():sub(8):gmatch("%S+") do B[#B + 1] = w end
  for l in h.readLine do if l == "end" then break end
    local a, b, c, w, r = l:match("^(%-?%d+),(%-?%d+),(%-?%d+),(%a)(.*)$"); local o = { tonumber(a), tonumber(b), tonumber(c), w }
    if w ~= "m" then local i, g, e, t = r:match("^,(%d*),?(%d*),?(%d*),?(%a?)$"); o[5], o[6], o[7], o[8] = tonumber(i), tonumber(g), tonumber(e), t ~= "" end      -- block (0: nothing), facing, what is there now, turn it
    L[#L + 1] = o end
  h.close(); return { id = id, kind = k, lo = tonumber(lo), hi = tonumber(hi), B = B, ops = L }
end
function start(i) local j = getJob(i); job, ops = j, j.ops end
function carry()                        -- what the rest of my batch needs
  local N, order = {}, {}
  for k = st.k, #st.batch do local j = getJob(st.batch[k]); for i = k == st.k and st.idx + 1 or 1, #j.ops do local b = j.ops[i][5]; if b and b > 0 then b = j.B[b]; if not N[b] then N[b] = 0; order[#order + 1] = b end N[b] = N[b] + 1 end end sleep(0) end
  return N, order
end
local SWAP
local function plug(n)
  if not SWAP then SWAP = {}; if fs.exists("crew.map") then local h = fs.open("crew.map", "r"); for l in h.readLine do local a, b = l:match("^swap (%S+) (%S+)"); if a then SWAP[a] = b end end h.close() end end
  n = SWAP[n] or n; return n:match("grass_block$") and n:gsub("grass_block", "dirt") or n
end      -- what I close a hole with
function load(empty)
  say("Loading up"); KEEPER.rest(); askUpdate(); burn(12000)
  local N, order = carry(); local slots = 0; for _, k in ipairs(order) do slots = slots + math.ceil(N[k] / 64) end
  while slots > 13 do local k = order[#order]; local n = math.ceil(N[k] / 64); if slots - n >= 12 or n == 1 then order[#order] = nil; N[k] = nil; slots = slots - n else N[k] = (n - slots + 13) * 64; slots = 13 end end      -- more than fits: I come back for the rest
  local kit, kinds = {}, 0; for _, n in pairs(st.holes) do n = plug(n); if not kit[n] then kinds = kinds + 1 end kit[n] = (kit[n] or 0) + 1 end      -- room to spare: what I need to close my shaft comes along
  st.kit = nil; if slots + kinds <= 11 and st.last then st.kit = true; for n, c in pairs(kit) do if not N[n] then order[#order + 1] = n end N[n] = (N[n] or 0) + c end end
  unload(turtle.getFuelLevel() < 4000 and {} or N); fuelUp(4000, 12000)      -- with a full bag there's no room for coal
  for _, k in ipairs(order) do take(k, N[k]) end
  for _, k in ipairs(order) do if not need(k, N[k], math.min(N[k], N[k] > 64 and 64 or N[k]), not empty) then unload({}); return load(true) end end      -- full: everything out, and once more
  unload(N); st.fresh = nil; save(); tell(true)
end
local function left(o, what, way)       -- this one stays as it is: the status computer hears about it
  st.left = st.left or { n = 0 }; local L = st.left; L.n = L.n + 1; if way then L.way = (L.way or 0) + 1 end
  if #L < 4 then local a, b, c = spot(o[4]); L[#L + 1] = ("%s at %d %d %d"):format(what, a, b, c) end; print("Left: " .. tostring(what)); save()
end
function change(o)                      -- one block. true: done (or left as it is); false: I don't have the block for it
  local s, want, old = o[4], o[5] > 0 and job.B[o[5]] or nil, o[7] and job.B[o[7]]
  if s == "f" or o[6] then face(o[6] or f) end
  for try = 1, 40 do
    if not want or old or try > 1 then
      local there, b = look[s]()
      if there and not FLUID[b.name] then
        if b.name:match("^computercraft:turtle") then sleep(1); tell()
        elseif b.name == want and not (o[8] and try == 1) then return true
        elseif old == "rock" and (rock(b.name) or b.name == "minecraft:stone_bricks") or b.name == old or try > 1 and b.name == want then
          if want and not find(want) then return false end
          pick(1); if dig[s]() then solidAt[key(spot(s))] = nil else sleep(0.3) end
        else left(o, b.name); return true end
      elseif not want then return true end
    end
    if want then
      local i = find(want); if not i then return false end
      pick(i); if put[s]() then return true end
      if try > 3 then sleep(0.5) end
    end
  end
  left(o, "it doesn't stay"); return true
end
function reach(o) local ok = reach1(o); missed = ok and 0 or missed + 1; return ok end
function reach1(o) if missed > 12 and (#ops - st.idx) % 8 ~= 0 then return false end if job.kind == "u" then return through(o[1], o[2], o[3], { WEST, 47, job.lo, job.hi, -16, 63 }, 700) end return through(o[1], o[2], o[3], around(o[1], o[2], o[3], 8), missed > 3 and 80 or 400) end
function toJob()                        -- to the spot where the next block of my job gets done
  local o = ops[math.min(st.idx + 1, #ops)]
  if job.kind == "u" then
    if y > CAP then getOut(); fly(st.sx, 64, st.sz) end
    if roomOf(y) ~= roomOf(job.lo) then toShaft(); shaft(math.max(job.lo, math.min(job.hi, o[2]))) end
    return
  end
  if y <= CAP then getOut() end
  if st.inn == job.id and not isHome() then return end
  getOut(); st.inn = job.id
  if o[2] > high(o[1], o[3]) then fly(o[1], o[2], o[3]); return end
  o = ops[1]; fly(o[1], o[2], o[3]); local bad = 0; for i = 2, st.idx do if reach(ops[i]) then bad = 0 else bad = bad + 1; if bad > 3 then break end end end
end
function work()
  while st.batch and st.k <= #st.batch do
    local id = st.batch[st.k]
    if not job or job.id ~= id then start(id) end
    if st.idx == 0 and st.asked ~= id then
      local r = askBoard({ ask = "start", job = id })
      if r and r.answer == "taken" then st.k = st.k + 1; save(); here(); goto continue end
      if r and r.answer == "later" then
        if st.k < #st.batch then table.insert(st.batch, table.remove(st.batch, st.k)) end
        say("Waiting until turtle " .. tostring(r.by) .. " is out of the way"); if y > CAP then if not openSky() then getOut() end if openSky() and st.up ~= id and y < 300 then st.up = id; local h = y + 3 + st.n % 12; through(x, h, z, around(x, h, z, 4), 60) end end      -- many jobs start and end at the same spot: I wait above it
        sleep(4); save(); goto continue
      end
      st.asked = id
    end
    if KEEPER.order == "home" and not isHome() then say("Going home for a rest"); goHome() end
    if st.idx == 0 and not isHome() and (free() < 4 or turtle.getFuelLevel() < 2000) then say("Going home for " .. (free() < 4 and "room" or "fuel")); goHome(); st.fresh = true; save() end      -- now, not halfway: some jobs close the way in behind me
    if isHome() then KEEPER.rest(); if st.fresh then load() end end
    say("Job " .. id); toJob()
    while st.idx < #ops do
      local o = ops[st.idx + 1]; local ok = true
      if (turtle.getFuelLevel() < 900 or free() == 0 or KEEPER.order == "home") and (y <= CAP or openSky() or turtle.getFuelLevel() < 300) then say("Going home for " .. (KEEPER.order == "home" and "a rest" or free() == 0 and "room" or "fuel")); goHome(); st.fresh = true; save(); break end
      if not reach(o) then if o[4] ~= "m" then st.redo = (st.redo or "") .. " " .. st.idx + 1; save() end
      elseif o[4] ~= "m" then ok = change(o) end
      if not ok then say("Going home for " .. short(job.B[o[5]])); goHome(); st.fresh = true; save(); break end
      st.idx = st.idx + 1; here(); tell()
    end
    while st.idx >= #ops and st.redo do            -- the spots where something or somebody was in the way: once more, with some patience
      local i = tonumber(st.redo:match("%d+")); local o = i and ops[i]; if not o then st.redo = nil; break end
      if turtle.getFuelLevel() < 900 or free() == 0 then goHome(); st.fresh = true; save(); load(); toJob() end
      local ok = reach(o); if not ok and missed < 4 and crowd() then sleep(6); busyAt = {}; ok = reach(o) end
      if ok then ok = change(o); if not ok then left(o, "no block left for it,", true) end else left(o, "no way to it,", true) end
      st.redo = st.redo:gsub("^%s*%d+", "", 1); save(); st.astray = true
    end
    if st.astray then st.astray = nil; if st.idx >= #ops and y > CAP and not openSky() then getOut() end end      -- out again the way this job ends, as long as I know it
    if st.idx >= #ops then
      st.unsent[#st.unsent + 1] = { id, st.left }; st.left, st.inn = nil, nil; st.k, st.idx = st.k + 1, 0; save(); here(); report()
    end
    ::continue::
  end
end
function report()                       -- what I finished, until the status computer has heard it
  while #st.unsent > 0 do
    local q = st.unsent[1]; local r = askBoard({ ask = "done", job = q[1], left = q[2] }, 2); if not r then return false end
    table.remove(st.unsent, 1); save()
  end
  return true
end
function closeShaft(from)               -- bottom to top, standing on top of every hole I dug
  local H = {}; for k, n in pairs(st.holes) do H[#H + 1] = { tonumber(k), n } end table.sort(H, function(a, b) return a[1] < b[1] end)
  if #H > 0 then
    say("Closing my shaft behind me")
    if y > CAP then local N = {}; for _, q in ipairs(H) do local n = plug(q[2]); N[n] = (N[n] or 0) + 1 end
      if not st.kit then goHome(); unload(N); for n, c in pairs(N) do need(n, c, c) end fuelUp(4000, 12000); st.kit = true; save() end
      getOut(); fly(st.sx, 64, st.sz)
    else toShaft() end
    for _, q in ipairs(H) do
      shaft(q[1] + 1)
      while not look.d() do local i = find(plug(q[2])) or find(FILL); if not i then break end pick(i); if not put.d() then sleep(0.5) end end
      if not look.d() then say("Going home for " .. short(plug(q[2]))); st.kit = nil; save(); shaft(64); return closeShaft() end
      st.holes[tostring(q[1])] = nil; save()
    end
    shaft(64)
  end
  st.phase, st.kit = "home", nil; save(); goHome(); unload({})
end
function retire()                       -- a batch I'm done with: kept for when a server crash puts me back in it
  if st.batch then st.old[#st.old + 1] = { b = st.b, batch = st.batch, from = st.from }; while #st.old > 5 do table.remove(st.old, 1) end end
end
function mend()                         -- the glass I broke to get out: from above, the lowest first
  local N, top = {}, 0; for _, q in ipairs(st.mend) do N[q[4]] = (N[q[4]] or 0) + 1; top = math.max(top, q[2]) end
  say("Putting back the glass I broke"); unload(N); for n, c in pairs(N) do need(n, c, c) end fuelUp(4000, 12000)
  while #st.mend > 0 do local q = st.mend[1]
    if x ~= q[1] or z ~= q[3] or y < q[2] then getOut(); fly(q[1], math.max(top + 1, high(q[1], q[3]) + 1), q[3]) end
    while y > q[2] + 1 and not look.d() and airStep("d") do end
    if y == q[2] + 1 then local i = find(q[4]); if i and not look.d() then pick(i); put.d() end end
    table.remove(st.mend, 1); save()
  end
  st.mend = nil; while not openSky() and airStep("u") do end; save(); goHome(); unload({})
end
function newBatch(r)
  retire()
  st.b, st.batch, st.k, st.idx, st.phase, st.run, st.from, st.asked, st.last = st.b + 1, r.jobs, 1, 0, "work", r.run, r.from, nil, r.last; st.redo = nil
end
function tidyJobs()                      -- job files of batches long gone
  local keep = {}; for _, o in ipairs(st.old) do for _, i in ipairs(o.batch or {}) do keep[tostring(i)] = true end end for _, i in ipairs(st.batch or {}) do keep[tostring(i)] = true end
  for _, n in ipairs(fs.list("jobs")) do if not keep[n] then fs.delete("jobs/" .. n) end end
end
function main()
  while true do
    if st.phase == "work" then
      work()
      local N = {}; for i = 1, FURN - 1 do local d = turtle.getItemDetail(i); if d then N[d.name] = (N[d.name] or 0) + d.count end end
      local r = KEEPER.order ~= "home" and turtle.getFuelLevel() > 1500 and free() > 1 and askBoard({ ask = "more", have = N, x = x, y = y, z = z }, 2)      -- something nearby I have the blocks for?
      if r and r.answer == "jobs" then newBatch(r); save(); here()
      elseif r and r.answer == "close" and st.kit then st.phase = "close"; save()
      else retire(); st.batch, st.k, st.idx, st.phase = nil, 1, 0, "home"; save(); here() end
    elseif st.phase == "close" then closeShaft()
    else
      if not isHome() then say("Going home"); goHome() end
      dock(); gear(); KEEPER.rest(); askUpdate(); report(); if st.mend then mend(); dock() end
      local r = askBoard({ ask = "want" })
      if r and r.answer == "jobs" then
        if r.map ~= st.map then local t = fetch(r.from .. "map.txt") if t and t:match("\nend%s*$") then write("crew.map", t); MAP, SWAP = nil, nil; st.map = r.map else r = nil end end
        if r then myShaft(); newBatch(r); st.fresh = true; save(); here(); tidyJobs() else say("Waiting for the map from GitHub"); sleep(4) end
      elseif r and r.answer == "close" and next(st.holes) then st.phase = "close"; save()
      else if next(st.bagged or {}) == nil and free() < 15 then unload({}) end
        say(not r and "Waiting for the status computer" or r.answer == "close" and "All done" or r.text or "Nothing to do right now", not r); askUpdate(5 + math.random() * 3) end
    end
  end
end

---------------------------------------------------------------- where am I
function tidy()                 -- the furnace belongs in slot 16
  local d = turtle.getItemDetail(FURN)
  if d and d.name == "minecraft:furnace" then return true end
  if d then pick(FURN); for i = 1, FURN - 1 do if turtle.getItemCount(i) == 0 then turtle.transferTo(i); break end end end
  for i = 1, FURN - 1 do local q = turtle.getItemDetail(i); if q and q.name == "minecraft:furnace" then pick(i); turtle.transferTo(FURN); break end end
  pick(1); d = turtle.getItemDetail(FURN); return d and d.name == "minecraft:furnace"
end
function readFacing()           -- a furnace I place above, below or in front of me looks back at me
  local function read(s) local there, b = look[s](); if there and b.name == "minecraft:furnace" then return b.state and NAMES[b.state.facing] end end
  tidy(); local s, d, was
  local mine = turtle.getItemCount(FURN) > 0      -- still in me: then a furnace next to me is somebody else's
  if not mine then
    for _, q in ipairs({ "u", "d" }) do if not d then d = read(q); s = d and q end end
    for _ = 1, 4 do if not d then d = read("f"); s = d and "f"; if not d then turtle.turnLeft() end end end
  end
  if not d then
    if not mine then return nil end
    for _, q in ipairs({ "u", "d" }) do if not s then local there, b = look[q](); if not there or FLUID[b.name] then s = q end end end
    for _ = 1, 4 do if not s then local there, b = look.f(); if not there or FLUID[b.name] then s = "f" else turtle.turnLeft() end end end      -- between two floors only the way I came from is free
    if not s then return nil end
    pick(FURN)
    for _ = 1, 20 do if put[s]() then break end sleep(0.3); pick(FURN) end
    d = read(s)
  end
  if d then pick(FURN); dig[s](); tidy() end
  pick(1)
  return d and (d + 2) % 4
end
function resume()
  turtle.detect(); sleep(1.5)       -- a move I was given just before the restart may still happen: let it finish first
  local S, cur = {}, turtle.getFuelLevel()
  for _, n in ipairs({ "crew.old", "crew.log" }) do if fs.exists(n) then jn = 0; local h = fs.open(n, "r"); for line in h.readLine do jn = jn + 1; local t = {}; for w in line:gmatch("%S+") do t[#t + 1] = tonumber(w) or w end; if #t == 9 then S[#S + 1] = t end end h.close() end end
  -- every spot where I had this much fuel; the newest one, unless what's in me says I was put back in time
  local C, mine, base = {}, items(), peripheral.getType("bottom") == "modem"
  for i = #S, 1, -1 do
    local t, px, py, pz = S[i], nil, nil, nil
    if t[1] == "P" and t[2] == cur or t[1] == "H" and i == #S and (cur == t[2] or cur == t[2] + 80 * t[3]) then
      local k = i; while k > 0 and S[k][1] ~= "P" do k = k - 1 end; local q = S[k]; if q then px, py, pz = q[3], q[4], q[5]; C[#C + 1] = { k, px, py, pz, math.abs(mine - t[9]) } end
    elseif t[1] == "M" and t[5] - 1 == cur then px, py, pz = t[2], t[3], t[4]; C[#C + 1] = { i, px, py, pz, math.abs(mine - t[9]) } end
    if px and (px == HX() and py == 64 and pz == HZ()) ~= base then C[#C] = nil end      -- the modem under me tells whether I'm home
  end
  local best = C[1]
  if best and not base and best[5] > 15 then for _, c in ipairs(C) do if c[5] < best[5] / 3 then best = c end end end
  if not best then stop("I can't tell where I am. Bring me back to my home spot. Then: rm crew.state   and: crew " .. st.n) end
  local at = best[1]; local t = S[at]; if at < #S - 3 then wentBack = os.clock() end      -- my notes go on, but I'm not there: the server lost a few minutes
  if t[1] == "M" then x, y, z = t[2], t[3], t[4] else x, y, z = t[3], t[4], t[5] end
  -- a server crash can put me back in time: take the first note I made on this spot, so nothing is skipped
  while at > 1 and S[at - 1][1] == "P" and S[at - 1][2] == cur and S[at - 1][3] == x and S[at - 1][4] == y and S[at - 1][5] == z and S[at - 1][6] == t[6] and S[at - 1][7] == t[7] do at = at - 1; t = S[at] end
  if t[6] ~= st.b or not st.batch and (t[7] > 1 or t[8] > 0) or t[7] < st.k or t[7] == st.k and t[8] < st.idx then        -- back in time: on from there. What I hadn't done by then I do again
    if t[6] ~= st.b or not st.batch then for _, o in ipairs(st.old) do if o.b == t[6] then st.batch, st.from = o.batch, o.from end end end
    st.b, st.back, st.fresh, st.inn, st.redo = t[6], true, true, nil, nil
  end
  if not base then st.fresh = nil end
  st.k, st.idx = t[7], t[8]; st.asked = st.batch and st.batch[st.k] or nil
  if st.batch and st.k <= #st.batch then st.phase = "work" elseif st.phase == "work" and not st.batch then st.phase = "home" end
  f = readFacing(); if not f then stop("I can't tell which way I'm facing. Is the furnace in slot 16, and is it free above or below me? Then run: crew") end
  save(); here()
end

---------------------------------------------------------------- start
local a = { ... }
if fs.exists("crew.state") or fs.exists("crew.state.new") then
  local h = fs.open(fs.exists("crew.state") and "crew.state" or "crew.state.new", "r"); st = textutils.unserialize(h.readAll()); h.close()
end
if a[1] and st and tonumber(a[1]) == st.n then a = {} end      -- that was me already: carry on
if a[1] then
  local n = tonumber(a[1]); if not n or n < 1 or n > 64 or n % 1 > 0 then stop("Usage: crew <number>   (1 to 64)") end
  if st then stop("I'm turtle " .. st.n .. ". To start over from my home spot: rm crew.state  then crew " .. a[1]) end
  if turtle.getFuelLevel() == "unlimited" then stop("Fuel is switched off here; I need it to know where I am.") end
  for _, l in ipairs({ "crew.log", "crew.old" }) do if fs.exists(l) then fs.delete(l) end end
  if not fs.exists("jobs") then fs.makeDir("jobs") end
  st = { n = n, sx = WEST, sz = -16 + n * 31 % 80, b = 0, k = 1, idx = 0, phase = "home", holes = {}, old = {}, unsent = {} }
  x, y, z = HX(), 64, HZ()
  modems(); if not wired then stop("I must stand on the wired modem of my home spot, and it must be on (red).") end
  if not tidy() then local _, u = look.u(); if not (_ and u.name == "minecraft:furnace") then dock(); take("minecraft:furnace", 1); if not tidy() then stop("Put one furnace in slot 16.") end end end
  f = readFacing(); if not f then stop("I couldn't place my furnace above me.") end
  face(1); here(); save()
  local h = fs.open("startup.lua", "w"); h.write('shell.run("crew")'); h.close()
  os.setComputerLabel("castle" .. n)
elseif not st then stop("Usage: crew <number>") end
print("crew " .. V .. ", turtle " .. st.n)
modems(); KEEPER.n = st.n
if not x then resume(); modems() end
main()
