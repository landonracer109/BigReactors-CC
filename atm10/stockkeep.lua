-- stockkeep: keeps your ME system stocked with autocrafted items (All the Mods 10).
-- Needs an ME Bridge (Advanced Peripherals) on the ME network, touching this computer or on
-- wired modems. Advanced Monitors (any number) show the dashboard; each one has its own page.
--   Home    how everything is doing: stock, crafting, storage, power
--   Stock   your list: have / keep, - and + to change, x twice to remove
--   Add     everything the ME can craft; tap one to put it on the list
--   Trends  what is going up or down, per hour
--   Seeds   orders Mystical Agriculture seeds from the seed maker at the infusion altar (another
--           computer): both need a wireless modem, or be on the same wired modems. Seeds you have
--           planted leave the list for the Planted tab: by themselves once their essence shows up in
--           the ME, or with the Planted button on the seed's page. Augments are on their own tab
--   Fusion  orders Draconic Evolution fusion crafts from the computer at the Fusion Crafting Core
--           (its own program, fusion.lua). It shows what a craft takes and what is short first
--   Modules every Draconic Evolution module and the potions they need: what each takes, how many you can make (counting every
--           step the ME would craft on the way), and which still have no pattern in the ME. With the brewer (its own computer,
--           brewer.lua) the potions need no patterns: it brews what a module you order is short of. Make orders them once; Keep stocked puts one on the Stock list
--   Castle  every block the castle and the 5x5 under it still take: need / have / short, and what the missing ones are
--           made of. The turtles report what they have placed (ender modem, channel 4471), so NEED goes down as they build.
--           Tap a row to craft what is missing (it goes on your Stock list)
-- Tap an item's name on any page for its own page: a graph of the last hour and quick amounts.
-- A row is "craft" (kept at its amount), "all" (crafted for as long as the ME has the stuff for it, like
-- turning every essence into its item) or "reserve" (never crafted; a craft that would
-- take it below its amount is cancelled). Typing on the computer searches the Stock, Add and
-- Seeds pages; the red x beside the search clears it.
-- UPDATE at the top right appears when GitHub has a newer version; it updates the seed maker, fusion and the brewer too.
-- "Report" on the Home page saves what the ME holds, its patterns, CPUs, your list and the seed
-- maker's numbers as a file in a private GitHub repo. It needs the file claude.key with two lines:
-- https://api.github.com/repos/<you>/<repo>/contents/ and a GitHub key that may only write to that repo.
-- Hold Ctrl+T to stop it.
local VERSION = "v1.34"

local CFG = {
  check     = 10,     -- seconds between stock checks
  listAll   = 60,     -- seconds between full ME listings (only while something needs them)
  info      = 30,     -- seconds between storage / power readings
  maxJob    = 1024,   -- most of one item asked for at once
  freeCPUs  = 1,      -- crafting CPUs left free for you (ignored when there is only one)
  startWait = 15,     -- seconds after start before the first craft (the ME loading)
  editWait  = 8,      -- seconds a row waits after you tapped it
  retry     = 60,     -- seconds before a craft that lacked something is tried again (doubles, up to...)
  retryMax  = 600,
  calcWait  = 60,     -- seconds the ME may take to plan a craft
  allWait   = 120,    -- seconds before an "all" row that ran out looks again
  stuck     = 600,    -- seconds a craft may run without a single new item before it is flagged
  window    = 3600,   -- seconds of history behind the per-hour numbers
  logKeep   = 200,
}
local LIST_FILE, UI_FILE, LOG_FILE, SEED_FILE = "stockkeep.list", "stockkeep.pages", "stockkeep.log", "stockkeep.seeds"
local PLANT_FILE, FUSE_FILE = "stockkeep.planted", "stockkeep.fusion"
local FIELD_SEEDS = 14     -- plants in one 5x5 field (8 of one crop + 6 of another, or 14 of one)
local LADDER = { 1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096, 8192, 16384, 32768, 65536,
                 131072, 262144, 524288, 1048576 }
local C = colors

------------------------------------------------------------------------------------------- helpers
local function commas(n)
  local s = ("%.0f"):format(math.abs(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (n < 0 and "-" or "") .. (s:gsub("^,", ""))
end
local function compact(n)
  if math.abs(n) < 10000 then return commas(n) end
  for _, u in ipairs({ { 1e9, "B" }, { 1e6, "M" }, { 1e3, "k" } }) do
    if math.abs(n) >= u[1] then return (("%.1f"):format(n / u[1]):gsub("%.0$", "")) .. u[2] end
  end
end
local function fit(s, w) s = tostring(s); if #s > w then return s:sub(1, math.max(0, w - 1)) .. "." end return s end
local function save(file, t)
  local h = fs.open(file .. ".new", "w")          -- written beside the old one first, so a
  if not h then return end                        -- server stop can't leave half a file
  h.write(textutils.serialize(t)); h.close()
  if fs.exists(file) then fs.delete(file) end
  fs.move(file .. ".new", file)
end
local function load(file)
  if not fs.exists(file) and fs.exists(file .. ".new") then file = file .. ".new" end
  local h = fs.open(file, "r")
  if not h then return {} end
  local t = textutils.unserialize(h.readAll() or "")
  h.close()
  return type(t) == "table" and t or {}
end
local logLines = 0
local function log(text)
  local h = fs.open(LOG_FILE, "a")
  if not h then return end
  h.writeLine(os.date("%d %b %H:%M ") .. text); h.close()
  logLines = logLines + 1
  if logLines >= CFG.logKeep then
    logLines = 0
    if fs.exists(LOG_FILE .. ".old") then fs.delete(LOG_FILE .. ".old") end
    fs.move(LOG_FILE, LOG_FILE .. ".old")
  end
end

--------------------------------------------------------------------------------------------- state
local LIST = {}            -- rows: { key, name, nbt, label, keep, how }
local byKey = {}
local bridge, online = nil, false
local can, all = {}, nil   -- key -> { key, name, nbt, label, count, max }: craftable / everything
local cpus = {}            -- { busy, key, label, n }
local info = {}            -- storage and power
local state = {}           -- row key -> { text, col, jobId, job, asked, tryAfter, wait, part, ... }
local hist = {}            -- key -> { {t, n}, ... }
local planted = {}         -- seed id -> true (planted) / false (you said it is not)
local started = os.clock()
local ui = { hits = {}, page = {}, mode = {}, rows = {}, search = "", message = nil, messageAt = 0,
             confirm = nil, confirmAt = 0, item = {}, back = {} }

local function keyOf(it) return it.name .. "|" .. (it.nbt or "") end
-- which potion it is: "!strength", "!!strength" for a splash potion, "!mod:name" for a mod's own (their names don't tell Strength from Strength II)
local function potion(it)
  local mark = it.name == "minecraft:potion" and "!" or it.name == "minecraft:splash_potion" and "!!"
  if not mark or type(it.components) ~= "table" then return end
  local v = it.components["minecraft:potion_contents"] or it.components.potion_contents
  if type(v) == "table" then v = v.potion end
  local id = type(v) == "string" and (v:match("minecraft:([%w_]+)") or v:match("[%w_]+:[%w_]+") or v:match("^[%w_]+$"))
  return id and mark .. id
end
local function clean(it)
  local label = tostring(it.displayName or it.name):gsub("^%s*%[(.*)%]%s*$", "%1")
  label = label:gsub("\194\167.", ""):gsub("[\128-\255]+", "?")
  return { key = keyOf(it), name = it.name, nbt = it.nbt, label = label,
           count = tonumber(it.count) or 0, max = tonumber(it.maxStackSize) or 64, pot = potion(it) }
end
local function reindex() byKey = {}; for _, e in ipairs(LIST) do byKey[e.key] = e end end
local function saveList() save(LIST_FILE, LIST) end
local function say(text) ui.message, ui.messageAt = text, os.clock() end
local function st(e) state[e.key] = state[e.key] or {}; return state[e.key] end
local function set(e, text, col) local s = st(e); s.text, s.col = text, col end

-- bridge calls answer nil, "REASON" when the ME can't answer; they throw when the bridge is gone
local function ask(method, ...)
  if not bridge then return nil, "no bridge" end
  local r = table.pack(pcall(bridge[method], ...))
  if not r[1] then return nil, tostring(r[2]) end
  return r[2], r[3]
end
local function findBridge()
  bridge = peripheral.find("me_bridge")
end

local function sample(key, t, n)
  local h = hist[key]
  if not h then h = {}; hist[key] = h end
  if #h > 0 and t - h[#h][1] < CFG.listAll - 1 then return end
  h[#h + 1] = { t, n }
  while #h > 2 and t - h[1][1] > CFG.window do table.remove(h, 1) end
end
local function rate(key)
  local h = hist[key]
  if not h or #h < 2 or h[#h][1] - h[1][1] < 120 then return nil end
  return (h[#h][2] - h[1][2]) * 3600 / (h[#h][1] - h[1][1])
end

------------------------------------------------------------------------------------------ the work
local function haveOf(e)
  local it = can[e.key] or (all and all[e.key])
  if it then return it.count end
  return all and 0 or nil
end
local function hasReserve() for _, e in ipairs(LIST) do if e.how == "reserve" then return true end end end
local function needAll()
  if ui.orders or hasReserve() then return true end
  for _, e in ipairs(LIST) do if e.how == "all" then return true end end
  for _, e in ipairs(LIST) do if online and not can[e.key] then return true end end
  for _, m in pairs(ui.mode) do if m == "trends" or m == "addall" or m == "castle" or m == "seeds" or m == "modules" then return true end end
end

-- a crop's essence in the ME means it grows here (inferium comes from every crop, so it says nothing)
local function lookPlanted()
  local new
  for _, it in pairs(all) do
    local id = it.count > 0 and it.name:match("^mystical%a+:(.+)_essence$")
    if id and id ~= "inferium" and planted[id] == nil then planted[id], new = true, true end
  end
  if new then save(PLANT_FILE, planted) end
end

-- true once a row is far enough under its amount to be worth a job: a quarter of it, at most 256
local function isLow(e, have) return have <= e.keep - math.max(1, math.min(256, math.floor(e.keep / 4))) end

local lastAll, lastInfo = -1e9, -1e9
local function look()
  online = ask("isOnline") == true
  if not online then return false end
  local now = os.clock()
  local list, why = ask("getCraftableItems")
  if type(list) ~= "table" then online = false; info.why = why; return false end
  can = {}
  for _, it in pairs(list) do
    if type(it) == "table" and it.name then local c = clean(it); can[c.key] = c end
  end
  if now - lastAll >= CFG.listAll and needAll() then
    local l = ask("getItems")
    if type(l) == "table" then
      lastAll, all = now, {}
      for _, it in pairs(l) do
        if type(it) == "table" and it.name then
          local c = clean(it)
          if all[c.key] then all[c.key].count = all[c.key].count + c.count else all[c.key] = c end
        end
      end
      lookPlanted()
      for key, it in pairs(all) do sample(key, now, it.count) end
      for key in pairs(hist) do if not all[key] and not can[key] then sample(key, now, 0) end end
    end
  end
  for key, it in pairs(can) do if byKey[key] then sample(key, now, it.count) end end
  local jobs = ask("getCraftingCPUs")
  if type(jobs) == "table" then
    cpus = {}
    for _, cpu in pairs(jobs) do
      local c = { busy = cpu.isBusy == true }
      local j = cpu.craftingJob
      if type(j) == "table" and type(j.resource) == "table" and j.resource.name then
        local it = clean(j.resource)
        c.key, c.label, c.n = it.key, it.label, tonumber(j.quantity) or 0
      end
      cpus[#cpus + 1] = c
    end
  end
  if now - lastInfo >= CFG.info then
    lastInfo = now
    info.used, info.max = ask("getUsedItemStorage"), ask("getMaxItemStorage")
    info.power, info.powerMax, info.draw = ask("getStoredEnergy"), ask("getEnergyCapacity"), ask("getEnergyUsage")
  end
  return true
end

-- a craft that lacked something: ask for less next time, and wait longer each time it fails
local function setback(e, text, smaller)
  local s = st(e)
  s.jobId, s.job = nil, nil
  s.text, s.col = text, C.orange
  if smaller and not e.craft and (s.asked or 1) > 1 then
    s.part = math.max(1, math.floor(s.asked / 4)); s.tryAfter = os.clock() + CFG.check
  else
    s.wait = math.min(e.craft and CFG.retry or CFG.retryMax, (s.wait or CFG.retry / 2) * 2); s.tryAfter = os.clock() + s.wait
  end
  if s.logged ~= text then s.logged = text; log(e.label .. ": " .. text) end
end

-- an "all" row asked for more than there is stuff for: work out how much would do, from what was short
local function trim(e, fits)            -- (a rest too small for one craft waits until more comes in)
  local s = st(e)
  local n = math.min(math.floor(s.asked * fits), s.asked - 1)
  s.jobId, s.job = nil, nil
  if n >= 1 and not (s.part and s.asked <= 64) then s.part, s.tryAfter = n, os.clock(); s.text, s.col = "planning...", C.lightGray
  else s.part, s.tryAfter = nil, os.clock() + CFG.allWait; s.text, s.col = "ok, all crafted", C.lime end
end
local function inME(key) local it = all and all[key] or can[key]; return it and it.count or 0 end

local function first(list)
  local best
  for _, it in pairs(type(list) == "table" and list or {}) do
    if type(it) == "table" and it.name then
      local c = clean(it)
      if not best or c.count > best.count then best = c end
    end
  end
  return best
end

-- events from the bridge about a craft this program asked for
local mods = {}                            -- the Modules page (its list and code are further down)
local function jobEvent(isError, id, what)
  local rows = {}
  for _, e in ipairs(LIST) do rows[#rows + 1] = e end
  for _, e in ipairs(mods.orders) do rows[#rows + 1] = e end
  for _, e in ipairs(rows) do
    local s = st(e)
    if s.jobId == id then
      if what == "CRAFTING_STARTED" then
        s.jobId = nil
        s.running, s.ranAt, s.ranHave = true, os.clock(), haveOf(e) or 0
        s.text, s.col = "crafting " .. compact(s.asked), C.yellow
        if e.craft then e.going, s.running = true, nil; mods.save() end
        -- a craft may not take a "reserve" item below its amount
        local ok, used = pcall(s.job.getUsedItems)
        for _, it in pairs(ok and type(used) == "table" and used or {}) do
          local r = type(it) == "table" and it.name and byKey[keyOf(it)]
          local src = r and (can[r.key] or all and all[r.key])
          if r and r.how == "reserve" and src then
            local left = src.count - (tonumber(it.count) or 0)
            if left < r.keep then
              ask("cancelCraftingTasks", { name = e.name, nbtHash = e.nbt or "" })
              s.running = nil
              if e.how == "all" then trim(e, math.max(0, src.count - r.keep) / math.max(1, tonumber(it.count) or 1)); return true end
              setback(e, "would use reserved " .. r.label, true)
              return true
            end
            src.count = left
          end
        end
        s.wait, s.logged = nil, nil
        if e.how ~= "all" then log("crafting " .. s.asked .. " " .. e.label) end
      elseif isError then
        if what == "MISSING_ITEMS" or what == "INCOMPLETE_PLAN" or what == "MISSING_INGREDIENT" then
          local ok, m = pcall(s.job.getMissingItems)
          local it = ok and first(m)
          if e.how == "all" and it then
            local fits = 1
            for _, x in pairs(m) do if type(x) == "table" and x.name then
              local c = clean(x); local have = inME(c.key); fits = math.min(fits, have / math.max(1, have + c.count)) end end
            trim(e, fits); return true
          end
          setback(e, it and (mods.exact(it, e) or "needs " .. compact(it.count) .. " " .. it.label) or "ingredients missing", true)
        elseif what == "CPU_TOO_SMALL" then setback(e, "crafting CPU too small", true)
        elseif what:find("CPU") then
          -- busy or too small: the ME gives one answer for both, so a free CPU means too small
          local free = 0
          for _, c in ipairs(cpus) do if not c.busy then free = free + 1 end end
          if #cpus == 0 then setback(e, "no crafting CPU", false)
          elseif free > 0 and what == "NO_SUITABLE_CPU_FOUND" then setback(e, "crafting CPU too small", true)
          else s.jobId, s.job, s.text, s.col = nil, nil, "waiting for a CPU", C.lightGray end
        elseif what == "NOT_CRAFTABLE" then setback(e, "no pattern", false)
        else setback(e, tostring(what):lower():gsub("_", " "), false) end
      end
      return true
    end
  end
end

local function work()
  local now = os.clock()
  if not look() then return end
  local crafting, busy = {}, 0
  for _, c in ipairs(cpus) do
    if c.busy then busy = busy + 1 end
    if c.key then crafting[c.key] = (crafting[c.key] or 0) + c.n end
  end
  local room = #cpus - busy - (#cpus > 1 and CFG.freeCPUs or 0)
  for _, e in ipairs(LIST) do if st(e).jobId then room = room - 1 end end   -- still being planned
  for _, e in ipairs(mods.orders) do if st(e).jobId then room = room - 1 end end
  room = mods.work(now, crafting, room)
  local want = {}
  for _, e in ipairs(LIST) do
    local s, have = st(e), haveOf(e)
    if e.how == "reserve" then
      if not have then set(e, "counting...", C.lightGray)
      elseif have < e.keep then set(e, "under reserve", C.orange) else set(e, "ok", C.lime) end
    elseif not can[e.key] then set(e, "no pattern in the ME", C.red)
    elseif crafting[e.key] then
      if not s.running or have > (s.ranHave or 0) then s.running, s.ranAt = true, now end
      s.ranHave = have
      if now - s.ranAt > CFG.stuck then
        set(e, "STUCK " .. math.floor((now - s.ranAt) / 60) .. " min, check its machine", C.red)
        if not s.stuckLogged then s.stuckLogged = true; log(e.label .. ": stuck") end
      else set(e, "crafting " .. compact(crafting[e.key]), C.yellow) end
    else
      if s.running then s.running, s.stuckLogged, s.part = nil, nil, s.part and s.part * 2 or nil end
      if s.jobId then
        if now - s.asked0 > CFG.calcWait then setback(e, "the ME didn't answer", false)
        else set(e, "planning...", C.lightGray) end
      elseif e.how == "all" then
        if now >= (s.tryAfter or 0) and now - (e.touched or -1e9) >= CFG.editWait then want[#want + 1] = e end
      elseif have >= e.keep then set(e, "ok", C.lime); s.part, s.wait, s.tryAfter = nil, nil, nil
      elseif not isLow(e, have) and not s.refill then set(e, "ok", C.lime)
      elseif now < (s.tryAfter or 0) or now - (e.touched or -1e9) < CFG.editWait then
        if now >= (s.tryAfter or 0) then set(e, "in a moment", C.lightGray) end
      else want[#want + 1] = e end
      s.refill = have < e.keep and (s.refill or isLow(e, have)) or nil   -- once started, fill it right up
    end
  end
  table.sort(want, function(a, b)          -- emptiest first, "all" rows after everything else
    if (a.how == "all") ~= (b.how == "all") then return b.how == "all" end
    if a.how == "all" and (st(a).asked0 or 0) ~= (st(b).asked0 or 0) then return (st(a).asked0 or 0) < (st(b).asked0 or 0) end
    local fa, fb = haveOf(a) / a.keep, haveOf(b) / b.keep
    if fa ~= fb then return fa < fb end
    return a.key < b.key
  end)
  for _, e in ipairs(want) do
    local s = st(e)
    if now - started < CFG.startWait then set(e, "starting up", C.lightGray)
    elseif #cpus == 0 then set(e, "no crafting CPU", C.red)
    elseif room <= 0 or e.how == "all" and #cpus > 2 and room <= 1 then set(e, "waiting for a CPU", C.lightGray)
    else
      s.asked = math.min(e.how == "all" and CFG.maxJob or e.keep - haveOf(e), CFG.maxJob, s.part or math.huge)
      local job, why = ask("craftItem", { name = e.name, nbtHash = e.nbt or "", count = s.asked })
      if type(job) == "table" and job.getId then
        s.job, s.jobId, s.asked0 = job, job.getId(), now
        room = room - 1
        set(e, "planning...", C.lightGray)
      else setback(e, tostring(why or "refused"):lower():gsub("_", " "), false) end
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

--------------------------------------------------------------------------------------- the screens
local MODES = { { "home", " Home " }, { "stock", " Stock " }, { "add", " Add " }, { "trends", " Trends " },
                { "seeds", " Seeds " }, { "castle", " Castle " }, { "fusion", " Fusion " }, { "modules", " Modules " } }

local rowBg                               -- the background of the row being drawn
local function put(m, x, y, text, fg, bg)
  m.setCursorPos(x, y); m.setTextColor(fg or C.white); m.setBackgroundColor(bg or rowBg or C.black); m.write(text)
end
local function band(m, y, w, bg) put(m, 1, y, (" "):rep(w), C.white, bg) end
local function stripe(m, i, y, w, tall)   -- every other row is lighter, so the eye can follow a line
  rowBg = i % 2 == 0 and C.brown or nil
  for d = 0, (tall or 1) - 1 do band(m, y + d, w) end
end
local function bar(m, x, y, w, f, col)
  f = math.max(0, math.min(1, f))
  local n = math.floor(f * w + 0.5)
  put(m, x, y, (" "):rep(n), C.white, col); put(m, x + n, y, (" "):rep(w - n), C.white, C.gray)
end
local function button(m, hits, x, y, text, bg, action, e, fg)
  put(m, x, y, text, fg or C.white, bg)
  hits[#hits + 1] = { x1 = x, x2 = x + #text - 1, y = y, action = action, e = e }
end
local function searchBox(m, hits, x, y, w)  -- what was typed, with an x to clear it
  if w - x < 8 then return end               -- no room (Add on a very narrow monitor)
  if ui.search == "" then return put(m, x, y, fit(w - x < 28 and "Type to search" or "Type on the computer to search", w - x), C.lightGray) end
  button(m, hits, x, y, " x ", C.red, "searchclear")
  put(m, x + 4, y, fit("Search: " .. ui.search, w - x - 4), C.yellow)
end
local function counts()
  local ok, craft, bad, low = 0, 0, 0, {}
  for _, e in ipairs(LIST) do
    local s = st(e)
    if s.col == C.lime or e.how == "all" and s.col ~= C.red and s.col ~= C.orange then ok = ok + 1 else
      low[#low + 1] = e
      if s.col == C.yellow then craft = craft + 1 elseif s.col == C.red or s.col == C.orange then bad = bad + 1 end
    end
  end
  local function rank(e) local c = st(e).col; return c == C.red and 1 or c == C.orange and 2 or c == C.yellow and 3 or 4 end
  table.sort(low, function(a, b) if rank(a) ~= rank(b) then return rank(a) < rank(b) end return a.label < b.label end)
  return ok, craft, bad, low
end

local function found(it)                  -- does it match what was typed?
  local find = ui.search:lower()
  return find == "" or it.label:lower():find(find, 1, true) or it.name:find(find, 1, true)
end
local function rowsFor(mode)
  local list = {}
  if mode == "stock" then
    for _, e in ipairs(LIST) do if found(e) then list[#list + 1] = e end end
  elseif mode == "trends" then
    for key, it in pairs(all or {}) do
      local r = rate(key)
      if r and math.abs(r) >= 1 then list[#list + 1] = { key = key, label = it.label, count = it.count, rate = r } end
    end
    table.sort(list, function(a, b)
      if math.abs(a.rate) ~= math.abs(b.rate) then return math.abs(a.rate) > math.abs(b.rate) end return a.key < b.key end)
    return list
  else
    for key, it in pairs(mode == "addall" and all or mode == "add" and can or {}) do
      if not byKey[key] and found(it) then
        list[#list + 1] = it
      end
    end
  end
  table.sort(list, function(a, b) if a.label ~= b.label then return a.label < b.label end return a.key < b.key end)
  return list
end

local sized = {}      -- monitor name -> the size it has after its text size was set
local function scale(m, name)
  -- the biggest text that fits every control in the rows, or else that fits at all
  for _, s in ipairs({ { 2, 80 }, { 1.5, 80 }, { 1, 80 }, { 1, 57 }, { 0.5, 0 } }) do
    m.setTextScale(s[1])
    local w, h = m.getSize()
    sized[name] = w .. "x" .. h
    if w >= s[2] and h >= 16 then return end
  end
end

local function drawHome(m, w, h, hits)
  local ok, craft, bad, low = counts()
  local busy = 0
  for _, c in ipairs(cpus) do if c.busy then busy = busy + 1 end end
  local half = math.floor(w / 2)
  local bw = half - 4
  local function gauge(x, y, title, value, f, col)
    put(m, x, y, title, C.lightGray); put(m, x + bw - #value, y, value, C.white); bar(m, x, y + 1, bw, f, col)
  end
  gauge(2, 4, "Stocked", ok .. " of " .. #LIST, #LIST > 0 and ok / #LIST or 0, bad > 0 and C.orange or C.lime)
  gauge(half + 2, 4, "Crafting CPUs", #cpus > 0 and (busy .. " of " .. #cpus .. " busy") or "none", #cpus > 0 and busy / #cpus or 0, C.yellow)
  if tonumber(info.max) and info.max > 0 then
    local f = (info.used or 0) / info.max
    gauge(2, 7, "Storage", math.floor(f * 100) .. "% full", f, f > 0.9 and C.red or f > 0.75 and C.orange or C.cyan)
  else gauge(2, 7, "Storage", "no cells read", 0, C.cyan) end
  local pf = (tonumber(info.powerMax) or 0) > 0 and (info.power or 0) / info.powerMax or 0
  gauge(half + 2, 7, "ME power", info.draw and (compact(info.draw) .. " AE/t") or "?", pf, pf < 0.2 and C.red or C.lime)
  -- left: what needs attention; right: what the CPUs are making
  local top = 10
  band(m, top, w, C.gray)
  put(m, 2, top, "NOT STOCKED YET", C.white, C.gray); put(m, half + 2, top, "CRAFTING NOW", C.white, C.gray)
  local rows = h - top - 1                -- the last line has the button
  if #LIST == 0 then put(m, 2, top + 1, "List is empty: tap Add", C.yellow)
  elseif #low == 0 then put(m, 2, top + 1, "Everything is stocked", C.lime) end
  local each = math.floor(rows / 2)
  for i = 1, math.min(#low, each) do
    local e, y = low[i], top + i * 2 - 1
    if i == each and #low > each then put(m, 2, y, "and " .. (#low - each + 1) .. " more on the Stock page", C.lightGray); break end
    local n = compact(haveOf(e) or 0) .. (e.how == "all" and "" or "/" .. compact(e.keep))
    put(m, 2, y, fit(e.label, bw - #n - 1)); put(m, 2 + bw - #n, y, n, C.lightBlue)
    put(m, 3, y + 1, fit(st(e).text or "", bw - 1), st(e).col or C.lightGray)
    for d = 0, 1 do hits[#hits + 1] = { x1 = 1, x2 = half, y = y + d, action = "name", e = e } end
  end
  local y = top + 1
  for _, c in ipairs(cpus) do
    if c.key and y < h then
      local n = compact(c.n)
      put(m, half + 2, y, fit(c.label, bw - #n - 1)); put(m, half + 2 + bw - #n, y, n, C.yellow); y = y + 1
    end
  end
  if y == top + 1 then put(m, half + 2, y, "Nothing", C.lightGray) end
  button(m, hits, w - 8, h, " Report ", C.purple, "send")
end

-- a filled graph drawn with the 2x3 dots inside each character
local function plot(m, x, y, w, h, vals, lo, hi, col)
  local W, H = w * 2, h * 3
  local top = {}
  for i = 1, W do
    local pos = 1 + (i - 1) / (W - 1) * (#vals - 1)
    local a = math.floor(pos)
    local v = vals[a] + ((vals[a + 1] or vals[a]) - vals[a]) * (pos - a)
    top[i] = hi > lo and math.max(1, math.floor((v - lo) / (hi - lo) * (H - 1) + 1.5)) or math.ceil(H / 2)
  end
  for cy = 0, h - 1 do
    m.setCursorPos(x, y + cy)
    for cx = 0, w - 1 do
      local bits, val = {}, 0
      for d = 0, 5 do bits[d] = top[cx * 2 + d % 2 + 1] >= H - (cy * 3 + math.floor(d / 2)) end
      local flip = bits[5]
      for d = 0, 4 do if bits[d] ~= flip then val = val + 2 ^ d end end
      m.setTextColor(flip and C.black or col); m.setBackgroundColor(flip and col or C.black)
      m.write(string.char(128 + val))
    end
  end
end

local QUICK = { 64, 256, 1024, 4096, 16384, 65536 }
local drawSeeds, drawCastle, drawFusion, drawAll, followRows
local update = {}                         -- newer versions found on GitHub, and what was tapped
local function drawItem(m, name, hits, w, h)
  local key = ui.item[name]
  local e = byKey[key]
  local it = can[key] or all and all[key] or e
  button(m, hits, 2, 3, " < Back ", C.gray, "back")
  if not it then put(m, 2, 5, "This item is not in the ME any more.", C.yellow); return end
  put(m, 12, 3, fit(it.label, w - 13 - (e and 10 or 0)), C.yellow)
  if e then
    local sure = ui.confirm == e and os.clock() - ui.confirmAt < 5
    button(m, hits, w - 9, 3, sure and " Sure?  " or " Remove ", sure and C.orange or C.red, "remove", e)
  end
  local have, r = (can[key] or all and all[key] or {}).count or 0, rate(key)
  put(m, 2, 5, "In the ME", C.lightGray); put(m, 13, 5, commas(have), C.lightBlue)
  put(m, 2, 6, "Per hour", C.lightGray)
  put(m, 13, 6, r and ((r > 0 and "+" or r < 0 and "-" or "") .. commas(math.abs(r))) or "measuring...", r and (r > 0 and C.lime or r < 0 and C.red) or C.lightGray)
  local half = math.floor(w / 2) + 1
  if e then
    button(m, hits, half, 5, e.how == "reserve" and "Reserve" or e.how == "all" and "  All  " or " Craft ", e.how == "reserve" and C.purple or e.how == "all" and C.green or C.blue, "how", e); put(m, half + 9, 5, e.how == "all" and "all there is" or "keep " .. commas(e.keep), C.white)
    put(m, half, 6, "Status", C.lightGray); put(m, half + 9, 6, fit(st(e).text or "not checked yet", w - half - 9), st(e).col or C.lightGray)
    if e.how == "all" then put(m, 2, 8, fit("Crafts as much as the ME has the stuff for.", w - 2), C.lightGray) else
    local x = 2
    button(m, hits, x, 8, " - ", C.gray, "less", e); button(m, hits, x + 4, 8, " + ", C.gray, "more", e)
    x = x + 9
    for _, q in ipairs(QUICK) do
      local t = " " .. (q >= 1024 and (q / 1024 .. "k") or q) .. " "
      if x + #t < w then button(m, hits, x, 8, t, e.keep == q and C.green or C.blue, "keep", { row = e, n = q }); x = x + #t + 1 end
    end end
  else button(m, hits, half, 5, can[key] and " Keep this stocked " or " Reserve this ", C.green, "pick", it) end
  local vals = {}
  for _, p in ipairs(hist[key] or {}) do vals[#vals + 1] = p[2] end
  local gy, gh = 11, h - 12
  if #vals < 2 then put(m, 2, gy, "The graph starts after about a minute.", C.lightGray); return end
  local lo, hi = math.huge, -math.huge
  for _, v in ipairs(vals) do lo, hi = math.min(lo, v), math.max(hi, v) end
  put(m, 2, 10, "high " .. commas(hi), C.lightGray)
  plot(m, 2, gy, w - 2, gh, vals, lo, hi, r and r < 0 and C.orange or C.lime)
  local mins = math.floor((hist[key][#vals][1] - hist[key][1][1]) / 60 + 0.5)
  put(m, 2, h, "low " .. commas(lo), C.lightGray)
  local t = "last " .. mins .. " min"
  put(m, w - #t, h, t, C.lightGray)
end

------------------------------------------------------------------------------- the seed maker's page
local PROTO = "seedmaker"
local TIER = { C.yellow, C.lime, C.orange, C.lightBlue, C.red, C.purple, C.cyan }
local seeds = { heardAt = -1e9, send = {}, pick = {}, amount = {}, group = {} }   -- list, n, state come from the altar
local function seedName(s) return s[2] .. ((s[7] == 5 or s[8] == "wake" or s[1] == "magical_soil") and "" or s[8] and " Augment" or " Seeds") end
local function seedsUp() return seeds.list and os.clock() - seeds.heardAt < 30 end
local lastSeq = 0
local function seedCmd(t)
  lastSeq = math.max(lastSeq + 1, os.epoch("utc")); t.type, t.seq, t.till = "cmd", lastSeq, os.clock() + 20
  seeds.send[#seeds.send + 1] = t
  if seeds.id and #seeds.send == 1 then rednet.send(seeds.id, t, PROTO) end
end
local function seedMail(from, m)          -- true when the screens should be drawn again
  if type(m) ~= "table" or seeds.id and from ~= seeds.id then return false end
  if m.type == "list" and type(m.seeds) == "table" then
    if not seeds.id then seeds.id = from; save(SEED_FILE, { id = from }); log("linked to the seed maker, computer " .. from) end
    seeds.list, seeds.wired, seeds.problem = m.seeds, m.wired, m.problem
  elseif not seeds.id then return false
  elseif m.type == "stock" and type(m.n2) == "table" and type(m.parts) == "table" then seeds.n, seeds.parts = m.n2, m.parts
  elseif m.type == "state" and type(m.queue) == "table" then
    seeds.state = m
    while seeds.send[1] and seeds.send[1].seq <= (tonumber(m.ack) or 0) do table.remove(seeds.send, 1) end
    if seeds.send[1] then rednet.send(seeds.id, seeds.send[1], PROTO) end
  else return false end
  seeds.heardAt = os.clock()
  for _, mode in pairs(ui.mode) do if mode == "seeds" or mode == "seedqueue" then return true end end
  return false
end

-- the fusion computer: the same idea, but it works out itself what an order takes
local fusion = { proto = "fusion", heardAt = -1e9, send = {}, pick = {}, amount = {}, group = {}, plans = {} }
local function fusionUp() return fusion.list and os.clock() - fusion.heardAt < 30 end
local function fusionCmd(t)
  lastSeq = math.max(lastSeq + 1, os.epoch("utc")); t.type, t.seq, t.till = "cmd", lastSeq, os.clock() + 20
  fusion.send[#fusion.send + 1] = t
  if fusion.id and #fusion.send == 1 then rednet.send(fusion.id, t, fusion.proto) end
end
local function fusionLook(name)           -- what does this many of it take?
  local i = fusion.pick[name]
  if i and fusion.id then rednet.send(fusion.id, { type = "look", id = fusion.list[i][1], n = fusion.amount[name] }, fusion.proto) end
end
local function fusionMail(from, m)        -- true when the screens should be drawn again
  if type(m) ~= "table" or fusion.id and from ~= fusion.id then return false end
  if m.type == "list" and type(m.list) == "table" then
    if not fusion.id then fusion.id = from; save(FUSE_FILE, { id = from }); log("linked to the fusion computer, " .. from) end
    if fusion.list and #fusion.list ~= #m.list then fusion.pick = {} end
    fusion.list, fusion.groups, fusion.tiers, fusion.wired = m.list, m.groups, m.tiers, m.wired
    fusion.by, mods.n = {}, {}             -- cores and crystals (group 1) by item, for the modules; never gear
    for _, x in ipairs(m.list) do if x[3] == 1 and type(x[8]) == "string" and type(x[9]) == "table" then fusion.by[x[8]] = { id = x[1], label = x[2], tier = x[4], y = x[5], round = x[7], p = x[9] } end end
  elseif not fusion.id then return false
  elseif m.type == "stock" and type(m.n) == "table" then
    fusion.n = m.n
    for name, mode in pairs(ui.mode) do if mode == "fusion" then fusionLook(name) end end
  elseif m.type == "plan" and type(m.rows) == "table" then fusion.plans[m.id .. " " .. m.n] = m
  elseif m.type == "state" and type(m.queue) == "table" then
    fusion.state = m
    while fusion.send[1] and fusion.send[1].seq <= (tonumber(m.ack) or 0) do table.remove(fusion.send, 1) end
    if fusion.send[1] then rednet.send(fusion.id, fusion.send[1], fusion.proto) end
  else return false end
  fusion.heardAt = os.clock()
  for _, mode in pairs(ui.mode) do if mode == "fusion" or mode == "fusionqueue" then return true end end
  return false
end
-- the brewing computer: it keeps the potions stocked by itself, and brews what a module order is short of
mods.brew = { proto = "brewer", heardAt = -1e9, send = {} }
function mods.brew.up() return mods.brew.state and os.clock() - mods.brew.heardAt < 30 end
function mods.brew.cmd(t)
  local b = mods.brew
  lastSeq = math.max(lastSeq + 1, os.epoch("utc")); t.type, t.seq, t.till = "cmd", lastSeq, os.clock() + 20
  b.send[#b.send + 1] = t
  if b.id and #b.send == 1 then rednet.send(b.id, t, b.proto) end
end
function mods.brew.mail(from, m)
  local b = mods.brew
  if type(m) ~= "table" or b.id and from ~= b.id or m.type ~= "state" or type(m.pots) ~= "table" then return false end
  if not b.id then b.id = from; save("stockkeep.brewer", { id = from }); log("linked to the brewer, computer " .. from) end
  if not mods.brew.up() then mods.n = {} end
  b.state, b.heardAt = m, os.clock()
  while b.send[1] and b.send[1].seq <= (tonumber(m.ack) or 0) do table.remove(b.send, 1) end
  if b.send[1] then rednet.send(b.id, b.send[1], b.proto) end
  for _, mode in pairs(ui.mode) do if mode == "modules" or mode == "modulequeue" then return true end end
  return false
end
function mods.brew.tick()
  local b = mods.brew
  if not b.id then rednet.broadcast({ type = "hello" }, b.proto)
  elseif not b.up() then rednet.send(b.id, { type = "hello" }, b.proto) end
  local c = b.send[1]
  if c and os.clock() > c.till then b.send = {}; say("The brewer didn't answer. Is it on and in range?")
  elseif c and b.id then rednet.send(b.id, c, b.proto) end
end
-- how the fusion computer makes this, if it is on and has the injectors for it
function mods.fuses(full)
  local s, f = fusion.state, fusion.by and fusion.by[full]
  if f and s and fusionUp() and s.tier and f.tier <= s.tier and f.round <= (tonumber(s.injectors) or 0) then return f end
end
function mods.whyNot(full)                   -- why nothing makes it
  if fusion.by and fusion.by[full] then return fusionUp() and ", weak injectors" or ", fusion is off" end
  for _, x in ipairs(fusion.list or {}) do if not x[8] and x[3] == 1 and "draconicevolution:" .. x[1] == full then return ", update fusion" end end
  return ", no pattern"
end
function mods.brews(id) return id:sub(1, 1) == "!" and mods.brew.up() and mods.brew.state.pots[id] ~= nil end
-- looks for new versions, and installs them when UPDATE is tapped: the other computers first, then this one
local function lookForUpdates(tell)
  local t, why = download("versions")
  if not t then if tell then say("No update: " .. why) end return end
  local mine, its = t:match("stockkeep (%S+)"), t:match("seedmaker (%S+)")
  local theirs = seedsUp() and seeds.state and seeds.state.version
  update.stockkeep = mine and newer(mine, VERSION) and mine or nil
  update.seedmaker = its and theirs and newer(its, theirs) and its or nil
  its, theirs = t:match("fusion (%S+)"), fusionUp() and fusion.state and fusion.state.version
  update.fusion = its and theirs and newer(its, theirs) and its or nil
  its, theirs = t:match("brewer (%S+)"), mods.brew.up() and mods.brew.state.version
  update.brewer = its and theirs and newer(its, theirs) and its or nil
  if tell then say((update.stockkeep or update.seedmaker or update.fusion or update.brewer) and "New version found: tap UPDATE." or "This is the newest version.") end
end
local function runUpdate()
  lookForUpdates(true)
  for _, u in ipairs({ { "seedmaker", "seed maker", seeds, seedCmd }, { "fusion", "fusion computer", fusion, fusionCmd }, { "brewer", "brewer", mods.brew, mods.brew.cmd } }) do if update[u[1]] then
    say("Updating the " .. u[2] .. "..."); drawAll()
    u[4]({ what = "update" })
    local t = os.clock()
    repeat
      sleep(1)
      local s = u[3].state or {}
      if s.version == update[u[1]] then update[u[1]] = nil
      elseif s.oops and #u[3].send == 0 and os.clock() - t > 3 then say("The " .. u[2] .. ": " .. s.oops); log(u[2] .. " update: " .. s.oops); drawAll(); sleep(4); break end
    until not update[u[1]] or os.clock() - t > 60
    if not update[u[1]] then log(u[2] .. " updated") end
  end end
  if update.stockkeep then
    say("Updating stockkeep, back in a moment..."); drawAll()
    local ok, why = install("stockkeep", shell and shell.getRunningProgram() or "stockkeep.lua")
    if ok then log("updated from " .. VERSION); os.reboot() end
    say("Not updated: " .. tostring(why)); log("not updated: " .. tostring(why))
  elseif not update.seedmaker and not update.fusion and not update.brewer then say("Everything is up to date.") end
end
-- everything there is to know about this setup, as plain text
local function describe()
  local out = {}
  local function add(...) out[#out + 1] = table.concat({ ... }, "\t") end
  local function dump(title, v)
    if v == nil then return end
    local function plain(x, deep)           -- a running job brings functions along: those can't be written down
      if type(x) == "function" then return nil elseif type(x) ~= "table" then return x end
      if deep > 8 then return "..." end
      local c = {}
      for k, y in pairs(x) do if type(k) ~= "table" and type(k) ~= "function" then c[k] = plain(y, deep + 1) end end
      return c
    end
    local ok, t = pcall(textutils.serialize, plain(v, 0), { compact = true })
    add("## " .. title .. (ok and "" or ": can't be written")); add(tostring(t):sub(1, 20000))
  end
  local function stacks(title, list)
    if type(list) ~= "table" then add("## " .. title .. ": no answer"); return 0 end
    local l = {}
    for _, it in pairs(list) do if type(it) == "table" and it.name then l[#l + 1] = it end end
    table.sort(l, function(a, b) local x, y = tonumber(a.count) or 0, tonumber(b.count) or 0
      if x ~= y then return x > y end return tostring(a.name) < tostring(b.name) end)
    add("## " .. title .. ": " .. #l)
    for i, it in ipairs(l) do
      add(("%.0f"):format(tonumber(it.count) or 0), tostring(it.name), (clean(it)).label or "", it.nbt and it.nbt ~= "" and tostring(it.nbt) or nil)
      if i % 500 == 0 then sleep(0) end
    end
    return #l
  end
  add("stockkeep " .. VERSION, "computer " .. os.getComputerID(), os.getComputerLabel() or "no label", "epoch " .. os.epoch("utc"))
  add("bridge " .. tostring(bridge and true or false), "online " .. tostring(online))
  dump("storage and power", info)
  dump("crafting CPUs", ask("getCraftingCPUs"))
  local n = stacks("items (count, id, name, nbt)", ask("getItems"))
  stacks("craftable", ask("getCraftableItems"))
  stacks("fluids", ask("getFluids")); stacks("chemicals", ask("getChemicals"))
  add("## stock list (how, keep, have, id, status)")
  for _, e in ipairs(LIST) do add(e.how, e.keep, haveOf(e) or 0, e.name, tostring(st(e).text)) end
  add("## touching or wired to this computer")
  for _, name in ipairs(peripheral.getNames()) do
    local m = peripheral.hasType(name, "monitor") and peripheral.wrap(name)
    local size = ""
    if m then local w, h = m.getSize(); size = w .. "x" .. h end
    add(name, table.concat({ peripheral.getType(name) }, ", "), size)
  end
  add("## seed maker: " .. (seedsUp() and "on" or "not heard"), "version " .. tostring(seeds.state and seeds.state.version), tostring(seeds.problem or ""))
  for _, l in ipairs(seeds.wired or {}) do add(l) end
  dump("planted seeds", planted)
  dump("seed queue", seeds.state and seeds.state.queue)
  if seeds.list and seeds.n then
    add("## seeds (id, can make, have)")
    for i, x in ipairs(seeds.list) do local v = seeds.n[i]; if v then add(x[1], v[1], v[2]) end end
  end
  add("## fusion: " .. (fusionUp() and "on" or "not heard"), "version " .. tostring(fusion.state and fusion.state.version))
  for _, l in ipairs(fusion.wired or {}) do add(l) end
  dump("fusion state", fusion.state)
  if fusion.list and fusion.n then
    add("## fusion (id, can make, have)")
    for i, x in ipairs(fusion.list) do local v = fusion.n[i]; if v then add(x[1], v[1], v[2]) end end
  end
  add("## brewer: " .. (mods.brew.up() and "on" or "not heard")); dump("brewer state", mods.brew.state)
  dump("module orders", mods.orders); dump("patterns read", mods.recipes)
  local h = fs.open(LOG_FILE, "r")
  if h then local t = h.readAll() or ""; h.close(); add("## log"); add(t:sub(-8000)) end
  return table.concat(out, "\n"), n
end
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local function base64(t)
  local out = {}
  for i = 1, #t, 3 do
    local a, b, c = t:byte(i, i + 2)
    local v = a * 65536 + (b or 0) * 256 + (c or 0)
    local function at(d) local n = math.floor(v / d) % 64 + 1; return B64:sub(n, n) end
    out[#out + 1] = at(262144) .. at(4096) .. (b and at(64) or "=") .. (c and at(1) or "=")
    if i % 30000 == 1 then sleep(0) end
  end
  return table.concat(out)
end
local WHY = { [401] = "wrong or expired key.", [403] = "the key can't write.", [404] = "the key can't see the repo." }
local function sendSetup()
  local h = fs.open("claude.key", "r")
  local where, key
  if h then where, key = (h.readAll() or ""):match("(https://api%.github%.com/%S+/contents/)%s+([%w_]+)"); h.close() end
  if not h then return say("Drag the file claude.key onto this computer first.") end
  if not key or key:find("PASTE") then return say("claude.key has no GitHub key in it yet.") end
  if not http then return say("Not sent: this server has web access turned off.") end
  if not bridge then return say("Not sent: no ME Bridge.") end
  say("Collecting everything..."); drawAll()
  local text, n = describe()
  local name = ("setup-%.0f.txt"):format(os.epoch("utc"))
  local ok, res, why, bad = pcall(http.post, { url = where .. name, method = "PUT",
    headers = { Authorization = "Bearer " .. key, Accept = "application/vnd.github+json", ["Content-Type"] = "application/json" },
    body = '{"message":"setup report","content":"' .. base64(text) .. '"}' })
  if ok and res then res.close(); say("Report sent: " .. n .. " kinds of item."); log("setup sent, " .. #text .. " bytes"); return end
  local code = ok and bad and bad.getResponseCode()
  if ok and bad then bad.close() end
  why = WHY[code] or tostring(ok and why or res)
  say("Not sent: " .. why); log("setup not sent: " .. why)
end
local function updater()
  local at = os.clock() + 20
  while true do
    if update.ask == "update" then update.ask = nil; runUpdate(); drawAll()
    elseif update.ask == "send" then
      update.ask = nil
      local ok, err = pcall(sendSetup)
      if not ok then say("Not sent: " .. tostring(err)); log("setup not sent: " .. tostring(err)) end
      drawAll()
    elseif update.ask then update.ask = nil; lookForUpdates(true); drawAll()
    elseif os.clock() >= at then at = os.clock() + 300
      local had = update.stockkeep or update.seedmaker or update.fusion or update.brewer
      lookForUpdates(); if had ~= (update.stockkeep or update.seedmaker or update.fusion or update.brewer) then drawAll() end end
    sleep(0.5)
  end
end
local function openModems()
  for _, n in ipairs(peripheral.getNames()) do if peripheral.hasType(n, "modem") then seeds.modem = true; if not rednet.isOpen(n) then rednet.open(n) end; pcall(peripheral.call, n, "open", 4471) end end
end
local function seedRadio()
  openModems()
  while true do
    if not seeds.id then rednet.broadcast({ type = "hello", aug = true, wake = true }, PROTO)
    elseif not seedsUp() then rednet.send(seeds.id, { type = "hello", aug = true, wake = true }, PROTO) end
    local c = seeds.send[1]
    if c and os.clock() > c.till then seeds.send = {}; say("The seed maker didn't answer. Is it on and in range?")
    elseif c and seeds.id then rednet.send(seeds.id, c, PROTO) end
    if not fusion.id then rednet.broadcast({ type = "hello" }, fusion.proto)
    elseif not fusionUp() then rednet.send(fusion.id, { type = "hello" }, fusion.proto) end
    c = fusion.send[1]
    if c and os.clock() > c.till then fusion.send = {}; say("The fusion computer didn't answer. Is it on and in range?")
    elseif c and fusion.id then rednet.send(fusion.id, c, fusion.proto) end
    mods.brew.tick()
    sleep(2)
  end
end
local GROUPS = { "Materials", "Mob drops", "Other", "Augments", "Awakened" }
local PLANTED = 6                           -- the tab with the seeds that are already in the ground
local function seedRows(group)
  local a, b, find = {}, {}, ui.search:lower()
  for i, s in ipairs(seeds.list) do
    local p = s[2]:lower():find(find, 1, true)
    if (find == "" or p) and (planted[s[1]] == true) == (group == PLANTED) and (group == 0 or group == PLANTED or (s[7] or 1) == group) then local l = (find == "" or p == 1) and a or b; if s[2]:lower() == find then table.insert(l, 1, i) else l[#l + 1] = i end end
  end
  for _, i in ipairs(b) do a[#a + 1] = i end
  return a
end
-- can the ME come up with n of this? "ok" = ready, "craft" = it has all it takes, "maybe" = it has a
-- pattern but not one the seed maker can check, "short" + { how many, of what, no pattern }
local function judge(r, n)
  if r[1] >= n then return "ok" end
  local worst, maybe
  for _, l in ipairs(r[2]) do
    local miss = n * l[2] - l[3]
    if miss > .01 then if l[4] then maybe = true elseif not worst then worst = { math.ceil(miss - .01), l[1], l[5] } end end
  end
  if worst then return "short", worst end
  return maybe and "maybe" or "craft"
end
-- cut into columns: a heading on top of each one and wherever the next group starts
local function seedPages(list, rows)
  local pages, page, last = { {} }, nil, nil
  page = pages[1]
  for _, at in ipairs(list) do
    local g = seeds.list[at][7] or 1
    if #page >= rows or #page > 0 and g ~= last and #page + 2 > rows then page, last = {}, nil; pages[#pages + 1] = page end
    if g ~= last then page[#page + 1] = GROUPS[g]; last = g end
    page[#page + 1] = at
  end
  return pages
end
function drawSeeds(m, name, w, h, hits, mode)
  if not seedsUp() then
    put(m, 2, 4, "No seed maker found yet.", C.yellow)
    for i, t in ipairs({ seeds.modem and "Its computer at the altar must be on," or "This computer needs a wireless modem.",
      "with a wireless modem, in a loaded chunk", "and within about 64 blocks.",
      "New stockkeep computer? Press Unlink on its Queue page." }) do put(m, 2, 5 + i, fit(t, w - 2), C.lightGray) end
    if seeds.id then button(m, hits, 2, 12, " Look for another one ", C.gray, "seedforget") end
    return
  end
  local state = seeds.state or { queue = {}, status = "" }
  local todo = #seeds.send > 0 and "+" or ""
  local left = 0
  for _, o in ipairs(state.queue) do left = left + math.max(0, o[4] - o[3]) end
  if not (ui.message and os.clock() - ui.messageAt < 12) then put(m, 2, 2, fit(state.status, w - 2 - (ui.tight or 0)), state.bad and C.red or C.lightGray) end
  local pick = mode == "seeds" and seeds.pick[name]
  local s = pick and seeds.list[pick]
  if s then
    local n = seeds.amount[name] or s[8] and 1 or FIELD_SEEDS
    local takes = s[8] or s[6] and { { s[4], 4 }, { s[5], 4 }, { s[6], 1 } } or { { s[4], 8 }, { s[5], 1 } }
    local four = s[7] == 5 and 3 or 0                  -- the four elements of an awakened thing share the first line
    local low = math.max(0, #takes - four - 3)         -- an augment can take one thing more
    button(m, hits, 2, 3, " < Back ", C.gray, "seedback"); put(m, 12, 3, fit(seedName(s), w - 13), TIER[s[3]])
    local v = seeds.n and seeds.n[pick]
    local lacks, maybe, crafts, bad4, least
    for k, part in ipairs(takes) do
      local each, by = part[2], part[3] and "makes " or "ME crafts "    -- the altar makes the lower augment itself
      local t, col = "...", C.lightGray
      local r = v and seeds.parts[v[k + 2]]
      if r then
        local verdict, why = judge(r, each * n)
        t, col = "have " .. compact(r[1]), C.lime
        if verdict == "short" then t, col = "MISSING " .. commas(each * n - math.max(r[1], r[3])), C.red; lacks = lacks or why
        elseif verdict == "maybe" then t, col, maybe = by .. commas(each * n - r[1]), C.yellow, true
        elseif verdict == "craft" then t, col, crafts = by .. commas(each * n - r[1]), C.lime, true end
      end
      local what = part[1]
      if k <= four + 1 and four > 0 then               -- show the worst of the four
        what = "Air, Earth, Water, Fire Essence each"
        if r and col == C.lime and not bad4 then least = math.min(least or r[1], r[1]); t = "have " .. compact(least)
        elseif r and col ~= C.lime then bad4 = bad4 or { t, col } end
        if bad4 then t, col = bad4[1], bad4[2] end
      end
      local y = 4 + math.max(1, k - four)
      put(m, 2, y, (" "):rep(w - 2)); put(m, 2, y, fit(commas(each * n) .. " x " .. what, w - #t - 3)); put(m, w - #t, y, t, col)
    end
    local t, col = "Ready: everything is in the ME.", C.lime
    if not v then t, col = "Looking in the ME...", C.lightGray
    elseif lacks then
      t, col = "Not enough: " .. commas(v[1]) .. " of " .. commas(n) .. " possible now.", C.red
      put(m, 2, 9 + low, fit("Short " .. commas(lacks[1]) .. " " .. lacks[2] .. (lacks[3] and " (no pattern)" or ""), w - 2), C.orange)
    elseif maybe then t, col = "OK if the ME can craft the yellow.", C.yellow
    elseif crafts then t = "Ready: the ME can craft the rest." end
    put(m, 2, 8 + low, fit(t, w - 2), col)
    put(m, 2, 10 + low, "How many?", C.lightGray); put(m, 13, 10 + low, commas(n), C.yellow)
    local x = 2
    for _, d in ipairs({ -16, -4, -1, 1, 4, 16 }) do local t = " " .. (d > 0 and "+" or "") .. d .. " "; button(m, hits, x, 12, t, C.gray, "seedamount", n + d); x = x + #t + 1 end
    x = 2
    for _, d in ipairs(s[8] and { 1, 2, 3, 4, 8, 16 } or { 6, 8, 14, 16, 28, 64 }) do local t = " " .. d .. " "; button(m, hits, x, 14, t, d == n and C.green or C.blue, "seedamount", d); x = x + #t + 1 end
    button(m, hits, 2, 16, "   Make " .. commas(n) .. "   ", C.lime, "seedmake", pick, C.black)
    local down = planted[seeds.list[pick][1]] == true
    if not s[8] then button(m, hits, 21, 16, w >= 34 and (down and " Not planted " or " Planted ") or down and " Unplant" or " Planted", down and C.gray or C.green, "seedplanted", pick) end
    if h >= 18 then put(m, 2, 18, fit("Items your seed queue needs are not counted.", w - 2), C.gray) end
    return
  end
  band(m, 3, w, C.gray)
  local list, group = state.queue, seeds.group[name] or 0
  local rows, cut = math.floor((h - 4) / 2), nil
  if mode == "seeds" then rows = h - 4; list = seedRows(group); cut = seedPages(list, rows) end
  local across = math.max(1, math.min(3, math.floor(w / 37)))   -- lists side by side on a wide screen
  local wide = math.floor(w / across)
  local pages = cut and math.ceil(#cut / across) or math.max(1, math.ceil(#list / rows))
  local page = math.max(1, math.min(ui.page[name] or 1, pages))
  ui.page[name], ui.rows[name] = page, rows
  local from = (page - 1) * rows
  if mode == "seeds" then
    local x = 1
    local down = 0
    for _, l in ipairs(seeds.list) do if planted[l[1]] == true then down = down + 1 end end
    for g = 0, PLANTED do
      local t = " " .. (g == 0 and "All" or g == PLANTED and "Planted " .. down or GROUPS[g]) .. " "
      if w < 67 then t = ({ [0] = " All ", " Mats ", " Mobs ", " Etc ", " Augs ", " Awake ", " Planted " .. down .. " " })[g] end
      if w < 48 then t = ({ [0] = " All", " Mat", " Mob", " Etc", " Aug", " Awk", " Planted" })[g] end
      button(m, hits, x, 3, t, g == group and C.green or C.gray, "seedgroup", g); x = x + #t
    end
    if #list == 0 then
      local t = "Nothing matches the search."
      if group == PLANTED then t = ui.search == "" and "No seeds marked as planted yet." or "No planted seed matches the search."
      elseif ui.search == "" then t = "All planted: see the Planted tab"
      elseif #seedRows(PLANTED) > 0 then t = "Already planted: see Planted tab" end
      put(m, 2, 5, fit(t, w - 2), C.yellow)
    end
    for col = 1, across do
      local x0, cw = (col - 1) * wide + 1, col < across and wide - 1 or w - (across - 1) * wide
      local c1 = math.min(cw - 14, 27); local c2 = math.min(cw - 5, c1 + 10)
      for i, at in ipairs(cut[(page - 1) * across + col] or {}) do
        local y = 3 + i
        if type(at) == "string" then
          rowBg = C.blue; put(m, x0, y, (" "):rep(cw))
          put(m, x0 + 1, y, at:upper(), C.yellow); put(m, x0 + c1, y, "CAN MAKE"); put(m, x0 + c2, y, "HAVE")
        else
          local v = seeds.n and seeds.n[at]
          rowBg = i % 2 == 0 and C.brown or nil; put(m, x0, y, (" "):rep(cw))
          put(m, x0 + 1, y, fit(seeds.list[at][2], c1 - 2), TIER[seeds.list[at][3]])
          put(m, x0 + c1, y, v and compact(v[1]) or "-", v and v[1] > 0 and C.lime or C.gray); put(m, x0 + c2, y, v and compact(v[2]) or "-", v and v[2] > 0 and C.lightBlue or C.gray)
          hits[#hits + 1] = { x1 = x0, x2 = x0 + cw - 1, y = y, action = "seedpick", e = at }
        end
      end
    end
  else
    put(m, 2, 3, "SEED QUEUE", C.white, C.gray)
    if #list == 0 then put(m, 2, 5, "Nothing queued.", C.lightGray) end
    for i = 1, math.min(rows, #list - from) do
      local o, y = list[from + i], 2 + i * 2
      local t = commas(o[3]) .. "/" .. commas(o[4])
      stripe(m, i, y, w, 2)
      put(m, 2, y, fit(seedName({ [2] = o[2], [8] = o[8] }), w - #t - 8), TIER[o[7]]); put(m, w - 4 - #t, y, t, o[3] >= o[4] and C.lime or C.white)
      button(m, hits, w - 3, y, " x ", C.red, "seedcmd", { what = "remove", uid = o[1] })
      put(m, 3, y + 1, fit(o[5], w - 4), o[3] >= o[4] and C.lime or o[6] and C.orange or C.lightGray)
    end
  end
  rowBg = nil
  button(m, hits, 2, h, " < ", C.gray, "prev"); put(m, 6, h, page .. "/" .. pages); button(m, hits, 12, h, " > ", C.gray, "next")
  if mode == "seeds" then
    button(m, hits, 16, h, " Queue " .. commas(left) .. todo .. " ", C.green, "seedqueue")
    if w > 48 then searchBox(m, hits, 32, h, w) end
  else
    button(m, hits, 16, h, " All seeds ", C.green, "seeds")
    button(m, hits, 28, h, " Clear ", C.gray, "seedcmd", { what = "clear" })
    if w >= 45 then button(m, hits, 36, h, state.paused and " Resume " or " Pause ", state.paused and C.lime or C.yellow, "seedcmd", { what = "pause", on = not state.paused }, C.black) end
  end
end

------------------------------------------------------------------------------- the fusion page
local FTIER = { C.lightBlue, C.magenta, C.orange, C.red }
local FCOL = { lime = C.lime, yellow = C.yellow, red = C.red }
function drawFusion(m, name, w, h, hits, mode)
  if not fusionUp() then
    put(m, 2, 4, fusion.list and "The fusion computer went quiet." or "No fusion computer found yet.", C.yellow)
    for i, t in ipairs({ seeds.modem and "It is a computer right against the" or "This computer needs a wireless modem too.", "Fusion Crafting Core, running fusion.lua,",
      "with a wireless modem, in a loaded chunk", "and within about 64 blocks (ender modem: any)." }) do put(m, 2, 5 + i, fit(t, w - 2), C.lightGray) end
    if fusion.id then button(m, hits, 2, 11, " Look for another one ", C.gray, "fusionforget") end
    return
  end
  local state = fusion.state or { queue = {}, status = "" }
  if not (ui.message and os.clock() - ui.messageAt < 12) then put(m, 2, 2, fit(state.status, w - 2 - (ui.tight or 0)), state.bad and C.red or C.lightGray) end
  local pick = mode == "fusion" and fusion.pick[name]
  local r = pick and fusion.list[pick]
  if r then
    local n = fusion.amount[name]
    button(m, hits, 2, 3, " < Back ", C.gray, "fusionback"); put(m, 12, 3, fit(r[2], w - 13), FTIER[r[4]])
    local p, y = fusion.plans[r[1] .. " " .. n], 5
    if not p then put(m, 2, y, "Looking in the ME...", C.lightGray); y = y + 1
    else
      for i, l in ipairs(p.rows) do
        rowBg = i % 2 == 0 and C.brown or nil; band(m, y, w)
        put(m, 2, y, fit(commas(l[2]) .. " x " .. l[1], w - #l[3] - 4)); put(m, w - #l[3], y, l[3], FCOL[l[4]]); y = y + 1
      end
      rowBg = nil; y = y + 1
      local tierBad = p.tier and p.need > p.tier
      local room = math.max(1, h - 6 - y - (tierBad and 1 or 0) - (p.have < p.round and 1 or 0))
      if tierBad then put(m, 2, y, fit("Needs " .. fusion.tiers[p.need] .. " injectors. Yours are " .. fusion.tiers[p.tier] .. ".", w - 2), C.red); y = y + 1 end
      if p.have < p.round then put(m, 2, y, fit("Needs " .. p.round .. " injectors. I see " .. p.have .. ".", w - 2), C.red); y = y + 1 end
      if #p.short == 0 then put(m, 2, y, fit(p.maybe and "OK if the ME can craft the yellow." or "Ready: you have all it takes.", w - 2), p.maybe and C.yellow or C.lime); y = y + 1
      else for i = 1, math.min(#p.short, room) do
        put(m, 2, y, fit("Short " .. p.short[i] .. (i == room and #p.short > room and ", and " .. #p.short - room .. " more" or ""), w - 2), C.orange); y = y + 1 end end
    end
    y = math.max(y, math.min(h - 5, 14))
    put(m, 2, y, "How many?", C.lightGray); put(m, 13, y, commas(n), C.yellow)
    if p then local t = compact(p.power) .. " FE"; put(m, w - #t, y, t, C.lightGray) end
    local x = 2
    for _, k in ipairs({ 1, 2, 4, 8, 16 }) do local t = " " .. k * r[5] .. " "; button(m, hits, x, y + 1, t, k * r[5] == n and C.green or C.blue, "fusionamount", k * r[5]); x = x + #t + 1 end
    button(m, hits, 2, y + 3, "   Make " .. commas(n) .. "   ", C.lime, "fusionmake", pick, C.black)
    return
  end
  band(m, 3, w, C.gray)
  local left = #fusion.send > 0 and "+" or ""
  local todo = 0; for _, o in ipairs(state.queue) do todo = todo + math.max(0, o[4] - o[3]) end
  if mode == "fusion" then
    local across = math.max(1, math.min(3, math.floor(w / 37)))
    local wide, rows, find = math.floor(w / across), h - 4, ui.search:lower()
    local cols, col, last = { {} }, nil, nil
    col = cols[1]
    for i, x in ipairs(fusion.list) do if find == "" or x[2]:lower():find(find, 1, true) then
      if #col >= rows or #col > 0 and x[3] ~= last and #col + 2 > rows then col, last = {}, nil; cols[#cols + 1] = col end
      if x[3] ~= last then col[#col + 1] = fusion.groups[x[3]]; last = x[3] end
      col[#col + 1] = i
    end end
    local pages = math.ceil(#cols / across)
    local page = math.max(1, math.min(ui.page[name] or 1, pages))
    ui.page[name], ui.rows[name] = page, rows
    local tx = 2
    put(m, 2, 3, "INJECTORS", C.white, C.gray); tx = 13
    for i, t in ipairs(fusion.tiers) do t = w < 50 and t:sub(1, 4) or " " .. t .. " "
      button(m, hits, tx, 3, t, i == state.tier and C.green or C.gray, "fusioncmd", { what = "tier", tier = i }); tx = tx + #t + 1 end
    if #cols[1] == 0 then put(m, 2, 5, "Nothing matches the search.", C.yellow) end
    for c = 1, across do
      local x0, cw = (c - 1) * wide + 1, c < across and wide - 1 or w - (across - 1) * wide
      local c1 = math.min(cw - 14, 27); local c2 = math.min(cw - 5, c1 + 10)
      for i, at in ipairs(cols[(page - 1) * across + c] or {}) do
        local y = 3 + i
        if type(at) == "string" then
          rowBg = C.blue; put(m, x0, y, (" "):rep(cw))
          put(m, x0 + 1, y, fit(at:upper(), c1 - 2), C.yellow); put(m, x0 + c1, y, "CAN MAKE"); put(m, x0 + c2, y, "HAVE")
        else
          local x, v = fusion.list[at], fusion.n and fusion.n[at]
          rowBg = i % 2 == 0 and C.brown or nil; put(m, x0, y, (" "):rep(cw))
          put(m, x0 + 1, y, fit(x[2], c1 - 2), state.tier and x[4] > state.tier and C.lightGray or FTIER[x[4]])
          put(m, x0 + c1, y, v and compact(v[1]) or "-", v and v[1] > 0 and C.lime or C.gray); put(m, x0 + c2, y, v and compact(v[2]) or "-", v and v[2] > 0 and C.lightBlue or C.gray)
          hits[#hits + 1] = { x1 = x0, x2 = x0 + cw - 1, y = y, action = "fusionpick", e = at }
        end
      end
    end
    rowBg = nil
    button(m, hits, 2, h, " < ", C.gray, "prev"); put(m, 6, h, page .. "/" .. pages); button(m, hits, 12, h, " > ", C.gray, "next")
    button(m, hits, 16, h, " Queue " .. commas(todo) .. left .. " ", C.green, "fusionqueue")
    if w > 48 then searchBox(m, hits, 32, h, w) end
    return
  end
  local list, rows = state.queue, math.floor((h - 4) / 2)
  local pages = math.max(1, math.ceil(#list / rows))
  local page = math.max(1, math.min(ui.page[name] or 1, pages))
  ui.page[name], ui.rows[name] = page, rows
  put(m, 2, 3, "FUSION QUEUE", C.white, C.gray)
  if #list == 0 then put(m, 2, 5, "Nothing queued.", C.lightGray) end
  for i = 1, math.min(rows, #list - (page - 1) * rows) do
    local o, y = list[(page - 1) * rows + i], 2 + i * 2
    local t = commas(o[3]) .. "/" .. commas(o[4])
    stripe(m, i, y, w, 2)
    put(m, 2, y, fit(o[2], w - #t - 8), FTIER[o[7]]); put(m, w - 4 - #t, y, t, o[3] >= o[4] and C.lime or C.white)
    button(m, hits, w - 3, y, " x ", C.red, "fusioncmd", { what = "remove", uid = o[1] })
    put(m, 3, y + 1, fit(o[5], w - 4), o[3] >= o[4] and C.lime or o[6] and C.orange or C.lightGray)
  end
  rowBg = nil
  button(m, hits, 2, h, " < ", C.gray, "prev"); put(m, 6, h, page .. "/" .. pages); button(m, hits, 12, h, " > ", C.gray, "next")
  button(m, hits, 16, h, " All crafts ", C.green, "fusion")
  button(m, hits, 29, h, " Clear ", C.gray, "fusioncmd", { what = "clear" })
  if w >= 46 then button(m, hits, 37, h, state.paused and " Resume " or " Pause ", state.paused and C.lime or C.yellow, "fusioncmd", { what = "pause", on = not state.paused }, C.black) end
end

------------------------------------------------------------------------------- the modules page
-- Every Draconic Evolution module and what it is made of (from the mod's own recipes). @ = a module, de: = Draconic Evolution,
-- ! = a potion and !! = a splash potion. The potions are brewed 3 at a time in Industrial Foregoing Potion Brewers.
mods.list = {
  { 1, "de:module_core", "Module Core", "4*iron_ingot 2*redstone 2*gold_ingot 1*de:draconium_ingot" },
  { 1, "@draconium_damage", "Damage Module", "2*iron_ingot 2*!strength 2*gold_ingot 2*glowstone_dust 1*de:module_core" },
  { 1, "@draconium_speed", "Speed Module", "4*iron_ingot 2*!swiftness 2*clock 1*de:module_core" },
  { 1, "@draconium_aoe", "AOE Module", "4*piston 2*de:draconium_ingot 2*de:draconium_core 1*de:module_core" },
  { 1, "@draconium_energy", "Energy Module", "6*redstone_block 2*iron_ingot 1*de:module_core" },
  { 1, "@draconium_jump", "Jump Module", "2*iron_ingot 2*!leaping 2*gold_ingot 2*glowstone_dust 1*de:module_core" },
  { 1, "@draconium_auto_feed", "Auto Feed Module", "4*iron_ingot 1*golden_apple 2*cookie 1*de:module_core 1*de:draconium_core" },
  { 2, "@wyvern_damage", "Wyvern Damage Module", "4*de:draconium_ingot 2*!strong_strength 2*@draconium_damage 1*de:draconium_core" },
  { 2, "@wyvern_speed", "Wyvern Speed Module", "6*de:draconium_ingot 2*@draconium_speed 1*de:draconium_core" },
  { 2, "@wyvern_aoe", "Wyvern AOE Module", "4*de:draconium_ingot 2*netherite_scrap 2*@draconium_aoe 1*de:wyvern_core" },
  { 2, "@wyvern_energy", "Wyvern Energy Module", "6*de:draconium_ingot 2*@draconium_energy 1*de:draconium_core" },
  { 2, "@wyvern_energy_link", "Wireless Energy Link", "4*de:draconium_ingot 1*end_crystal 2*de:basic_wireless_crystal 1*de:module_core 1*de:wyvern_core" },
  { 2, "@wyvern_shield_capacity", "Wyvern Shield Capacity Module", "4*de:draconium_ingot 2*netherite_scrap 2*glowstone_dust 1*de:module_core" },
  { 2, "@wyvern_large_shield_capacity", "Wyvern Large Shield Capacity Module", "5*@wyvern_shield_capacity 4*de:draconium_core" },
  { 2, "@wyvern_shield_recovery", "Wyvern Shield Recovery Module", "4*de:draconium_ingot 2*netherite_scrap 2*redstone 1*de:module_core" },
  { 2, "@wyvern_shield_control", "Wyvern Shield Control Module", "4*diamond 1*de:dragon_heart 2*de:wyvern_core 1*de:module_core 1*de:particle_generator" },
  { 2, "@wyvern_flight", "Wyvern Flight Module", "4*de:draconium_ingot 1*elytra 2*de:draconium_core 1*de:module_core 1*firework_rocket" },
  { 2, "@wyvern_jump", "Wyvern Jump Module", "4*de:draconium_ingot 2*!strong_leaping 2*@draconium_jump 1*de:draconium_core" },
  { 2, "@wyvern_undying", "Wyvern Undying Module", "4*de:draconium_ingot 1*totem_of_undying 2*de:draconium_core 1*de:module_core 1*@wyvern_shield_capacity" },
  { 2, "@wyvern_auto_feed", "Wyvern Auto Feed Module", "4*de:draconium_ingot 2*cookie 2*de:draconium_core 1*@draconium_auto_feed" },
  { 2, "@wyvern_ender_collection", "Ender Collection Module", "4*ender_eye 1*de:draconium_core 2*de:draconium_ingot 1*de:module_core 1*ender_chest" },
  { 2, "@wyvern_tree_harvest", "Wyvern Tree Harvester", "4*de:draconium_ingot 2*diamond_axe 2*de:draconium_core 1*de:module_core" },
  { 2, "@wyvern_proj_damage", "Wyvern Projectile Damage Module", "4*de:draconium_ingot 1*!!strong_strength 2*de:draconium_core 1*de:module_core 1*arrow" },
  { 2, "@wyvern_proj_velocity", "Wyvern Projectile Velocity Module", "4*de:draconium_ingot 1*!!strong_swiftness 2*de:draconium_core 1*de:module_core 1*arrow" },
  { 2, "@wyvern_proj_accuracy", "Wyvern Projectile Accuracy Module", "4*de:draconium_ingot 1*target 2*de:draconium_core 1*de:module_core 1*arrow" },
  { 2, "@wyvern_proj_penetration", "Wyvern Projectile Penetration Module", "4*de:draconium_ingot 1*shield 2*de:draconium_core 1*de:module_core 1*arrow" },
  { 2, "@wyvern_proj_grav_comp", "Wyvern Projectile Gravity Compensation Module", "4*de:draconium_ingot 1*!!long_slow_falling 2*de:draconium_core 1*de:module_core 1*arrow" },
  { 2, "@wyvern_aqua_adapt", "Aqua Adept Module", "4*de:draconium_ingot 1*heart_of_the_sea 2*de:draconium_core 1*de:module_core 1*iron_pickaxe" },
  { 2, "@wyvern_auto_fire", "Auto Fire Module", "4*de:draconium_ingot 1*clock 2*de:draconium_core 1*de:module_core 1*bow" },
  { 2, "@wyvern_hill_step", "Hill Step Module", "3*de:draconium_ingot 1*golden_boots 2*de:draconium_core 1*de:module_core 2*piston" },
  { 2, "@wyvern_junk_filter", "Selective Incineration Module", "4*de:draconium_ingot 1*lava_bucket 2*de:draconium_core 1*de:module_core 1*redstone" },
  { 2, "@wyvern_mining_stability", "Mining Stabilizer Module", "4*de:draconium_ingot 1*phantom_membrane 2*de:draconium_core 1*de:module_core 1*golden_pickaxe" },
  { 2, "@wyvern_night_vision", "Night Vision Module", "4*de:draconium_ingot 2*!night_vision 2*de:draconium_core 1*de:module_core" },
  { 3, "@draconic_damage", "Draconic Damage Module", "4*de:awakened_draconium_nugget 2*dragon_breath 2*@wyvern_damage 1*de:wyvern_core" },
  { 3, "@draconic_speed", "Draconic Speed Module", "6*de:awakened_draconium_nugget 2*@wyvern_speed 1*de:wyvern_core" },
  { 3, "@draconic_aoe", "Draconic AOE Module", "4*netherite_ingot 2*de:awakened_draconium_ingot 2*@wyvern_aoe 1*de:awakened_core" },
  { 3, "@draconic_energy", "Draconic Energy Module", "6*de:awakened_draconium_nugget 2*@wyvern_energy 1*de:wyvern_core" },
  { 3, "@draconic_energy_link", "Quantum Energy Tunnel", "4*de:awakened_draconium_ingot 1*end_crystal 2*de:wyvern_wireless_crystal 1*@wyvern_energy_link 1*de:awakened_core" },
  { 3, "@draconic_shield_capacity", "Draconic Shield Capacity Module", "4*netherite_ingot 1*de:draconium_core 2*de:awakened_draconium_ingot 1*@wyvern_shield_capacity 1*de:wyvern_core" },
  { 3, "@draconic_large_shield_capacity", "Draconic Large Shield Capacity Module", "5*@draconic_shield_capacity 4*de:draconium_core" },
  { 3, "@draconic_shield_recovery", "Draconic Shield Recovery Module", "4*netherite_ingot 1*de:draconium_core 2*de:awakened_draconium_ingot 1*@wyvern_shield_recovery 1*de:wyvern_core" },
  { 3, "@draconic_shield_control", "Draconic Shield Control Module", "4*emerald 2*netherite_ingot 2*de:awakened_core 1*@wyvern_shield_control" },
  { 3, "@draconic_flight", "Draconic Flight Module", "4*de:awakened_draconium_ingot 1*!slow_falling 2*de:wyvern_core 1*@wyvern_flight 1*firework_rocket" },
  { 3, "@draconic_jump", "Draconic Jump Module", "6*de:awakened_draconium_nugget 2*@wyvern_jump 1*de:wyvern_core" },
  { 3, "@draconic_undying", "Draconic Undying Module", "4*de:awakened_draconium_ingot 1*!strong_healing 2*de:wyvern_core 1*@wyvern_undying 1*@draconic_shield_capacity" },
  { 3, "@draconic_auto_feed", "Draconic Auto Feed Module", "4*de:awakened_draconium_nugget 2*cookie 2*de:draconium_core 1*@wyvern_auto_feed" },
  { 3, "@draconic_ender_collection", "Filterable Ender Collection Module", "4*de:awakened_draconium_nugget 1*de:draconium_core 2*comparator 1*@wyvern_ender_collection 1*chest" },
  { 3, "@draconic_tree_harvest", "Draconic Forest Reduction Assistant", "4*de:awakened_draconium_ingot 1*de:draconium_core 2*netherite_ingot 1*@wyvern_tree_harvest 1*de:wyvern_core" },
  { 3, "@draconic_proj_damage", "Draconic Projectile Damage Module", "6*de:awakened_draconium_nugget 2*@wyvern_proj_damage 1*de:wyvern_core" },
  { 3, "@draconic_proj_velocity", "Draconic Projectile Velocity Module", "6*de:awakened_draconium_nugget 2*@wyvern_proj_velocity 1*de:wyvern_core" },
  { 3, "@draconic_proj_accuracy", "Draconic Projectile Accuracy Module", "6*de:awakened_draconium_nugget 2*@wyvern_proj_accuracy 1*de:wyvern_core" },
  { 3, "@draconic_proj_penetration", "Draconic Projectile Penetration Module", "6*de:awakened_draconium_nugget 2*@wyvern_proj_penetration 1*de:wyvern_core" },
  { 3, "@draconic_proj_grav_comp", "Draconic Projectile Gravity Compensation Module", "6*de:awakened_draconium_nugget 2*@wyvern_proj_grav_comp 1*de:wyvern_core" },
  { 3, "@draconic_proj_anti_immune", "Projectile Immunity Cancellation Module", "4*de:awakened_draconium_nugget 1*wither_skeleton_skull 2*de:wyvern_core 1*de:module_core 1*ender_pearl" },
  { 4, "@chaotic_damage", "Chaotic Damage Module", "6*de:medium_chaos_frag 2*@draconic_damage 1*de:awakened_core" },
  { 4, "@chaotic_speed", "Chaotic Speed Module", "6*de:medium_chaos_frag 2*@draconic_speed 1*de:awakened_core" },
  { 4, "@chaotic_aoe", "Chaotic AOE Module", "4*netherite_ingot 2*de:awakened_draconium_ingot 2*@draconic_aoe 1*de:chaotic_core" },
  { 4, "@chaotic_energy", "Chaotic Energy Module", "6*de:medium_chaos_frag 2*@draconic_energy 1*de:awakened_core" },
  { 4, "@chaotic_energy_link", "Chaos-Entangled Quantum Energy Tunnel", "4*netherite_ingot 1*end_crystal 2*de:draconic_wireless_crystal 1*@draconic_energy_link 1*de:chaotic_core" },
  { 4, "@chaotic_shield_capacity", "Chaotic Shield Capacity Module", "4*de:awakened_draconium_ingot 1*de:wyvern_core 2*de:large_chaos_frag 1*@draconic_shield_capacity 1*de:awakened_core" },
  { 4, "@chaotic_large_shield_capacity", "Chaotic Large Shield Capacity Module", "5*@chaotic_shield_capacity 4*de:draconium_core" },
  { 4, "@chaotic_shield_recovery", "Chaotic Shield Recovery Module", "4*de:awakened_draconium_ingot 1*de:wyvern_core 2*de:large_chaos_frag 1*@draconic_shield_recovery 1*de:awakened_core" },
  { 4, "@chaotic_shield_control", "Chaotic Shield Control Module", "4*nether_star 2*netherite_ingot 2*de:chaotic_core 1*@draconic_shield_control" },
  { 4, "@chaotic_flight", "Chaotic Flight Module", "4*!strong_swiftness 2*de:large_chaos_frag 2*de:awakened_core 1*@draconic_flight" },
  { 4, "@chaotic_jump", "Chaotic Jump Module", "6*de:medium_chaos_frag 2*@draconic_jump 1*de:awakened_core" },
  { 4, "@chaotic_undying", "Chaotic Undying Module", "4*de:medium_chaos_frag 1*enchanted_golden_apple 2*de:awakened_core 1*@draconic_undying 1*@chaotic_shield_capacity" },
  { 4, "@chaotic_tree_harvest", "Chaotic Deforestation Module", "4*netherite_ingot 1*de:draconium_core 2*de:large_chaos_frag 1*@draconic_tree_harvest 1*de:awakened_core" },
  { 4, "@chaotic_proj_damage", "Chaotic Projectile Damage Module", "6*de:medium_chaos_frag 2*@draconic_proj_damage 1*de:awakened_core" },
  { 4, "@chaotic_proj_velocity", "Chaotic Projectile Velocity Module", "6*de:medium_chaos_frag 2*@draconic_proj_velocity 1*de:awakened_core" },
  { 4, "@chaotic_proj_accuracy", "Chaotic Projectile Accuracy Module", "6*de:medium_chaos_frag 2*@draconic_proj_accuracy 1*de:awakened_core" },
  { 4, "@chaotic_proj_penetration", "Chaotic Projectile Penetration Module", "6*de:medium_chaos_frag 2*@draconic_proj_penetration 1*de:awakened_core" },
  { 4, "@chaotic_proj_grav_comp", "Chaotic Projectile Gravity Compensation Module", "6*de:medium_chaos_frag 2*@draconic_proj_grav_comp 1*de:awakened_core" },
  { 5, "!swiftness", "Swiftness", "3*glass_bottle 1*nether_wart 1*sugar" },
  { 5, "!strong_swiftness", "Swiftness II", "3*glass_bottle 1*nether_wart 1*sugar 1*glowstone_dust" },
  { 5, "!!strong_swiftness", "Splash Swiftness II", "3*glass_bottle 1*nether_wart 1*sugar 1*glowstone_dust 1*gunpowder" },
  { 5, "!strength", "Strength", "3*glass_bottle 1*nether_wart 1*blaze_powder" },
  { 5, "!strong_strength", "Strength II", "3*glass_bottle 1*nether_wart 1*blaze_powder 1*glowstone_dust" },
  { 5, "!!strong_strength", "Splash Strength II", "3*glass_bottle 1*nether_wart 1*blaze_powder 1*glowstone_dust 1*gunpowder" },
  { 5, "!leaping", "Leaping", "3*glass_bottle 1*nether_wart 1*rabbit_foot" },
  { 5, "!strong_leaping", "Leaping II", "3*glass_bottle 1*nether_wart 1*rabbit_foot 1*glowstone_dust" },
  { 5, "!slow_falling", "Slow Falling", "3*glass_bottle 1*nether_wart 1*phantom_membrane" },
  { 5, "!!long_slow_falling", "Splash Slow Fall 4m", "3*glass_bottle 1*nether_wart 1*phantom_membrane 1*redstone 1*gunpowder" },
  { 5, "!night_vision", "Night Vision", "3*glass_bottle 1*nether_wart 1*golden_carrot" },
  { 5, "!strong_healing", "Healing II", "3*glass_bottle 1*nether_wart 1*glistering_melon_slice 1*glowstone_dust" },
  -- not for a module: 4x XP for 2 minutes, and level IV: 16x for 1 minute
  { 5, "!apothic_attributes:knowledge", "Ancient Knowledge", "3*glass_bottle 1*nether_wart 1*experience_bottle" },
  { 5, "!apothic_attributes:strong_knowledge", "Ancient Knowledge IV", "3*glass_bottle 1*nether_wart 2*experience_bottle" },
}
mods.groups = { "Draconium", "Wyvern", "Draconic", "Chaotic", "Potions" }
mods.nopat = 6                              -- the tab with everything that has no pattern in the ME yet
mods.at, mods.group, mods.pick, mods.amount = {}, {}, {}, {}
mods.orders = {}                            -- { key, name, nbt, label, n, going, touched }: made once, then gone from the list
do
  local SHORT = { energy_link = "Energy Link", tree_harvest = "Tree Harvest", proj_anti_immune = "Proj. Anti-Immune", ender_collection = "Ender Collection",
    junk_filter = "Junk Filter", mining_stability = "Mining Stabilizer", large_shield_capacity = "Large Shield Cap.", shield_capacity = "Shield Capacity" }
  for i, x in ipairs(mods.list) do
    mods.at[x[2]] = i
    local parts = {}
    for n, id in x[4]:gmatch("(%d+)%*(%S+)") do parts[#parts + 1] = { id, tonumber(n) } end
    x.parts, x.yield = parts, x[1] == 5 and 3 or 1
    x.short = SHORT[x[2]:match("^@%a-_(.*)") or ""] or x[3]:gsub(" Module$", ""):gsub("^" .. mods.groups[x[1]] .. " ", ""):gsub("Projectile", "Proj."):gsub("Compensation", "Comp.")
    if x[1] == 5 then x[3] = "Potion of " .. x[3]; if x[2]:sub(1, 2) == "!!" then x[3] = "Splash Potion of " .. x.short:gsub("^Splash ", ""):gsub("Slow Fall 4m", "Slow Falling (4 min)") end end
  end
end
function mods.full(id)                      -- the short ids above, written out
  if id:sub(1, 1) == "!" then return id end
  return (id:gsub("^@", "draconicevolution:item_"):gsub("^de:", "draconicevolution:"):gsub("^([^:]+)$", "minecraft:%1"))
end
function mods.called(id)
  local x = mods.list[mods.at[id]]
  if x then return x[3] end
  local full = mods.full(id)
  local it = mods.can[full] or mods.seen[full] or fusion.by and fusion.by[full]
  return it and it.label or (id:gsub("^.*:", ""):gsub("_", " "):gsub("(%a)(%a*)", function(a, b) return a:upper() .. b end))
end
-- what the ME holds and can craft, by the ids used here; made again after every look at the ME
-- a module that was in armor, or an energy crystal that was placed once, keeps data: recipes take it all the same, so it counts
function mods.any(name) return name:find("^draconicevolution:item_") or name:find("^draconicevolution:[%w_]+_crystal$") end
function mods.id(it) return it.pot or it.nbt and not mods.any(it.name) and it.key or it.name end
function mods.exact(it, e)                   -- the ME misses something it has in another version: the pattern to change
  local id = mods.id(it)
  if not mods.any(id) or not all then return end
  mods.look()                              -- nobody may have opened the Modules page yet
  if (mods.have[id] or 0) < it.count then return end
  if e.id and mods.at[e.id] then mods.plan(mods.at[e.id], 1) end      -- has the patterns on the way read, to name the one
  for full, x in pairs(mods.recipes) do if x.odd and x.odd[id] then return mods.called(full) .. " pattern: turn Substitutions ON" end end
  return it.label .. ": turn Substitutions ON in its patterns"
end
function mods.look()
  if mods.from == can and mods.all == all then return end
  local fus = fusionUp() and fusion.state and tostring(fusion.state.tier) .. " " .. tostring(fusion.state.injectors)
  local fresh, n = mods.all ~= all or fus ~= mods.fus, 0        -- counted again once a minute, or when a pattern came or went: it is a lot of sums
  mods.fus = fus
  mods.from, mods.all, mods.can, mods.have, mods.seen, mods.used = can, all, {}, {}, {}, {}
  for _, l in ipairs({ all or {}, can }) do for _, it in pairs(l) do
    local id = mods.id(it)
    if l == can then
      if not mods.can[id] or (it.nbt or "") == "" then mods.can[id] = it end      -- the plain one, when there are more
      mods.have[id] = math.max(mods.have[id] or 0, it.count)
    else
      mods.have[id], mods.seen[id] = (mods.have[id] or 0) + it.count, it
      if it.nbt and it.nbt ~= "" and id == it.name then mods.used[id] = (mods.used[id] or 0) + it.count end
    end
  end end
  for _ in pairs(can) do n = n + 1 end
  if fresh or n ~= mods.kinds then mods.n, mods.kinds = {}, n end
end
-- What a part is made of, read from its pattern in the ME: { y = how many one craft gives, p = { { id, n }, ... } }.
-- One pattern is asked for at a time, only for parts that ran short, and kept on disk for a day: the bridge writes a
-- warning in the server's log for every ingredient it reads.
mods.recipes, mods.want = load("stockkeep.recipes"), {}
for full, x in pairs(mods.recipes) do for _, q in ipairs(x.p or {}) do        -- read by v1.31 or older, which told the versions apart
  if mods.any(q[1]:match("^(.*)|") or "") then mods.recipes[full] = nil; break end
end end
function mods.recipe(full)
  local x = mods.recipes[full]
  local age = x and os.epoch("utc") - (x.at or 0)
  if (not x or age < 0 or age > (x.p and 86400000 or 600000)) and not mods.want[full] then mods.want[full] = true; mods.want[#mods.want + 1] = full end
  return x and x.p and x
end
function mods.read(full)
  local it = mods.can[full]
  local t = it and ask("getPatterns", { output = { name = it.name, nbtHash = it.nbt or "" } })
  local x = { at = os.epoch("utc") }
  if type(t) == "table" and type(t.inputs) == "table" then
    local p, n, y, odd = {}, {}, 0, nil
    for _, i in pairs(t.inputs) do
      local a, back = type(i) == "table" and i.primaryInput, type(i) == "table" and i.remaining
      if type(a) == "table" and a.name and a.maxStackSize then          -- fluids are not counted: they are taken as there
        a = clean(a)
        if not (type(back) == "table" and back.name == a.name) then      -- a tool that comes back is not used up
          local id = mods.id(a)
          n[id] = (n[id] or 0) + math.max(1, a.count) * (tonumber(i.multiplier) or 1)
          if (a.nbt or "") ~= "" and id == a.name then odd = odd or {}; odd[id] = true end
        end
      end
    end
    for id, c in pairs(n) do p[#p + 1] = { id, c } end
    table.sort(p, function(a, b) return a[1] < b[1] end)
    for _, o in pairs(type(t.outputs) == "table" and t.outputs or { t.primaryOutput }) do
      if type(o) == "table" and o.name then o = clean(o); if mods.id(o) == full then y = y + o.count end end
    end
    if y > 0 then x.y, x.p, x.odd = y, p, odd end
  end
  mods.recipes[full] = x
  for _, q in ipairs(x.p or {}) do if mods.can[q[1]] and not mods.at[q[1]] and not mods.recipes[q[1]] then mods.recipe(q[1]) end end
end
function mods.learn()                        -- a few at a time, so the rest of the work goes on
  if not mods.want[1] then return end
  for _ = 1, 20 do
    local full = table.remove(mods.want, 1)
    if not full then break end
    mods.want[full] = nil; mods.read(full)
  end
  mods.n = {}; save("stockkeep.recipes", mods.recipes)
end
-- take n of something: from the stock, else crafted, else what that is made of is crafted too, and so on.
-- bad = what is short, maybe = the ME can craft it but its pattern has not been read
function mods.take(id, n, r, deep)
  if r.quick and r.bad[1] then return end    -- one thing short is all the count wants to know
  local full = mods.full(id)
  local have = r.stock[full] or mods.have[full] or 0
  local got = math.min(n, have)
  r.stock[full] = have - got
  n = n - got
  if n <= 0 then return end
  local x = mods.list[mods.at[id]]
  local able, fuse = mods.can[full], mods.fuses(full)
  local brewed = not able and mods.brews(id)
  if able and not x then x = mods.recipe(full); if not x then r.maybe[id] = (r.maybe[id] or 0) + n; r.unsure = true; return end end
  -- the ME goes first, unless that comes back to what is being made: awakened ingots out of blocks out of ingots
  if able and fuse then for _, p in ipairs(x.p or {}) do if r.path[p[1]] then able = nil end end end
  if able or brewed then fuse = nil end
  if fuse then x = fuse end
  r.steps = (r.steps or 0) + 1
  if not able and not brewed and not fuse or r.path[full] or deep > 20 or r.steps > 2000 then      -- path: ingots out of blocks out of ingots
    if not r.bad[id] then r.bad[#r.bad + 1] = id end
    r.bad[id] = (r.bad[id] or 0) + n
    return
  end
  if brewed then r.brew[id] = (r.brew[id] or 0) + n; end
  local y = x.yield or x.y
  local times = math.ceil(n / y)
  local inside = r.inside
  if fuse then if not inside then r.fuse[full] = (r.fuse[full] or 0) + times * y end; r.inside = true end      -- what goes into a fusion craft the fusion computer sees to
  r.path[full] = true
  for _, p in ipairs(x.parts or x.p) do mods.take(p[1], p[2] * times, r, deep + 1) end
  r.path[full], r.inside = nil, inside
  r.stock[full] = r.stock[full] + times * y - n
end
function mods.try(parts, times, quick)
  local r = { stock = {}, bad = {}, maybe = {}, path = {}, brew = {}, fuse = {}, quick = quick }
  for _, p in ipairs(parts) do mods.take(p[1], p[2] * times, r, 1) end
  return r
end
function mods.plan(i, n) local x = mods.list[i]; return mods.try(x.parts, math.ceil(n / x.yield)) end   -- what n more would take (the ones already there are not counted)
function mods.makes(i)                      -- how many, and whether a pattern still to be read may make it more
  local v = mods.n[i]
  if v then return v[1], v[2] end
  local x, unsure = mods.list[i], false
  local function ok(times) local r = mods.try(x.parts, times, true); if r.unsure and not r.bad[1] then unsure = true end; return not r.bad[1] and not r.unsure end
  local lo, hi = 0, 1
  while hi <= 1024 and ok(hi) do lo, hi = hi, hi * 2 end
  while hi - lo > 1 do local mid = math.floor((lo + hi) / 2); if ok(mid) then lo = mid else hi = mid end end
  mods.n[i] = { lo * x.yield, unsure }
  return lo * x.yield, unsure
end
function mods.pattern(i) return mods.can[mods.full(mods.list[i][2])] end
function mods.able(i) return mods.pattern(i) or mods.brews(mods.list[i][2]) end
function mods.save() save("stockkeep.orders", mods.orders) end
function mods.order(i, n)
  local it = mods.pattern(i)
  if not it then return end
  mods.uid = (mods.uid or 0) + 1
  mods.orders[#mods.orders + 1] = { key = "order " .. mods.uid .. " " .. it.key, craft = it.key, name = it.name, nbt = it.nbt, label = mods.list[i][3], n = n, id = mods.list[i][2], sent = {} }
  mods.save(); log("ordered " .. n .. " " .. mods.list[i][3])
end
function mods.unfuse(e)
  if e.fused and fusionUp() then fusionCmd({ what = "cancel", tag = e.tag .. "#" .. e.fused }) end
  e.fused = nil
end
function mods.drop(e)
  for j, o in ipairs(mods.orders) do if o == e then table.remove(mods.orders, j); break end end
  if e.tag and mods.brew.id then mods.brew.cmd({ what = "cancel", tag = e.tag }) end
  mods.unfuse(e)
  state[e.key] = nil; mods.save()
end
-- the cores an order is short of, fused first: true while it has to wait for them. One batch at a time: when the
-- fusion computer is through with it and the ME has been counted again, what is still short goes in the next one
function mods.melts(e, r, now)
  local s, tag = st(e), e.fused and e.tag .. "#" .. e.fused
  if e.fused then
    local open
    for _, o in ipairs(fusion.state and fusion.state.queue or {}) do if o[8] == tag and o[3] < o[4] then open = open or o end end
    for _, c in ipairs(fusion.send) do if c.tag == tag then open = open or true end end
    if open and not next(r.fuse) and not r.bad[1] then return false end      -- there are enough now: no need to wait for the rest
    if open or not next(r.fuse) and r.bad[1] then
      s.counted = nil
      if not fusionUp() then set(e, "the fusion computer went quiet", C.orange); return true end
      if open == true then set(e, "sent to fusion", C.yellow); return true end
      if open then
        if fusion.state.paused then set(e, "fusion is paused", C.orange)
        else set(e, (open[6] and "fusion: " .. open[5] or "fusing " .. commas(open[3]) .. "/" .. commas(open[4]) .. " " .. open[2]), open[6] and C.orange or C.yellow) end
        return true
      end
    end
  end
  if not next(r.fuse) then return false end
  s.counted = s.counted or now
  if lastAll <= s.counted then set(e, "counting the ME", C.lightGray); if now - lastAll > 5 then lastAll = -1e9 end; return true end
  if r.bad[1] then return false end
  if (e.fused or 0) >= 3 then set(e, "still short after fusing 3 times", C.red); return true end
  local n = (e.fused or 0) + 1
  if e.fused then fusionCmd({ what = "cancel", tag = tag }) end
  e.fused, s.counted = n, nil
  for full, c in pairs(r.fuse) do
    fusionCmd({ what = "add", id = fusion.by[full].id, n = math.min(9999, c), tag = e.tag .. "#" .. n })
    log("fusing " .. c .. " " .. fusion.by[full].label .. " for " .. e.label)
  end
  mods.save(); set(e, "sent to fusion", C.yellow)
  return true
end
-- the potions and cores an order is short of come first: true while it has to wait for them
function mods.waits(e, now)
  local i = e.id and mods.at[e.id]
  if not i or not mods.brew.id and not fusion.id then return false end
  if not all then set(e, "looking in the ME", C.lightGray); return true end
  mods.look()
  local r = mods.plan(i, e.n)
  if not next(r.brew) and not next(r.fuse) and not e.fused then return false end
  e.tag = e.tag or ("%.0f"):format(os.epoch("utc")) .. " " .. e.key
  local melting = mods.melts(e, r, now)
  if melting then lastAll = math.min(lastAll, now - CFG.listAll + 20) end
  if r.bad[1] and not melting then
    if not next(r.brew) and not next(r.fuse) then return false end
    set(e, "short " .. commas(r.bad[r.bad[1]]) .. " " .. mods.called(r.bad[1]), C.red); return true
  end
  if not next(r.brew) then
    if not melting then mods.unfuse(e) end
    return melting
  end
  if r.bad[1] then return true end
  e.sent = e.sent or {}
  local what
  for id, n in pairs(r.brew) do
    what = what or commas(n) .. " " .. mods.called(id)
    if not e.sent[id] or now < e.sent[id] or now - e.sent[id] > 900 then     -- told once; again if nothing came of it
      e.sent[id] = now; mods.brew.cmd({ what = "order", id = id, n = n, tag = e.tag }); mods.save()
    end
  end
  set(e, "brewing " .. what, C.yellow); lastAll = math.min(lastAll, now - CFG.listAll + 20)      -- look in the ME a bit more often
  return true
end
-- hand the orders to the ME, one craft each; the ME makes the lower modules and potions itself
function mods.work(now, crafting, room)
  ui.orders = #mods.orders > 0            -- the whole ME is listed while something is ordered
  for j = #mods.orders, 1, -1 do
    local e = mods.orders[j]; local s = st(e)
    if e.going then
      if crafting[e.craft] then s.seen, s.gone = true, nil; set(e, "crafting", C.yellow)
      else s.gone = (s.gone or 0) + 1; if s.gone >= 2 then log("done: " .. e.n .. " " .. e.label); mods.drop(e) end end
    end
  end
  for _, e in ipairs(mods.orders) do
    local s = st(e)
    if e.going then
    elseif s.jobId then
      if now - s.asked0 > CFG.calcWait then setback(e, "the ME didn't answer", false) end
    elseif now - started < CFG.startWait then set(e, "starting up", C.lightGray)
    elseif not can[e.craft] then set(e, "no pattern in the ME", C.red)
    elseif now < (s.tryAfter or 0) then
    elseif mods.waits(e, now) then
    elseif room <= 0 then set(e, "waiting for a CPU", C.lightGray)
    else
      s.asked = e.n
      local job, why = ask("craftItem", { name = e.name, nbtHash = e.nbt or "", count = e.n })
      if type(job) == "table" and job.getId then
        s.job, s.jobId, s.asked0 = job, job.getId(), now; room = room - 1; set(e, "planning...", C.lightGray)
      else setback(e, tostring(why or "refused"):lower():gsub("_", " "), false) end
    end
  end
  return room
end
function mods.draw(m, name, w, h, hits, mode)
  if not all then put(m, 2, 4, fit("Counting the ME, this takes a moment.", w - 2), C.yellow); return end
  mods.look()
  local pick = mode == "modules" and mods.pick[name]
  if pick then
    local x, n, it = mods.list[pick], mods.amount[name], mods.pattern(pick)
    local pot = mods.brews(x[2]) and mods.brew.state.pots[x[2]]
    button(m, hits, 2, 3, " < Back ", C.gray, "modback"); put(m, 12, 3, fit(x[3], w - 13), C.yellow)
    local many, more = mods.makes(pick)
    local t = "In the ME: " .. commas(mods.have[mods.full(x[2])] or 0)
    put(m, 2, 4, t, C.lightBlue); put(m, #t + 5, 4, "Can make: " .. commas(many) .. (more and "+" or ""), many > 0 and C.lime or C.lightGray)
    local r, y, worn = mods.plan(pick, n), 6, nil
    for i, p in ipairs(x.parts) do
      local need, have = p[2] * math.ceil(n / x.yield), mods.have[mods.full(p[1])] or 0
      local t, col = "have " .. compact(have), C.lime
      if have < need then
        local one = mods.try({ { p[1], need } }, 1)
        local full = mods.full(p[1])
        if not mods.can[full] and not mods.brews(p[1]) and not mods.fuses(full) then t, col = "short " .. commas(need - have) .. mods.whyNot(full), C.red
        elseif one.bad[1] then t, col = "short " .. commas(need - have), C.red
        else t, col = (one.brew[p[1]] and "brews " or one.fuse[full] and "fuses " or "ME crafts ") .. commas(need - have), one.unsure and C.yellow or C.lime end
      end
      rowBg = i % 2 == 0 and C.brown or nil; band(m, y, w)
      put(m, 2, y, fit(commas(need) .. " x " .. mods.called(p[1]), w - #t - 4)); put(m, w - #t, y, t, col); y = y + 1
      local used = mods.used[mods.full(p[1])] or 0
      if used > 0 and need > have - used then worn = used end
    end
    rowBg = nil; y = y + 1
    if worn then put(m, 2, y, fit(commas(worn) .. " charged/used: pattern needs Substitutions ON", w - 2), C.yellow); y = y + 1 end
    if pot then
      put(m, 2, y, fit("Brewer: keeps " .. commas(pot[2]) .. (pot[3] ~= "" and ", " .. pot[3] or "") .. (pot[5] > 0 and ", " .. commas(pot[5]) .. " ordered" or ""), w - 2), pot[4] and C.orange or C.lightBlue); y = y + 1
    elseif not it then put(m, 2, y, fit(x[1] == 5 and "No brewer heard and no pattern in the ME." or "No pattern for this one in the ME yet.", w - 2), C.red); y = y + 1 end
    if not r.bad[1] then
      if it or pot then put(m, 2, y, fit(r.unsure and "Still reading the patterns of the yellow ones." or next(r.brew) and "Ready: the potions are brewed first." or next(r.fuse) and "Ready: the cores are fused first." or r.steps and "Ready: the ME crafts what is missing." or "Ready: the ME has all it takes.", w - 2), r.unsure and C.yellow or C.lime) end; y = y + 1
    else
      local room = math.max(1, h - 6 - y)
      for i = 1, math.min(#r.bad, room) do
        local id = r.bad[i]
        put(m, 2, y, fit("Short " .. commas(r.bad[id]) .. " " .. mods.called(id) .. (i == room and #r.bad > room and ", and " .. #r.bad - room .. " more" or ""), w - 2), C.orange); y = y + 1
      end
    end
    y = math.max(y + 1, math.min(h - 5, 16))
    if y > h - 3 then y = h - 3 end
    put(m, 2, y, "How many?", C.lightGray); put(m, 13, y, commas(n), C.yellow)
    local bx = 2
    for _, d in ipairs({ -1, 1, 5, 10 }) do local t = " " .. (d > 0 and "+" or "") .. d * x.yield .. " "; button(m, hits, bx, y + 1, t, C.gray, "modamount", n + d * x.yield); bx = bx + #t + 1 end
    bx = bx + 1
    for _, k in ipairs({ 1, 2, 4, 8, 16 }) do local t = " " .. k * x.yield .. " "
      if bx + #t <= w then button(m, hits, bx, y + 1, t, k * x.yield == n and C.green or C.blue, "modamount", k * x.yield) end; bx = bx + #t + 1 end
    if it or pot then
      button(m, hits, 2, y + 3, "   Make " .. commas(n) .. "   ", C.lime, "modmake", pick, C.black)
      if pot then button(m, hits, 18, y + 3, " Keep " .. commas(n) .. " ", C.gray, "modkeep", pick)
        if pot[2] > 0 and w >= 40 then button(m, hits, 29, y + 3, " Keep none ", C.gray, "modkeep0", pick) end
      elseif w >= 34 then button(m, hits, 18, y + 3, byKey[it.key] and " On the Stock list " or " Keep stocked ", C.gray, "name", it) end
    end
    return
  end
  band(m, 3, w, C.gray)
  if mode == "modulequeue" then
    local list, rows = mods.orders, math.floor((h - 4) / 2)
    local pages = math.max(1, math.ceil(#list / rows))
    local page = math.max(1, math.min(ui.page[name] or 1, pages))
    ui.page[name], ui.rows[name] = page, rows
    put(m, 2, 3, "MODULE ORDERS", C.white, C.gray)
    if #list == 0 then put(m, 2, 5, "Nothing ordered.", C.lightGray) end
    for i = 1, math.min(rows, #list - (page - 1) * rows) do
      local o, y = list[(page - 1) * rows + i], 2 + i * 2
      local s = st(o)
      stripe(m, i, y, w, 2)
      put(m, 2, y, fit(commas(o.n) .. " x " .. o.label, w - 7), C.white); button(m, hits, w - 3, y, " x ", C.red, "modcancel", o)
      put(m, 3, y + 1, fit(s.text or "in a moment", w - 4), s.col or C.lightGray)
    end
    rowBg = nil
    button(m, hits, 2, h, " < ", C.gray, "prev"); put(m, 6, h, page .. "/" .. pages); button(m, hits, 12, h, " > ", C.gray, "next")
    button(m, hits, 16, h, " All modules ", C.green, "modules")
    return
  end
  local group, bx, without = mods.group[name] or 0, 1, 0
  for i in ipairs(mods.list) do if not mods.able(i) then without = without + 1 end end
  local top = 3                              -- the line the tabs end on: a narrow monitor takes two or three
  for g = 0, mods.nopat do
    local t = " " .. (g == 0 and "All" or g == mods.nopat and "No pattern " .. without or mods.groups[g]) .. " "
    if bx + #t - 1 > w and h > 20 then top, bx = top + 1, 1; band(m, top, w, C.gray) end
    if bx + #t - 1 <= w then button(m, hits, bx, top, t, g == group and C.green or C.gray, "modgroup", g); bx = bx + #t end
  end
  if mods.brew.up() and not (ui.message and os.clock() - ui.messageAt < 12) then
    local b = mods.brew.state
    put(m, 2, 2, fit("Brewer: " .. tostring(b.status), w - 2 - (ui.tight or 0)), b.bad and C.red or C.lightGray)
  end
  local across = math.max(1, math.min(4, math.floor(w / 40)))
  local wide, rows, find = math.floor(w / across), h - 1 - top, ui.search:lower()
  local cols, col, last = { {} }, nil, nil
  col = cols[1]
  for i, x in ipairs(mods.list) do
    if (find == "" or x[3]:lower():find(find, 1, true) or x.short:lower():find(find, 1, true))
      and (group == 0 or group == x[1] or group == mods.nopat and not mods.able(i)) then
      if #col >= rows or #col > 0 and x[1] ~= last and #col + 2 > rows then col, last = {}, nil; cols[#cols + 1] = col end
      if x[1] ~= last then col[#col + 1] = mods.groups[x[1]]; last = x[1] end
      col[#col + 1] = i
    end
  end
  local pages = math.ceil(#cols / across)
  local page = math.max(1, math.min(ui.page[name] or 1, pages))
  ui.page[name], ui.rows[name] = page, rows
  if #cols[1] == 0 then put(m, 2, top + 2, fit(find ~= "" and "Nothing matches the search." or "Every one has a pattern.", w - 2), C.yellow) end
  for c = 1, across do
    local x0, cw = (c - 1) * wide + 1, c < across and wide - 1 or w - (across - 1) * wide
    local c2 = math.min(cw - 5, 40); local c1 = c2 - 11
    for i, at in ipairs(cols[(page - 1) * across + c] or {}) do
      local y = top + i
      if type(at) == "string" then
        rowBg = C.blue; put(m, x0, y, (" "):rep(cw))
        put(m, x0 + 1, y, fit(at:upper(), c1 - 2), C.yellow); put(m, x0 + c1, y, "CAN MAKE"); put(m, x0 + c2, y, "HAVE")
      else
        local x, have = mods.list[at], mods.have[mods.full(mods.list[at][2])] or 0
        local t, tc, n, more = "no pattern", C.orange, 0, nil
        if mods.able(at) then
          n, more = mods.makes(at)
          t, tc = compact(n) .. (more and "+" or ""), more and C.yellow or n > 0 and C.lime or C.lightGray
        end
        rowBg = i % 2 == 0 and C.brown or nil; put(m, x0, y, (" "):rep(cw))
        put(m, x0 + 1, y, fit(x.short, c1 - 2), (n > 0 or have > 0) and C.white or C.lightGray)
        put(m, x0 + c1, y, t, tc); put(m, x0 + c2, y, have > 0 and compact(have) or "-", have > 0 and C.lightBlue or C.lightGray)
        hits[#hits + 1] = { x1 = x0, x2 = x0 + cw - 1, y = y, action = "modpick", e = at }
      end
    end
  end
  rowBg = nil
  button(m, hits, 2, h, " < ", C.gray, "prev"); put(m, 6, h, page .. "/" .. pages); button(m, hits, 12, h, " > ", C.gray, "next")
  button(m, hits, 16, h, " Orders " .. #mods.orders .. " ", C.green, "modulequeue")
  if w > 48 then searchBox(m, hits, 32, h, w) end
end

-- The castle: every block it takes, the bigger rooms below included, the reactor not (that is built by hand).
-- Counted by "Baco base/castle/model.js" (bill); change it there first.
local CASTLE = {
  { "minecraft:quartz_bricks", 40381 }, { "minecraft:deepslate_tiles", 33225 }, { "minecraft:stone_bricks", 23992 }, { "minecraft:smooth_quartz", 15302 },
  { "minecraft:quartz_pillar", 14600 }, { "minecraft:gold_block", 9359 }, { "minecraft:deepslate_bricks", 5181 }, { "minecraft:glowstone", 5198 },
  { "minecraft:yellow_stained_glass", 2916 }, { "rechiseled:gold_block_smooth_stairs", 2366 }, { "minecraft:orange_stained_glass", 1380 },
  { "minecraft:deepslate_tile_stairs", 1328 }, { "regions_unexplored:larch_planks", 1180 }, { "minecraft:glass", 980 }, { "minecraft:quartz_stairs", 536 },
  { "minecraft:smooth_quartz_slab", 439 }, { "minecraft:iron_bars", 317 }, { "rechiseled:gold_block_smooth_slab", 316 }, { "minecraft:quartz_slab", 104 },
  { "minecraft:polished_andesite", 50 }, { "minecraft:deepslate_tile_slab", 48 }, { "minecraft:deepslate_brick_stairs", 16 }, { "minecraft:beacon", 4 },
}
-- The 5x5 under it: what has to come from the ME, then how many are on the turtles' lists when that is more (they get
-- the difference back out of the old rooms).
local DEEP = {
  { "minecraft:deepslate_tiles", 47223, 62872 }, { "minecraft:quartz_bricks", 25797 }, { "minecraft:deepslate_bricks", 10532 }, { "minecraft:gold_block", 6948 },
  { "minecraft:quartz_pillar", 3800 }, { "minecraft:glowstone", 3492, 4372 }, { "regions_unexplored:peat_dirt", 48 },
}
local PARTS = { castle = { CASTLE, 32 }, deep = { DEEP, 48 } }
local LIVE_FILE, LIVE_CHANNEL = "stockkeep.castle", 4471
local liveSaved, live, liveDirty = 0, { castle = {}, deep = {} }, false     -- part -> turtle -> { put = placed, bag = carried }
local function castleMail(m)                 -- a turtle says what it has placed
  if type(m) ~= "table" or not m.castle or type(m.n) ~= "number" or m.n % 1 ~= 0 then return end
  local part = m.deep and "deep" or "castle"
  if m.n < 1 or m.n > PARTS[part][2] then return end
  if m.deep and not live.over and m.n <= 32 and (tonumber(m.stage) or 0) >= 200 then live.over, liveDirty = true, true end      -- it only starts on the 5x5 once the castle stands
  if type(m.put) ~= "table" or type(m.bag) ~= "table" then return end
  local r = { put = {}, bag = {} }
  for k, l in pairs(r) do for id, c in pairs(m[k]) do if type(id) == "string" and type(c) == "number" and c > 0 then l[id] = c end end end
  live[part][m.n], liveDirty = r, true
end
-- what a part still has to get out of the ME: { { id, still, whole } }, blocks placed, blocks in all, turtles heard, turtles
local function stillFor(part)
  local put, bag, heard, out, done, whole = {}, {}, 0, {}, 0, 0
  for _, r in pairs(live[part]) do
    heard = heard + 1
    for id, c in pairs(r.put) do put[id] = (put[id] or 0) + c end; for id, c in pairs(r.bag) do bag[id] = (bag[id] or 0) + c end
  end
  for i, f in ipairs(PARTS[part][1]) do
    local plan = f[3] or f[2]; local p = part == "castle" and live.over and plan or math.min(plan, put[f[1]] or 0)
    out[i] = { f[1], math.max(0, math.min(f[2], plan - p) - (p < plan and bag[f[1]] or 0)), f[2] }
    done, whole = done + p, whole + plan
  end
  return out, done, whole, heard, PARTS[part][2]
end
local function castleList(view)              -- one part, or "both" added up
  local at, out, done, whole, heard, crew = {}, {}, 0, 0, 0, 0
  for _, part in ipairs({ "castle", "deep" }) do if view == part or view == "both" then
    local l, d, w, h, c = stillFor(part)
    for _, f in ipairs(l) do local o = at[f[1]]; if o then o[2], o[3] = o[2] + f[2], o[3] + f[3] else at[f[1]] = f; out[#out + 1] = f end end
    done, whole = done + d, whole + w; if view == part or part == "castle" then heard, crew = h, c end
  end end
  return out, done, whole, heard, crew
end
local function castleView(name) return (ui.mode["#castle " .. name] or live.over and "=deep" or "=castle"):sub(2) end
local CHISEL = { ["rechiseled:gold_block_smooth_stairs"] = true, ["rechiseled:gold_block_smooth_slab"] = true }
-- what every part is made of: how many come out, then what goes in (most stairs and slabs as a stonecutter makes them)
local MADE = {
  ["minecraft:quartz_bricks"] = { 4, { "minecraft:quartz_block", 4 } }, ["minecraft:quartz_pillar"] = { 2, { "minecraft:quartz_block", 2 } },
  ["minecraft:quartz_stairs"] = { 1, { "minecraft:quartz_block", 1 } }, ["minecraft:quartz_slab"] = { 2, { "minecraft:quartz_block", 1 } },
  ["minecraft:smooth_quartz"] = { 1, { "minecraft:quartz_block", 1 } }, ["minecraft:smooth_quartz_slab"] = { 2, { "minecraft:smooth_quartz", 1 } },
  ["minecraft:quartz_block"] = { 1, { "minecraft:quartz", 4 } },
  ["minecraft:gold_block"] = { 1, { "minecraft:gold_ingot", 9 } },
  ["rechiseled:gold_block_smooth_stairs"] = { 1, { "minecraft:gold_block", 1 } }, ["rechiseled:gold_block_smooth_slab"] = { 2, { "minecraft:gold_block", 1 } },
  ["minecraft:deepslate_tiles"] = { 1, { "minecraft:cobbled_deepslate", 1 } }, ["minecraft:deepslate_bricks"] = { 1, { "minecraft:cobbled_deepslate", 1 } },
  ["minecraft:deepslate_tile_stairs"] = { 4, { "minecraft:deepslate_tiles", 6 } }, ["minecraft:deepslate_tile_slab"] = { 2, { "minecraft:cobbled_deepslate", 1 } },
  ["minecraft:deepslate_brick_stairs"] = { 1, { "minecraft:cobbled_deepslate", 1 } },
  ["minecraft:stone_bricks"] = { 4, { "minecraft:stone", 4 } }, ["minecraft:stone"] = { 1, { "minecraft:cobblestone", 1 } },
  ["minecraft:glowstone"] = { 1, { "minecraft:glowstone_dust", 4 } },
  ["minecraft:yellow_stained_glass"] = { 8, { "minecraft:glass", 8 }, { "minecraft:yellow_dye", 1 } }, ["minecraft:orange_stained_glass"] = { 8, { "minecraft:glass", 8 }, { "minecraft:orange_dye", 1 } },
  ["minecraft:glass"] = { 1, { "minecraft:sand", 1 } }, ["minecraft:iron_bars"] = { 16, { "minecraft:iron_ingot", 6 } },
  ["regions_unexplored:larch_planks"] = { 4, { "regions_unexplored:larch_log", 1 } }, ["minecraft:polished_andesite"] = { 1, { "minecraft:andesite", 1 } },
  ["minecraft:beacon"] = { 1, { "minecraft:nether_star", 1 }, { "minecraft:glass", 5 }, { "minecraft:obsidian", 3 } },
}
-- raw things in the order they are shown
local RAW = { "minecraft:quartz", "minecraft:gold_ingot", "minecraft:cobbled_deepslate", "minecraft:cobblestone", "minecraft:glowstone_dust", "minecraft:sand",
  "regions_unexplored:larch_log", "minecraft:yellow_dye", "minecraft:orange_dye", "minecraft:iron_ingot", "minecraft:andesite", "minecraft:obsidian", "minecraft:nether_star" }
local AS = { ["regions_unexplored:larch_wood"] = "regions_unexplored:larch_log" }     -- makes the same planks
local CALLED = { ["minecraft:quartz"] = "Nether Quartz", ["minecraft:gold_block"] = "Block of Gold", ["rechiseled:gold_block_smooth_stairs"] = "Smooth Gold Stairs", ["rechiseled:gold_block_smooth_slab"] = "Smooth Gold Slab" }
local function called(id) return CALLED[id] or (id:gsub("^.*:", ""):gsub("_", " "):gsub("(%a)(%a*)", function(a, b) return a:upper() .. b end)) end
local function craftable(id) for _, it in pairs(can) do if it.name == id and not it.nbt then return it end end end
-- a row is only topped up once it is well under its amount, so it has to be kept a bit above what is needed
local function lowest(keep) return keep - math.max(1, math.min(256, math.floor(keep / 4))) + 1 end
local function keepFor(need) local k = need; while lowest(k) < need do k = k + 1 end return k end
local function enough(row, need) return row and (row.how == "all" or row.how == "craft" and lowest(row.keep) >= need) end
-- takes n of something out of pool, making what isn't there; false when the materials run out
local function takeFrom(pool, id, n)
  local got = math.min(n, pool[id] or 0)
  pool[id], n = (pool[id] or 0) - got, n - got
  if n <= 0 then return true end
  local r = MADE[id]; if not r then return false end
  local times = math.ceil(n / r[1])
  for i = 2, #r do if not takeFrom(pool, r[i][1], times * r[i][2]) then return false end end
  pool[id] = pool[id] + times * r[1] - n
  return true
end
-- the most of something out of this pool: what is there plus what can still be made
local function mostOf(pool, id, limit)
  local lo, hi = pool[id] or 0, limit or 1e7
  while lo < hi do
    local mid, copy = math.ceil((lo + hi) / 2), {}
    for k, v in pairs(pool) do copy[k] = v end
    if takeFrom(copy, id, mid) then lo = mid else hi = mid - 1 end
  end
  return lo
end
-- rows of the Stock page made by a tap here follow what is still needed, or the ME would craft again what the turtles took
local function followCastle()
  local changed = false
  for i = #LIST, 1, -1 do local e = LIST[i]
    if e.castle == nil and e.how == "craft" then for _, f in ipairs(CASTLE) do if f[1] == e.name and f[2] >= 300 and e.keep >= f[2] * 0.97 and e.keep <= f[2] * 1.05 + 260 then e.castle, changed = "castle", true end end end
    if e.castle then
      local need = 0; for _, f in ipairs((castleList(e.castle))) do if f[1] == e.name then need = f[2] end end
      if need > 0 then local k = math.max(e.was or 0, keepFor(need)); if k ~= e.keep then e.keep, changed = k, true end
      elseif e.was then e.keep, e.castle, e.was, changed = e.was, false, nil, true
      else table.remove(LIST, i); state[e.key] = nil; changed = true; log("castle: " .. tostring(e.label) .. " all placed, off the list") end
    end
  end
  if changed then reindex(); saveList() end
end
followRows = followCastle
local function castleNeeds(view)
  local parts, placed, whole, heard, crew = castleList(view)
  local have, need, rows, order, seen = {}, {}, {}, {}, {}
  for _, l in ipairs({ can or {}, all or {} }) do   -- the full list wins; both have the same totals
    local sum = {}
    for _, it in pairs(l) do local id = AS[it.name] or it.name; sum[id] = (sum[id] or 0) + it.count end
    for id, c in pairs(sum) do have[id] = c end
  end
  -- a part is worked out only after everything that uses it, so rounding up happens once
  local function visit(id) if seen[id] then return end seen[id] = true
    for i = 2, #(MADE[id] or {}) do visit(MADE[id][i][1]) end table.insert(order, 1, id) end
  for _, f in ipairs(parts) do visit(f[1]) end; for _, f in ipairs(parts) do need[f[1]] = f[2] end
  for _, id in ipairs(order) do
    local r, miss = MADE[id], (need[id] or 0) - (have[id] or 0)
    if r and miss > 0 then local times = math.ceil(miss / r[1]); for i = 2, #r do need[r[i][1]] = (need[r[i][1]] or 0) + times * r[i][2] end end
  end
  local sum, made, got, some, small, shared = 0, 0, 0, false, {}, {}
  for _, id in ipairs(order) do small[id], shared[id] = have[id] or 0, have[id] or 0 end
  rows[1] = "BLOCKS"
  for _, f in ipairs(parts) do
    local h = have[f[1]] or 0
    local n = mostOf(shared, f[1], math.max(f[2], h)); n = math.min(n, f[2]); takeFrom(shared, f[1], n)   -- for the total no material counts twice
    sum, made, got = sum + f[2], made + math.min(f[2], h), got + n
    rows[#rows + 1] = { id = f[1], need = f[2], have = h, can = mostOf(small, f[1]), block = true }
  end
  rows[#rows + 1] = "RAW MATERIALS FOR WHAT'S MISSING"
  for _, id in ipairs(RAW) do if (need[id] or 0) > 0 then rows[#rows + 1] = { id = id, need = need[id], have = have[id] or 0 }; some = true end end
  if not some then rows[#rows] = nil end
  return rows, sum, got, made, placed, whole, heard, crew
end
function drawCastle(m, name, w, h, hits)
  if not all then put(m, 2, 4, fit("Counting the ME, this takes a moment.", w - 2), C.yellow); return end
  local view = castleView(name)
  local list, sum, got, made, placed, whole, heard, crew = castleNeeds(view)
  local rows = h - 5
  local pages = math.max(1, math.ceil(#list / rows))
  local page = math.max(1, math.min(ui.page[name] or 1, pages))
  ui.page[name], ui.rows[name] = page, rows
  local done = sum > 0 and math.floor(got / sum * 100) or 100
  local text = done .. "% ready: " .. commas(got) .. " of " .. commas(sum) .. (placed > 0 and " left" or " blocks") .. (w >= 66 and made < got and ", " .. commas(made) .. " made" or "")
  if sum == 0 then text = "All placed!" elseif placed > 0 then text = math.floor(placed / whole * 100) .. "% placed. " .. text end
  put(m, 2, 3, fit(text, w - 2), C.yellow)
  if w - #text > 16 then bar(m, #text + 4, 3, math.min(40, w - #text - 5), sum > 0 and got / sum or 1, C.lime) end
  local wide = w >= 52                                     -- room for the craft buttons?
  local e3 = math.min(w - 1, wide and 84 or 70) - (wide and 13 or 0); 
  local cw = w < 66 and 8 or 9
  local e2 = e3 - cw; local e1 = e2 - cw                   -- where the three numbers end
  local function title(l)                                  -- shortened so stairs and slabs still look different
    local t, room = called(l.id), e1 - #commas(l.need) - 2
    if #t > room then t = t:gsub("Stained ", ""):gsub("Deepslate (.)", "Deep. %1") end
    return fit(t, room)
  end
  local function num(e, y, t, col) put(m, e - #t + 1, y, t, col) end
  for i = 1, math.min(rows, #list - (page - 1) * rows) do
    local l, y = list[(page - 1) * rows + i], 3 + i
    if type(l) == "string" then
      rowBg = C.blue; band(m, y, w); put(m, 2, y, fit(l, e1 - 7), C.yellow); num(e1, y, "NEED"); num(e2, y, "HAVE"); num(e3, y, "SHORT")
    else
      stripe(m, i, y, w)
      local have = l.can or l.have; local short = l.need - have
      put(m, 2, y, title(l)); num(e1, y, commas(l.need)); num(e2, y, have > 99999 and w < 66 and compact(have) or commas(have), C.lightBlue)
      num(e3, y, short > 0 and commas(short) or "ok", short > 0 and C.red or C.lime)
      if l.block then
        hits[#hits + 1] = { x1 = 1, x2 = w, y = y, action = "castle!", e = l }
        if wide and l.need > l.have then
          local it = craftable(l.id)
          if CHISEL[l.id] then put(m, e3 + 3, y, "use chisel", C.orange)
          elseif not it then put(m, e3 + 3, y, "no pattern", C.orange)
          elseif enough(byKey[it.key], l.need) then put(m, e3 + 3, y, "on list", C.lime)
          else put(m, e3 + 3, y, " craft ", C.white, C.green) end
        end
      end
    end
  end
  rowBg = nil
  local x = 2
  if pages > 1 then button(m, hits, 2, h, " < ", C.gray, "prev"); put(m, 6, h, page .. "/" .. pages); button(m, hits, 12, h, " > ", C.gray, "next"); x = 17 end
  for _, v in ipairs({ { "castle", " Castle " }, { "deep", " 5x5 " }, { "both", " Both " } }) do if x + #v[2] - 1 <= w then
    button(m, hits, x, h, v[2], v[1] == view and C.white or C.gray, "castleview", v[1], v[1] == view and C.black or C.white); x = x + #v[2] + 1 end end
  local note = heard > 0 and (view == "both" and "Live from the turtles." or "Live from " .. heard .. " of " .. crew .. " turtles.") or view == "castle" and live.over and "" or "No word from the turtles yet: whole amounts."
  if w - x > 10 then put(m, x + 1, h, fit(note .. (w - x > 75 and " HAVE counts what you can still make. Tap to craft." or ""), w - x - 1), C.lightGray) end
end
local function draw(name, m)
  local w, h = m.getSize()
  local hits = {}
  ui.hits[name] = hits
  local mode = ui.mode[name] or "home"
  rowBg = nil
  m.setPaletteColor(C.brown, 0x2C2C36)     -- the lighter rows
  m.setBackgroundColor(C.black); m.clear()
  band(m, 1, w, C.blue)
  local x = 1
  if w >= 68 then put(m, 2, 1, "STOCKKEEP", C.yellow, C.blue); x = 13 end
  local gap = w >= 78 and 1 or 0
  for _, t in ipairs(MODES) do if gap == 0 and t[1] == "modules" then t = { t[1], " Mods " } end if x + #t[2] - 1 <= w then
    local on = t[1] == mode or (t[1] == "add" and mode == "addall") or (t[1] == "seeds" and mode == "seedqueue") or (t[1] == "fusion" and mode == "fusionqueue") or (t[1] == "modules" and mode == "modulequeue")
    button(m, hits, x, 1, t[2], on and C.white or C.gray, t[1], nil, on and C.black or C.white)
    x = x + #t[2] + gap
  end end
  local fresh = update.stockkeep or update.seedmaker or update.fusion or update.brewer
  if w - 8 > x then
    if fresh then button(m, hits, w - 8, 1, " UPDATE ", C.lime, "update", nil, C.black)
    else button(m, hits, w - #VERSION, 1, VERSION, C.blue, "lookup", nil, C.lightBlue) end
  end
  -- line 2: trouble first, then the last thing you did, then a hint
  if not bridge then put(m, 2, 2, fit("No ME Bridge found: touch it to the computer or use wired modems", w - 2), C.red)
  elseif not online then put(m, 2, 2, fit("The ME Bridge is offline: it needs a channel and power", w - 2), C.red)
  elseif ui.message and os.clock() - ui.messageAt < 12 then put(m, 2, 2, fit(ui.message, w - 2), C.yellow) end
  ui.tight = w - 8 <= x and fresh and 10 or 0
  if w - 8 <= x then                       -- no room at the top of a narrow monitor
    if fresh then button(m, hits, w - 8, 2, " UPDATE ", C.lime, "update", nil, C.black)
    elseif mode == "home" and not (ui.message and os.clock() - ui.messageAt < 12) then button(m, hits, w - #VERSION, 2, VERSION, C.black, "lookup", nil, C.lightBlue) end
  end
  if mode == "item" then return drawItem(m, name, hits, w, h) end
  if mode == "home" then return drawHome(m, w, h, hits) end
  if mode == "modules" or mode == "modulequeue" then return mods.draw(m, name, w, h, hits, mode) end
  if mode == "castle" then return drawCastle(m, name, w, h, hits) end
  if mode == "seeds" or mode == "seedqueue" then return drawSeeds(m, name, w, h, hits, mode) end
  if mode == "fusion" or mode == "fusionqueue" then return drawFusion(m, name, w, h, hits, mode) end

  local list, rows = rowsFor(mode), h - 4
  local pages = math.max(1, math.ceil(#list / rows))
  local page = math.max(1, math.min(ui.page[name] or 1, pages))
  ui.page[name], ui.rows[name] = page, rows
  band(m, 3, w, C.gray)
  local from = (page - 1) * rows
  if mode == "stock" then
    -- wide monitors get every control in the row; on others tap a row to change it on its own page
    local wide = w >= 80
    local sw = math.max(12, math.floor(w * (wide and 0.28 or 0.36)))
    local cBtn = w - sw - (wide and 12 or 0)
    local cHave = cBtn - 15
    local nw = cHave - (wide and 10 or 1)
    put(m, 2, 3, (wide or nw < 22) and "ITEM" or "ITEM (tap to change)", C.white, C.gray)
    if wide then put(m, cHave - 9, 3, "HOW", C.white, C.gray) end
    put(m, cHave, 3, "HAVE / KEEP", C.white, C.gray); put(m, w - sw + 1, 3, "STATUS", C.white, C.gray)
    if #list == 0 then put(m, 2, 5, fit(#LIST > 0 and "Nothing on your list matches the search." or "Your list is empty. Tap Add at the top and pick items.", w - 2), C.yellow) end
    for i = 1, math.min(rows, #list - from) do
      local e, y = list[from + i], 3 + i
      local s = st(e)
      stripe(m, i, y, w)
      put(m, 2, y, fit(e.label, nw - 2))
      hits[#hits + 1] = { x1 = 1, x2 = w, y = y, action = "name", e = e }
      put(m, cHave, y, fit(compact(haveOf(e) or 0) .. " / " .. (e.how == "all" and "all" or compact(e.keep)), 14), C.lightBlue)
      put(m, w - sw + 1, y, fit(s.text or "", sw - 1), s.col or C.lightGray)
      if wide then
        button(m, hits, cHave - 9, y, e.how == "reserve" and "reserve" or e.how == "all" and "  all  " or " craft ", e.how == "reserve" and C.purple or e.how == "all" and C.green or C.blue, "how", e)
        if e.how ~= "all" then button(m, hits, cBtn, y, " - ", C.gray, "less", e); button(m, hits, cBtn + 4, y, " + ", C.gray, "more", e) end
        local sure = ui.confirm == e and os.clock() - ui.confirmAt < 5
        button(m, hits, cBtn + 8, y, sure and " ? " or " x ", sure and C.orange or C.red, "remove", e)
      end
    end
  elseif mode == "trends" then
    local c1 = math.min(w - 27, 42)
    put(m, 2, 3, "ITEM", C.white, C.gray); put(m, c1, 3, "HAVE", C.white, C.gray); put(m, c1 + 14, 3, "PER HOUR", C.white, C.gray)
    if #list == 0 then put(m, 2, 5, fit("Measuring... changes show after about 2 minutes.", w - 2), C.yellow) end
    for i = 1, math.min(rows, #list - from) do
      local t, y = list[from + i], 3 + i
      stripe(m, i, y, w)
      put(m, 2, y, fit(t.label, c1 - 3)); put(m, c1, y, compact(t.count), C.lightBlue)
      put(m, c1 + 14, y, (t.rate > 0 and "+" or "-") .. compact(math.floor(math.abs(t.rate) + 0.5)), t.rate > 0 and C.lime or C.red)
      hits[#hits + 1] = { x1 = 1, x2 = w, y = y, action = "name", e = t }
    end
  else
    local c1 = math.min(w - 10, 46)
    put(m, 2, 3, fit("TAP AN ITEM TO KEEP IT STOCKED", c1 - 3), C.white, C.gray); put(m, c1, 3, "HAVE", C.white, C.gray)
    if #list == 0 then
      put(m, 2, 5, fit(ui.search ~= "" and "Nothing matches the search." or mode == "addall" and "Counting the ME..." or "No patterns found that aren't on your list.", w - 2), C.yellow)
    end
    for i = 1, math.min(rows, #list - from) do
      local it, y = list[from + i], 3 + i
      stripe(m, i, y, w)
      put(m, 2, y, "+", C.lime); put(m, 4, y, fit(it.label, c1 - 6), C.white)
      put(m, c1, y, compact(it.count), C.lightBlue)
      hits[#hits + 1] = { x1 = 1, x2 = w, y = y, action = "pick", e = it }
    end
  end
  rowBg = nil
  -- bottom line: pages, and what the Add page lists
  button(m, hits, 2, h, "  <  ", C.gray, "prev")
  put(m, 8, h, page .. "/" .. pages)
  button(m, hits, 15, h, "  >  ", C.gray, "next")
  if mode == "add" or mode == "addall" then
    button(m, hits, 22, h, mode == "add" and " Craftable " or " All items ", C.green, "which")
    searchBox(m, hits, 35, h, w)
  elseif mode == "stock" then searchBox(m, hits, 22, h, w) end
end

local function drawTerm()
  local w, h = term.getSize()
  local ok, craft, bad, low = counts()
  term.setCursorBlink(false)
  term.setBackgroundColor(C.black); term.clear()
  band(term, 1, w, C.blue); put(term, 2, 1, "STOCKKEEP " .. VERSION, C.yellow, C.blue)
  if not bridge then put(term, 2, 3, "No ME Bridge found.", C.red); put(term, 2, 4, "Touch it to this computer or use wired modems.")
  elseif not online then put(term, 2, 3, "The ME Bridge is offline.", C.red); put(term, 2, 4, "It needs a channel and power.")
  else
    put(term, 2, 3, ok .. " of " .. #LIST .. " stocked, " .. craft .. " crafting" .. (bad > 0 and (", " .. bad .. " with a problem") or ""), bad > 0 and C.orange or C.lime)
    for i = 1, math.min(#low, h - 7) do
      put(term, 2, 4 + i, fit(low[i].label, math.floor(w / 2) - 2)); put(term, math.floor(w / 2) + 1, 4 + i, fit(st(low[i]).text or "", math.floor(w / 2)), st(low[i]).col)
    end
  end
  put(term, 2, h - 1, "Search: " .. ui.search .. "_", C.white)
  put(term, 2, h, fit(peripheral.find("monitor") and "Type to search. Hold Ctrl+T to stop." or "Attach an Advanced Monitor for the dashboard.", w - 2), C.lightGray)
end

function drawAll()
  pcall(drawTerm)
  for _, name in ipairs(peripheral.getNames()) do
    if peripheral.hasType(name, "monitor") then
      local m = peripheral.wrap(name)
      local ok, err = pcall(function()
        if not m.isColor() then return end
        if not sized[name] then scale(m, name) end
        draw(name, m)
      end)
      if not ok and err ~= ui.lastError then ui.lastError = err; log("screen error: " .. tostring(err)) end
    end
  end
end

local function step(n, dir)
  if dir > 0 then for _, v in ipairs(LADDER) do if v > n then return v end end return n end
  for i = #LADDER, 1, -1 do if LADDER[i] < n then return LADDER[i] end end
  return n
end

local function touch(name, x, y)
  for i = #(ui.hits[name] or {}), 1, -1 do
    local hit = ui.hits[name][i]
    if y == hit.y and x >= hit.x1 and x <= hit.x2 then
      local a, e = hit.action, hit.e
      local sure = ui.confirm == e and os.clock() - ui.confirmAt < 5
      ui.confirm = nil
      if a == "home" or a == "stock" or a == "add" or a == "trends" or a == "seeds" or a == "seedqueue" or a == "castle" or a == "fusion" or a == "fusionqueue" or a == "modules" or a == "modulequeue" then
        ui.mode[name], ui.page[name], seeds.pick[name], fusion.pick[name], mods.pick[name] = a, 1, nil, nil, nil; save(UI_FILE, ui.mode)
        if (a == "trends" or a == "castle" or a == "modules") and needAll() and not all then say("Counting the ME, this takes a moment.") end
      elseif a == "which" then
        ui.mode[name], ui.page[name] = ui.mode[name] == "add" and "addall" or "add", 1; save(UI_FILE, ui.mode)
      elseif a == "searchclear" then ui.search = ""; for n in pairs(ui.page) do ui.page[n] = 1 end
      elseif a == "prev" then ui.page[name] = math.max(1, (ui.page[name] or 1) - 1)
      elseif a == "next" then ui.page[name] = (ui.page[name] or 1) + 1
      elseif a == "pick" then
        if byKey[e.key] then return true end
        local craft = can[e.key] ~= nil
        local row = { key = e.key, name = e.name, nbt = e.nbt, label = e.label, how = craft and "craft" or "reserve",
                      keep = e.max == 1 and 1 or 64, touched = os.clock() }
        LIST[#LIST + 1] = row; reindex(); saveList()
        say(e.label .. (craft and " added: keeping " or " reserved: crafts leave at least ") .. row.keep .. ". Change it on the Stock page.")
        log("added " .. e.label .. " (" .. row.how .. " " .. row.keep .. ")")
      elseif a == "name" then
        ui.back[name], ui.item[name], ui.mode[name] = ui.mode[name] or "home", e.key, "item"
      elseif a == "seedpick" then seeds.pick[name], seeds.amount[name] = e, seeds.list[e][8] and 1 or FIELD_SEEDS; seedCmd({ what = "look" })
      elseif a == "update" or a == "lookup" or a == "send" then update.ask = a; say(a == "update" and "Updating..." or a == "send" and "Sending..." or "Looking for a new version...")
      elseif a == "castle!" then
        local it = craftable(e.id)
        if not it then say(called(e.id) .. (CHISEL[e.id] and " are made by hand with the Rechiseled chisel." or ": the ME has no pattern for it."))
        elseif e.have >= e.need then say("You have all the " .. called(e.id) .. ".")
        elseif not enough(byKey[it.key], e.need) then
          local row = byKey[it.key]
          if not row then row = { key = it.key, name = it.name, nbt = it.nbt, label = it.label }; LIST[#LIST + 1] = row
          elseif not row.castle and row.how == "craft" then row.was = row.keep end
          row.castle = castleView(name)
          row.how, row.keep, row.touched = "craft", keepFor(e.need), os.clock(); state[it.key] = nil; reindex(); saveList()
          say("Crafting " .. called(e.id) .. " up to " .. commas(e.need) .. ". It is on the Stock page now."); log("castle: " .. it.label .. " " .. row.keep)
        else say(called(e.id) .. " is already being kept at that amount. See the Stock page.") end
      elseif a == "castleview" then ui.mode["#castle " .. name], ui.page[name] = "=" .. e, 1; save(UI_FILE, ui.mode)
      elseif a == "seedgroup" then seeds.group[name], ui.page[name] = e, 1
      elseif a == "seedplanted" then
        local l = seeds.list[e]; planted[l[1]] = planted[l[1]] ~= true; save(PLANT_FILE, planted); seeds.pick[name] = nil
        say(l[2] .. (planted[l[1]] and " marked as planted: now on the Planted tab." or " is back on the list."))
      elseif a == "seedback" then seeds.pick[name] = nil
      elseif a == "seedamount" then seeds.amount[name] = math.max(1, math.min(9999, e))
      elseif a == "seedmake" then
        seedCmd({ what = "add", id = seeds.list[e][1], n = seeds.amount[name] or FIELD_SEEDS })
        say(commas(seeds.amount[name] or FIELD_SEEDS) .. " " .. seedName(seeds.list[e]) .. " ordered."); seeds.pick[name] = nil
        ui.mode[name], ui.page[name] = "seedqueue", 1
      elseif a == "seedcmd" then seedCmd(e)
      elseif a == "seedforget" then
        seeds.id, seeds.list, seeds.n, seeds.state, seeds.send = nil, nil, nil, nil, {}
        if fs.exists(SEED_FILE) then fs.delete(SEED_FILE) end
      elseif a == "fusionpick" then fusion.pick[name], fusion.amount[name] = e, fusion.list[e][5]; fusionLook(name)
      elseif a == "fusionamount" then fusion.amount[name] = e; fusionLook(name)
      elseif a == "fusionback" then fusion.pick[name] = nil
      elseif a == "fusionmake" then
        fusionCmd({ what = "add", id = fusion.list[e][1], n = fusion.amount[name] })
        say(fusion.amount[name] .. " " .. fusion.list[e][2] .. " ordered."); fusion.pick[name] = nil
        ui.mode[name], ui.page[name] = "fusionqueue", 1
      elseif a == "fusioncmd" then fusionCmd(e)
      elseif a == "fusionforget" then
        fusion.id, fusion.list, fusion.n, fusion.state, fusion.send = nil, nil, nil, nil, {}
        if fs.exists(FUSE_FILE) then fs.delete(FUSE_FILE) end
      elseif a == "modgroup" then mods.group[name], ui.page[name] = e, 1
      elseif a == "modpick" then mods.pick[name], mods.amount[name] = e, mods.list[e].yield
      elseif a == "modback" then mods.pick[name] = nil
      elseif a == "modamount" then mods.amount[name] = math.max(mods.list[mods.pick[name]].yield, math.min(999, e))
      elseif a == "modkeep" or a == "modkeep0" then
        local n = a == "modkeep" and mods.amount[name] or 0
        mods.brew.cmd({ what = "keep", id = mods.list[e][2], n = n }); say(n > 0 and "The brewer keeps " .. n .. " x " .. mods.list[e][3] .. "." or "The brewer stops keeping " .. mods.list[e][3] .. ".")
      elseif a == "modmake" and mods.brews(mods.list[e][2]) then
        mods.brew.cmd({ what = "order", id = mods.list[e][2], n = mods.amount[name] }); say("The brewer makes " .. mods.amount[name] .. " x " .. mods.list[e][3] .. "."); mods.pick[name] = nil
      elseif a == "modmake" then
        mods.order(e, mods.amount[name]); say(mods.amount[name] .. " x " .. mods.list[e][3] .. " ordered."); mods.pick[name] = nil
        ui.mode[name], ui.page[name] = "modulequeue", 1
      elseif a == "modcancel" then
        if e.going and not sure then ui.confirm, ui.confirmAt = e, os.clock(); say("Being crafted now. Tap again to take it off this list; stop the craft itself in the ME.")
        else mods.drop(e); say(e.label .. " taken off the list.") end
      elseif a == "back" then ui.mode[name] = ui.back[name] or "home"
      elseif a == "keep" then
        e.row.castle, e.row.was = false, nil; e.row.keep, e.row.touched = e.n, os.clock(); st(e.row).tryAfter, st(e.row).wait = nil, nil; saveList()
      elseif a == "less" or a == "more" then
        e.castle, e.was = false, nil; e.keep, e.touched = step(e.keep, a == "more" and 1 or -1), os.clock()
        st(e).tryAfter, st(e).wait = nil, nil; saveList()
      elseif a == "how" then
        if e.how == "reserve" and not can[e.key] then say(e.label .. " has no pattern, so it can only be a reserve.")
        else
          e.castle, e.was = false, nil; e.how, e.touched = e.how == "craft" and "all" or e.how == "all" and "reserve" or "craft", os.clock(); state[e.key] = nil; saveList()
          say(e.label .. (e.how == "craft" and ": crafted up to its amount." or e.how == "all" and ": crafts all it can, as long as there is stuff for it." or ": never crafted; other crafts leave this much alone."))
        end
      elseif a == "remove" then
        if sure then
          for j, r in ipairs(LIST) do if r == e then table.remove(LIST, j); break end end
          state[e.key] = nil; reindex(); saveList(); say(e.label .. " removed."); log("removed " .. e.label)
          if ui.mode[name] == "item" then ui.mode[name] = ui.back[name] or "stock" end
        else ui.confirm, ui.confirmAt = e, os.clock(); say("Tap again to remove " .. e.label) end
      end
      return true
    end
  end
end

---------------------------------------------------------------------------------------------- main
for _, e in ipairs(load(LIST_FILE)) do
  if type(e) == "table" and e.name and tonumber(e.keep) then e.key, e.touched = keyOf(e), nil; LIST[#LIST + 1] = e end
end
reindex()
ui.mode = load(UI_FILE)
for n, m in pairs(ui.mode) do if m == "item" then ui.mode[n] = "home" elseif m == "fields" then ui.mode[n] = "castle" end end
ui.mode["#fields"] = nil
seeds.id = tonumber(load(SEED_FILE).id)
fusion.id = tonumber(load(FUSE_FILE).id)
mods.brew.id = tonumber(load("stockkeep.brewer").id)
planted = load(PLANT_FILE)
for _, e in ipairs(load("stockkeep.orders")) do
  if type(e) == "table" and e.name and e.craft and tonumber(e.n) then mods.uid = (mods.uid or 0) + 1; e.key = "order " .. mods.uid .. " " .. e.craft; mods.orders[#mods.orders + 1] = e end
end
do local l = load(LIVE_FILE); live.castle, live.deep, live.over = type(l.castle) == "table" and l.castle or {}, type(l.deep) == "table" and l.deep or {}, l.over end
findBridge()
-- start by itself after a restart (never replaces another program's startup)
local me = shell and shell.getRunningProgram() or "stockkeep.lua"
if not me:find("startup") and not fs.exists("startup.lua") and not fs.exists("startup") then
  local h = fs.open("startup.lua", "w")
  if h then h.write('shell.run("' .. me .. '")\n'); h.close() end
end
log("started " .. VERSION .. ", " .. #LIST .. " rows")

-- Two tasks: the ME calls each wait a game tick, and taps must not wait with them.
local wake = false
local function worker()
  while true do
    if not bridge then findBridge() end
    local ok, err = pcall(function() followRows(); if liveDirty and os.clock() - liveSaved > 60 then liveDirty, liveSaved = false, os.clock(); save(LIVE_FILE, live) end work(); if all then mods.learn() end end)
    if not ok then log("error: " .. tostring(err)); say("Error: " .. tostring(err)) end
    drawAll()
    local till = os.clock() + CFG.check
    repeat sleep(0.5) until os.clock() >= till or wake
    wake = false
  end
end
local function screens()
  while true do
    local ev, a, b, c, eventData = os.pullEvent()
    local redraw = true
    if ev == "monitor_touch" then redraw = touch(a, b, c)
      if redraw and (ui.mode[a] == "addall" or ui.mode[a] == "trends" or ui.mode[a] == "modules") and not all then wake = true end
    elseif ev == "monitor_resize" then
      -- (setting the text size sends this event too: only a real change counts)
      local m = peripheral.wrap(a)
      local w, h
      if m then w, h = m.getSize() end
      if w and sized[a] ~= w .. "x" .. h then sized[a] = nil else redraw = false end
    elseif ev == "ae_crafting" then redraw = jobEvent(a, b, c)
    elseif ev == "peripheral" or ev == "peripheral_detach" then sized[a] = nil; findBridge(); openModems()
    elseif ev == "modem_message" then redraw = false; if b == LIVE_CHANNEL then castleMail(eventData) end
    elseif ev == "rednet_message" then redraw = c == PROTO and seedMail(a, b) or c == fusion.proto and fusionMail(a, b) or c == mods.brew.proto and mods.brew.mail(a, b)
    elseif ev == "char" then
      ui.search = ui.search .. a; for n in pairs(ui.page) do ui.page[n] = 1 end
    elseif ev == "key" and a == keys.backspace then ui.search = ui.search:sub(1, -2)
    else redraw = false end
    if redraw then drawAll() end
  end
end
local ok, err = pcall(parallel.waitForAny, worker, screens, seedRadio, updater)
term.setBackgroundColor(C.black); term.setTextColor(C.white); term.clear(); term.setCursorPos(1, 1)
print("stockkeep stopped" .. ((ok or err == "Terminated") and "." or (": " .. tostring(err))))
print("Type stockkeep to start it again.")
-- end of file
