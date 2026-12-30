-- Brewer 1.0 : keeps the ME stocked with potions, brewed on ordinary brewing stands (All the Mods 10).
-- stockkeep's Modules page orders from it by itself: a module that needs a potion waits until it is brewed.
-- Set up: 1. this (advanced) computer touches a dispenser, and the dispenser faces a water source block
--         2. an ME Bridge, an empty barrel and the brewing stands (1 to 16)
--         3. wired modems on the bridge, the barrel, the dispenser, every stand and this computer, all on one cable
--         4. a wireless or ender modem on this computer, to talk to stockkeep
-- Water, glass bottles, ingredients and blaze powder (the fuel) are all handled here. The barrel is only for passing things
-- on: whatever lies in it goes into the ME.
-- Save it as startup.lua so it starts by itself.
local VERSION = "1.0"
local STATE = "brewer.db"

-- id (as stockkeep writes it: ! = potion, !! = splash potion), name, how many to keep at first, then what goes in, in order
local LIST, BYID = {}, {}
for id, keep, label, steps in ([[
!swiftness 3 Swiftness: nether_wart sugar
!strong_swiftness 3 Swiftness II: nether_wart sugar glowstone_dust
!!strong_swiftness 3 Splash Swiftness II: nether_wart sugar glowstone_dust gunpowder
!strength 3 Strength: nether_wart blaze_powder
!strong_strength 3 Strength II: nether_wart blaze_powder glowstone_dust
!!strong_strength 3 Splash Strength II: nether_wart blaze_powder glowstone_dust gunpowder
!leaping 3 Leaping: nether_wart rabbit_foot
!strong_leaping 3 Leaping II: nether_wart rabbit_foot glowstone_dust
!slow_falling 3 Slow Falling: nether_wart phantom_membrane
!!long_slow_falling 3 Splash Slow Falling (4 min): nether_wart phantom_membrane redstone gunpowder
!night_vision 3 Night Vision: nether_wart golden_carrot
!strong_healing 3 Healing II: nether_wart glistering_melon_slice glowstone_dust
!apothic_attributes:knowledge 0 Ancient Knowledge: nether_wart experience_bottle
!apothic_attributes:strong_knowledge 0 Ancient Knowledge IV: nether_wart experience_bottle experience_bottle
]]):gmatch("(%S+) (%d+) ([^\n]-): ([^\n]+)") do
  local x = { id = id, label = label, keep = tonumber(keep), steps = {}, takes = { ["minecraft:glass_bottle"] = 3 } }
  for s in steps:gmatch("%S+") do s = "minecraft:" .. s; x.steps[#x.steps + 1] = s; x.takes[s] = (x.takes[s] or 0) + 1 end
  LIST[#LIST + 1] = x; BYID[id] = x
end
local GLASS, FUEL = "minecraft:glass_bottle", "minecraft:blaze_powder"
local function pretty(name) return (name:gsub("^.*:", ""):gsub("_", " "):gsub("(%a)(%a*)", function(a, b) return a:upper() .. b end)) end

------------------------------------------------------------------------------------------ what survives a restart
local keep, orders, jobs = {}, {}, {}     -- how many to keep; { id, n, made, tag }; stand -> { id, step, was }
local paused, link, ack = false, nil, 0
for _, x in ipairs(LIST) do keep[x.id] = x.keep end
local function save()
  local f = fs.open(STATE .. ".new", "w"); if not f then return end
  f.write(textutils.serialize({ keep = keep, orders = orders, jobs = jobs, paused = paused, link = link, ack = ack })); f.close()
  if fs.exists(STATE) then fs.delete(STATE) end
  fs.move(STATE .. ".new", STATE)
end
do
  if not fs.exists(STATE) and fs.exists(STATE .. ".new") then fs.move(STATE .. ".new", STATE) end
  local f = fs.exists(STATE) and fs.open(STATE, "r")
  local d = f and textutils.unserialize(f.readAll() or ""); if f then f.close() end
  if type(d) == "table" then
    paused, link, ack = d.paused == true, tonumber(d.link), tonumber(d.ack) or 0
    for id, n in pairs(type(d.keep) == "table" and d.keep or {}) do if BYID[id] and tonumber(n) then keep[id] = n end end
    for _, o in ipairs(type(d.orders) == "table" and d.orders or {}) do if BYID[o.id] and tonumber(o.n) then orders[#orders + 1] = { id = o.id, n = o.n, made = tonumber(o.made) or 0, tag = o.tag } end end
    for s, j in pairs(type(d.jobs) == "table" and d.jobs or {}) do if type(j) == "table" and BYID[j.id] and tonumber(j.step) then jobs[s] = j end end
  end
end

------------------------------------------------------------------------------------------ machines
local bridge, barrel, disp, side, stands, problem = nil, nil, nil, nil, {}, "Starting"
local status, statusCol = "Starting", colors.lightGray
local dirty = true
local function say(t, c) if t ~= status or c ~= statusCol then status, statusCol, dirty = t, c or colors.lightGray, true end end
local function hasType(name, t)
  for _, x in ipairs({ peripheral.getType(name) }) do if x == t then return true end end
  return false
end
local SIDE = { top = true, bottom = true, left = true, right = true, front = true, back = true }
local function isBox(n) for _, x in ipairs({ peripheral.getType(n) }) do x = tostring(x); if x:find("barrel") or x:find("chest") then return true end end return false end
local foundAt = -1e9
local function find()
  foundAt = os.clock()
  local had = problem
  bridge, barrel, disp, side, stands = nil, nil, nil, nil, {}
  local boxes, disps, touching, seen = 0, 0, false, {}
  for _, n in ipairs(peripheral.getNames()) do if not seen[n] then
    seen[n] = true
    if hasType(n, "me_bridge") then if SIDE[n] then touching = true else bridge = bridge or n end   -- one that only touches me can't reach the barrel
    elseif hasType(n, "minecraft:dispenser") then if SIDE[n] then side = n else disp = disp or n; disps = disps + 1 end
    elseif hasType(n, "minecraft:brewing_stand") then if not SIDE[n] then stands[#stands + 1] = n end
    elseif isBox(n) and not SIDE[n] then barrel = barrel or n; boxes = boxes + 1 end
  end end
  table.sort(stands)
  if not bridge then problem = touching and "Put a wired modem on the ME Bridge, on this cable" or "I can't find the ME Bridge"
  elseif not barrel then problem = "I can't find the barrel: put a wired modem on it"
  elseif boxes > 1 then problem = "I see " .. boxes .. " barrels or chests. Connect just one"
  elseif not disp then problem = side and "Put a wired modem on the dispenser too" or "I can't find the dispenser"
  elseif disps > 1 then problem = "I see " .. disps .. " dispensers. Connect just one"
  elseif not side then problem = "Put this computer right against the dispenser"
  elseif #stands == 0 then problem = "I can't find any brewing stands: put wired modems on them"
  else problem = nil end
  if had ~= problem then dirty = true end
  return problem == nil
end
-- answers nil, "why" when the machine can't answer or is gone
local function ask(name, method, ...)
  if not name then return nil, "missing" end
  local r = table.pack(pcall(peripheral.call, name, method, ...))
  if not r[1] then return nil, tostring(r[2]) end
  return r[2], r[3]
end
local function slots(name) local l = ask(name, "list"); return type(l) == "table" and l or nil end
local function kind(it) return it and it.name .. "|" .. (it.nbt or "") end

------------------------------------------------------------------------------------------ what the ME has
local stock, stockAt, craftable, craftAt, asked = nil, -1e9, {}, -1e9, {}
local fresh, odd = {}, {}                 -- potions just put in that the ME may not show yet; times one came out wrong
local function potion(it)                 -- "!strength", "!!strength" for a splash potion, "!mod:name" for a mod's own
  local mark = it.name == "minecraft:potion" and "!" or it.name == "minecraft:splash_potion" and "!!"
  if not mark or type(it.components) ~= "table" then return end
  local v = it.components["minecraft:potion_contents"] or it.components.potion_contents
  if type(v) == "table" then v = v.potion end
  local id = type(v) == "string" and (v:match("minecraft:([%w_]+)") or v:match("[%w_]+:[%w_]+") or v:match("^[%w_]+$"))
  return id and mark .. id
end
local function lookAtME()
  local l = ask(bridge, "getItems")
  if type(l) ~= "table" then return false end
  local s = {}
  for _, it in pairs(l) do if type(it) == "table" and it.name then
    local id = potion(it) or (it.nbt == nil or it.nbt == "") and it.name
    if id then s[id] = (s[id] or 0) + (tonumber(it.count) or 0) end
  end end
  for id, f in pairs(fresh) do             -- its list can run behind: believe what I put in until it shows, or for 30 s
    if (s[id] or 0) > f.base then odd[id], f.seen = nil, true end
    if (s[id] or 0) >= f.want or os.clock() > f.till then
      if not f.seen then odd[id] = (odd[id] or 0) + 1 end
      fresh[id] = nil
    else s[id] = f.want end
  end
  stock, stockAt, dirty = s, os.clock(), true
  if os.clock() - craftAt > 120 then
    l = ask(bridge, "getCraftableItems")
    if type(l) == "table" then craftable, craftAt = {}, os.clock(); for _, it in pairs(l) do if type(it) == "table" and it.name and (it.nbt == nil or it.nbt == "") then craftable[it.name] = true end end end
  end
  return true
end

------------------------------------------------------------------------------------------ moving things
-- everything goes ME <-> barrel <-> stand: the bridge itself can't reach every slot of a stand, CC can
local function emptyBarrel()              -- into the ME; true once nothing is left
  for _ = 1, 60 do
    local l = slots(barrel)
    if not l then return false end
    local _, it = next(l)
    if not it then return true end
    if (tonumber((ask(bridge, "importItem", barrel, { name = it.name }))) or 0) < 1 then return false end
  end
  return false
end
local function fetch(name, n)             -- n of a plain item from the ME into the barrel; the slot it lies in
  if not emptyBarrel() then return nil, "The ME won't take what is in the barrel. Is it full?" end
  local got = tonumber((ask(bridge, "exportItem", barrel, { name = name, nbtHash = "", count = n }))) or 0
  if stock then stock[name] = math.max(0, (stock[name] or 0) - got) end
  if got < n then emptyBarrel(); stockAt = -1e9; return nil, "The ME gave no " .. pretty(name) end
  for i, it in pairs(slots(barrel) or {}) do if it.name == name then return i end end
  return nil, "The barrel didn't get the " .. pretty(name)
end
local function push(from, i, to, slot) return (tonumber((ask(from, "pushItems", to, i, 1, slot))) or 0) == 1 end
local held = true                             -- finished potions still lie in the barrel: the ME is full
local dry                                 -- the dispenser has no water in front of it: no more bottles until you say so
local function water(stand, slot)         -- one bottle of water into the stand
  for i in pairs(slots(disp) or {}) do ask(disp, "pushItems", barrel, i) end
  if next(slots(disp) or { 1 }) then return nil, "Something is stuck in the dispenser" end
  local i, why = fetch(GLASS, 1)
  if not i then return nil, why end
  if not push(barrel, i, disp, 1) then return nil, "The dispenser didn't take a bottle" end
  for try = 1, 3 do
    redstone.setOutput(side, true); sleep(0.4); redstone.setOutput(side, false); sleep(0.2)
    local l = slots(disp)
    if not l then return nil, "The dispenser is gone" end
    if not next(l) then dry = true; return nil, "The dispenser threw the bottle out: no water in front" end
    if l[1] and l[1].name == "minecraft:potion" then
      if push(disp, 1, stand, slot) then return true end
      return nil, "The stand didn't take the bottle"
    end
  end
  return nil, "The dispenser does nothing: is this computer against it?"
end

------------------------------------------------------------------------------------------ what to brew
local notes, bad = {}, {}                 -- per potion: what it is waiting for, and whether that is trouble
local function brewing(id) local n = 0; for _, j in pairs(jobs) do if j.id == id then n = n + 3 end end return n end
local function ordered(id) local n = 0; for _, o in ipairs(orders) do if o.id == id then n = n + math.max(0, o.n - o.made) end end return n end
local function free(name)                 -- in the ME, less what the stands at work still need
  local n = stock[name] or 0
  for _, j in pairs(jobs) do
    local x = BYID[j.id]
    for k = math.max(1, j.step + (j.was and 1 or 0)), #x.steps do if x.steps[k] == name then n = n - 1 end end
    if j.step == 0 and name == GLASS then n = n - (3 - (j.full or 0)) end
  end
  return n
end
local function lacks(x)                   -- nil, or what is short for one brew
  local short
  for name, n in pairs(x.takes) do
    local miss = n - free(name)
    if miss > 0 then
      short = (short and short .. ", " or "") .. miss .. " " .. pretty(name)
      if craftable[name] and os.clock() - (asked[name] or -1e9) > 120 then   -- the ME can make some
        asked[name] = os.clock(); ask(bridge, "craftItem", { name = name, nbtHash = "", count = math.max(miss, name == GLASS and 24 or 4) })
      end
    end
  end
  return short
end
-- orders first (a module is waiting for them), then whatever is furthest under its amount
local function choose()
  local best, score
  for i, x in ipairs(LIST) do
    local id = x.id
    local due, under = ordered(id) - brewing(id), keep[id] + ordered(id) - brewing(id) - (stock[id] or 0)
    notes[id], bad[id] = brewing(id) > 0 and "brewing" or nil, false
    if (due > 0 or under > 0 and keep[id] > 0) and (odd[id] or 0) < 2 then
      local short = lacks(x)
      if short then if not notes[id] then notes[id], bad[id] = "needs " .. short, true end
      else
        if not notes[id] then notes[id] = "next" end
        local s = (due > 0 and 1000 or 0) + under - i / 100
        if not best or s > score then best, score = x, s end
      end
    elseif (odd[id] or 0) >= 2 then notes[id], bad[id] = "comes out as something else", true end
  end
  return best
end

------------------------------------------------------------------------------------------ one stand
-- job.step = the ingredient that is in (0 = still filling bottles), job.was = what the bottles were before it went in.
-- Written down before anything moves, so a restart in the middle carries on where it was.
local trouble = {}
local function finish(stand, l)           -- bottles out, into the ME
  for i = 1, 3 do if l[i] then push(stand, i, barrel) end end
  local after = slots(stand)
  if not after or after[1] or after[2] or after[3] then return nil, "The barrel is full: the ME won't take what is in it" end
  return true, emptyBarrel()              -- in the barrel is good enough: it is emptied before anything else goes in
end
-- a brew that is done. job.out (how many the ME had before) is saved first, so a restart halfway doesn't brew it again
local function hand(stand, l, j, x)
  local ok, inside = finish(stand, l)
  if not ok then return nil, inside end
  jobs[stand] = nil
  local left = 3
  for _, o in ipairs(orders) do if o.id == x.id and left > 0 then local n = math.min(left, o.n - o.made); o.made = o.made + n; left = left - n end end
  for i = #orders, 1, -1 do if orders[i].made >= orders[i].n then table.remove(orders, i) end end
  local f = fresh[x.id]
  fresh[x.id] = { base = f and f.base or j.out, want = j.out + 3, till = os.clock() + 30 }
  save()
  if inside == true then lookAtME() else held = true end
  return true
end
local function tend(stand)
  local l = slots(stand)
  if not l then return nil, "A brewing stand is gone" end
  local j = jobs[stand]
  if not j then
    if l[1] or l[2] or l[3] or l[4] then   -- not mine: put it away before starting
      if l[4] then push(stand, 4, barrel) end
      return finish(stand, l)
    end
    return true
  end
  local x = BYID[j.id]
  if j.step == 0 then
    local n = 0
    for i = 1, 3 do if l[i] then n = n + 1 end end
    j.full = n
    if n < 3 then
      if dry then return nil, "No water at the dispenser. Fix it, tap Try again" end
      for i = 1, 3 do if not l[i] then return water(stand, i) end end
    end
    j.step, j.was = 1, nil; save()
    return true
  end
  if j.out then return hand(stand, l, j, x) end
  if not (l[1] and l[2] and l[3]) then     -- someone took the bottles
    jobs[stand] = nil; save(); return true
  end
  if j.was and not l[4] and kind(l[1]) ~= j.was and kind(l[2]) ~= j.was and kind(l[3]) ~= j.was then
    if j.step < #x.steps then j.step, j.was = j.step + 1, nil; save()
    else
      if not lookAtME() then return nil, "The ME doesn't answer" end
      j.out = stock[x.id] or 0; save()
      return hand(stand, l, j, x)
    end
  end
  if l[4] and j.was then
    if not l[5] and not j.fed then         -- an empty slot may still have fuel inside: one more goes in to be safe
      local i, why = fetch(FUEL, 1)
      if not i then return nil, why == "The ME gave no Blaze Powder" and "No blaze powder left to heat the stands" or why end
      j.fed = push(barrel, i, stand, 5)
    end
    j.since = j.since or os.clock()
    if os.clock() - j.since > 60 then j.since, j.fed, j.slow = os.clock(), nil, (j.slow or 0) + 1
      if j.slow >= 3 then jobs[stand] = nil; save(); return true end      -- wrong bottles in there: all out, and start again
      return nil, "A stand isn't brewing " .. x.label end
    return true
  end
  if l[4] then push(stand, 4, barrel); return emptyBarrel() end
  local i, why = fetch(x.steps[j.step], 1)
  if not i then return nil, why end
  j.was, j.since, j.fed, j.slow = kind(l[1]), nil, nil, nil; save()
  if not push(barrel, i, stand, 4) then return nil, "The stand won't take " .. pretty(x.steps[j.step]) end
  return true
end

local function worker()
  sleep(2)                                -- after a restart the ME needs a moment to list what came in last
  for s in pairs(SIDE) do redstone.setOutput(s, false) end
  find()
  while true do
    if problem then say(problem, colors.red); sleep(2); find()
    elseif ask(bridge, "isOnline") ~= true then say("The ME Bridge is offline (no channel or power)", colors.red); sleep(3); find()
    else
      if os.clock() - foundAt > 30 then find() end
      if not problem and (stock and os.clock() - stockAt < (next(fresh) and 2 or 30) or lookAtME()) then
        local worst, now, idle = nil, os.clock(), {}
        for s, j in pairs(jobs) do             -- a stand that was broken or lost its modem
          local there = false; for _, n in ipairs(stands) do there = there or n == s end
          if there then j.gone = nil else j.gone = j.gone or now; if now - j.gone > 120 or now < j.gone then jobs[s] = nil; save() end end
        end
        for _, s in ipairs(stands) do
          if now >= (trouble[s] or 0) then
            local mine = jobs[s] ~= nil
            local ok, why = tend(s)
            if not ok then trouble[s], worst = os.clock() + 5, why or "Something is stuck"; stands.why = worst else trouble[s] = nil end
            if ok and not mine then idle[#idle + 1] = s end
          else worst = stands.why or "Trying again" end
        end
        choose()
        if held then
          if emptyBarrel() then held = nil; lookAtME() else worst = "The ME won't take what is in the barrel. Is it full?" end
        end
        if not paused and not dry and not held then for _, s in ipairs(idle) do
          local x = choose()
          if x then jobs[s] = { id = x.id, step = 0, full = 0 }; save() end
        end end
        choose()
        local busy, shorts = 0, {}
        for _ in pairs(jobs) do busy = busy + 1 end
        for _, x in ipairs(LIST) do if bad[x.id] then shorts[#shorts + 1] = x.label .. " " .. notes[x.id] end end
        if dry then say("No water at the dispenser. Fix it, tap Try again", colors.red)
        elseif worst then say(worst, colors.red)
        elseif busy > 0 then say("Brewing on " .. busy .. " of " .. #stands .. " stands", colors.lime)
        elseif paused then say("Paused", colors.yellow)
        elseif shorts[1] then say(shorts[math.floor(os.clock() / 4) % #shorts + 1], colors.orange)   -- one after the other
        else say("Everything is stocked", colors.lime) end
        dirty = true
      elseif not problem then say("The ME doesn't answer", colors.red); sleep(3) end
      sleep(1)
    end
  end
end

------------------------------------------------------------------------------------------ online updates
-- the "versions" file there says what is newest; a file is only installed when it has that version and loads
local WEB = "https://raw.githubusercontent.com/landonracer109/BigReactors-CC/atm10/atm10/"
local function download(file)
  if not http then return nil, "this server has web access turned off" end
  local ok, h, why = pcall(http.get, WEB .. file .. "?t=" .. math.floor(os.epoch("utc") / 1000))
  if not ok or not h then return nil, "can't reach GitHub (" .. tostring(ok and why or h) .. ")" end
  local t = h.readAll(); h.close()
  return t
end
local function newer(a, b)                -- is version a later than b? ("v1.12" and "1.12" are the same)
  local x, y = {}, {}
  for n in tostring(a):gmatch("%d+") do x[#x + 1] = tonumber(n) end
  for n in tostring(b):gmatch("%d+") do y[#y + 1] = tonumber(n) end
  for i = 1, math.max(#x, #y) do if (x[i] or 0) ~= (y[i] or 0) then return (x[i] or 0) > (y[i] or 0) end end
  return false
end
local function newest(what)
  local t, why = download("versions")
  if not t then return nil, why end
  return t:match(what .. " (%S+)")
end
local function install(what, path)        -- true, or nil and why not
  local want, why = newest(what)
  if not want then return nil, why or "no version listed" end
  if not newer(want, VERSION) then return nil, "already the newest" end
  local text
  text, why = download(what .. ".lua")
  if not text then return nil, why end
  if text:match('local VERSION = "([^"]+)"') ~= want then return nil, "GitHub is still updating, try again in 5 minutes" end
  if not text:find("%-%- end of file%s*$") or not (loadstring or load)(text, "@" .. what) then return nil, "the download is damaged" end
  local ok, bad = pcall(function()
    local h = assert(fs.open(path .. ".new", "w"), "can't write"); h.write(text); h.close()
    assert(fs.getSize(path .. ".new") >= #text, "disk full")
    if fs.exists(path) then fs.delete(path) end
    fs.move(path .. ".new", path)
  end)
  if not ok then return nil, tostring(bad) end
  return true
end

------------------------------------------------------------------------------------------ what every button does
local function order(id, n, tag)          -- the same order sent twice counts once
  for _, o in ipairs(orders) do if tag and o.tag == tag and o.id == id then o.n = math.max(o.n, n); return end end
  orders[#orders + 1] = { id = id, n = n, made = 0, tag = tag }
end
local function cancel(tag, id) for i = #orders, 1, -1 do if (tag and orders[i].tag == tag) or (id and orders[i].id == id) then table.remove(orders, i) end end end
local function setKeep(id, n) keep[id] = math.max(0, math.min(300, n)) end
local function again() dry, trouble, odd, foundAt = nil, {}, {}, -1e9 end

------------------------------------------------------------------------------------------ this computer's own screen
local hit, scroll = {}, 0
local function draw()
  local buf = window.create(term.current(), 1, 1, term.current().getSize())
  buf.setVisible(false)
  local w, h = buf.getSize()
  hit = {}
  local stripe
  local function put(x, y, s, fg, bg)
    if y < 1 or y > h then return end
    buf.setCursorPos(x, y); buf.setTextColor(fg or colors.white); buf.setBackgroundColor(bg or stripe or colors.black); buf.write(s)
  end
  local function button(x, y, s, fg, bg, fn)
    put(x, y, s, fg, bg); hit[#hit + 1] = { x, y, x + #s - 1, fn }
    return x + #s + 1
  end
  buf.setPaletteColor(colors.brown, 0x2C2C36)
  buf.setBackgroundColor(colors.black); buf.clear()
  put(1, 1, (" "):rep(w), nil, colors.gray); put(2, 1, "Brewer " .. VERSION, nil, colors.gray)
  local t = link and "linked to stockkeep" or "stockkeep not found yet"
  put(w - #t, 1, t, link and colors.lime or colors.orange, colors.gray)
  put(2, 2, status:sub(1, w - 2), statusCol)
  local rows = h - 4
  scroll = math.max(0, math.min(scroll, #LIST - rows))
  put(1, 3, (" "):rep(w), nil, colors.blue); put(2, 3, "POTION", colors.yellow, colors.blue); put(23, 3, "HAVE", nil, colors.blue); put(29, 3, "KEEP", nil, colors.blue)
  for i = 1, math.min(rows, #LIST) do
    local x, y = LIST[scroll + i], 3 + i
    local id = x.id
    stripe = i % 2 == 0 and colors.brown or nil
    put(1, y, (" "):rep(w))
    local have = stock and stock[id] or 0
    put(2, y, x.label:sub(1, 20)); put(23, y, stock and tostring(have) or "...", have >= keep[id] and colors.lime or colors.lightBlue)
    button(28, y, " - ", colors.white, colors.gray, function() setKeep(id, keep[id] - 3) end)
    put(32, y, tostring(keep[id]), colors.yellow)
    button(36, y, " + ", colors.white, colors.gray, function() setKeep(id, keep[id] + 3) end)
    local n = notes[id] or keep[id] == 0 and "off" or "ok"
    if ordered(id) > 0 and not bad[id] then n = "ordered " .. ordered(id) end
    put(40, y, n:sub(1, w - 40), bad[id] and colors.orange or notes[id] and colors.lime or colors.lightGray)
  end
  stripe = nil
  local x = button(2, h, paused and " Resume " or " Pause ", colors.black, paused and colors.lime or colors.yellow, function() paused = not paused end)
  x = button(x, h, " Try again ", colors.white, dry and colors.green or colors.gray, again)
  if link then button(w - 8, h, " Unlink ", colors.white, colors.gray, function() link = nil end) end
  buf.setCursorBlink(false); buf.setVisible(true)
end

------------------------------------------------------------------------------------------ stockkeep's Modules page
local PROTO = "brewer"
local updateNote, updateNow = nil, false
local sentText, sentAt = nil, -1e9
local function openModems()
  for _, n in ipairs(peripheral.getNames()) do if hasType(n, "modem") and not rednet.isOpen(n) then rednet.open(n) end end
end
local function news()
  local p = {}
  for _, x in ipairs(LIST) do p[x.id] = { stock and stock[x.id] or 0, keep[x.id], notes[x.id] or "", bad[x.id] or false, ordered(x.id) } end
  return { type = "state", pots = p, status = status, bad = statusCol == colors.red, paused = paused, ack = ack, version = VERSION, oops = updateNote, stands = #stands }
end
local function tell(force)
  if not link then return end
  local m = news()
  local text = textutils.serialize(m)
  if force or text ~= sentText or os.clock() - sentAt > 8 then sentText, sentAt = text, os.clock(); rednet.send(link, m, PROTO) end
end
local function whole(n) return type(n) == "number" and n >= 0 and n <= 999 and n % 1 == 0 end
local function heard(from, m)
  if type(m) ~= "table" then return end
  if m.type == "hello" then
    if not link then link = from; ack = 0; save(); dirty = true end
    if link == from then tell(true) end
  elseif from ~= link then return
  elseif m.type == "cmd" and type(m.seq) == "number" then
    if m.seq > ack then
      ack = m.seq
      if m.what == "order" and BYID[m.id] and whole(m.n) and m.n > 0 then order(m.id, m.n, type(m.tag) == "string" and m.tag or nil)
      elseif m.what == "keep" and BYID[m.id] and whole(m.n) then setKeep(m.id, m.n)
      elseif m.what == "cancel" and type(m.tag) == "string" then cancel(m.tag)
      elseif m.what == "stop" and BYID[m.id] then cancel(nil, m.id)
      elseif m.what == "pause" then paused = m.on == true
      elseif m.what == "again" then again()
      elseif m.what == "update" then updateNow, updateNote = true, nil end
      save(); dirty = true
    end
    tell(true)
  end
end
local function radio()
  openModems()
  local timer = os.startTimer(1)
  while true do
    local e, a, b, c = os.pullEvent()
    if e == "rednet_message" and c == PROTO then heard(a, b)
    elseif e == "timer" and a == timer then
      tell()
      if updateNow then
        updateNow = false
        local ok, why = install("brewer", shell and shell.getRunningProgram() or "startup.lua")
        if ok then os.reboot() end        -- the stands carry on by themselves meanwhile
        updateNote = why; tell(true)
      end
      timer = os.startTimer(1)
    elseif e == "peripheral" then openModems() end
  end
end

local function ui()
  local timer = os.startTimer(0.25)
  while true do
    local e = { os.pullEvent() }
    if e[1] == "timer" and e[2] == timer then
      if dirty then dirty = false; draw() end
      timer = os.startTimer(0.25)
    elseif e[1] == "mouse_click" then
      for _, z in ipairs(hit) do if e[4] == z[2] and e[3] >= z[1] and e[3] <= z[3] then z[4](); save(); dirty = true; break end end
    elseif e[1] == "mouse_scroll" then scroll = scroll + e[2]; dirty = true
    elseif e[1] == "term_resize" then dirty = true
    elseif e[1] == "peripheral" or e[1] == "peripheral_detach" then foundAt = -1e9 end
  end
end

parallel.waitForAny(ui, worker, radio)
-- end of file
