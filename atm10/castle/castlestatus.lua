-- castlestatus: the status page of the castle crew, on an advanced monitor (6 wide and 3 high looks best).
-- The computer stands on the last modem of the crew's row (switched on, red). With an ender modem on it as well it sees the turtles
-- everywhere; without one only when they're home. STOP: every turtle freezes where it is. HOME: they fly home and rest. GO: on with the work.
-- - and +: how many of them work at the same time, the others rest at home. With the file claude.key on it, the computer sends a report every five minutes.
-- The button starts the castle once all rooms are done, and the 5x5 under it once the castle stands.
local V, CH, ORDERS = "2.6", 4471, 4473
local WEB = "https://raw.githubusercontent.com/landonracer109/BigReactors-CC/atm10/atm10/castle/"
local JOBS = { "River", "Digging", "Drying", "Rooms", "Castle" }
local SAY = { "Filling the river so nothing floods", "Digging the base out to 3x3 chunks", "Looking for leaks and closing them", "Building the new rooms", "Building the castle" }
local HOURS = { 0.1, 2.5, 0.3, 1.6, 4 }                    -- how long each takes, more or less
local FLOORS = { 63, 54, 44, 34, 24, 4, -6, -16, -26, -36, -56 }   -- room r lies between FLOORS[r + 1] and FLOORS[r]
local TOP, GROUND, SOUTH = 306, 63, 13                     -- turtles 1 to 13 dig the south side, the others the east side
-- the 5x5 job: other names, other rooms, and strips that run west to east, the first one in the north
local DEEP, LANE, PASSES, SUM = false, {}, { 0, 0, 0, 0, 0, 0, 0 }, 0
local function deepMode()
  DEEP = true; JOBS = { "", "Digging", "Drying", "Building", "Finish" }; HOURS = { 0, 5.2, 1.8, 1.7, 1.9 }
  SAY = { "", "Digging out the 5x5 under the castle", "Looking for leaks and closing them", "Floors, ceilings and the tall room", "Quartz walls and gold, and the old rooms" }
  FLOORS = { 63, 54, 44, 34, 24, 4, -6, -56 }; local z = -16
  for i = 1, 48 do for _ = 1, tonumber(("111111111111111233323333233323333111111111111111"):sub(i, i)) do LANE[z] = i; z = z + 1 end end
  PASSES = { 5, 5, 5, 5, 8, 5, 20 }; for _, q in ipairs(PASSES) do SUM = SUM + q end
end
local LOG, newest, upAt, upNote = {}, nil, 0, nil           -- what happened, oldest first; the versions I offer since when
local function stamp() return os.epoch("utc") / 1000 end      -- goes on while this place isn't loaded, os.clock doesn't
local function log(n, text, warn) LOG[#LOG + 1] = { t = stamp(), n = n, text = text, warn = warn or nil }; if #LOG > 60 then table.remove(LOG, 1) end end
local T, crew, wired, air, samples, confirm, far = {}, 32, nil, nil, {}, 0, false
local C = colours
local INK = { [C.black] = 0x0A0E18, [C.white] = 0xF1EEE4, [C.yellow] = 0xF5B82E, [C.grey] = 0x434A5A, [C.orange] = 0xFFC766, [C.lightGrey] = 0x94A0B5, [C.lightBlue] = 0x5FB4F0, [C.lime] = 0x5BE37D,
  [C.red] = 0xF0525A, [C.green] = 0x35713F, [C.pink] = 0x1F4D33, [C.cyan] = 0x24649C, [C.blue] = 0x26324F, [C.purple] = 0x46557F, [C.brown] = 0x4E4036, [C.magenta] = 0x231F29 }
local mon, out, buf, W, H
local function screen()
  mon = peripheral.find("monitor", function(_, m) return m.isColour() end); out = mon or term.current()
  if mon then mon.setTextScale(0.5); for c, rgb in pairs(INK) do mon.setPaletteColour(c, rgb) end end
  W, H = out.getSize(); buf = window.create(out, 1, 1, W, H, false)
end

---------------------------------------------------------------- the parts: after the digging the rest of the 5x5 goes in three parts, so it fits into 14 loaded chunks
local PART = 0                                              -- 0 while they dig, then 1 to 3
local SECT = { hours = { { 0.9, 1.2, 1.1 }, { 0.9, 1.2, 1.3 }, { 0.6, 0.7, 0.6 } } }      -- drying, building, finishing of each part
function SECT.crew(p, n) if p == 0 then return true elseif p == 2 then return n <= 16 or n >= 33 and n <= 45 end return n <= (p == 1 and 32 or 48) end      -- the same as in deep.lua
function SECT.of(z) return z < 16 and 1 or z < 48 and 2 or 3 end
function SECT.owner(z)                                      -- who does row z (the same as in plan.js)
  if z < 16 then return z + 17 elseif z > 47 then return z - 47 end
  local k = z - 15 - (z > 22 and 1 or 0) - (z > 33 and 1 or 0) - (z > 46 and 1 or 0); return k <= 16 and k or k + 16
end
-- the loaders, north on top: A and B are the two players with 7 each, small letters: that one stays where it was
SECT.map = { { "abAAB", "aAbbB", "a.bb.", "a....", "....." }, { ".ba..", "..bb.", "aAbbB", "aAAAB", "....." }, { "BbaA.", "..bb.", "..bb.", "..a..", "AAAAB" } }

---------------------------------------------------------------- the pictures
local PIC, VIEWS = {}, {}
do
  if not fs.exists("view.txt") then
    print("Getting the pictures...")
    local r = http.get(WEB .. "view.txt"); if r then local h = fs.open("view.txt", "w"); h.write(r.readAll()); h.close(); r.close() end
  end
  if fs.exists("view.txt") then
    local h, now = fs.open("view.txt", "r"), nil
    for l in h.readLine do
      local v = l:match("^v (%d+)$")
      if v then now = { y = tonumber(v) }; VIEWS[#VIEWS + 1] = now elseif l == "land" or l == "house" or l == "side" then now = {}; PIC[l] = now else now[#now + 1] = l end
    end
    h.close()
  end
end
local MADE = { w = C.white, g = C.yellow, d = C.grey, l = C.orange, y = C.orange }
local LAND = { g = C.green, w = C.cyan, t = C.pink, r = C.grey, H = C.brown, h = C.lightGrey }

---------------------------------------------------------------- BOARD: who digs which room of the 5x5. Rooms nobody has started go to turtles that are done
local BOARD
do
  local PASS = { 5, 4, 4, 4, 7, 4, 7, 7, 6 }                 -- how much work a room is, more or less
  local B, P = { claims = {}, started = {} }, {}
  local function own(n) local p = P[n]; if not p then return 0 end if p.stage > 200 or p.idle or p.strip then return #PASS + 1 end return p.room end
  local function done(n, r)                                 -- room r of strip n is dug and its walls are closed
    local c = B.claims[n .. ":" .. r]; if c then return c.done end return own(n) > r
  end
  local function free(h, n, r)                              -- can h get there? Down its own shaft, then along the west edge of that room. Where that isn't dug yet it digs its way: the rock has to go anyway
    for q = 1, r do if not done(h, q) then return false end end return true
  end
  BOARD = {
    load = function(t) if type(t) == "table" and t.claims and t.started then B = t end end,
    heard = function(m)                                     -- every message of a turtle; true when something has to be saved
      if not m.deep or type(m.stage) ~= "number" then return end
      P[m.n] = { stage = m.stage, idle = m.idle, strip = m.strip, room = tonumber(m.room) or 0, board = m.board, v = tonumber(tostring(m.castle):match("^%d+%.%d+")) or 0 }
      if m.stage >= 300 and next(B.claims) then B = { claims = {}, started = {} }; return true end
      if m.strip then local c = B.claims[m.strip .. ":" .. tostring(m.room)]; if c and c.done and c.by == m.n then c.done = nil; return true end end      -- put back in time
    end,
    answer = function(m, crew)
      if m.ask == "start" then
        local c = B.claims[m.n .. ":" .. m.room]; if c then return { answer = "taken" }, false end
        B.started[m.n] = math.max(B.started[m.n] or 0, m.room); return { answer = "go" }, true
      elseif m.ask == "done" then
        local c = B.claims[m.strip .. ":" .. m.room]; if c then c.done = true end return { answer = "thanks" }, true
      elseif m.ask == "want" then
        for k, c in pairs(B.claims) do if c.by == m.n and not c.done then local a, r = k:match("(%d+):(%d+)"); return { answer = "help", strip = tonumber(a), room = tonumber(r) }, false end end
        if not P[m.n] or P[m.n].v < 1.7 then return { answer = "none" }, false end      -- 1.5 and 1.6 get stuck on Create's stone and hold up everybody behind them
        local best, much, room = nil, 0, nil
        for n = 1, crew do local p = P[n]
          if n ~= m.n and p and p.stage == 200 and p.board and not p.idle and not p.strip and B.started[n] then
            local now, left, r = math.max(B.started[n], p.room), 0, nil
            for q = now, #PASS do if not B.claims[n .. ":" .. q] then left = left + PASS[q]; if q > now then r = q end end end
            if r and left > much and free(m.n, n, r) then best, much, room = n, left, r end
          end end
        if not best then return { answer = "none" }, false end
        B.claims[best .. ":" .. room] = { by = m.n }; return { answer = "help", strip = best, room = room }, true
      elseif m.ask == "built" and type(m.who) == "table" then                       -- who isn't done building this part yet? Also when I haven't heard of it since I was switched on
        local miss = {}
        for _, n in ipairs(m.who) do local p = P[n]; if not p or p.v < 2 or p.stage < m.part * 1000 + 400 or p.stage == m.part * 1000 + 400 and not p.idle then miss[#miss + 1] = n end end
        return { answer = "built", miss = miss }, false
      elseif m.ask == "home" and type(m.who) == "table" then                        -- who isn't home and done with this part yet?
        local miss = {}
        for _, n in ipairs(m.who) do local p = P[n]; if not p or p.stage ~= m.part * 1000 + 500 or not p.idle then miss[#miss + 1] = n end end
        return { answer = "home", miss = miss }, false
      end
    end,
    state = function() return B end,
  }
end
---------------------------------------------------------------- /BOARD
---------------------------------------------------------------- what the turtles say
for _, s in ipairs({ "bottom", "top", "left", "right", "front", "back" }) do
  if peripheral.getType(s) == "modem" then
    local m = peripheral.wrap(s); m.open(CH)
    if m.isWireless() then air = m elseif m.getNameLocal and m.getNameLocal() then wired = m end
  end
end
local function home(m) return m.z == -16 and m.y == 64 end
local function plain(m) return (tostring(m.msg or ""):gsub(", height .*$", ""):gsub(", layer.*$", "")) end
local function happened(o, m)                               -- what's worth a line in the log
  if o.castle ~= m.castle then log(m.n, "updated to " .. tostring(m.castle)) end
  local a, b = plain(o), plain(m)
  if m.bad and (not o.bad or a:gsub("%d+", "") ~= b:gsub("%d+", "")) then log(m.n, b, true)
  elseif o.bad and not m.bad then log(m.n, "goes on again")
  elseif m.idle and not o.idle then log(m.n, m.stage >= 1000 and m.stage % 1000 == 500 and "is done with this part" or m.stage >= 500 and m.stage < 1000 and "is finished" or "is done, waits for the others")
  elseif a ~= b and b:match("^Going home") then log(m.n, b:sub(1, 1):lower() .. b:sub(2)) end
end
-- sharing: the turtles of the 5x5 ask me who digs which room. What I gave away is on disk before they hear it, so a restart changes nothing
local function keepBoard() local h = fs.open("castle.board.new", "w"); if h then h.write(textutils.serialise(BOARD.state())); h.close(); if fs.exists("castle.board") then fs.delete("castle.board") end fs.move("castle.board.new", "castle.board") end end
for _, f in ipairs({ "castle.board", "castle.board.new" }) do if fs.exists(f) then local h = fs.open(f, "r"); local ok, t = pcall(textutils.unserialise, h.readAll()); h.close(); if ok and type(t) == "table" and t.claims then BOARD.load(t); break end end end
local function reply(m)
  if type(m) ~= "table" or not m.castle or not m.deep or not m.ask or type(m.n) ~= "number" or m.n < 1 or m.n > 64 or m.n % 1 > 0 then return end
  if (m.ask == "start" or m.ask == "done") and type(m.room) ~= "number" or m.ask == "done" and type(m.strip) ~= "number" then return end
  local a, new = BOARD.answer(m, crew); if not a then return end
  if new then keepBoard() end
  if a.answer == "help" and new then log(m.n, "helps turtle " .. a.strip .. " with room " .. a.room) end
  a.castle, a.to, a.id = V, m.n, m.id; for _, w in pairs({ wired, air }) do w.transmit(CH + 1, CH, a) end
end
local CRASHED                                              -- see the reports, further down
local function hear(m, old)
  if type(m) ~= "table" or not m.castle or type(m.n) ~= "number" or type(m.stage) ~= "number" or m.n < 1 or m.n > 64 or m.n % 1 > 0 then return end
  for _, k in ipairs({ "x", "y", "z" }) do m[k] = tonumber(m[k]) or 0 end
  if m.deep and not DEEP then deepMode(); T = {}; samples = {} elseif DEEP and not m.deep then return end
  crew = math.max(1, math.min(64, tonumber(m.crew) or crew)); if not home(m) then m.far = true end
  if m.dug then m.idle = true end                           -- done digging, waits for the button
  m.t = os.clock(); if T[m.n] and T[m.n].far then m.far = true end
  if T[m.n] and not old then happened(T[m.n], m) end
  -- how far it was when, for the time left: once a minute, the last half hour
  local p, was = T[m.n], stamp(); if not old then m.hist = p and p.stage == m.stage and p.hist or {} elseif type(m.hist) ~= "table" then m.hist = {} end
  local h, d = m.hist, math.max(0, math.min(1, (tonumber(m.done) or 0) / math.max(1, tonumber(m.of) or 1)))
  if not old and (#h == 0 or was - h[#h][1] >= 60) then h[#h + 1] = { was, d }; if #h > 41 then table.remove(h, 1) end end
  if not old and m.crash and not (p and p.crash == m.crash) and CRASHED then CRASHED(m) end
  T[m.n] = m; if DEEP then PART = math.max(PART, math.min(3, math.floor(m.stage / 1000))) end
  if DEEP and not old and BOARD.heard(m) then keepBoard() end
end
-- what I heard last is kept on disk, so a restart doesn't make me forget the ones that are out
local savedAt = 0
local function remember()
  savedAt = os.clock(); local K = {}
  for n, m in pairs(T) do K[n] = { castle = m.castle, deep = m.deep, n = n, crew = m.crew, stage = m.stage, idle = m.idle, done = m.done, of = m.of, x = m.x, y = m.y, z = m.z, msg = m.msg, far = m.far, bad = m.bad, fuel = m.fuel, hist = m.hist and #m.hist > 1 and { m.hist[1], m.hist[#m.hist] } or nil, at = stamp() - (os.clock() - m.t) } end
  K.log, K.new, K.newAt = LOG, newest, upAt
  local ok, text = pcall(textutils.serialise, K); local h = ok and fs.open("castle.seen", "w"); if h then h.write(text); h.close() end
end
if fs.exists("castle.seen") then
  local h = fs.open("castle.seen", "r"); local K = textutils.unserialise(h.readAll()); h.close()
  if type(K) == "table" then for n, m in pairs(K) do if type(n) == "number" then hear(m, true) end end
    if type(K.log) == "table" then LOG = K.log end if type(K.new) == "table" then newest, upAt = K.new, tonumber(K.newAt) or 0 end end
  for _, m in pairs(T) do m.t = os.clock() - (m.at and stamp() - m.at or 1e9) end
end
local function job(m) return math.max(1, math.min(5, math.floor(m.stage % 1000 / 100))) end
local function part(m) if m.idle then return 1 end return math.max(0, math.min(1, (tonumber(m.done) or 0) / math.max(1, tonumber(m.of) or 1))) end
local function upTo(n, j)                                  -- how far turtle n is with job j
  local m = T[n]; if not m then return 0 end
  if PART > 0 then if j == 2 or not SECT.crew(PART, n) then return 1 elseif math.floor(m.stage / 1000) < PART then return 0 end end
  local k = job(m); return k > j and 1 or k < j and 0 or j == 3 and not m.idle and 0.5 or part(m)
end
local function sums()
  local F, known, all, of = {}, 0, 0, 0
  for n = 1, crew do if T[n] then known = known + 1 end end
  if DEEP then                                               -- F: the jobs of this part, among those who are in it
    for j = 1, 5 do local s, c = 0, 0; for n = 1, crew do if SECT.crew(PART, n) then s = s + upTo(n, j); c = c + 1 end end F[j] = s / c end
    all, of = F[2] * HOURS[2], HOURS[2]; for p, h in ipairs(SECT.hours) do for q = 1, 3 do of = of + h[q]; all = all + h[q] * (p < PART and 1 or p == PART and F[q + 2] or 0) end end
    return F, all / of, known
  end
  for j = 1, 5 do local s = 0; for n = 1, crew do s = s + upTo(n, j) end F[j] = s / crew; all = all + F[j] * HOURS[j]; of = of + HOURS[j] end
  return F, all / of, known
end
local function height()                                    -- how high the castle is by now
  local s, n = 0, 0
  for i = 1, crew do local m = T[i]; if m and job(m) == 5 then
    local h = m.idle and TOP or tonumber(tostring(m.msg):match("height (%-?%d+)")) or m.h or GROUND; m.h = h; s = s + h; n = n + 1 end end
  return n > 0 and s / n or GROUND
end
-- ok, home (done with its part), wait (the ME is short of something), turn (waits for another turtle), bad (somebody has to look), away (no ender modem, so nothing heard), quiet, none
local function how(m)
  if not m then return "none" end
  if m.bad then local w = tostring(m.msg):match("^Waiting for (.+)"); if not w then return "bad" end
    return (w:match("^turtle %d") or w:match("^somebody") or w:match("^the status computer")) and "turn" or "wait" end
  if m.idle then return "home" end
  if m.held and os.clock() - m.t < 120 then return "held" end
  if os.clock() - m.t > 120 then if os.clock() < 120 then return "away" end return m.far and "quiet" or "away" end
  return "ok"
end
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
local FONT = { ["0"] = "111101101101111", ["1"] = "010110010010111", ["2"] = "111001111100111", ["3"] = "111001111001111", ["4"] = "101101111001001", ["5"] = "111100111001111", ["6"] = "111100111101111",
  ["7"] = "111001001001001", ["8"] = "111101111101111", ["9"] = "111101111001111", ["%"] = "101001010100101" }
local function big(x, y, t, c)                             -- every dot of the font is 3 x 3 dots; 5 rows high
  dots(x, y, #t * 6, 5, function(px, py)
    local i = math.floor(px / 12) + 1; local col = math.floor((px % 12) / 3); local f = FONT[t:sub(i, i)]
    if col > 2 then return C.black end
    local k = math.floor(py / 3) * 3 + col + 1; return f:sub(k, k) == "1" and c or C.black
  end)
end
local function marks(tox, toy, fat, seen)                        -- the turtles as dots: the key of a dot -> its colour
  local M = {}
  for _, kind in ipairs({ "home", "held", "away", "ok", "quiet", "turn", "wait", "bad" }) do for n = 1, crew do local m = T[n]
    if m and how(m) == kind and (not seen or seen(m)) then local px, py = tox(m), toy(m)
      local s = fat and not home(m) and 1 or 0
      for a = 0, s do for b = 0, s do M[(py + b) * 1000 + px + a] = TILE[kind] end end end end end
  return function(px, py) return M[py * 1000 + px] end
end
local function star(px, py) return px + py > 0 and (px * 7919 + py * 104729 + px * py * 31) % 397 == 0 end
local function sky(px, py, pw)                             -- a moon and a few stars
  local a, b = px - (pw - 11), py - 12; local r = a * a + b * b
  if r < 42 then return (a + 3) ^ 2 + (b + 2) ^ 2 < 30 and C.black or C.white end
  return star(px, py) and C.lightGrey or C.black
end
-- the castle from the west: what stands in its colours, what is still to come as a shadow
local function castleScene(x0, y0, w, h, high)
  local side = PIC.side; if not side then return end
  local pw, ph, under = w * 2, h * 3, 8
  local k = math.max((#side + under / 2) / (ph - 3), 40 / pw)      -- rows of the picture per dot
  local left, ground = math.floor((pw - 40 / k) / 2), ph - math.floor(under / 2 / k)
  dots(x0, y0, w, h, function(px, py)
    if py >= ground then return py < ground + 1 and C.green or C.brown end
    local r, c = #side - math.floor((ground - 1 - py) * k), math.floor((px - left) * k) + 1
    local q = r >= 1 and c >= 1 and c <= 40 and side[r]:sub(c, c) or "."
    if q == "." then return sky(px, py, pw) end
    if TOP - (r - 1) * 2 <= high then return MADE[q] end
    return (q == "g" or q == "l") and C.purple or C.blue
  end, marks(function(m) return left + math.floor((m.z + 16) / 2 / k) end, function(m) return ground - 1 - math.floor((m.y - GROUND) / 2 / k) end, true))
end
-- a cut through the base, seen from the west: the old rooms, and the new ones as far as they are
local function digScene(x0, y0, w, h, F)
  local pw, ph = w * 2, h * 3
  local k = math.max(142 / ph, 84 / pw); local left = math.floor((pw - 48 / k) / 2) ; local top = 84      -- blocks per dot
  local dug, built = {}, {}
  for r = 1, 10 do
    local s, b = 0, 0; for n = 1, crew do s = s + math.max(0, math.min(1, upTo(n, 2) * 10 - (r - 1))); b = b + math.max(0, math.min(1, upTo(n, 4) * 10 - (10 - r))) end
    dug[r], built[r] = s / crew, b / crew
  end
  dots(x0, y0, w, h, function(px, py)
    local z, y = math.floor((px - left) * k), top - math.floor(py * k)
    if y > GROUND then
      local l = PIC.house and PIC.house[96 - y]
      if l and z >= 0 and z < 32 and l:sub(z + 1, z + 1) == "h" then return (y % 7 > 2 and z % 6 > 2) and C.orange or C.grey end
      return sky(px, py, pw)
    end
    if y == GROUND or y == GROUND - 1 then return C.green end
    if z < 0 or z > 47 or y < -56 then return y > 52 and C.brown or C.magenta end
    local r = 10; for i = 1, 10 do if y > FLOORS[i + 1] then r = i; break end end
    if y <= FLOORS[r] and y > FLOORS[r] - 2 or z == 0 or z == 47 or z == 31 or z == 32 then return z < 32 and C.grey or built[r] > 0.99 and C.grey or C.purple end
    if z < 32 then return y >= FLOORS[r] - 4 and z % 8 > 5 and C.orange or C.lightGrey end      -- there already: nobody touches it
    local f = (FLOORS[r] - 2 - y + 0.5) / (FLOORS[r] - 2 - FLOORS[r + 1])
    if built[r] > 0 and 1 - f <= built[r] then return y >= FLOORS[r] - 4 and z % 8 > 5 and C.orange or C.white end
    return f <= dug[r] and C.yellow or C.blue
  end, marks(function(m) return left + math.floor(m.z / k) end, function(m) return math.floor((top - m.y) / k) end, true,
    function(m) return m.y > GROUND or m.z > 31 end))      -- the ones on the east side are behind the old rooms: the map shows them
end
-- the land from above, one block to a dot. While they dig, the strip of every turtle fills up; later the castle as high as it is
local function map(x0, y0, now, F, high)
  local g = PIC.land; if not g then return end
  if now == 5 and high >= 66 then for _, v in ipairs(VIEWS) do if v.y <= high + 4 or v == VIEWS[1] then g = v end end end
  local lane = {}
  if now < 5 then for n = 1, crew do
    local south = n <= SOUTH; local i, of, len = south and n - 1 or n - 1 - SOUTH, south and SOUTH or crew - SOUTH, south and 32 or 48
    for v = math.floor(i * len / of), math.floor((i + 1) * len / of) - 1 do lane[(south and 100 or 0) + v] = n end
  end end
  dots(x0, y0, 40, 27, function(px, py)
    local x, z = px - 32, py - 17
    if now < 5 and x >= 0 and z >= 0 and x < 48 and z < 48 and (x > 31 or z > 31) then
      local u, n; if x > 31 then u, n = x - 32, lane[z] else u, n = z - 32, lane[100 + x] end
      if n then local a, b = upTo(n, 2) * 16, upTo(n, 4) * 16; return u < b and C.white or u < a and C.yellow or C.purple end
    end
    local q = g[py + 1]:sub(px + 1, px + 1)
    if g ~= PIC.land then
      if q ~= "." then return high > GROUND + 1 and MADE[q] or C.purple end
      q = PIC.land[py + 1]:sub(px + 1, px + 1); return q == "w" and C.cyan or C.green
    end
    return LAND[q] or C.green
  end, marks(function(m) return m.x + 32 end, function(m) return m.z + 17 end, true))
end
-- the 5x5: a cut seen from the west, every turtle's strip fills up; and the same from above
local function dugIn(n, r) local d = upTo(n, 2) * SUM; for i = 1, r - 1 do d = d - PASSES[i] end return math.max(0, math.min(1, d / PASSES[r])) end
local function rowAt(z, j)                                 -- how far row z is with job j
  if PART == 0 or j == 2 then return upTo(LANE[z], j) end
  local q = SECT.of(z); local n = SECT.owner(z); return q < PART and 1 or q > PART and 0 or q == 3 and (upTo(n, j) + upTo(n + 16, j) + upTo(n + 32, j)) / 3 or upTo(n, j)      -- part 3: three to a row
end
local function deepScene(x0, y0, w, h)
  local pw, ph = w * 2, h * 3; local k = math.max(142 / ph, 84 / pw); local left = math.floor((pw - 80 / k) / 2)
  dots(x0, y0, w, h, function(px, py)
    local z, y = math.floor((px - left) * k) - 16, 84 - math.floor(py * k)
    if y > GROUND then
      local side = PIC.side; local c = math.floor((z + 16) / 2) + 1; local q = side and side[#side - math.floor((y - 64) / 2)]; q = q and c >= 1 and q:sub(c, c) or "."
      return q ~= "." and q ~= "" and MADE[q] or C.black
    end
    if y >= GROUND - 1 then return C.green end
    if z < -16 or z > 63 or y < -56 then return y > 52 and C.brown or C.magenta end
    local r = 7; for i = 1, 7 do if y > FLOORS[i + 1] then r = i; break end end
    local n = LANE[z]; local built = rowAt(z, 4) * 7 >= 7.5 - r
    if y <= FLOORS[r] and y > FLOORS[r] - (r == 7 and 1 or 2) then return built and C.grey or C.purple end
    if rowAt(z, 5) * 7 >= 7.5 - r then return y >= FLOORS[r] - 4 and (z + 16) % 8 > 5 and C.orange or C.white end
    if built then return C.lightGrey end
    local d = dugIn(n, r); return d > 0 and (FLOORS[r] - 2 - y + 0.5) / (FLOORS[r] - 2 - FLOORS[r + 1]) <= d and C.yellow or C.blue
  end, marks(function(m) return left + math.floor((m.z + 16) / k) end, function(m) return math.floor((84 - m.y) / k) end, true))
end
local function deepMap(x0, y0, now)
  dots(x0, y0, 40, 27, function(px, py)
    local x, z = 47 - px, 63 - py; if not LANE[z] or x > 47 then return C.green end
    local n = LANE[z]; if x >= -1 and z >= 0 and z < 48 then return rowAt(z, 5) * 48 > math.max(0, x) and C.white or C.grey end
    local long = n < 16 or n > 33; local u = (x + 32) / (long and 80 or 31)
    if u < rowAt(z, 5) then return C.white elseif u < rowAt(z, 4) then return C.lightGrey elseif u < upTo(n, 2) then return C.yellow end
    return C.purple
  end, marks(function(m) return 47 - m.x end, function(m) return 63 - m.z end, true))
end
-- the 5x5 chunks with the loaders for part p, south on top like the map from above: whoever reads the screen looks south
local function loaders(x0, y0, p)
  local M = SECT.map[p]; at(x0, y0, " SOUTH (the way you face)     ", C.lightGrey)
  for r = 1, 5 do for c = 1, 5 do
    local q = M[6 - r]:sub(6 - c, 6 - c); local bg = q == "." and C.blue or q:upper() == "A" and (q == "A" and C.lime or C.green) or (q == "B" and C.yellow or C.orange)
    for i = 0, 2 do at(x0 + (c - 1) * 7, y0 + 1 + (r - 1) * 4 + i, i == 1 and (q == "." and "      " or q:match("%u") and " NEW  " or " stay ") or "      ", C.black, bg) end
  end end
  at(x0, y0 + 21, "  ", nil, C.lime); at(x0 + 3, y0 + 21, "you: 7", C.white); at(x0 + 13, y0 + 21, "  ", nil, C.yellow); at(x0 + 16, y0 + 21, "your friend: 7", C.white)
  at(x0, y0 + 22, "NEW: put a loader there. stay: leave it", C.lightGrey)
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
-- the update: first me, then for twelve hours I tell every turtle that comes home which version is the newest
local function version(f) local r = http.get(WEB .. f .. ".lua"); local t = r and r.readAll(); if r then r.close() end return t and t:match('\nlocal V[^=]*= "([%d.]+)"'), t end
local function update()
  local mine, text = version("castlestatus"); local c, d = version("castle"), version("deep")
  if not mine or not c or not d then upNote = "GitHub doesn't answer. Try again in a minute."; return end
  if mine ~= V and #text > 20000 then local h = fs.open("status.go", "w"); h.write("go"); h.close(); h = fs.open("castlestatus.lua", "w"); h.write(text); h.close(); remember(); os.reboot() end
  newest, upAt, upNote = { castle = c, deep = d }, stamp(), nil; remember()
end
if fs.exists("status.go") then fs.delete("status.go"); update() end
local function updateLine()
  if upNote then return upNote end
  if not newest or stamp() - upAt > 43200 then return nil end
  local want, n = DEEP and newest.deep or newest.castle, 0; for i = 1, crew do if T[i] and T[i].castle == want then n = n + 1 end end
  if n == crew then return "Everything is up to date (" .. want .. ")" end
  return n .. " of " .. crew .. " have " .. want .. (wired and ". The others get it when they come home." or ". I need the wired modem to tell the others.")
end
---------------------------------------------------------------- STOP, HOME, GO and how many at once: said again every three seconds, so whoever gets loaded later hears it too
local ORDER = { act = nil, max = nil, part = nil, on = {} }             -- act: nil as long as nobody has touched a button
if fs.exists("castle.order") then local h = fs.open("castle.order", "r"); local ok, o = pcall(textutils.unserialise, h.readAll()); h.close(); if ok and type(o) == "table" then ORDER.act, ORDER.max, ORDER.part, ORDER.dry = o.act, tonumber(o.max), tonumber(o.part), o.dry == true or nil; PART = math.max(PART, ORDER.part or 0); for _, n in ipairs(type(o.on) == "table" and o.on or {}) do ORDER.on[n] = true end end end
local function onList()                                     -- who works: whoever was working already, then the lowest numbers that still have something to do
  if not ORDER.max or ORDER.max >= crew then ORDER.on = {}; return nil end
  local L, was = {}, ORDER.on
  for pass = 1, 2 do for n = 1, crew do local m = T[n]
    if #L < ORDER.max and m and not m.idle and os.clock() - m.t < 600 and (was[n] == true) == (pass == 1) then L[#L + 1] = n end end end
  ORDER.on = {}; for _, n in ipairs(L) do ORDER.on[n] = true end return L
end
local kept
local function keepOrder()
  local L = {}; for n in pairs(ORDER.on) do L[#L + 1] = n end; table.sort(L); local now = tostring(ORDER.act) .. tostring(ORDER.max) .. tostring(ORDER.part) .. tostring(ORDER.dry) .. " " .. table.concat(L, " "); if now == kept then return end
  local h = fs.open("castle.order", "w"); if h then h.write(textutils.serialise({ act = ORDER.act, max = ORDER.max, part = ORDER.part, dry = ORDER.dry, on = L })); h.close(); kept = now end
end
local function order()
  if PART > 0 then ORDER.part = PART end
  if not ORDER.act and not ORDER.part then return end
  local L = onList(); keepOrder(); for _, w in pairs({ wired, air }) do w.transmit(ORDERS, CH, { castle = V, order = { act = ORDER.act, on = L, part = ORDER.part, dry = ORDER.dry } }) end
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
-- reports: all I know as one file in a private GitHub repo, replaced every five minutes. claude.key: the address https://api.github.com/repos/<you>/<repo>/contents/ and a key that may write there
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
  local o, now = {}, stamp(); local function put(...) o[#o + 1] = table.concat({ ... }, "\t") end
  put("castle report", ("%.0f"):format(now), "dashboard " .. V, "newest " .. (newest and tostring(newest.deep) or "?"), "job " .. (DEEP and "5x5" or "castle"), "crew " .. crew)
  local sp = tps(); put("tps", sp and ("%.1f"):format(sp) or "?", "before", table.concat(SPEEDS, " ")); local L = {}; for n in pairs(ORDER.on) do L[#L + 1] = n end; table.sort(L)
  put("order", tostring(ORDER.act), "at once " .. tostring(ORDER.max or crew), "part " .. PART, table.concat(L, " "))
  put("n", "seen", "version", "stage", "room", "strip", "done", "of", "x", "y", "z", "fuel", "flags", "message")
  for n = 1, crew do local m = T[n]
    if not m then put(n, "never") else
      put(n, ("%.0f"):format(os.clock() - m.t), tostring(m.castle), m.stage, tostring(m.room), tostring(m.strip), tostring(m.done), tostring(m.of), m.x, m.y, m.z, tostring(m.fuel),
        (m.bad and "BAD " or "") .. (m.idle and "idle " or "") .. (m.held and "held:" .. tostring(m.held) or ""), (tostring(m.msg):gsub("%s+", " "))) end end
  put("crashes"); for _, c in ipairs(CRASHES) do put(("%.0f"):format(c.t), c.n, c.x, c.y, c.z, c.text) end
  put("log"); for _, l in ipairs(LOG) do put(("%.0f"):format(l.t), tostring(l.n), l.text) end
  put("board"); for k, c in pairs(BOARD.state().claims) do put(k, "by " .. tostring(c.by), c.done and "done" or "") end
  return table.concat(o, "\n")
end
CRASHED = function(m) CRASHES[#CRASHES + 1] = { t = stamp(), n = m.n, x = m.x, y = m.y, z = m.z, text = (tostring(m.crash):sub(1, 900):gsub("[\t ]*\n[\t ]*", " | ")) }; if #CRASHES > 20 then table.remove(CRASHES, 1) end; REP.soon = os.clock() + 15 end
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
---------------------------------------------------------------- the dashboard, like the quarry's: a row per turtle, a log, the title bar with the buttons at the bottom
local touch, showMap = {}, false                            -- what can be tapped: { x1, x2, y1, y2, what }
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
local function wanted()                                     -- the version they should have: the one I offer, or the newest I've seen on one of them
  local v = newest and (DEEP and newest.deep or newest.castle) or nil
  for n = 1, crew do local m = T[n]; if m and (not v or newer(m.castle, v)) then v = m.castle end end return v
end
local INKS = { ok = C.lime, away = C.lime, home = C.lightBlue, wait = C.orange, turn = C.yellow, bad = C.red, quiet = C.red, held = C.yellow, none = C.lightGrey }
local function saying(m, k, small)
  if small and k == "turn" then return "Waiting" end
  if small and (k == "wait" or k == "bad" or k == "quiet" or k == "home") then return k == "wait" and "Short of items" or k == "bad" and "Needs you" or k == "quiet" and "Silent" or "Done" end
  if k == "none" then return "Not heard yet" elseif k == "quiet" then return "Silent: are its chunks loaded?" elseif k == "away" then return "Out working"
  elseif k == "home" then return job(m) == 5 and "Finished" or "Done, waiting for the others" end
  local t = tostring(m.msg or ""):gsub(", height .*$", ""):gsub(", layer.*$", ""); if k == "wait" then t = t:gsub(": I have.*$", "") end return t ~= "" and t or "Working"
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
-- how long still: this job is done when its slowest turtle is, each at the speed it had in the last half hour. Then the jobs after it
local function hoursLeft(now, F)
  local later, speeds, open = 0, {}, {}; local H = HOURS
  if DEEP then H = { 0, HOURS[2] }; for p, h in ipairs(SECT.hours) do if p == math.max(1, PART) then for q = 1, 3 do H[q + 2] = h[q] end elseif p > PART then later = later + h[1] + h[2] + h[3] end end end
  for j = now + 1, 5 do later = later + H[j] end
  if now == 3 then return later + (1 - F[3]) * H[3] end
  for n = 1, crew do local m = T[n]
    if not SECT.crew(PART, n) then elseif not m then open[#open + 1] = { 1 } elseif job(m) == now and not m.idle then
      local h = m.hist or {}; local a, b = h[1], h[#h]; local v = a and b[1] - a[1] >= 240 and b[2] > a[2] and (b[2] - a[2]) / (b[1] - a[1]) or nil
      open[#open + 1] = { 1 - part(m), v }; if v then speeds[#speeds + 1] = v end end end
  table.sort(speeds); local mid = speeds[math.floor(#speeds / 2) + 1] or 1 / (H[now] * 3600)
  local worst, all, list = 0, 0, {}
  for _, o in ipairs(open) do list[#list + 1] = o[1] / math.max(o[2] or mid, mid / 4); all = all + o[1] / (o[2] or mid) end
  if #list == 0 then return later end                      -- everybody is waiting for the next job
  table.sort(list, function(p, q) return p > q end); local top = math.max(1, math.floor(#list / 5)); for i = 1, top do worst = worst + list[i] / top end
  if DEEP and now == 2 then worst = math.min(worst, all / crew * 1.25 + 600) end      -- there the others help the slow ones
  return later + worst / 3600
end
local function draw()
  buf.setVisible(false); buf.setBackgroundColour(C.black); buf.clear(); touch = {}
  local F, all, known = sums(); local clock = os.clock()
  local N = { ok = 0, home = 0, wait = 0, turn = 0, bad = 0, away = 0, quiet = 0, held = 0, none = 0 }; for n = 1, crew do local k = how(T[n]); N[k] = N[k] + 1 end
  local now, ready, put, of = 5, 0, 0, 0
  for n = 1, crew do local m = T[n]; if m then now = math.min(now, job(m)); if job(m) == 4 and m.idle then ready = ready + 1 end end end
  if DEEP then now = 5; for n = 1, crew do local m = T[n]; if m and SECT.crew(PART, n) then now = math.min(now, math.floor(m.stage / 1000) < PART and 3 or math.max(2, job(m))) end end end
  if known == 0 then now = 1 end
  local over = DEEP and PART < 3 and known == crew             -- this part is done: now the loaders move
  if over then for n = 1, crew do local m = T[n]; if SECT.crew(PART, n) and not (m.idle and (PART == 0 and m.stage == 200 and (tonumber(tostring(m.castle):match("^%d+%.%d+")) or 0) >= 1.9 or m.stage == PART * 1000 + 500)) then over = false end end end
  local stale = {}; if over and PART > 0 then for n = 1, crew do if (tonumber(tostring(T[n].castle):match("^%d+%.%d+")) or 0) < 2.3 then stale[#stale + 1] = n end end end      -- 2.2 has other plans for parts 2 and 3, 2.3 can't leave its shaft through a ceiling: all of them or none
  for n = 1, crew do local m = T[n]; if m and job(m) == 5 then local o = tonumber(m.of) or 0; of = of + o; put = put + (m.idle and o or math.min(o, tonumber(m.done) or 0)) end end
  local s = samples[#samples]
  if known == crew and (not s or clock - s[1] > 60) then samples[#samples + 1] = { clock, all, put }; if #samples > 600 then table.remove(samples, 1) end end
  local done = all >= 0.9999; local yours, next5, high = not DEEP and ready == crew, not DEEP and done, height()
  local eta; if yours then samples = {}; eta = "-" elseif done then eta = "none" elseif known == 0 then eta = "-" else local ok, h = pcall(hoursLeft, now, F); eta = ok and "~" .. hm(h) or "-" end
  local rate; for i = #samples, 1, -1 do local q = samples[i]; if clock - q[1] >= 600 or i == 1 then if clock - q[1] >= 240 then rate = (put - q[3]) / (clock - q[1]) * 3600 end break end end

  -- on top: how far this job is, and the numbers
  local f = yours and 1 or F[now]; local pct = math.floor(f * 100) .. "%"
  local head = (" Crew %d   Job %d of 5   %s "):format(crew, now, JOBS[now]); if DEEP then head = PART == 0 and " Digging, then 3 parts " or (" Part %d of 3   %s "):format(PART, JOBS[now]) end at(1, 1, head, C.lightGrey); local bw = W - #head - #pct - 2
  if bw > 9 then solid(#head + 1, 1, bw, f, C.lime) end at(W - #pct, 1, pct, C.white)
  local x = 2
  local function stat(label, value, c) if x + #label + #value + 1 > W then return end at(x, 2, label, C.lightGrey); at(x + #label + 1, 2, value, c or C.white); x = x + #label + #value + 4 end
  if now == 5 and of > 0 and not DEEP then stat("Blocks", comma(put) .. " of " .. comma(of)); stat("Per hour", rate and rate > 0 and comma(rate) or "-") end
  stat("Time left", eta); stat("Working", tostring(N.ok + N.away), C.lime)
  if N.held > 0 then stat("Resting", tostring(N.held), C.yellow) end if N.turn > 0 then stat("Waiting", tostring(N.turn), C.yellow) end if N.home > 0 then stat("Done", tostring(N.home), C.lightBlue) end if N.wait > 0 then stat("Short", tostring(N.wait), C.orange) end
  local speed = tps(); if speed then stat("TPS", ("%.1f"):format(speed), speed < 15 and C.red or speed < 18.5 and C.orange or C.lime) end
  if N.bad > 0 then stat("Stuck", tostring(N.bad), C.red) end if N.quiet > 0 then stat("Silent", tostring(N.quiet), C.red) end if N.none > 0 then stat("Not heard", tostring(N.none)) end

  -- right: the picture (tap it: from above and back) with the log under it
  local pw = W >= 110 and 40 or 0; local tw = pw > 0 and W - pw - 3 or W - 1; local cols = crew > H - 6 and tw >= 74 and 2 or 1
  local rows = math.min(math.ceil(crew / cols), H - 6)
  if pw > 0 then
    local px, room = W - pw, H - 4; local ph = showMap and math.min(27, room) or cols == 2 and room or math.min(23, room)
    if over and ph >= 23 then loaders(px, 4, PART + 1)
    elseif showMap then if ph == 27 then if DEEP then deepMap(px, 3, now) else map(px, 3, now, F, high) end end
    elseif DEEP then deepScene(px, 3, pw, ph) elseif now == 5 or yours then castleScene(px, 3, pw, ph, now == 5 and high or 0) else digScene(px, 3, pw, ph, F) end
    at(px, 3, over and " LOADERS FOR PART " .. PART + 1 .. " " or showMap and (DEEP and " FROM ABOVE, SOUTH ON TOP " or " FROM ABOVE ") or " FROM THE WEST ", C.black, C.lightGrey); touch[#touch + 1] = { px, W, 3, 2 + ph, "picture" }
    if cols == 1 or showMap then drawLog(px, 4 + ph, pw, H - 5 - ph) end
  end

  -- the turtles
  local cw = math.floor((tw - (cols - 1) * 2) / cols); local small = cw < 66; local bl = small and 5 or 12
  local sw = cw - 3 - bl - 1 - (small and 4 or 7) - (small and 0 or 8) - 5 - 4; local want = wanted()
  for c = 1, cols do local cx = 1 + (c - 1) * (cw + 2)
    at(cx, 3, pad("  #", 4) .. pad("STATUS", sw - 1) .. pad(small and "DONE" or "PROGRESS", bl + 1) .. pad(small and "Y" or "HEIGHT", small and 4 or 7) .. (small and "" or pad("FUEL", 8)) .. pad("SEEN", 5) .. "VER", C.lightGrey) end
  for n = 1, math.min(crew, rows * cols) do
    local m = T[n]; local k = how(m); local cx, cy = 1 + math.floor((n - 1) / rows) * (cw + 2), 4 + (n - 1) % rows
    at(cx, cy, ("%3d "):format(n), C.white); at(cx + 4, cy, pad(saying(m, k, small), sw - 1), INKS[k]); local bx = cx + 3 + sw
    bar(bx, cy, bl, m and part(m) or 0, m and m.idle and C.lightBlue or C.lime, C.grey); bx = bx + bl + 1
    if m then
      at(bx, cy, pad(math.floor(m.y), small and 4 or 7), C.white); bx = bx + (small and 4 or 7)
      if not small then local fu = tonumber(m.fuel); at(bx, cy, pad(fu and comma(fu) or m.fuel and "-" or "?", 8), fu and fu < 500 and C.red or C.white); bx = bx + 8 end
      at(bx, cy, pad(ago(clock - m.t), 5), k == "quiet" and C.red or C.lightGrey); at(bx + 5, cy, tostring(m.castle):sub(1, 4), m.castle == want and C.lime or C.red)
    end
  end

  -- under them: what the ME is short of and who needs you, all of it on one line each
  local y = 4 + rows; local groups, order = {}, {}
  local function add(key, rank, c, n) local g = groups[key]; if not g then g = { key = key, rank = rank, c = c, who = {} }; groups[key] = g; order[#order + 1] = g end g.who[#g.who + 1] = n end
  for n = 1, crew do local m = T[n]; local k, t = how(m), m and tostring(m.msg or "") or ""
    if k == "bad" then add("Needs you: " .. t, 1, C.red, n) elseif k == "wait" then add("The ME is out of " .. (t:match("^Waiting for ([^:]+)") or "something"), 2, C.orange, n)
    elseif k == "turn" then local who = t:match("^Waiting for turtle ([%d ]+) to finish building")
      add(who and "Nothing is missing: these go on when turtle " .. who .. " is done building" or t, 4, C.yellow, n)
    elseif k == "quiet" then add("Silent, are their chunks loaded?", 3, C.red, n) end end
  table.sort(order, function(p, q) if p.rank ~= q.rank then return p.rank < q.rank end if #p.who ~= #q.who then return #p.who > #q.who end return p.key < q.key end)
  local L = {}
  if yours then L[1] = { "Empty the house on top first, chests too: it gets taken down. Then tap START THE CASTLE twice, or press Y on any turtle.", C.yellow }
  elseif over and #stale > 0 then L[1] = { "Part " .. PART .. " is done. First tap UPDATE: turtle " .. list(stale) .. " needs version 2.3. Leave the loaders till then.", C.orange }
  elseif over then L[1] = { (PART == 0 and "All dug!" or "Part " .. PART .. " is done.") .. " Put the loaders where the map shows, then tap START PART " .. PART + 1 .. " twice.", C.yellow }
  elseif next5 then L[1] = { "The castle stands! With the blocks for the 5x5 in the ME: tap DIG THE 5x5 twice, or press Y on any turtle.", C.yellow }
  elseif known == 0 then L[1] = { air and "Nobody heard yet. Turtles without an ender modem only report when they're home." or wired and "I only hear turtles that are home." or "I need a modem.", C.orange } end
  for _, g in ipairs(order) do L[#L + 1] = { g.key .. " (" .. (#g.who > 1 and "turtles " or "turtle ") .. list(g.who) .. ")", g.c } end
  if REP.note then L[#L + 1] = { REP.note, C.lightGrey } elseif REP.sent then L[#L + 1] = { "Report sent " .. ago(stamp() - REP.sent) .. " ago", C.lightGrey } end
  if updateLine() then table.insert(L, math.min(#L + 1, 2), { updateLine(), C.lightBlue }) end
  local last = H - 1
  for _, l in ipairs(L) do for i, t in ipairs(wrap(l[1], tw - 2)) do if i > 2 or y > last then break end at(2, y, t, l[2]); y = y + 1 end end
  if pw == 0 or cols == 2 and not showMap then drawLog(2, y + 1, tw - 2, last - y) end

  -- the title bar, on the bottom row: nearest to you
  at(1, H, (" "):rep(W), nil, C.grey); local name = (DEEP and " 5x5 " or " CASTLE ") .. tostring(want or V) .. " "; at(1, H, name, C.white, C.cyan)
  local state, sc = "WORKING", C.lime
  if known == 0 then state, sc = "NOBODY HEARD", C.orange elseif yours or next5 or over then state, sc = "WAITING FOR YOU", C.yellow elseif done then state, sc = "FINISHED", C.lightBlue
  elseif N.bad > 0 then state, sc = N.bad .. (N.bad > 1 and " NEED YOU" or " NEEDS YOU"), C.red elseif N.ok + N.away == 0 and N.wait > 0 then state, sc = "OUT OF BLOCKS", C.orange elseif N.ok + N.away == 0 and N.quiet > 0 then state, sc = "SILENT", C.red end
  if DEEP and known > 0 and ORDER.act == "stop" then state, sc = "STOPPED", C.red elseif DEEP and known > 0 and ORDER.act == "home" then state, sc = "SENT HOME", C.orange end
  at(#name + 2, H, state, sc, C.grey); local r = W + 1
  local function button(t, bg, what) r = r - #t; if r > #name + #state + 2 then at(r, H, t, C.black, bg); touch[#touch + 1] = { r, r + #t - 1, H, H, what } end r = r - 1 end
  button(" UPDATE ", C.lightBlue, "update")
  if DEEP and known > 0 then
    local act = ORDER.act or "go"
    if act ~= "go" then button(" GO ", C.lime, "go") end
    if act ~= "home" then button(" HOME ", C.orange, "home") end
    if act ~= "stop" then button(" STOP ", C.red, "stop") end
    r = r - 1; button(" + ", C.lightGrey, "more"); r = r + 1; button(" " .. math.min(crew, ORDER.max or crew) .. " at once ", C.white, "none"); r = r + 1; button(" - ", C.lightGrey, "less")
  end
  if over and #stale == 0 then if clock < confirm then button(" LOADERS MOVED? TAP AGAIN ", C.red, "part") else button(" START PART " .. PART + 1 .. " ", C.lime, "part") end; button(SKIPDRY and " [x] NO WATER, SKIP DRYING " or " [ ] NO WATER, SKIP DRYING ", SKIPDRY and C.yellow or C.lightGrey, "dry") end
  if yours or next5 then local go = next5 and "deep" or 5
    if not wired then button(" NO WIRED MODEM ", C.orange, "none") elseif clock < confirm then button(next5 and " SURE? TAP AGAIN " or " HOUSE EMPTY? TAP AGAIN ", C.red, go) else button(next5 and " DIG THE 5x5 " or " START THE CASTLE ", C.lime, go) end
  end
  buf.setVisible(true)
end

---------------------------------------------------------------- go
screen()
if shell and not fs.exists("startup.lua") then local h = fs.open("startup.lua", "w"); h.write('shell.run("castlestatus")'); h.close() end
if mon then term.clear(); term.setCursorPos(1, 1); print("castlestatus " .. V .. ": it's on the monitor.") end
local timer, pulse, beat, slow = os.startTimer(0), os.startTimer(0.5), 0, stamp()
while true do
  local e, a, b, c, d = os.pullEvent()
  if e == "timer" and a == timer then draw(); reports(); if stamp() - slow > 300 then slow = stamp(); local s = tps(); SPEEDS[#SPEEDS + 1] = s and ("%.1f"):format(s) or "?"; if #SPEEDS > 24 then table.remove(SPEEDS, 1) end end; if os.clock() - savedAt > 30 and next(T) then remember() end timer = os.startTimer(2)
  elseif e == "modem_message" then if type(d) == "table" and d.ask then reply(d) else hear(d) end
  elseif e == "timer" and a == pulse then
    if newest and wired and stamp() - upAt < 43200 then wired.transmit(CH, CH, { castle = V, update = newest }) end beat = beat + 1; if beat % 6 == 0 then order() end pulse = os.startTimer(0.5)
  elseif (e == "http_success" or e == "http_failure") and REP.busy and tostring(a):find("^https://api%.github%.com/") then local ok, err = pcall(answered, e == "http_success", e == "http_failure" and b or nil, e == "http_success" and b or e == "http_failure" and c or nil); if not ok then REP.busy = nil; REP.note = "Report not sent: " .. tostring(err) end
  elseif e == "monitor_touch" and mon and a ~= peripheral.getName(mon) then      -- a monitor on several modems sends every tap once for each of them: only the first one counts
  elseif e == "monitor_touch" or e == "mouse_click" then
    for _, q in ipairs(touch) do if b >= q[1] and b <= q[2] and c >= q[3] and c <= q[4] then
      if q[5] == "picture" then showMap = not showMap
      elseif q[5] == "update" then upNote = "Looking on GitHub..."; draw(); upNote = nil; update()
        timer, pulse = os.startTimer(2), os.startTimer(0.5)      -- waiting for GitHub swallows every other event, the timers too: start them again
      elseif q[5] == "stop" then give("stop", nil, "STOP: everybody stays where they are") elseif q[5] == "home" then give("home", nil, "HOME: everybody comes home and rests") elseif q[5] == "go" then give("go", nil, "GO: on with the work")
      elseif q[5] == "more" or q[5] == "less" then local n = math.min(crew, ORDER.max or crew); n = q[5] == "more" and math.min(crew, (math.floor(n / 4) + 1) * 4) or math.max(4, (math.ceil(n / 4) - 1) * 4); give(nil, n, n .. " turtles at once")
      elseif q[5] == "part" then if os.clock() < confirm then confirm = 0; PART = PART + 1; ORDER.part, ORDER.act, ORDER.dry = PART, "go", SKIPDRY or nil; SKIPDRY = nil; samples = {}; order(); log("ALL", "Part " .. PART .. " starts") else confirm = os.clock() + 10 end
      elseif q[5] == "dry" then SKIPDRY = not SKIPDRY or nil
      elseif q[5] ~= "none" then if os.clock() < confirm then confirm = 0; for _ = 1, 3 do wired.transmit(CH, CH, { castle = V, go = q[5] }) end else confirm = os.clock() + 10 end end
      draw(); break end end
  elseif e == "peripheral" or e == "peripheral_detach" or e == "monitor_resize" or e == "term_resize" then screen() end
end
