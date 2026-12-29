-- castlestatus: the status page of the castle crew, on an advanced monitor (6 wide and 3 high looks best).
-- The computer stands on the last modem of the crew's row (switched on, red). With an ender modem on it as well it sees the turtles
-- everywhere; without one only when they're home. The button starts the castle once all rooms are done, and the 5x5 under it once the castle stands.
local V, CH = "1.4", 4471
local WEB = "https://raw.githubusercontent.com/landonracer109/BigReactors-CC/atm10/atm10/castle/"
local JOBS = { "River", "Digging", "Drying", "Rooms", "Castle" }
local SAY = { "Filling the river so nothing floods", "Digging the base out to 3x3 chunks", "Looking for leaks and closing them", "Building the new rooms", "Building the castle" }
local HOURS = { 0.1, 2.5, 0.3, 1.6, 4 }                    -- how long each takes, more or less
local FLOORS = { 63, 54, 44, 34, 24, 4, -6, -16, -26, -36, -56 }   -- room r lies between FLOORS[r + 1] and FLOORS[r]
local TOP, GROUND, SOUTH = 306, 63, 13                     -- turtles 1 to 13 dig the south side, the others the east side
-- the 5x5 job: other names, other rooms, and strips that run west to east, the first one in the north
local DEEP, LANE, PASSES, SUM = false, {}, { 0, 0, 0, 0, 0, 0, 0 }, 0
local function deepMode()
  DEEP = true; JOBS = { "", "Digging", "Drying", "Building", "Finish" }; HOURS = { 0, 6.5, 1.6, 3.3, 2.1 }
  SAY = { "", "Digging out the 5x5 under the castle", "Looking for leaks and closing them", "Floors, ceilings and the tall room", "Quartz walls and gold, and the old rooms" }
  FLOORS = { 63, 54, 44, 34, 24, 4, -6, -56 }; local z = -16
  for i = 1, 48 do for _ = 1, tonumber(("111111111111111233323333233323333111111111111111"):sub(i, i)) do LANE[z] = i; z = z + 1 end end
  PASSES = { 5, 5, 5, 5, 8, 5, 18 }; for _, q in ipairs(PASSES) do SUM = SUM + q end
end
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

---------------------------------------------------------------- what the turtles say
for _, s in ipairs({ "bottom", "top", "left", "right", "front", "back" }) do
  if peripheral.getType(s) == "modem" then
    local m = peripheral.wrap(s); m.open(CH)
    if m.isWireless() then air = m elseif m.getNameLocal and m.getNameLocal() then wired = m end
  end
end
local function home(m) return m.z == -16 and m.y == 64 end
local function hear(m)
  if type(m) ~= "table" or not m.castle or type(m.n) ~= "number" or type(m.stage) ~= "number" or m.n < 1 or m.n > 64 or m.n % 1 > 0 then return end
  for _, k in ipairs({ "x", "y", "z" }) do m[k] = tonumber(m[k]) or 0 end
  if m.deep and not DEEP then deepMode(); T = {}; samples = {} elseif DEEP and not m.deep then return end
  crew = math.max(1, math.min(64, tonumber(m.crew) or crew)); if not home(m) then m.far = true end
  m.t = os.clock(); if T[m.n] and T[m.n].far then m.far = true end; T[m.n] = m
end
-- what I heard last is kept on disk, so a restart doesn't make me forget the ones that are out
local savedAt = 0
local function remember()
  savedAt = os.clock(); local K = {}
  for n, m in pairs(T) do K[n] = { castle = m.castle, deep = m.deep, n = n, crew = m.crew, stage = m.stage, idle = m.idle, done = m.done, of = m.of, x = m.x, y = m.y, z = m.z, msg = m.msg, far = m.far } end
  local h = fs.open("castle.seen", "w"); if h then h.write(textutils.serialise(K)); h.close() end
end
if fs.exists("castle.seen") then
  local h = fs.open("castle.seen", "r"); local K = textutils.unserialise(h.readAll()); h.close()
  if type(K) == "table" then for _, m in pairs(K) do hear(m) end end
  for _, m in pairs(T) do m.t = -1e9 end                   -- heard long ago: shown as out working until they say something
end
local function job(m) return math.max(1, math.min(5, math.floor(m.stage / 100))) end
local function part(m) if m.idle then return 1 end return math.max(0, math.min(1, (tonumber(m.done) or 0) / math.max(1, tonumber(m.of) or 1))) end
local function upTo(n, j)                                  -- how far turtle n is with job j
  local m = T[n]; if not m then return 0 end
  local k = job(m); return k > j and 1 or k < j and 0 or j == 3 and not m.idle and 0.5 or part(m)
end
local function sums()
  local F, known, all, of = {}, 0, 0, 0
  for n = 1, crew do if T[n] then known = known + 1 end end
  for j = 1, 5 do local s = 0; for n = 1, crew do s = s + upTo(n, j) end F[j] = s / crew; all = all + F[j] * HOURS[j]; of = of + HOURS[j] end
  return F, all / of, known
end
local function height()                                    -- how high the castle is by now
  local s, n = 0, 0
  for i = 1, crew do local m = T[i]; if m and job(m) == 5 then
    local h = m.idle and TOP or tonumber(tostring(m.msg):match("height (%-?%d+)")) or m.h or GROUND; m.h = h; s = s + h; n = n + 1 end end
  return n > 0 and s / n or GROUND
end
-- ok, home (done with its part), wait (the ME is short of something), bad (somebody has to look), away (no ender modem, so nothing heard), quiet, none
local function how(m)
  if not m then return "none" end
  if m.bad then return tostring(m.msg):match("^Waiting for") and "wait" or "bad" end
  if m.idle then return "home" end
  if os.clock() - m.t > 120 then return m.far and "quiet" or "away" end
  return "ok"
end
local TILE = { ok = C.lime, home = C.lightBlue, wait = C.orange, bad = C.red, away = C.green, quiet = C.orange, none = C.blue }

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
  for _, kind in ipairs({ "home", "away", "ok", "quiet", "wait", "bad" }) do for n = 1, crew do local m = T[n]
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
    local n = LANE[z]; local built = upTo(n, 4) * 7 >= 7.5 - r
    if y <= FLOORS[r] and y > FLOORS[r] - (r == 7 and 1 or 2) then return built and C.grey or C.purple end
    if upTo(n, 5) * 7 >= 7.5 - r then return y >= FLOORS[r] - 4 and (z + 16) % 8 > 5 and C.orange or C.white end
    if built then return C.lightGrey end
    local d = dugIn(n, r); return d > 0 and (FLOORS[r] - 2 - y + 0.5) / (FLOORS[r] - 2 - FLOORS[r + 1]) <= d and C.yellow or C.blue
  end, marks(function(m) return left + math.floor((m.z + 16) / k) end, function(m) return math.floor((84 - m.y) / k) end, true))
end
local function deepMap(x0, y0, now)
  dots(x0, y0, 40, 27, function(px, py)
    local x, z = px - 32, py - 17; if not LANE[z] or x > 47 then return C.green end
    local n = LANE[z]; if x >= -1 and z >= 0 and z < 48 then return upTo(n, 5) * 48 > math.max(0, x) and C.white or C.grey end
    local long = n < 16 or n > 33; local u = (x + 32) / (long and 80 or 31)
    if u < upTo(n, 5) then return C.white elseif u < upTo(n, 4) then return C.lightGrey elseif u < upTo(n, 2) then return C.yellow end
    return C.purple
  end, marks(function(m) return m.x + 32 end, function(m) return m.z + 17 end, true))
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
local button, button2
-- the update: first me, then for two hours I tell every turtle that comes home which version is the newest
local newest, upAt, upNote = nil, nil, nil
local function version(f) local r = http.get(WEB .. f .. ".lua"); local t = r and r.readAll(); if r then r.close() end return t and t:match('\nlocal V[^=]*= "([%d.]+)"'), t end
local function update()
  local mine, text = version("castlestatus"); local c, d = version("castle"), version("deep")
  if not mine or not c or not d then upNote = "GitHub doesn't answer. Try again in a minute."; return end
  if mine ~= V and #text > 20000 then local h = fs.open("status.go", "w"); h.write("go"); h.close(); h = fs.open("castlestatus.lua", "w"); h.write(text); h.close(); os.reboot() end
  newest, upAt, upNote = { castle = c, deep = d }, os.clock(), nil
end
if fs.exists("status.go") then fs.delete("status.go"); update() end
local function updateLine()
  if upNote then return upNote end
  if not newest then return nil end
  local want, n = DEEP and newest.deep or newest.castle, 0; for i = 1, crew do if T[i] and T[i].castle == want then n = n + 1 end end
  if n == crew then return "Everything is up to date (" .. want .. ")" end
  return n .. " of " .. crew .. " have " .. want .. (wired and ". The others get it when they come home." or ". I need the wired modem to tell the others.")
end
local function news(x, y, w, known)                        -- who needs you, who waits for what, who does what: together, not one by one
  local groups, order = {}, {}
  local function add(key, rank, head, colour, n) local g = groups[key]; if not g then g = { rank = rank, head = head, colour = colour, i = #order, who = {} }; groups[key] = g; order[#order + 1] = g end g.who[#g.who + 1] = n; return g end
  local late = {}
  for n = 1, crew do local m = T[n]; local k, t = how(m), m and tostring(m.msg or "") or ""
    if k == "bad" then add("bad" .. t, 1, "NEEDS YOU: " .. t, C.red, n)
    elseif k == "wait" then local what = t:match("^Waiting for ([^:]+)") or "something"; add("wait" .. what, 2, "The ME is out of " .. what, C.orange, n)
    elseif k == "quiet" then add(k, 3, "Not heard for a while. Are the chunks loaded?", C.orange, n)
    elseif k == "ok" then local s, hi = t:gsub(", layer.*$", ""):gsub(", height .*$", ""), tonumber(t:match("height (%d+)"))
      local g = add(s, 4, s ~= "" and s or "Working", C.lime, n)
      if hi then g.lo, g.hi = math.min(g.lo or hi, hi), math.max(g.hi or hi, hi); g.head = s .. ", height " .. g.lo .. (g.hi > g.lo and " to " .. g.hi or "") end
    elseif k == "away" then add(k, 5, "Out working (no ender modem on them)", C.lime, n)
    elseif k == "none" then add(k, 7, "Not heard yet", C.lightGrey, n) end
    if m and m.idle then add("home", 6, job(m) == 5 and "Finished" or "Done, waiting for the others", C.lightBlue, n) end
  end
  table.sort(order, function(a, b) if a.rank ~= b.rank then return a.rank < b.rank end if #a.who ~= #b.who then return #a.who > #b.who end return a.i < b.i end)
  if known == 0 then local t = air and "Nobody home right now. Turtles without an ender modem only report when they're home." or wired and "I only hear turtles that are home" or "I need a modem"
    for i, l in ipairs(wrap(t, w)) do at(x, y + i - 1, l, C.orange) end return end
  for _, g in ipairs(order) do
    if y > H - 1 then break end
    at(x, y, " ", nil, g.colour)
    for i, l in ipairs(wrap(g.head, w - 3)) do if i > 3 or y > H then break end at(x + 2, y, l, g.colour); y = y + 1 end
    local names = #g.who == crew and "all of them" or (#g.who > 1 and "turtles " or "turtle ") .. list(g.who)
    for i, l in ipairs(wrap(names, w - 3)) do if i > 2 or y > H then break end at(x + 2, y, l, C.lightGrey); y = y + 1 end
    y = y + (H > 30 and 1 or 0)
  end
end
local function draw()
  buf.setVisible(false); buf.setBackgroundColour(C.black); buf.clear()
  local F, all, known = sums(); local clock = os.clock()
  local s = samples[#samples]; if known == crew and (not s or clock - s[1] > 60) then samples[#samples + 1] = { clock, all }; if #samples > 600 then table.remove(samples, 1) end end
  local N = { ok = 0, home = 0, wait = 0, bad = 0, away = 0, quiet = 0, none = 0 }; for n = 1, crew do local k = how(T[n]); N[k] = N[k] + 1 end
  local now, ready = 5, 0
  for n = 1, crew do local m = T[n]; if m then now = math.min(now, job(m)); if job(m) == 4 and m.idle then ready = ready + 1 end end end
  if known == 0 then now = 1 end
  local done = all >= 0.9999; local yours, next5, high = not DEEP and ready == crew, not DEEP and done, height()
  -- how long still: from how fast it went so far, in the first quarter of an hour from how long it should take
  local eta; local a = samples[1]
  if yours then samples = {}; eta = "waiting for you" elseif done then eta = "finished"
  elseif known == 0 then eta = "" elseif a and clock - a[1] > 900 and all - a[2] > 0.002 then eta = "about " .. hm((1 - all) / ((all - a[2]) / (clock - a[1])) / 3600) .. " to go"
  else local h = 0; for j = 1, 5 do h = h + (1 - F[j]) * HOURS[j] end eta = "about " .. hm(h) .. " to go" end
  local wide, tall = W >= 110, H >= 36
  local sw = wide and math.floor(W * 0.27) or W >= 64 and math.floor(W * 0.36) or 0
  local x = 2
  if sw > 0 then if DEEP then deepScene(1, 1, sw, H) elseif now == 5 or yours then castleScene(1, 1, sw, H, now == 5 and high or 0) else digScene(1, 1, sw, H, F) end x = sw + 3 end
  if wide and tall then
    at(x, 1, "FROM ABOVE", C.lightGrey); at(x + 32, 1, "north up", C.purple); if DEEP then deepMap(x, 2, now) else map(x, 2, now, F, high) end
    local across, pitch = crew > 32 and 12 or 8, crew > 32 and 3 or 5
    for n = 1, math.min(crew, 48) do                       -- every turtle a tile, its bar is how far it is with this job
      local m = T[n]; local k = how(m); local cx, cy = x + (n - 1) % across * pitch, 30 + math.floor((n - 1) / across) * 2
      at(cx, cy, crew > 32 and ("%2d"):format(n) or (" %2d "):format(n), k == "none" and C.lightGrey or C.black, TILE[k]); bar(cx, cy + 1, pitch - 1, m and upTo(n, now) or 0, TILE[k])
    end
    x = x + 43
  end
  local w = W - x
  -- the job they're on, in big
  local f = yours and 1 or F[now]; local pct = math.floor(f * 100); if tall then
    at(x, 1, yours and "ROOMS READY" or done and (DEEP and "5X5 FINISHED" or "CASTLE FINISHED") or JOBS[now]:upper(), C.yellow); at(x + w - #eta, 1, eta, C.white)
    big(x, 3, pct .. "%", C.white)
    local t = yours and "The rooms are done" or done and "All done. Enjoy!" or SAY[now]
    for i, l in ipairs(wrap(t, w - #(pct .. "%") * 6 - 2)) do at(x + #(pct .. "%") * 6 + 1, 3 + i, l, C.lightGrey) end
  else at(x, 1, JOBS[now]:upper() .. " " .. pct .. "%", C.yellow); at(x + w - #eta, 1, eta, C.white) end
  local y = tall and 10 or 3
  for j = DEEP and 2 or 1, 5 do
    local c = F[j] >= 1 and C.lime or j == now and C.yellow or C.purple
    at(x, y, F[j] >= 1 and "\7" or j == now and "\16" or "\183", c); at(x + 2, y, JOBS[j], F[j] >= 1 and C.lightGrey or j == now and C.white or C.purple)
    bar(x + 10, y, w - 16, F[j], F[j] >= 1 and C.lime or C.yellow); local t = math.floor(F[j] * 100) .. "%"; at(x + w - #t, y, t, F[j] > 0 and C.white or C.purple); y = y + 1
  end
  y = y + 1; at(x, y, "All", C.white); bar(x + 10, y, w - 16, all, C.lightBlue); local t = math.floor(all * 100) .. "%"; at(x + w - #t, y, t); y = y + 2
  local cx = x
  for _, q in ipairs({ { N.ok + N.away, "working", C.lime }, { N.home, "done", C.lightBlue }, { N.wait, "short", C.orange }, { N.bad, "stuck", C.red }, { N.quiet, "quiet", C.orange } }) do
    if q[1] > 0 then local s = q[1] .. " " .. q[2]; if cx + #s > x + w then break end at(cx, y, s, q[3]); cx = cx + #s + 3 end end
  y = y + 2; button = nil
  if yours or next5 then
    local t = next5 and (not wired and "Press Y on a turtle to start the 5x5" or clock < confirm and "SURE? TAP AGAIN: THEY START DIGGING" or "DIG THE 5x5 UNDER IT")
      or not wired and "Press Y on a turtle to start the castle" or clock < confirm and "HOUSE EMPTY? TAP AGAIN: IT GOES" or "START THE CASTLE"
    local c = not wired and C.orange or clock < confirm and C.red or C.lime
    local pad = math.floor((w - #t) / 2); for i = 0, 2 do at(x, y + i, (" "):rep(w), nil, c) end at(x + pad, y + 1, t, C.black, c)
    if wired then button = { x, y, x + w - 1, y + 2, next5 and "deep" or 5 } end
    y = y + 4
    for _, l in ipairs(wrap(next5 and "The castle stands. When the blocks for the 5x5 are in the ME, tap the button twice, or press Y on any turtle. The turtles get the new program by themselves." or "Empty the house on top first, chests too: it gets taken down. Then tap the button twice, or press Y on any turtle.", w)) do at(x, y, l, C.white); y = y + 1 end
  else news(x, y, w, known) end
  local u = updateLine(); local t = " UPDATE "
  at(1, H, (" "):rep(W)); if u then at(2, H, u:sub(1, W - #t - 4), C.lightGrey) end
  at(W - #t, H, t, C.black, C.lightBlue); button2 = W - #t
  buf.setVisible(true)
end

---------------------------------------------------------------- go
screen()
if shell and not fs.exists("startup.lua") then local h = fs.open("startup.lua", "w"); h.write('shell.run("castlestatus")'); h.close() end
if mon then term.clear(); term.setCursorPos(1, 1); print("castlestatus " .. V .. ": it's on the monitor.") end
local timer, pulse = os.startTimer(0), os.startTimer(0.5)
while true do
  local e, a, b, c, d = os.pullEvent()
  if e == "timer" and a == timer then draw(); if os.clock() - savedAt > 30 and next(T) then remember() end timer = os.startTimer(2)
  elseif e == "modem_message" then hear(d)
  elseif e == "timer" and a == pulse then
    if newest and wired and os.clock() - upAt < 7200 then wired.transmit(CH, CH, { castle = V, update = newest }) end pulse = os.startTimer(0.5)
  elseif (e == "monitor_touch" or e == "mouse_click") and button2 and c == H and b >= button2 then upNote = "Looking on GitHub..."; draw(); upNote = nil; update(); draw()
  elseif (e == "monitor_touch" or e == "mouse_click") and button and c >= button[2] and c <= button[4] and b >= button[1] and b <= button[3] then
    if os.clock() < confirm then confirm = 0; for _ = 1, 3 do wired.transmit(CH, CH, { castle = V, go = button[5] }) end else confirm = os.clock() + 10 end
    draw()
  elseif e == "peripheral" or e == "peripheral_detach" or e == "monitor_resize" or e == "term_resize" then screen() end
end
