-- castlestatus: the status page of the castle crew, on an advanced monitor (6 wide and 3 high looks best), and the one who hands out the work.
-- The computer stands on the last modem of the crew's row (switched on, red) and has an ender modem, so it hears the turtles everywhere.
-- The work is cut into about 2,000 small jobs (folder rebuild/). Any turtle that has nothing to do asks me for the nearest open one.
-- START: the work begins. STOP: every turtle freezes where it is. HOME: they fly home and rest. GO: on with the work. - and +: how many work at the same time.
-- Tap the picture: from above, from the west, and the list of things the turtles left alone.
--   castlestatus at <x> <z>     where turtle 1 stands at home (F3), just once: then places are shown the way F3 shows them
-- With the file claude.key on it, the computer sends a report every five minutes.
local V, CH, ORDERS = "3.1", 4471, 4473
local WEB = "https://raw.githubusercontent.com/landonracer109/BigReactors-CC/atm10/atm10/castle/"
local PLAN, MYX, MYZ, HOMEZ = WEB .. "rebuild/", 0, -16, -16      -- the plan and its places are relative to the corner of the plot
local HUB
do      ---------------------------------------------------------------- HUB: who does which job. No screen and no modem in here, so the simulator runs exactly this
  local S = { run = 0, claims = {}, done = {}, left = {}, again = {} }      -- on disk. claims: job -> { by, o (order), go (started) }
  local BACK; local J, NAMES, heard, orderNo, N, ready = {}, {}, {}, 0, 0, false
  local SHAFT = {}; local function shaft(n) local q = SHAFT[n]; if q then return q[1], q[2] end return -32, -16 + n * 31 % 80 end                      -- the same as in crew.lua
  local function ids(t) local o = {}; if t ~= "-" then for w in t:gmatch("%d+") do o[#o + 1] = tonumber(w) end end return o end
  local function open(id) if S.done[id] or S.claims[id] then return false end for _, d in ipairs(J[id].after) do if not S.done[d] then return false end end return true end
  -- seconds of flying from a (room, x, y, z) to a job. Under the ground every room is reached by the turtle's own shaft on the edge (sx, sz)
  local function trip(r, x, y, z, j, sx, sz)
    if r == j.room and r ~= "s" then return 0.45 * (math.abs(x - j.x) + math.abs(y - j.y) + math.abs(z - j.z)) end
    if r == "s" and j.room == "s" then local d = math.abs(x - j.x) + math.abs(z - j.z); return 0.45 * (d + math.abs(y - j.y) + (d > 12 and 30 or 0)) end
    return 0.45 * ((r == "s" and 0 or math.abs(x - sx) + math.abs(z - sz)) + math.abs(y - j.y) + (r == "s" and math.abs(x - sx) + math.abs(z - sz) or 0) + math.abs(j.x - sx) + math.abs(j.z - sz) + 10)
  end
  local function mine(n) local o = {}; for id, c in pairs(S.claims) do if c.by == n then o[#o + 1] = id end end table.sort(o, function(a, b) return S.claims[a].o < S.claims[b].o end) return o end
  local function slots(mats, dug, put) local s = 0; for _, c in pairs(mats) do s = s + math.ceil(c / 64) end return s + (dug > 0 and 2 or 0) + math.max(0, math.ceil((dug - put) / 64)) end
  local function give(n, L) for _, id in ipairs(L) do orderNo = orderNo + 1; S.claims[id] = { by = n, o = orderNo } end end
  HUB = {
    index = function(text)                                                  -- index.txt of plan.js; false when it isn't complete
      if not text:match("\nend%s*$") then return false end
      J, NAMES, N = {}, {}, 0; local first = true
      for l in text:gmatch("[^\n]+") do
        if l:match("^blocks ") then for w in l:sub(8):gmatch("%S+") do NAMES[#NAMES + 1] = w end
        elseif l:match("^shafts ") then SHAFT = {}; for a, c in l:gmatch("(%-?%d+),(%-?%d+)") do SHAFT[#SHAFT + 1] = { tonumber(a), tonumber(c) } end
        elseif l:match("^%d") then local w = {}; for q in l:gmatch("%S+") do w[#w + 1] = q end
          local j = { room = w[2] == "s" and "s" or tonumber(w[2]), x = tonumber(w[3]), y = tonumber(w[4]), z = tonumber(w[5]), x2 = tonumber(w[6]), y2 = tonumber(w[7]), z2 = tonumber(w[8]), secs = tonumber(w[9]), n = tonumber(w[10]), behind = tonumber(w[11]), after = ids(w[12]), excl = ids(w[13]), mats = {}, dug = tonumber(w[15]), put = 0 }
          for a, b in w[14]:gmatch("(%d+):(%d+)") do j.mats[NAMES[tonumber(a)]] = tonumber(b); j.put = j.put + tonumber(b) end
          J[tonumber(w[1])] = j; N = N + 1 end
      end
      ready = true; return true
    end,
    load = function(t) if type(t) == "table" and t.claims and t.done then S = t; S.again = S.again or {}; for _, c in pairs(S.claims) do orderNo = math.max(orderNo, c.o or 0) end end end,
    state = function() return S end, jobs = function() return J, N end, ready = function() return ready end,
    new = function(run, from, map) S = { run = run, from = from, map = map, claims = {}, done = {}, left = {}, again = {} } end,
    heard = function(n, now, back)
      heard[n] = now; if not back or BACK and now - BACK < 400 then return end
      BACK = now; local k, last = 0, 0; for _, t in pairs(S.done) do if type(t) == "number" and t > last then last = t end end      -- a turtle was put back in time: the server crashed. What was finished in the minutes before may be gone with it: look at it once more
      for id, t in pairs(S.done) do if type(t) == "number" and last - t < 420 then S.done[id] = nil; k = k + 1 end end
      return k
    end,
    -- one question of a turtle. The answer, and whether something has to be saved before it's sent
    answer = function(m, now)
      local n = m.n; heard[n] = now
      if not ready or not S.from then return { answer = "wait", text = "Nothing to do yet" }, false end
      if m.ask == "done" then
        local id = tonumber(m.job); if m.run ~= S.run or not J[id] then return { answer = "thanks" }, false end
        local was = S.done[id]; if S.claims[id] and S.claims[id].by == n then S.claims[id] = nil end S.done[id] = math.floor(now); S.left[id] = nil
        if type(m.left) == "table" then S.left[id] = { n = tonumber(m.left.n) or 1, by = n, m.left[1], m.left[2], m.left[3] }
          if (tonumber(m.left.way) or 0) > 0 and not S.again[id] and not was then S.again[id] = true; S.done[id] = nil end end      -- somebody or something was in the way: once more, later
        return { answer = "thanks" }, true
      elseif m.ask == "start" then
        local id = tonumber(m.job); local j = J[id]; if m.run ~= S.run or not j then return { answer = "taken" }, false end
        local c = S.claims[id]; if c and c.by ~= n then return { answer = "taken" }, false end
        for _, e in ipairs(j.excl) do local q = S.claims[e]; if q and q.go and q.by ~= n then return { answer = "later", by = q.by }, false end end
        for _, d in ipairs(j.after) do if not S.done[d] then return { answer = "later", by = S.claims[d] and S.claims[d].by or "?" }, false end end
        S.done[id] = nil; if not c then orderNo = orderNo + 1; c = { by = n, o = orderNo }; S.claims[id] = c end c.go = true      -- done already, but not by the same world: the server was put back in time
        return { answer = "go" }, true
      elseif m.ask == "want" or m.ask == "more" then
        local changed = false; for _, id in ipairs(mine(n)) do S.claims[id] = nil; changed = true end
        local L, secs, crew = {}, 0, 1; for k, t in pairs(heard) do if k ~= n and now - t < 120 then crew = crew + 1 end end
        for id in pairs(J) do if open(id) then L[#L + 1] = id; secs = secs + J[id].secs end end
        local have = m.ask == "more" and m.have or nil
        if #L == 0 then                                                     -- nothing left to give: take what somebody has but hasn't started
          for k, t in pairs(heard) do if k ~= n and now - t > 900 then for _, id in ipairs(mine(k)) do S.claims[id] = nil; changed = true; if open(id) then L[#L + 1] = id; secs = secs + J[id].secs end end end end
          if #L == 0 then local T, much, who = {}, 0, nil; for id, c in pairs(S.claims) do if not c.go then T[c.by] = (T[c.by] or 0) + J[id].secs end end
            for k, s in pairs(T) do if s > much then much, who = s, k end end
            if who and much > 60 then local M, got = mine(who), 0; for i = #M, 1, -1 do local id = M[i]; local free = not S.claims[id].go; for _, d in ipairs(J[id].after) do free = free and S.done[d] end
              if free and (got == 0 or got + J[id].secs <= much * 0.55) then S.claims[id] = nil; changed = true; L[#L + 1] = id; got = got + J[id].secs end end; secs = got end end
        end
        local sx, sz = shaft(n); local x, y, z, r = sx, 64, sz, "s"; if m.ask == "more" then x, y, z = tonumber(m.x) or x, tonumber(m.y) or y, tonumber(m.z) or z; if y < 64 then r = 1e9; for _, j in pairs(J) do if j.room ~= "s" and y > j.room and y < r + 60 and (r == 1e9 or j.room > r) then r = j.room end end end end
        local cap = math.max(240, math.min(1500, secs / crew * 0.6)); local out, much, mats, dug, put, blocks = {}, 0, {}, 0, 0, 0
        while #L > 0 and #out < 40 do
          local b, bs; for i, id in ipairs(L) do local j = J[id]
            local s = trip(r, x, y, z, j, sx, sz) - 1.0 * j.behind
            if not bs or s < bs then
              local ok = true
              if have then for k, c in pairs(j.mats) do if (have[k] or 0) < (mats[k] or 0) + c then ok = false end end if s > 25 then ok = false end
              else local M = {}; for k, c in pairs(mats) do M[k] = c end for k, c in pairs(j.mats) do M[k] = (M[k] or 0) + c end; if #out > 0 and slots(M, dug + j.dug, put + j.put) > 13 then ok = false end end
              if ok then b, bs = i, s end end end
          if not b then break end
          local id = table.remove(L, b); local j = J[id]
          if #out > 0 and (much + j.secs > cap or bs > 120) then break end
          out[#out + 1] = id; much = much + j.secs; dug, put = dug + j.dug, put + j.put; for k, c in pairs(j.mats) do mats[k] = (mats[k] or 0) + c end
          x, y, z, r = j.x2, j.y2, j.z2, j.room
        end
        if #out > 0 then give(n, out); return { answer = "jobs", jobs = out, run = S.run, from = S.from, map = S.map, last = (secs - much) / crew < 400 }, true end
        if have and #L > 0 then return { answer = "home" }, changed end
        for id, j in pairs(J) do if not S.done[id] and not S.claims[id] then return { answer = "wait", text = "Waiting for a job: others have to finish something first" }, changed end end
        return { answer = "close" }, changed
      end
    end,
  }
end
---------------------------------------------------------------- /HUB
local LOG, newest, upAt, upNote, SAVED = {}, nil, 0, nil, 0
local function stamp() return os.epoch("utc") / 1000 end
local function log(n, text, warn) LOG[#LOG + 1] = { t = stamp(), n = n, text = text, warn = warn or nil }; if #LOG > 60 then table.remove(LOG, 1) end end
local T, crew, wired, air, confirm, samples = {}, 48, nil, nil, 0, {}
local C = colours
local INK = { [C.black] = 0x0A0E18, [C.white] = 0xF1EEE4, [C.yellow] = 0xF5B82E, [C.grey] = 0x434A5A, [C.orange] = 0xFFC766, [C.lightGrey] = 0x94A0B5, [C.lightBlue] = 0x5FB4F0, [C.lime] = 0x5BE37D,
  [C.red] = 0xF0525A, [C.green] = 0x35713F, [C.pink] = 0x1F4D33, [C.cyan] = 0x24649C, [C.blue] = 0x26324F, [C.purple] = 0x46557F, [C.brown] = 0x4E4036, [C.magenta] = 0x231F29 }
local mon, out, buf, W, H
local function screen()
  mon = peripheral.find("monitor", function(_, m) return m.isColour() end); out = mon or term.current()
  if mon then mon.setTextScale(0.5); for c, rgb in pairs(INK) do mon.setPaletteColour(c, rgb) end end
  W, H = out.getSize(); buf = window.create(out, 1, 1, W, H, false)
end

local function readFile(n) if not fs.exists(n) then return nil end local h = fs.open(n, "r"); local t = h.readAll(); h.close(); return t end
local function writeFile(n, t) local h = fs.open(n .. ".new", "w"); if not h then return false end h.write(t); h.close(); if fs.exists(n) then fs.delete(n) end fs.move(n .. ".new", n); return true end
local function readTable(n) for _, f in ipairs({ n, n .. ".new" }) do local t = readFile(f); local ok, v = pcall(textutils.unserialise, t or ""); if ok and type(v) == "table" then return v end end end

---------------------------------------------------------------- where things are, in the numbers of F3 once I know where I stand
local OFF = readTable("board.at")
local function place(x, y, z) if OFF then return ("%d %d %d"):format(x + OFF.x, y, z + OFF.z) end
  local a, b = x - MYX, z - MYZ; return ("%d %s, %d %s of turtle 1's home, height %d"):format(math.abs(a), a < 0 and "west" or "east", math.abs(b), b < 0 and "north" or "south", y) end
local function worldly(t) return (tostring(t):gsub("x (%-?%d+), y (%-?%d+), z (%-?%d+) on the plot", function(a, b, c) return place(tonumber(a), tonumber(b), tonumber(c)) end):gsub(" at (%-?%d+) (%-?%d+) (%-?%d+)$", function(a, b, c) return " at " .. place(tonumber(a), tonumber(b), tonumber(c)) end)) end

---------------------------------------------------------------- the work: the list of jobs comes from GitHub and stays on disk, and so does who does what
local PROG = { at = -1e9 }                                  -- what's done, counted again every few seconds
local HIGH, planNote                                        -- how high the castle is: HIGH[z][x]
local function keepHub() SAVED = SAVED + 1; if not writeFile("board.jobs", textutils.serialise(HUB.state())) then log("ME", "My disk is full", true) end end
local function getPlan(fresh)
  local t, m = readFile("board.index"), readFile("board.map")
  if fresh or not (t and m and t:match("\nend%s*$") and m:match("\nend%s*$")) then
    local function get(n) local r = http.get(PLAN .. n); local q = r and r.readAll(); if r then r.close() end return q and q:match("\nend%s*$") and q end
    local a, b = get("index.txt"), get("map.txt"); if a and b then t, m = a, b; writeFile("board.index", t); writeFile("board.map", m) end
  end
  if not (t and m and HUB.index(t)) then planNote = "I can't get the list of jobs from GitHub. I keep trying."; return false end
  HIGH = {}; local z = -18; for l in m:gmatch("[^\n]+") do if not l:match("^[%d:;<=>?@A-Z]+$") or #l < 80 then break end HIGH[z] = {}; for i = 1, 80 do HIGH[z][i - 33] = 63 + 8 * (l:byte(i) - 48) end z = z + 1 end
  planNote = nil; PROG.at = -1e9; return true
end
do local s = readTable("board.jobs"); if s then HUB.load(s) end end
local function running() return HUB.ready() and HUB.state().from ~= nil end
local function begin() local id = math.floor(stamp()) % 1e8; HUB.new(id, PLAN, id); keepHub(); PROG.at = -1e9; samples = {}; log("ALL", "The work begins") end
local function progress()                                   -- at most every five seconds: there are thousands of jobs
  if os.clock() - PROG.at < 5 or not HUB.ready() then return PROG end
  local J, N = HUB.jobs(); local S = HUB.state(); local p = { at = os.clock(), n = N, done = 0, secs = 0, all = 0, blocks = 0, of = 0, chain = 0, open = 0, out = 0, cell = {}, left = 0 }
  for id, j in pairs(J) do local d = S.done[id] and running(); local b = math.max(j.put, j.dug); p.all = p.all + j.secs; p.of = p.of + b
    if d then p.done = p.done + 1; p.secs = p.secs + j.secs; p.blocks = p.blocks + b else
      p.chain = math.max(p.chain, j.behind + j.secs); if S.claims[id] then p.out = p.out + 1 end
      for a = math.floor(math.min(j.x, j.x2) / 4), math.floor(math.max(j.x, j.x2) / 4) do for c = math.floor(math.min(j.z, j.z2) / 4), math.floor(math.max(j.z, j.z2) / 4) do p.cell[a * 100 + c] = true end end
      for c = math.floor(math.min(j.z, j.z2) / 4), math.floor(math.max(j.z, j.z2) / 4) do p.cell["w" .. math.floor(j.y / 4) * 100 + c] = true end end end
  for _, l in pairs(S.left) do p.left = p.left + l.n end
  PROG = p; return p
end

---------------------------------------------------------------- what the turtles say
for _, s in ipairs({ "bottom", "top", "left", "right", "front", "back" }) do
  if peripheral.getType(s) == "modem" then
    local m = peripheral.wrap(s); m.open(CH)
    if m.isWireless() then air = m elseif m.getNameLocal and m.getNameLocal() then wired = m end
  end
end
local function good(m) return type(m) == "table" and m.castle and type(m.n) == "number" and m.n >= 1 and m.n <= 64 and m.n % 1 == 0 end
local told = {}                                             -- the last questions and my answers: the same question twice gets the same answer
local function reply(m)
  if not good(m) or not m.jobs or type(m.ask) ~= "string" or m.have ~= nil and type(m.have) ~= "table" then return end
  local k = m.n .. ":" .. tostring(m.id); local a = told[m.n] and told[m.n][1] == k and told[m.n][2]
  if not a then
    local ok, r, new = pcall(HUB.answer, m, stamp()); if not ok then log("ME", "Question of turtle " .. m.n .. ": " .. tostring(r), true); return end
    if new then keepHub() end      -- on disk before the turtle hears it, so a restart changes nothing
    a = r; told[m.n] = { k, r }
  end
  a.castle, a.to, a.id = V, m.n, m.id; for _, w in pairs({ wired, air }) do w.transmit(CH + 1, CH, a) end
end
local CRASHED
local function hear(m, old)
  if not good(m) or not m.jobs and not m.stage then return end
  for _, k in ipairs({ "x", "y", "z" }) do m[k] = tonumber(m[k]) or 0 end
  if not old and m.jobs then
    local k = HUB.heard(m.n, stamp(), m.back); if k then log("ALL", "The server lost a few minutes: " .. k .. " jobs get looked at once more"); keepHub() end
    local o = T[m.n]
    if o then
      if o.castle ~= m.castle then log(m.n, "updated to " .. tostring(m.castle)) end
      local a, b = tostring(o.msg), tostring(m.msg); if m.bad and (not o.bad or a:gsub("%d+", "") ~= b:gsub("%d+", "")) then log(m.n, worldly(b), true) elseif o.bad and not m.bad then log(m.n, "goes on again") elseif a ~= b and b:match("^Shut in") then log(m.n, b) end
      if m.crash and m.crash ~= o.crash and CRASHED then CRASHED(m) end
    end
  end
  m.t = os.clock(); m.old = not m.jobs or nil; crew = math.max(crew, m.n); T[m.n] = m
end
local savedAt = 0
local function remember()
  savedAt = os.clock(); local K = { log = {}, new = newest and { crew = newest.crew, deep = newest.deep }, newAt = upAt, crew = crew }; for i, l in ipairs(LOG) do K.log[i] = { t = l.t, n = l.n, text = l.text, warn = l.warn } end
  for n, m in pairs(T) do K[n] = { castle = m.castle, jobs = m.jobs, stage = m.stage, n = n, idle = m.idle, done = m.done, of = m.of, job = m.job, x = m.x, y = m.y, z = m.z, msg = m.msg, bad = m.bad, fuel = m.fuel, at = stamp() - (os.clock() - m.t) } end
  writeFile("board.seen", textutils.serialise(K))
end
do local K = readTable("board.seen"); if K then
  for n, m in pairs(K) do if type(n) == "number" and type(m) == "table" then hear(m, true) end end
  for _, m in pairs(T) do m.t = os.clock() - (m.at and stamp() - m.at or 1e9) end
  LOG, upAt = K.log or {}, tonumber(K.newAt) or 0; newest = K.new; crew = math.max(crew, tonumber(K.crew) or 0) end end
-- ok, home (nothing to do any more), wait (the ME is short of something), turn (waits for other turtles), bad (somebody has to look), old (has the program from before), quiet, none
local function how(m)
  if not m then return "none" end
  if os.clock() - m.t > 150 then return "quiet" end
  if m.old then return "old" end
  local t = tostring(m.msg or "")
  if m.bad then return (t:match("^Waiting for the status") or t:match("GitHub")) and "turn" or t:match("^Waiting for ") and "wait" or "bad" end
  if t:match("^Stopped by") or t:match("^Resting") then return "held" end
  if t == "All done" or t:match("^Nothing to do") then return "home" end
  if t:match("^Waiting") then return "turn" end
  return "ok"
end

---------------------------------------------------------------- drawing
local TILE = { ok = C.lime, home = C.lightBlue, wait = C.orange, turn = C.yellow, bad = C.red, away = C.green, quiet = C.orange, held = C.yellow, none = C.blue }

---------------------------------------------------------------- drawing
local function at(x, y, t, fg, bg) if y < 1 or y > H then return end buf.setCursorPos(x, y); buf.setTextColour(fg or C.white); buf.setBackgroundColour(bg or C.black); buf.write(t) end
-- w x h characters, 2 x 3 dots in each. over() may put something on top of a dot, that always stays visible
local function dots(x0, y0, w, h, colour, over)
  for cy = 0, h - 1 do for cx = 0, w - 1 do
    local c, count, best, second = {}, {}, nil, nil
    for i = 0, 5 do
      local px, py = cx * 2 + i % 2, cy * 3 + math.floor(i / 2)
      local q = over and over(px, py); local weight = q and 10 or 1; q = q or colour(px, py)
      c[i] = q; count[q] = (count[q] or 0) + weight
    end
    for q, n in pairs(count) do if not best or n > count[best] or n == count[best] and q < best then second = best; best = q elseif not second or n > count[second] or n == count[second] and q < second then second = q end end
    if not second then at(x0 + cx, y0 + cy, " ", C.white, best)
    else
      local v, fg, bg = 0, second, best                    -- a third colour in one character goes to the more common one
      if count[best] >= 10 then fg, bg = best, second end
      local function on(q) if q == fg then return true elseif q == bg then return false end return bg ~= best end
      for i = 0, 4 do if on(c[i]) then v = v + 2 ^ i end end
      if on(c[5]) then v = 31 - v; fg, bg = bg, fg end
      at(x0 + cx, y0 + cy, string.char(128 + v), fg, bg)
    end
  end end
end
local function bar(x, y, w, f, c, back)                    
  local full = math.floor(w * math.max(0, math.min(1, f)) + 0.5); if f > 0 and full == 0 then full = 1 end
  at(x, y, ("\143"):rep(full), c); at(x + full, y, ("\143"):rep(w - full), back or C.blue)      -- two thirds high, so bars below each other stay apart
end
TILE.old = C.orange
local function marks(tox, toy)                              -- the turtles as dots: the key of a dot -> its colour
  local M = {}
  for _, kind in ipairs({ "home", "old", "held", "quiet", "ok", "turn", "wait", "bad" }) do for n = 1, crew do local m = T[n]
    if m and how(m) == kind then local px, py = tox(m), toy(m); for a = 0, 1 do for b = 0, 1 do M[(py + b) * 1000 + px + a] = TILE[kind] end end end end end
  return function(px, py) return M[py * 1000 + px] end
end
local function fromAbove(x0, y0)                            -- 80 x 80 blocks, south on top: whoever reads the screen looks south
  local p = progress()
  dots(x0, y0, 40, 27, function(px, py)
    local x, z = 47 - px, 63 - py; if z < -16 or x < -32 or not HIGH then return C.black end
    local h = HIGH[z] and HIGH[z][x] or 63; local todo = running() and p.cell and p.cell[math.floor(x / 4) * 100 + math.floor(z / 4)]
    if h <= 63 then return todo and C.pink or C.green end
    if not running() or todo then return h > 190 and C.lightGrey or h > 110 and C.purple or C.blue end
    return h > 190 and C.yellow or h > 110 and C.white or C.lightGrey
  end, marks(function(m) return 47 - m.x end, function(m) return 63 - m.z end))
end
local SIDE
local function fromWest(x0, y0, w, h)
  if not HIGH then return end
  if not SIDE then SIDE = {}; for z = -16, 63 do local s = {}; for x = -32, 47 do local q = HIGH[z] and HIGH[z][x] or 63; if q > (s[1] or 63) then s[1] = q; s[#s + 1] = { q, x } end end SIDE[z] = s end end
  local p = progress(); local pw, ph = w * 2, h * 3; local k = math.max(290 / ph, 80 / pw); local left = math.floor((pw - 80 / k) / 2)
  dots(x0, y0, w, h, function(px, py)
    local z, y = math.floor((px - left) * k) - 16, math.floor(232 - py * k); if z < -16 or z > 63 then return y <= 63 and y > 58 and C.brown or C.black end
    local todo = running() and p.cell and p.cell["w" .. math.floor(y / 4) * 100 + math.floor(z / 4)]
    if y > 63 then
      for i = 2, #SIDE[z] do local q = SIDE[z][i]; if y <= q[1] then if not running() or todo then return q[2] < 0 and C.purple or C.blue end return q[2] < -16 and C.yellow or q[2] < 8 and C.white or C.lightGrey end end
      return C.black
    end
    if y < -56 then return C.brown end
    for _, f in ipairs({ 63, 62, 54, 53, 44, 43, 34, 33, 24, 23, 4, 3, -6, -7, -56 }) do if math.abs(y - f) < k / 2 then return C.grey end end
    return (not running() or todo) and C.blue or C.lightGrey
  end, marks(function(m) return left + math.floor((m.z + 16) / k) end, function(m) return math.floor((232 - m.y) / k) end))
end
local function hm(h) if h < 0.95 then return math.max(1, math.floor(h * 60 + 0.5)) .. " min" end return ("%.1f h"):format(h) end
local function list(L)                                     -- 1 2 3 5 -> 1-3 5
  local o, i = {}, 1
  while i <= #L do local j = i; while L[j + 1] == L[j] + 1 do j = j + 1 end o[#o + 1] = j > i + 1 and L[i] .. "-" .. L[j] or j > i and L[i] .. " " .. L[j] or tostring(L[i]); i = j + 1 end
  return table.concat(o, " ")
end
local function wrap(t, w)
  local o = {}
  while #t > w do local cut = w + 1; while cut > w / 2 and t:sub(cut, cut) ~= " " do cut = cut - 1 end if t:sub(cut, cut) ~= " " then cut = w end o[#o + 1] = t:sub(1, cut):gsub("%s+$", ""); t = t:sub(cut + 1) end
  o[#o + 1] = t; return o
end
local function leftList(x, y, w, h)                         -- what the turtles left alone, for the players
  local L = {}; for id, l in pairs(HUB.state().left) do for i = 1, 3 do if l[i] then L[#L + 1] = { id, tostring(l[i]), l.by } end end end
  table.sort(L, function(a, b) local p, q = a[2]:match("^no way") and 1 or 0, b[2]:match("^no way") and 1 or 0; if p ~= q then return p < q end return a[1] < b[1] end); local i = 0
  if #L == 0 then at(x, y, running() and "Nothing so far" or "The work hasn't started", C.lightGrey) end
  for _, q in ipairs(L) do for _, t in ipairs(wrap(worldly(q[2]:gsub("^no way to it,", "couldn't get there,"):gsub("^%w+:", "")), w)) do if i >= h then return end at(x, y + i, t, q[2]:match("^no way") and C.lightGrey or C.orange); i = i + 1 end end
end

---------------------------------------------------------------- the update: first me, then for twelve hours I tell every turtle that is home which version is the newest
local function version(f) local r = http.get(WEB .. f .. ".lua"); local t = r and r.readAll(); if r then r.close() end return t and t:match('\nlocal V[^=]*= "([%d.]+)"'), t end
-- turtles that finished the 5x5 have ended their program: nobody listens there. But the cable lets me restart them, and a turtle that starts looks at every floppy on the cable first
local BOOT = [[
local d = fs.getDir(shell.getRunningProgram())
local n = turtle and tonumber((os.getComputerLabel() or ""):match("^castle(%d+)$") or "")
local function get(f) local h = fs.exists(f) and fs.open(f, "r"); local t = h and h.readAll() or ""; if h then h.close() end return t end
local was = get("deep.state") .. get("deep.new"); local text = get(fs.combine(d, "crew.lua"))
if n and text ~= "" and not fs.exists("crew.state") and not fs.exists("crew.state.new") and (was == "" or was:find("[^%w]done%s*=%s*%d")) then
  for _, f in ipairs(fs.list("")) do if not fs.isReadOnly(f) and not fs.isDir(f) and (f:match("^startup") or f:match("^castle") or f:match("^deep") or f == "crew.lua") then fs.delete(f) end end
  local h = fs.open("crew.lua", "w"); h.write(text); h.close()
  h = fs.open("startup.lua", "w"); h.write('shell.run("crew", "' .. n .. '")'); h.close()
end
if fs.exists("/startup.lua") then shell.run("/startup.lua") end
]]
local fit
local function unfit()                                      -- who stands on the cable without the new program: number -> its name on the cable
  local L, c = {}, 0
  for _, s in ipairs(peripheral.getNames()) do if peripheral.hasType(s, "turtle") then
    local ok, l = pcall(peripheral.call, s, "getLabel"); local n = ok and tonumber(tostring(l):match("^castle(%d+)$") or "")
    if n and n >= 1 and n <= 64 and not (T[n] and not T[n].old) then L[n] = s; c = c + 1 end
  end end
  return L, c
end
local function floppy()                                     -- the program and the way to install it onto a floppy on the cable; what's missing, if it can't
  local path; for _, s in ipairs(peripheral.getNames()) do if peripheral.hasType(s, "drive") and disk.isPresent(s) and disk.hasData(s) then path = disk.getMountPath(s) end end
  if not path then return nil, "put a disk drive with a floppy disk against a red modem of the row. Only needed this once." end
  local _, text = version("crew"); if not text or #text < 20000 or not load(text) then return nil, "I'm waiting for GitHub." end
  for _, f in ipairs({ "startup.lua", "crew.lua", "number", "ok", "castle.lua", "deep.lua", "deep.new.lua", "repaired" }) do f = fs.combine(path, f); if fs.exists(f) then fs.delete(f) end end
  if fs.getFreeSpace(path) < #text + 4000 then return nil, "the floppy disk is too full, use an empty one." end
  for f, t in pairs({ ["crew.lua"] = text, ["startup.lua"] = BOOT }) do local h = fs.open(fs.combine(path, f), "w"); if not h then return nil, "I can't write on the floppy disk." end h.write(t); h.close() end
  return path
end
local function fitStart()
  fit = nil; if running() or not wired then return end
  local _, c = unfit(); if c == 0 then return end
  fit = { all = c, tries = 0, t0 = os.clock(), at = -1e9, ask = -1e9 }; log("ALL", c .. " turtles get the new program")
end
local function fitStep()                                    -- every two seconds. First I switch on whoever is off: a turtle whose program still runs takes the new one by itself. Who has ended it needs the floppy
  if not fit then return end
  local L, c = unfit(); local who = {}; for n in pairs(L) do who[#who + 1] = n end table.sort(who); local now = os.clock()
  if c < (fit.c or 99) then fit.c, fit.moved = c, now end
  if c == 0 or running() or fit.tries >= 6 and now - fit.at > 45 then
    if fit.path then for _, f in ipairs({ "startup.lua", "crew.lua" }) do f = fs.combine(fit.path, f); pcall(function() if fs.exists(f) then fs.delete(f) end end) end end
    local gone = {}; for n = 1, crew do if not T[n] then gone[#gone + 1] = n end end
    upNote = c == 0 and #gone > 0 and "The others have it, but I don't see turtle " .. list(gone) .. " on the cable. Is the modem under it red? Then tap UPDATE again." or c == 0 and "All of them have the new program." .. (fit.path and " You can take the disk drive away." or "") or "Not done: turtle " .. list(who) .. ". Is it still busy with the old work, or is its chunk not loaded? Then tap UPDATE again."; fit = nil; return
  end
  upNote = "Giving the turtles the new program: " .. math.max(0, fit.all - c) .. " of " .. fit.all
  if not fit.path then
    if now - fit.t0 < 90 or now - fit.moved < 45 then      -- they may still be listening
      if now - fit.at > 20 then fit.at = now; for _, s in pairs(L) do pcall(function() if not peripheral.call(s, "isOn") then peripheral.call(s, "turnOn") end end) end end
      return
    end
    if now - fit.ask > 10 then fit.ask = now; fit.path, fit.why = floppy(); fit.at = -1e9 end
    if not fit.path then upNote = upNote .. ". " .. (c > 1 and "The other " .. c .. " have" or "Turtle " .. who[1] .. " has") .. " ended the old program and can't hear me: " .. fit.why; return end
  end
  if now - fit.at > 45 then
    fit.at = now; fit.tries = fit.tries + 1
    for _, s in pairs(L) do pcall(function() peripheral.call(s, peripheral.call(s, "isOn") and "reboot" or "turnOn") end) end
  end
  upNote = upNote .. ". Leave the floppy disk in."
end
local function update()
  local mine, text = version("castlestatus"); local c, d = version("crew"), version("deep")
  if not mine or not c then upNote = "GitHub doesn't answer. Try again in a minute."; return end
  if mine ~= V and #text > 20000 and load(text) then writeFile("status.go", "go"); writeFile("castlestatus.lua", text); remember(); os.reboot() end
  newest, upAt, upNote = { crew = c, deep = d }, stamp(), nil; if not running() then getPlan(true) end; remember(); fitStart()
end
local function wanted() local v = newest and newest.crew; for n = 1, crew do local m = T[n]; if m and not m.old and (not v or tonumber(m.castle) and tonumber(m.castle) > tonumber(v)) then v = m.castle end end return v end
local function updateLine()
  if upNote then return upNote end
  if not newest or stamp() - upAt > 43200 then return nil end
  local n, all = 0, 0; for i = 1, crew do if T[i] then all = all + 1; if not T[i].old and T[i].castle == newest.crew then n = n + 1 end end end
  if all > 0 and n == all then return "Everything is up to date (" .. newest.crew .. ")" end
  return n .. " of " .. all .. " have the new program " .. newest.crew .. (wired and ". The others get it at home, one look a minute." or ". I need the wired modem to tell the others.")
end

---------------------------------------------------------------- STOP, HOME, GO and how many at once: said again every three seconds, so whoever gets loaded later hears it too
local ORDER = { act = nil, max = nil, on = {} }             -- act: nil as long as nobody has touched a button
do local o = readTable("board.order"); if o then ORDER.act, ORDER.max = o.act, tonumber(o.max); for _, n in pairs(type(o.on) == "table" and o.on or {}) do ORDER.on[n] = true end end end
local function onList()                                     -- who works: whoever was working already, then the lowest numbers
  if not ORDER.max or ORDER.max >= crew then ORDER.on = {}; return nil end
  local L, was = {}, ORDER.on
  for pass = 1, 2 do for n = 1, crew do local m = T[n]; if #L < ORDER.max and m and os.clock() - m.t < 600 and (was[n] == true) == (pass == 1) then L[#L + 1] = n end end end
  ORDER.on = {}; for _, n in ipairs(L) do ORDER.on[n] = true end return L
end
local kept
local function order()
  if not ORDER.act then return end
  local L = onList(); local text = textutils.serialise({ act = ORDER.act, max = ORDER.max, on = L }); if text ~= kept then writeFile("board.order", text); kept = text end
  for _, w in pairs({ wired, air }) do w.transmit(ORDERS, CH, { castle = V, order = { act = ORDER.act, on = L } }) end
end
local function give(act, max, text)
  ORDER.act, ORDER.max = act or ORDER.act or "go", max or ORDER.max; order(); local l = LOG[#LOG]; if max and l and l.n == "ALL" and l.text:match("at once$") and stamp() - l.t < 60 then LOG[#LOG] = nil end log("ALL", text)
end
-- the server's speed: this computer's clock counts its ticks, the other one real time
local TICKS = {}
local function tps()
  local c, s = os.clock(), stamp(); local q = TICKS[#TICKS]
  if q and (s - q[2] > 60 or c < q[1]) then TICKS = {}; q = nil end      -- not loaded for a while
  if not q or s - q[2] >= 5 then TICKS[#TICKS + 1] = { c, s }; if #TICKS > 7 then table.remove(TICKS, 1) end end
  local a = TICKS[1]; if s - a[2] < 10 then return nil end return math.min(20, (c - a[1]) / (s - a[2]) * 20)
end
local REP = { at = -240, soon = nil, busy = nil, sha = nil, note = nil, sent = nil, ask = nil }
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local function base64(t)
  local o = {}
  for i = 1, #t, 3 do
    local a, b, c = t:byte(i, i + 2); local v = a * 65536 + (b or 0) * 256 + (c or 0)
    local function d(q) local n = math.floor(v / q) % 64 + 1; return B64:sub(n, n) end
    o[#o + 1] = d(262144) .. d(4096) .. (b and d(64) or "=") .. (c and d(1) or "=")
  end
  return table.concat(o)
end
local CRASHES, SPEEDS = {}, {}
local function reportText()
  local o, now, p = {}, stamp(), progress(); local function put(...) o[#o + 1] = table.concat({ ... }, "\t") end
  put("castle report", ("%.0f"):format(now), "dashboard " .. V, "newest " .. (newest and tostring(newest.crew) or "?"), running() and "running" or "not started", "crew " .. crew)
  local sp = tps(); put("tps", sp and ("%.1f"):format(sp) or "?", "before", table.concat(SPEEDS, " ")); put("order", tostring(ORDER.act), "at once " .. tostring(ORDER.max or crew))
  put("jobs", tostring(p.done), "of", tostring(p.n), "out", tostring(p.out), "left alone", tostring(p.left)); put("speed", (function() local q = {}; for _, s in ipairs(samples) do q[#q + 1] = ("%.0f:%.0f"):format(s[1], s[2]) end return table.concat(q, " ") end)())
  put("n", "seen", "version", "job", "done", "of", "x", "y", "z", "fuel", "flags", "message")
  for n = 1, crew do local m = T[n]
    if not m then put(n, "never") else put(n, ("%.0f"):format(os.clock() - m.t), tostring(m.castle), tostring(m.job), tostring(m.done), tostring(m.of), m.x, m.y, m.z, tostring(m.fuel), (m.bad and "BAD " or "") .. (m.old and "old " or "") .. (m.idle and "idle" or ""), (tostring(m.msg):gsub("%s+", " "))) end end
  put("crashes"); for _, c in ipairs(CRASHES) do put(("%.0f"):format(c.t), c.n, c.x, c.y, c.z, c.text) end
  put("log"); for _, l in ipairs(LOG) do put(("%.0f"):format(l.t), tostring(l.n), l.text) end
  put("claims"); for id, c in pairs(HUB.state().claims) do put(id, "by " .. tostring(c.by), c.go and "started" or "") end
  put("left alone"); for id, l in pairs(HUB.state().left) do put(id, l.n, "by " .. tostring(l.by), tostring(l[1]), tostring(l[2]), tostring(l[3])) end
  return table.concat(o, "\n")
end
function CRASHED(m) CRASHES[#CRASHES + 1] = { t = stamp(), n = m.n, x = m.x, y = m.y, z = m.z, text = (tostring(m.crash):sub(1, 900):gsub("[\t ]*\n[\t ]*", " | ")) }; if #CRASHES > 20 then table.remove(CRASHES, 1) end; REP.soon = os.clock() + 15 end
local function key()
  if not http or not fs.exists("claude.key") then return nil end
  local h = fs.open("claude.key", "r"); local where, k = (h.readAll() or ""):match("(https://api%.github%.com/%S+/contents/)%s+([%w_]+)"); h.close(); if k and not k:find("PASTE") then return where .. "castle.txt", k end
end
local function sendReport()                                -- doesn't wait for GitHub: the answer comes as an event, see the bottom
  local url, k = key(); if not url then REP.note = "No reports: drag claude.key onto this computer"; return end
  local head = { Authorization = "Bearer " .. k, Accept = "application/vnd.github+json", ["Content-Type"] = "application/json" }
  REP.at, REP.soon, REP.busy = os.clock(), nil, os.clock()
  local ok, sent, why
  if REP.sha == nil then REP.ask = "sha"; ok, sent, why = pcall(http.request, { url = url, headers = head })      -- to replace a file GitHub wants to know which one
  else REP.ask = "put"; ok, sent, why = pcall(http.request, { url = url, method = "PUT", headers = head, body = '{"message":"castle report","content":"' .. base64(reportText()) .. '"' .. (REP.sha ~= "" and ',"sha":"' .. REP.sha .. '"' or "") .. "}" }) end
  if not ok or not sent then REP.busy = nil; REP.note = "Report not sent: " .. tostring(ok and why or sent) end
end
local function answered(good, why, r)
  local ask, code, text = REP.ask, r and r.getResponseCode(), r and r.readAll() or ""; if r then r.close() end; REP.busy = nil
  if ask == "sha" then
    if good then REP.sha = text:match('"sha"%s*:%s*"(%x+)"') elseif code == 404 then REP.sha = "" end      -- no such file yet
    if REP.sha then sendReport() else REP.note = "Report not sent: " .. tostring(code or why) end
  elseif good then REP.sha, REP.sent, REP.note = text:match('"sha"%s*:%s*"(%x+)"'), stamp(), nil
  else REP.sha = nil; if code == 409 or code == 422 then REP.at = os.clock() - 240 end; REP.note = "Report not sent: " .. (code == 401 and "wrong or expired key" or code == 403 and "the key can't write" or code == 404 and "the key can't see the repo" or tostring(code or why)) end
end
local function reports()
  if REP.busy and os.clock() - REP.busy > 90 then REP.busy = nil; REP.sha = nil end
  if REP.busy then return end
  if os.clock() - REP.at > 300 or REP.soon and os.clock() > REP.soon and os.clock() - REP.at > 60 then REP.at = os.clock(); local ok, e = pcall(sendReport); if not ok then REP.busy = nil; REP.note = "Report not sent: " .. tostring(e) end end
end
---------------------------------------------------------------- the dashboard: a row per turtle, a log, the title bar with the buttons at the bottom
local touch, picture = {}, 1                            -- what can be tapped: { x1, x2, y1, y2, what }
local function comma(n) local s = tostring(math.floor(n + 0.5)); while true do local k; s, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2"); if k == 0 then return s end end end
local function pad(t, w) t = tostring(t); if #t >= w then return t:sub(1, math.max(0, w - 1)) .. " " end return t .. (" "):rep(w - #t) end
local function ago(s) return s < 100 and math.max(0, math.floor(s)) .. "s" or s < 6000 and math.floor(s / 60) .. "m" or s < 3e6 and math.floor(s / 3600) .. "h" or "-" end
local function solid(x, y, w, f, c)
  local n = math.floor(w * math.max(0, math.min(1, f)) + 0.5); if f > 0 and n == 0 then n = 1 end if f < 1 and n == w then n = w - 1 end
  at(x, y, (" "):rep(n), nil, c); at(x + n, y, (" "):rep(w - n), nil, C.grey)
end
local function newer(a, b)                                  -- is version a newer than b?
  local p, q = {}, {}; for d in tostring(a):gmatch("%d+") do p[#p + 1] = tonumber(d) end for d in tostring(b):gmatch("%d+") do q[#q + 1] = tonumber(d) end
  for i = 1, math.max(#p, #q) do if (p[i] or 0) ~= (q[i] or 0) then return (p[i] or 0) > (q[i] or 0) end end return false
end
local INKS = { ok = C.lime, home = C.lightBlue, wait = C.orange, turn = C.yellow, bad = C.red, quiet = C.red, held = C.yellow, old = C.orange, none = C.lightGrey }
local function saying(m, k, small)
  if k == "none" then return "Not heard" elseif k == "quiet" then return small and "Silent" or "Silent: are its chunks loaded?" elseif k == "old" then return small and "Old program" or "Old program: tap UPDATE" elseif k == "home" then return running() and "Done" or "Ready" end
  if small and k == "bad" then return "Needs you" elseif small and k == "wait" then return "Short of items" elseif k == "turn" then return small and "Waiting" or tostring(m.msg) end
  local t = tostring(m.msg or ""):gsub(": I have.*$", ""); return t ~= "" and t or "Working"
end
local function drawLog(x, y, w, h)
  if h < 2 then return end
  at(x, y, " LOG ", C.white, C.grey); at(x + 5, y, (" "):rep(w - 5), nil, C.black); local rows = {}
  for i = #LOG, 1, -1 do
    local e = LOG[i]; local L = wrap(e.text, w - 9)
    for j = #L, 1, -1 do table.insert(rows, 1, { j == 1 and e or nil, L[j], e.warn }) end
    if #rows >= h - 1 then break end
  end
  while #rows > h - 1 do table.remove(rows, 1) end
  for i, r in ipairs(rows) do
    if r[1] then at(x, y + i, pad(ago(stamp() - r[1].t), 5), C.lightGrey); at(x + 5, y + i, pad(type(r[1].n) == "number" and "T" .. r[1].n or r[1].n or "ME", 4), C.lightBlue) end
    at(x + 9, y + i, r[2], r[3] and C.orange or C.white)
  end
  if #rows == 0 then at(x, y + 1, "Nothing yet", C.lightGrey) end
end
local function hoursLeft(p)                                 -- at the speed of the last half hour, but never shorter than the longest row of jobs that wait for each other
  local s = samples[#samples]; if not s then return nil end
  local first; for i = #samples, 1, -1 do if s[1] - samples[i][1] <= 1900 then first = samples[i] end end
  local v = first and s[1] - first[1] >= 600 and (s[2] - first[2]) / (s[1] - first[1]) or nil; if not v or v <= 0 then local n = 0; for i = 1, crew do local k = how(T[i]); if k == "ok" or k == "turn" then n = n + 1 end end v = math.max(1, n) * 0.55 end
  return math.max((p.all - p.secs) / v, p.chain * 1.15) / 3600
end
local function draw()
  buf.setVisible(false); buf.setBackgroundColour(C.black); buf.clear(); touch = {}
  local p, clock, live = progress(), os.clock(), running(); local done = live and p.n and p.done == p.n
  local N = { ok = 0, home = 0, wait = 0, turn = 0, bad = 0, quiet = 0, held = 0, old = 0, none = 0 }; local known = 0; for n = 1, crew do local k = how(T[n]); N[k] = N[k] + 1; if T[n] then known = known + 1 end end
  local s = samples[#samples]; if live and p.secs and (not s or stamp() - s[1] >= 60) then samples[#samples + 1] = { stamp(), p.secs }; if #samples > 60 then table.remove(samples, 1) end end
  -- on top: how far it is, and the numbers
  local f = live and p.all and p.all > 0 and p.secs / p.all or 0; local pct = (done and 100 or math.min(99, math.floor(f * 100))) .. "%"; local head = live and " Rebuilding the castle " or " The new castle "
  at(1, 1, head, C.lightGrey); local bw = W - #head - #pct - 2; if bw > 9 then solid(#head + 1, 1, bw, done and 1 or f, C.lime) end at(W - #pct, 1, pct, C.white)
  local x = 2
  local function stat(label, value, c) if x + #label + #value + 1 > W then return end at(x, 2, label, C.lightGrey); at(x + #label + 1, 2, value, c or C.white); x = x + #label + #value + 4 end
  if p.n then stat("Jobs", comma(p.done) .. " of " .. comma(p.n)); if live then stat("Blocks", comma(p.blocks) .. " of " .. comma(p.of)) else stat("Blocks", comma(p.of)) end end
  if live then local h = not done and hoursLeft(p); stat("Time left", done and "none" or h and "~" .. hm(h) or "-") end
  stat("Working", tostring(N.ok), C.lime)
  if N.held > 0 then stat("Resting", tostring(N.held), C.yellow) end if N.turn > 0 then stat("Waiting", tostring(N.turn), C.yellow) end if N.home > 0 then stat(live and "Done" or "Ready", tostring(N.home), C.lightBlue) end if N.wait > 0 then stat("Short", tostring(N.wait), C.orange) end
  local speed = tps(); if speed then stat("TPS", ("%.1f"):format(speed), speed < 15 and C.red or speed < 18.5 and C.orange or C.lime) end
  if N.old > 0 then stat("Old program", tostring(N.old), C.orange) end if N.bad > 0 then stat("Stuck", tostring(N.bad), C.red) end if N.quiet > 0 then stat("Silent", tostring(N.quiet), C.red) end if N.none > 0 then stat("Not heard", tostring(N.none)) end
  if p.left and p.left > 0 then stat("Left alone", tostring(p.left), C.orange) end

  -- right: the picture with the log under it
  local pw = W >= 110 and 40 or 0; local tw = pw > 0 and W - pw - 3 or W - 1; local cols = crew > H - 6 and tw >= 74 and 2 or 1; local rows = math.min(math.ceil(crew / cols), H - 6)
  if pw > 0 then
    local px, room = W - pw, H - 4; local ph = math.min(27, room)
    if picture == 1 and ph == 27 then fromAbove(px, 3) elseif picture == 3 then leftList(px, 5, pw, ph - 2) else fromWest(px, 3, pw, ph) end
    at(px, 3, picture == 1 and " FROM ABOVE, SOUTH ON TOP " or picture == 3 and " LEFT ALONE " or " FROM THE WEST ", C.black, C.lightGrey); touch[#touch + 1] = { px, W, 3, 2 + ph, "picture" }
    drawLog(px, 4 + ph, pw, H - 5 - ph)
  end

  -- the turtles
  local cw = math.floor((tw - (cols - 1) * 2) / cols); local small = cw < 66; local bl = small and 5 or 12
  local sw = cw - 3 - bl - 1 - (small and 4 or 7) - (small and 0 or 8) - 5 - 4; local want = wanted()
  for c = 1, cols do local cx = 1 + (c - 1) * (cw + 2)
    at(cx, 3, pad("  #", 4) .. pad("STATUS", sw - 1) .. pad(small and "DONE" or "THIS JOB", bl + 1) .. pad(small and "Y" or "HEIGHT", small and 4 or 7) .. (small and "" or pad("FUEL", 8)) .. pad("SEEN", 5) .. "VER", C.lightGrey) end
  for n = 1, math.min(crew, rows * cols) do
    local m = T[n]; local k = how(m); local cx, cy = 1 + math.floor((n - 1) / rows) * (cw + 2), 4 + (n - 1) % rows
    at(cx, cy, ("%3d "):format(n), C.white); at(cx + 4, cy, pad(saying(m, k, small), sw - 1), INKS[k]); local bx = cx + 3 + sw
    local share = m and not m.old and not m.idle and math.max(0, math.min(1, (tonumber(m.done) or 0) / math.max(1, tonumber(m.of) or 1))) or 0
    bar(bx, cy, bl, share, C.lime, C.grey); bx = bx + bl + 1
    if m then
      at(bx, cy, pad(math.floor(m.y), small and 4 or 7), C.white); bx = bx + (small and 4 or 7)
      if not small then local fu = tonumber(m.fuel); at(bx, cy, pad(fu and comma(fu) or "-", 8), fu and fu < 500 and C.red or C.white); bx = bx + 8 end
      at(bx, cy, pad(ago(clock - m.t), 5), k == "quiet" and C.red or C.lightGrey); at(bx + 5, cy, tostring(m.castle):sub(1, 4), not m.old and m.castle == want and C.lime or C.red)
    end
  end

  -- under them: what the ME is short of and who needs you, all of it on one line each
  local y = 4 + rows; local groups, L0 = {}, {}
  local function add(key, rank, c, n) local g = groups[key]; if not g then g = { key = key, rank = rank, c = c, who = {} }; groups[key] = g; L0[#L0 + 1] = g end g.who[#g.who + 1] = n end
  for n = 1, crew do local m = T[n]; local k, t = how(m), m and worldly(m.msg or "") or ""
    if k == "bad" then add("Needs you: " .. t, 1, C.red, n) elseif k == "wait" then add("The ME is out of " .. (t:match("^Waiting for ([^:]+)") or "something"), 2, C.orange, n)
    elseif k == "quiet" then add("Silent, are their chunks loaded?", 3, C.red, n) end end
  table.sort(L0, function(a, b) if a.rank ~= b.rank then return a.rank < b.rank end if #a.who ~= #b.who then return #a.who > #b.who end return a.key < b.key end)
  local L = {}
  if planNote then L[1] = { planNote, C.orange }
  elseif known == 0 then L[1] = { (air or wired) and "Nobody heard yet. Tap UPDATE to give the turtles the new program." or "I need a modem.", C.orange }
  elseif not live and N.old > 0 then L[1] = { "Some still have the old program. Tap UPDATE, then START.", C.yellow }
  elseif not live then L[1] = { "Everything is ready. Is the whole 5x5 loaded? Then tap START twice.", C.yellow }
  elseif done then L[1] = { "The castle is done! " .. (p.left > 0 and "Tap the picture for the " .. p.left .. " things the turtles left alone." or ""), C.lightBlue } end
  for _, g in ipairs(L0) do L[#L + 1] = { g.key .. " (" .. (#g.who > 1 and "turtles " or "turtle ") .. list(g.who) .. ")", g.c } end
  if REP.note then L[#L + 1] = { REP.note, C.lightGrey } elseif REP.sent then L[#L + 1] = { "Report sent " .. ago(stamp() - REP.sent) .. " ago", C.lightGrey } end
  if updateLine() then table.insert(L, math.min(#L + 1, 2), { updateLine(), C.lightBlue }) end
  local last = H - 1
  for _, l in ipairs(L) do for i, t in ipairs(wrap(l[1], tw - 2)) do if i > 2 or y > last then break end at(2, y, t, l[2]); y = y + 1 end end
  if pw == 0 then drawLog(2, y + 1, tw - 2, last - y) end

  -- the title bar, on the bottom row: nearest to you
  at(1, H, (" "):rep(W), nil, C.grey); local name = " CASTLE " .. V .. " "; at(1, H, name, C.white, C.cyan)
  local state, sc = "WORKING", C.lime
  if known == 0 then state, sc = "NOBODY HEARD", C.orange elseif not live then state, sc = "WAITING FOR YOU", C.yellow elseif done then state, sc = "FINISHED", C.lightBlue
  elseif N.bad > 0 then state, sc = N.bad .. (N.bad > 1 and " NEED YOU" or " NEEDS YOU"), C.red elseif N.ok == 0 and N.wait > 0 then state, sc = "OUT OF BLOCKS", C.orange elseif N.ok == 0 and N.quiet > 0 then state, sc = "SILENT", C.red end
  if known > 0 and ORDER.act == "stop" then state, sc = "STOPPED", C.red elseif known > 0 and ORDER.act == "home" then state, sc = "SENT HOME", C.orange end
  at(#name + 2, H, state, sc, C.grey); local r = W + 1
  local function button(t, bg, what) r = r - #t; if r > #name + #state + 2 then at(r, H, t, C.black, bg); touch[#touch + 1] = { r, r + #t - 1, H, H, what } end r = r - 1 end
  button(" UPDATE ", C.lightBlue, "update")
  if known > 0 then
    local act = ORDER.act or "go"
    if act ~= "go" then button(" GO ", C.lime, "go") end if act ~= "home" then button(" HOME ", C.orange, "home") end if act ~= "stop" then button(" STOP ", C.red, "stop") end
    r = r - 1; button(" + ", C.lightGrey, "more"); r = r + 1; button(" " .. math.min(crew, ORDER.max or crew) .. " at once ", C.white, "none"); r = r + 1; button(" - ", C.lightGrey, "less")
  end
  if not live and HUB.ready() and known > 0 then if clock < confirm then button(" 5x5 LOADED? TAP AGAIN ", C.red, "start") else button(" START ", C.lime, "start") end end
  buf.setVisible(true)
end

---------------------------------------------------------------- go
local A = { ... }
if A[1] == "at" and tonumber(A[2]) and tonumber(A[3]) then writeFile("board.at", textutils.serialise({ x = math.floor(tonumber(A[2])) - MYX, z = math.floor(tonumber(A[3])) - MYZ })); OFF = readTable("board.at"); print("Good. From now on places are shown like F3 does.") end
screen(); getPlan(false)
if fs.exists("status.go") then fs.delete("status.go"); update() end
if not fs.exists("startup.lua") then writeFile("startup.lua", 'shell.run("castlestatus")') end
if mon then term.clear(); term.setCursorPos(1, 1); print("castlestatus " .. V .. ": it's on the monitor.") end
local timer, pulse, beat, slow, tried = os.startTimer(0), os.startTimer(0.5), 0, stamp(), os.clock()
while true do
  local e, a, b, c, d = os.pullEvent()
  if e == "timer" and a == timer then
    fitStep(); draw(); reports()
    if stamp() - slow > 300 then slow = stamp(); local s = tps(); SPEEDS[#SPEEDS + 1] = s and ("%.1f"):format(s) or "?"; if #SPEEDS > 24 then table.remove(SPEEDS, 1) end end
    if os.clock() - savedAt > 30 and next(T) then remember() end
    if not HUB.ready() and os.clock() - tried > 30 then tried = os.clock(); getPlan(false); pulse = os.startTimer(0.5) end
    timer = os.startTimer(2)
  elseif e == "modem_message" then if type(d) == "table" and d.ask then if good(d) and d.jobs and T[d.n] and not T[d.n].old then T[d.n].t = os.clock() end reply(d) else hear(d) end
  elseif e == "timer" and a == pulse then
    beat = beat + 1; if newest and wired and stamp() - upAt < 43200 then wired.transmit(CH, CH, { castle = V, update = newest }) end
    if beat % 6 == 0 then order() end pulse = os.startTimer(0.5)
  elseif (e == "http_success" or e == "http_failure") and REP.busy and tostring(a):find("^https://api%.github%.com/") then local ok, err = pcall(answered, e == "http_success", e == "http_failure" and b or nil, e == "http_success" and b or e == "http_failure" and c or nil); if not ok then REP.busy = nil; REP.note = "Report not sent: " .. tostring(err) end
  elseif e == "monitor_touch" and mon and a ~= peripheral.getName(mon) then      -- a monitor on several modems sends every tap once for each of them: only the first one counts
  elseif e == "monitor_touch" or e == "mouse_click" then
    for _, q in ipairs(touch) do if b >= q[1] and b <= q[2] and c >= q[3] and c <= q[4] then local w = q[5]
      if w == "picture" then picture = picture % 3 + 1
      elseif w == "update" then upNote = "Looking on GitHub..."; draw(); upNote = nil; update(); timer, pulse = os.startTimer(2), os.startTimer(0.5)      -- waiting for GitHub swallows every other event, the timers too: start them again
      elseif w == "stop" then give("stop", nil, "STOP: everybody stays where they are") elseif w == "home" then give("home", nil, "HOME: everybody comes home and rests") elseif w == "go" then give("go", nil, "GO: on with the work")
      elseif w == "more" or w == "less" then local n = math.min(crew, ORDER.max or crew); n = w == "more" and math.min(crew, (math.floor(n / 4) + 1) * 4) or math.max(4, (math.ceil(n / 4) - 1) * 4); give(nil, n, n .. " turtles at once")
      elseif w == "start" then if os.clock() < confirm then confirm = 0; begin(); if ORDER.act then ORDER.act = "go"; order() end else confirm = os.clock() + 10 end end
      draw(); break end end
  elseif e == "peripheral" or e == "peripheral_detach" or e == "monitor_resize" or e == "term_resize" then screen() end
end
