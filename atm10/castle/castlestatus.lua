-- castlestatus: the status page of the castle crew, on an advanced monitor (6 wide and 3 high looks best).
-- The computer stands on the last modem of the crew's row (switched on, red). With an ender modem on it as well it sees the turtles
-- everywhere; without one only when they're home. The button starts the castle once all rooms are done.
local V, CH = "1.0", 4471
local WEB = "https://raw.githubusercontent.com/landonracer109/BigReactors-CC/atm10/atm10/castle/"
local JOBS = { "River", "Digging", "Drying", "Rooms", "Castle" }
local HOURS = { 0.1, 2.5, 0.3, 1.6, 4 }                    -- how long each takes, more or less: for the big bar
local TOP, GROUND, BOTTOM = 306, 63, -56
local T, crew, wired, air, samples, confirm = {}, 32, nil, nil, {}, 0
local mon = peripheral.find("monitor", function(_, m) return m.isColour() end)
local out = mon or term.current(); if mon then mon.setTextScale(0.5) end

---------------------------------------------------------------- the picture of the castle
if not fs.exists("side.txt") then local r = http.get(WEB .. "side.txt"); if r then local h = fs.open("side.txt", "w"); h.write(r.readAll()); h.close(); r.close() end end
local PIC = {}
if fs.exists("side.txt") then local h = fs.open("side.txt", "r"); for l in h.readLine do PIC[#PIC + 1] = l end h.close() end
local COL = { w = colours.white, g = colours.yellow, d = colours.grey, l = colours.orange, y = colours.orange }

---------------------------------------------------------------- what the turtles say
for _, s in ipairs({ "bottom", "top", "left", "right", "front", "back" }) do
  if peripheral.getType(s) == "modem" then
    local m = peripheral.wrap(s); m.open(CH)
    if m.isWireless() then air = m elseif m.getNameLocal and m.getNameLocal() then wired = m end
  end
end
local function hear(m)
  if type(m) ~= "table" or not m.castle or type(m.n) ~= "number" or type(m.stage) ~= "number" or m.n < 1 or m.n > 64 then return end
  crew = tonumber(m.crew) or crew
  m.t = os.clock(); T[m.n] = m
end
local function job(m) return math.max(1, math.min(5, math.floor(m.stage / 100))) end
local function part(m) if m.idle then return 1 end return math.max(0, math.min(1, (tonumber(m.done) or 0) / math.max(1, tonumber(m.of) or 1))) end
local function sums()                                      -- how far each job is, 0 to 1
  local F, known = { 0, 0, 0, 0, 0 }, 0
  for n = 1, crew do local m = T[n]; if m then known = known + 1; local j = job(m)
    for k = 1, 5 do if k < j then F[k] = F[k] + 1 elseif k == j then F[k] = F[k] + (j == 3 and not m.idle and 0.5 or part(m)) end end end end
  for k = 1, 5 do F[k] = known > 0 and F[k] / known or 0 end
  local all, of = 0, 0; for k = 1, 5 do all = all + F[k] * HOURS[k]; of = of + HOURS[k] end
  return F, all / of, known
end
local function height()                                    -- how high the castle is by now
  local s, n = 0, 0
  for i = 1, crew do local m = T[i]; if m and job(m) == 5 then
    local h = m.idle and TOP or tonumber(tostring(m.msg):match("height (%-?%d+)")) or m.h or GROUND; m.h = h; s = s + h; n = n + 1 end end
  return n > 0 and s / n or GROUND
end

---------------------------------------------------------------- drawing
local W, H, buf
local function at(x, y, t, fg, bg) buf.setCursorPos(x, y); buf.setTextColour(fg or colours.white); buf.setBackgroundColour(bg or colours.black); buf.write(t) end
local function bar(x, y, w, f, c) local n = math.floor(w * f + 0.5); at(x, y, (" "):rep(n), nil, c); at(x + n, y, (" "):rep(w - n), nil, colours.grey) end
local function picture(x0, y0, w, h, F, high)              -- 2 x 3 dots in every character
  local rows, under = #PIC, math.floor((GROUND - BOTTOM) / 2)
  if rows == 0 or w < 6 then return end
  local all = rows + under; local pw, ph = w * 2, h * 3
  local dot = math.max(all / ph, 40 / pw * 1)              -- blocks per dot, the same both ways (a dot is as good as square)
  local wide = math.floor(40 / dot); local left = math.floor((pw - wide) / 2)
  local function colour(px, py)
    local c, r = math.floor((px - left) * dot) + 1, math.floor(py * dot) + 1
    if px < left or c > 40 or r > all then return colours.black end
    if r <= rows then
      local k = PIC[r]:sub(c, c); if k == "." or k == "" then return colours.black end
      local y = TOP - (r - 1) * 2
      if y <= high and F[5] > 0 then return COL[k] or colours.white end
      return colours.blue                                  -- still to come
    end
    local x, down = -32 + (c - 1) * 2, (r - rows) / under
    if x < 0 then return colours.brown end
    if x < 32 then return colours.lightGrey end           -- the rooms that are there already
    if down <= F[4] then return colours.white elseif down <= F[2] then return colours.green end
    return colours.brown
  end
  for cy = 0, h - 1 do for cx = 0, w - 1 do
    local c, count, best, second = {}, {}, nil, nil
    for i = 0, 5 do local q = colour(cx * 2 + i % 2, cy * 3 + math.floor(i / 2)); c[i] = q; count[q] = (count[q] or 0) + 1 end
    for q, n in pairs(count) do if not best or n > count[best] or n == count[best] and q < best then second = best; best = q elseif not second or n > count[second] or n == count[second] and q < second then second = q end end
    second = second or best
    local v, fg, bg = 0, second, best
    for i = 0, 4 do if c[i] ~= bg then v = v + 2 ^ i end end
    if c[5] ~= bg then v = 31 - v; fg, bg = bg, fg end
    at(x0 + cx, y0 + cy, string.char(128 + v), fg, bg)
  end end
end
local function hm(h) if h < 1 then return math.max(1, math.floor(h * 60 + 0.5)) .. " min" end return ("%.1f h"):format(h) end
local button
local function draw()
  W, H = out.getSize(); buf = window.create(out, 1, 1, W, H, false); buf.setBackgroundColour(colours.black); buf.clear()
  local F, all, known = sums(); local now = os.clock()
  local s = samples[#samples]; if known == crew and (not s or now - s[1] > 60) then samples[#samples + 1] = { now, all }; if #samples > 31 then table.remove(samples, 1) end end
  local busy, idle, bad, quiet = 0, 0, {}, 0
  for n = 1, crew do local m = T[n]; if m then
    if m.bad then bad[#bad + 1] = m elseif m.idle then idle = idle + 1 elseif now - m.t > 120 then quiet = quiet + 1 else busy = busy + 1 end end end
  local waiting = 0; for n = 1, crew do local m = T[n]; if m and job(m) == 4 and m.idle then waiting = waiting + 1 end end
  local a = samples[1]; local eta = ""
  if waiting == crew then samples = {}; a = nil; eta = "waiting for you" end
  if all >= 0.9999 then eta = "finished" elseif a and now - a[1] > 300 and all - a[2] > 0.001 then eta = "about " .. hm((1 - all) / ((all - a[2]) / (now - a[1])) / 3600) .. " to go" end
  at(1, 1, (" "):rep(W), nil, colours.blue); at(2, 1, "CASTLE", colours.yellow, colours.blue); at(math.max(10, W - #eta), 1, eta, colours.white, colours.blue)
  local pw = W >= 60 and math.floor(W * 0.36) or 0; local x, w = pw + 2, W - pw - 2
  if pw > 0 then picture(1, 3, pw, H - 3, F, height()) end
  at(x, 3, ("%d%%"):format(math.floor(all * 100)), colours.yellow); bar(x + 5, 3, w - 5, all, colours.yellow)
  for k = 1, 5 do local c = F[k] >= 1 and colours.lime or F[k] > 0 and colours.white or colours.lightGrey
    at(x, 4 + k, JOBS[k], c); bar(x + 9, 4 + k, w - 15, F[k], F[k] >= 1 and colours.green or colours.lightBlue); at(x + w - 5, 4 + k, ("%4d%%"):format(math.floor(F[k] * 100)), c) end
  local y = 11
  at(x, y, busy .. " working", colours.lime); at(x + 12, y, idle .. " home", colours.lightBlue); at(x + 21, y, #bad .. " stuck", #bad > 0 and colours.red or colours.lightGrey); if quiet > 0 and w > 38 then at(x + 31, y, quiet .. " quiet", colours.orange) end
  y = y + 1
  local per = math.max(1, math.floor(w / 3))
  for n = 1, crew do local m = T[n]
    local c = not m and colours.grey or m.bad and colours.red or m.idle and colours.lightBlue or now - m.t > 120 and colours.orange or colours.lime
    at(x + (n - 1) % per * 3, y + math.floor((n - 1) / per), ("%2d"):format(n), colours.black, c) end
  y = y + math.ceil(crew / per) + 1
  button = nil
  if waiting == crew then
    local t = not wired and "Press Y on a turtle to start the castle" or now < confirm and " HOUSE EMPTY? TAP AGAIN: IT GOES " or " START THE CASTLE "
    at(x, y, t, colours.black, not wired and colours.orange or now < confirm and colours.red or colours.lime); if wired then button = { x, y, x + #t - 1 } end
    y = y + 2; at(x, y, "All rooms are done. Empty the house on top first: it goes."); y = y + 1; at(x, y, "Then tap the button, or press Y on any turtle.")
    y = H + 1
  end
  local L = {}
  for _, m in ipairs(bad) do L[#L + 1] = { m.n, tostring(type(m.bad) == "string" and m.bad or m.msg), colours.red } end
  for n = 1, crew do local m = T[n]; if m and not m.bad then L[#L + 1] = { n, tostring(m.msg or ""), m.idle and colours.lightBlue or colours.lightGrey } end end
  if known == 0 then at(x, y, air and "Waiting for the turtles" or wired and "I only hear turtles that are home" or "I need a modem", colours.orange) end
  local two, top = w >= 68 and math.floor(w / 2), nil      -- two columns when there's room
  for _, l in ipairs(L) do
    if two and l[3] ~= colours.red then
      if not top then top = y elseif y > H and x == pw + 2 then x, y = x + two, top end
      if y > H then break end
      at(x, y, ("%2d "):format(l[1]), colours.white); at(x + 3, y, l[2]:sub(1, two - 4), l[3]); y = y + 1
    else
    if y > H then break end
    local t = l[2]; at(x, y, ("%2d "):format(l[1]), colours.white)
    if #t > w - 3 and l[3] == colours.red then local cut = w - 3; while cut > 10 and t:sub(cut, cut) ~= " " do cut = cut - 1 end at(x + 3, y, t:sub(1, cut), l[3]); y = y + 1; if y <= H then at(x + 3, y, t:sub(cut + 1):sub(1, w - 3), l[3]) end
    else at(x + 3, y, t:sub(1, w - 3), l[3]) end
    y = y + 1 end
  end
  buf.setVisible(true)
end

---------------------------------------------------------------- go
if shell and not fs.exists("startup.lua") then local h = fs.open("startup.lua", "w"); h.write('shell.run("castlestatus")'); h.close() end
if mon then term.clear(); term.setCursorPos(1, 1); print("castlestatus " .. V .. ": it's on the monitor.") end
local timer = os.startTimer(0)
while true do
  local e, a, b, c, d = os.pullEvent()
  if e == "timer" and a == timer then draw(); timer = os.startTimer(2)
  elseif e == "modem_message" then hear(d)
  elseif (e == "monitor_touch" or e == "mouse_click") and button and c == button[2] and b >= button[1] and b <= button[3] then
    if os.clock() < confirm then confirm = 0; for _ = 1, 3 do wired.transmit(CH, CH, { castle = V, go = 5 }) end else confirm = os.clock() + 10 end
    draw()
  elseif e == "peripheral" or e == "monitor_resize" then mon = peripheral.find("monitor", function(_, m) return m.isColour() end); if mon then mon.setTextScale(0.5); out = mon end end
end
