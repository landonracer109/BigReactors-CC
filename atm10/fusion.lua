-- Fusion 1.1 : runs a Draconic Evolution Fusion Crafting Core for stockkeep (All the Mods 10).
-- Order things on stockkeep's Fusion page. Everything comes out of the ME, the finished item goes back in.
-- Steps in between are made too: ordering a Draconic Sword makes the Wyvern Sword first if the ME has none.
-- Set up: 1. this computer touches the Fusion Crafting Core (it starts the core with redstone)
--         2. an ME Bridge, and wired modems on the bridge, the core and every injector, all on one cable
--         3. a wireless or ender modem on this computer, to talk to stockkeep
--         4. power for the injectors
-- Keep cables and modems out of the straight line between an injector and the core.
-- Save it as startup.lua so it starts by itself.
local VERSION = "1.1"
local STATE = "fusion.db"

-- group, injectors needed (1 basic 2 wyvern 3 draconic 4 chaotic), power, what (*n = n come out), what goes in the
-- core, what goes round it. No mod name = Draconic Evolution, "m:" = Minecraft.
local DATA = [[
1 2 1000000 awakened_core m:nether_star 4 wyvern_core 4 awakened_draconium_ingot
1 3 100000000 chaotic_core large_chaos_frag 4 awakened_draconium_ingot 4 awakened_core 4 large_chaos_frag
1 2 50000000 awakened_draconium_block*4 draconium_block*4 6 draconium_core 1 dragon_heart
1 3 128000 draconic_relay_crystal*4 wyvern_relay_crystal*4 4 wyvern_energy_core 4 m:diamond 1 wyvern_core
2 1 32000 wyvern_crafting_injector basic_crafting_injector 1 wyvern_core 4 m:diamond 2 draconium_core 1 draconium_block
2 2 256000 awakened_crafting_injector wyvern_crafting_injector 4 m:diamond 2 wyvern_core 1 awakened_draconium_block
2 3 8000000 chaotic_crafting_injector awakened_crafting_injector 4 m:diamond 4 large_chaos_frag 1 m:dragon_egg
4 3 256000000 draconic_staff awakened_core 6 awakened_draconium_ingot 1 draconic_pickaxe 1 draconic_sword 1 draconic_shovel 1 draconic_energy_core
5 4 1024000000 chaotic_staff chaotic_core 6 medium_chaos_frag 1 chaotic_pickaxe 1 chaotic_sword 1 chaotic_shovel 1 chaotic_energy_core
5 4 1024000000 chaotic_staff=chaotic_staff_2 draconic_staff 2 medium_chaos_frag 1 chaotic_core 3 chaotic_energy_core 2 awakened_core 2 large_chaos_frag
3 2 8000000 wyvern_capacitor wyvern_core 4 draconium_ingot 4 wyvern_energy_core
4 3 32000000 draconic_capacitor wyvern_capacitor 4 awakened_draconium_ingot 1 awakened_core 3 draconic_energy_core
5 4 128000000 chaotic_capacitor draconic_capacitor 4 awakened_draconium_ingot 1 chaotic_core 3 chaotic_energy_core
6 4 64000000 reactor_core chaos_shard 4 awakened_draconium_ingot 3 draconium_ingot 2 large_chaos_frag
6 4 16000000 reactor_stabilizer reactor_prt_stab_frame 1 draconic_energy_core 1 reactor_prt_rotor_full 1 reactor_prt_focus_ring 3 awakened_draconium_ingot 1 chaotic_core 1 large_chaos_frag
6 4 16000000 reactor_injector wyvern_core 4 draconium_ingot 4 reactor_prt_in_rotor 2 m:iron_ingot
6 1 2000000 draconium_chest m:chest 5 m:furnace 2 draconium_core 2 m:crafting_table 1 draconium_block
6 2 1000000 advanced_dislocator dislocator 3 m:ender_pearl 4 draconium_ingot 1 wyvern_core
]]
for _, t in ipairs({ "chestpiece m:diamond_chestplate", "sword m:diamond_sword", "pickaxe m:diamond_pickaxe", "axe m:diamond_axe", "shovel m:diamond_shovel", "hoe m:diamond_hoe", "bow m:bow" }) do
  local k, from = t:match("(%S+) (%S+)")
  DATA = DATA .. ("3 2 8000000 wyvern_%s %s 1 draconium_core 2 draconium_ingot 2 basic_relay_crystal 1 wyvern_energy_core\n"):format(k, from)
    .. ("4 3 32000000 draconic_%s wyvern_%s 4 m:netherite_ingot 1 wyvern_core 2 awakened_draconium_ingot 1 draconic_energy_core\n"):format(k, k)
    .. ("5 4 128000000 chaotic_%s draconic_%s 6 awakened_draconium_ingot 1 chaotic_core 1 chaotic_energy_core\n"):format(k, k)
end
-- what the ME can make when it has the pattern: used to work out if there is enough, and what is short
local PATTERNS = [[
draconium_core 4 draconium_ingot 4 m:gold_ingot 1 m:diamond
wyvern_core 4 draconium_ingot 4 draconium_core 1 m:nether_star
wyvern_energy_core 4 draconium_ingot 4 m:redstone_block 1 draconium_core
draconic_energy_core 4 awakened_draconium_ingot 4 wyvern_energy_core 1 wyvern_core
chaotic_energy_core 4 medium_chaos_frag 4 draconic_energy_core 1 awakened_core
basic_relay_crystal*4 4 m:diamond 1 wyvern_energy_core
wyvern_relay_crystal*4 4 wyvern_energy_core 4 basic_relay_crystal 1 draconium_core
basic_crafting_injector 2 m:diamond 1 draconium_core 5 m:stone 1 m:iron_block
draconium_block 9 draconium_ingot
draconium_ingot*9 1 draconium_block
awakened_draconium_block 9 awakened_draconium_ingot
awakened_draconium_ingot*9 1 awakened_draconium_block
large_chaos_frag*9 1 chaos_shard
medium_chaos_frag*9 1 large_chaos_frag
chaos_shard 9 large_chaos_frag
reactor_prt_out_rotor 3 m:diamond 1 draconium_core 2 draconium_ingot
reactor_prt_in_rotor 3 awakened_draconium_ingot 1 draconium_core 2 draconium_ingot
reactor_prt_rotor_full 2 reactor_prt_in_rotor 2 reactor_prt_out_rotor 1 wyvern_core 2 draconium_ingot
reactor_prt_stab_frame 6 m:iron_ingot 1 wyvern_core 1 awakened_draconium_ingot
reactor_prt_focus_ring 4 m:gold_ingot 3 m:diamond 2 wyvern_core
dislocator 4 m:blaze_powder 4 draconium_dust 1 m:ender_eye
m:ender_eye 1 m:ender_pearl 1 m:blaze_powder
m:blaze_powder*2 1 m:blaze_rod
m:redstone_block 9 m:redstone
m:iron_block 9 m:iron_ingot
m:diamond_chestplate 8 m:diamond
m:diamond_sword 2 m:diamond 1 m:stick
m:diamond_pickaxe 3 m:diamond 2 m:stick
m:diamond_axe 3 m:diamond 2 m:stick
m:diamond_shovel 1 m:diamond 2 m:stick
m:diamond_hoe 2 m:diamond 2 m:stick
m:bow 3 m:string 3 m:stick
m:furnace 8 m:cobblestone
]]
local GROUPS = { "Cores and crystals", "Injectors", "Wyvern gear", "Draconic gear", "Chaotic gear", "Reactor and other" }
local TIERS = { "Basic", "Wyvern", "Draconic", "Chaotic" }
local NAMES = { awakened_core = "Draconic Core", wyvern_energy_core = "Wyvern Energy Controller", draconic_energy_core = "Draconic Energy Controller",
  chaotic_energy_core = "Chaotic Energy Controller", basic_crafting_injector = "Basic Injector", wyvern_crafting_injector = "Wyvern Injector",
  awakened_crafting_injector = "Draconic Injector", chaotic_crafting_injector = "Chaotic Injector", large_chaos_frag = "Large Chaos Fragment",
  medium_chaos_frag = "Small Chaos Fragment", basic_relay_crystal = "Basic Relay Crystal", chaotic_staff_2 = "Chaotic Staff (upgrade)",
  reactor_prt_out_rotor = "Reactor Outer Rotor", reactor_prt_in_rotor = "Reactor Inner Rotor", reactor_prt_rotor_full = "Reactor Rotor Assembly",
  reactor_prt_stab_frame = "Reactor Stabilizer Frame", reactor_prt_focus_ring = "Reactor Focus Ring", reactor_core = "Draconic Reactor Core",
  reactor_injector = "Reactor Energy Injector" }
local CORE, INJECTOR = "draconicevolution:crafting_core", "crafting_injector"
local function full(id) return id:sub(1, 2) == "m:" and "minecraft:" .. id:sub(3) or "draconicevolution:" .. id end
local function pretty(name)
  local id = name:gsub("^.*:", "")
  return NAMES[id] or (id:gsub("_", " "):gsub("(%a)(%w*)", function(a, b) return a:upper() .. b end))
end
local LIST, BYID, FUSED, CHAIN, KNOWN = {}, {}, {}, {}, {}   -- a recipe: { out, parts = { { item, how many } } }, the core's one first
local function partsOf(text, l) for n, id in text:gmatch("(%d+) (%S+)") do l[#l + 1] = { full(id), tonumber(n) } end return l end
local function many(s) local id, n = s:match("^(.-)%*(%d+)$"); return id or s, tonumber(n) or 1 end
for g, t, power, what, from, rest in DATA:gmatch("(%d) (%d) (%d+) (%S+) (%S+) ([^\n]+)") do
  local out, n = many(what)
  local item, id = out:match("^(.-)=(.+)$"); item = item or out
  local base, bn = many(from)
  local r = { id = id or item, item = full(item), out = n, group = tonumber(g), tier = tonumber(t), power = tonumber(power), base = full(base), baseN = bn,
              fuse = true, parts = partsOf(rest, { { full(base), bn } }), round = 0 }
  for i = 2, #r.parts do r.round = r.round + r.parts[i][2] end
  r.label = pretty(r.id); r.gear = r.group >= 3 and r.group <= 5
  LIST[#LIST + 1] = r; BYID[r.id] = r; FUSED[r.item] = FUSED[r.item] or r
end
do local at = {}; for i, r in ipairs(LIST) do at[r] = i end
  table.sort(LIST, function(a, b) if a.group ~= b.group then return a.group < b.group end return at[a] < at[b] end) end
for what, rest in PATTERNS:gmatch("(%S+) ([^\n]+)") do local id, n = many(what); CHAIN[full(id)] = { out = n, parts = partsOf(rest, {}) } end
for _, t in ipairs({ LIST, CHAIN }) do for k, r in pairs(t) do for _, p in ipairs(r.parts) do KNOWN[p[1]] = true end if type(k) == "string" then KNOWN[k] = true end end end

------------------------------------------------------------------------------------------ saved queue
local queue, paused, tier = {}, false, nil
local loaded = false                      -- things I put on the injectors that are not used up yet
local job                                 -- what is in the core now: { id, sub = made for another order }
local link, ack, uid, count = nil, 0, 0, 0   -- the stockkeep computer, its last order, order numbers, a clock of orders placed and finished
local function save()
  local f = fs.open(STATE .. ".new", "w"); if not f then return end
  f.write(textutils.serialize({ queue = queue, paused = paused, tier = tier, job = job, loaded = loaded, link = link, ack = ack, count = count })); f.close()
  if fs.exists(STATE) then fs.delete(STATE) end
  fs.move(STATE .. ".new", STATE)
end
do
  if not fs.exists(STATE) and fs.exists(STATE .. ".new") then fs.move(STATE .. ".new", STATE) end
  local f = fs.exists(STATE) and fs.open(STATE, "r")
  local d = f and textutils.unserialize(f.readAll() or ""); if f then f.close() end
  if type(d) == "table" and type(d.queue) == "table" then
    paused, link, ack, count, tier = d.paused == true, tonumber(d.link), tonumber(d.ack) or 0, tonumber(d.count) or 0, TIERS[d.tier] and d.tier or nil
    loaded = d.loaded == true
    if type(d.job) == "table" and BYID[d.job.id] then job = d.job end
    for _, o in ipairs(d.queue) do if BYID[o.id] and tonumber(o.want) then
      uid = uid + 1; queue[#queue + 1] = { id = o.id, want = o.want, made = tonumber(o.made) or 0, uid = uid, placed = tonumber(o.placed) or 0, fin = tonumber(o.fin), tag = o.tag } end end
  end
end

------------------------------------------------------------------------------------------ machines
local bridge, core, side, inj, problem = nil, nil, nil, {}, "Starting"
local status, statusCol = "Starting", colors.lightGray
local dirty = true
local function say(t, c) if t ~= status or c ~= statusCol then status, statusCol, dirty = t, c or colors.lightGray, true end end
local function hasType(name, t)
  for _, x in ipairs({ peripheral.getType(name) }) do if x == t then return true end end
  return false
end
local function isInjector(name) for _, x in ipairs({ peripheral.getType(name) }) do if tostring(x):find(INJECTOR, 1, true) then return true end end return false end
local function isCore(name) return hasType(name, CORE) or hasType(name, "draconicevolution:fusion_crafting_core") end
local SIDE = { top = true, bottom = true, left = true, right = true, front = true, back = true }
local foundAt = -1e9
local function find()
  foundAt = os.clock()
  bridge, core, side, inj = nil, nil, nil, {}
  local cores, seen, touching = 0, {}, false
  for _, n in ipairs(peripheral.getNames()) do if not seen[n] then
    seen[n] = true
    if hasType(n, "me_bridge") then if SIDE[n] then touching = true else bridge = bridge or n end   -- one that only touches me can't reach the injectors
    elseif isCore(n) then if SIDE[n] then side = n else core = core or n; cores = cores + 1 end
    elseif isInjector(n) and not SIDE[n] then inj[#inj + 1] = n end
  end end
  table.sort(inj)
  if not bridge then problem = touching and "Put a wired modem on the ME Bridge, on this cable" or "I can't find the ME Bridge"
  elseif not core then problem = side and "Put a wired modem on the Fusion Core too" or "I can't find the Fusion Crafting Core"
  elseif cores > 1 then problem = "I see " .. cores .. " fusion cores. Connect just one"
  elseif not side then problem = "Put this computer right against the Fusion Core"
  elseif #inj == 0 then problem = "I can't find any injectors: put wired modems on them"
  elseif not tier then problem = "Which injectors do you have? Tap the lowest kind"
  else problem = nil end
  dirty = true
  return problem == nil
end
-- answers nil, "why" when the machine can't answer or is gone
local function ask(name, method, ...)
  if not name then return nil, "missing" end
  local r = table.pack(pcall(peripheral.call, name, method, ...))
  if not r[1] then return nil, tostring(r[2]) end
  return r[2], r[3]
end
local function all(jobs) if #jobs > 0 then parallel.waitForAll(table.unpack(jobs)) end end
local function slots(name)
  local l = ask(name, "list")
  return type(l) == "table" and l or nil
end

------------------------------------------------------------------------------------------ what the ME has
local stock, stockAt = nil, -1e9          -- n = item -> count, kinds = item -> { count, nbt, size } for each different one
local asked = {}                          -- what the ME was asked for -> { at, till, n, bad, ran, had }
local craftable, craftAt = {}, -1e9
local function plain(name) return name:sub(1, 10) == "minecraft:" end   -- enchanted, named or worn Minecraft items are left alone
local function size(v) if type(v) ~= "table" then return 1 end local n = 1; for _, x in pairs(v) do n = n + size(x) end return n end
local function lookAtME()
  local l, pats
  local inside, crafting = {}, {}
  local jobs = { function() l = ask(bridge, "getItems") end, function() inside[1] = slots(core) or {} end }
  if os.clock() - craftAt > 60 then jobs[3] = function() pats = ask(bridge, "getCraftableItems") end end
  for i, p in ipairs(inj) do jobs[#jobs + 1] = function() inside[i + 1] = slots(p) or {} end end
  for name, a in pairs(asked) do if not a.bad then jobs[#jobs + 1] = function() if ask(bridge, "isCrafting", { name = name }) == true then crafting[name] = a.n end end end end
  all(jobs)
  if type(l) ~= "table" then return false end
  if type(pats) == "table" then
    craftable, craftAt = {}, os.clock()
    for _, it in pairs(pats) do if type(it) == "table" and it.name then craftable[it.name] = true end end
  end
  local s = { n = {}, kinds = {}, inside = {}, crafting = crafting }
  for _, it in pairs(l) do if type(it) == "table" and KNOWN[it.name] then
    local nbt = it.nbt ~= "" and it.nbt or nil
    if not (nbt and plain(it.name)) then
      local c = tonumber(it.count) or 0
      s.n[it.name] = (s.n[it.name] or 0) + c
      s.kinds[it.name] = s.kinds[it.name] or {}
      if c > 0 then table.insert(s.kinds[it.name], { count = c, nbt = nbt, size = size(it.components) }) end
    end
  elseif type(it) == "table" and it.name and FUSED[it.name] then s.n[it.name] = (s.n[it.name] or 0) + (tonumber(it.count) or 0) end end
  for i, c in pairs(inside) do local it = c[1]; if it then s.inside[it.name] = (s.inside[it.name] or 0) + (tonumber(it.count) or 1) end end
  stock, stockAt, dirty = s, os.clock(), true
  for name, a in pairs(asked) do if not a.bad and not a.ran then a.ran = crafting[name] ~= nil or (s.n[name] or 0) > a.had or nil end end
  return true
end
-- finished things stay out of reach of orders that were already waiting then: ordering a Wyvern and a Draconic Sword gives you both
local function kept(item, order)
  local n = 0
  for _, q in ipairs(queue) do if BYID[q.id].item == item and q ~= order and (not q.fin or order and q.fin > order.placed) then n = n + q.made end end
  return n
end
local function free(item, order) return math.max(0, (stock and stock.n[item] or 0) - kept(item, order)) end

-- takes n of an item out of pool, making what isn't there. short = { item = how many } that can't be made,
-- maybe = the ME has a pattern I don't know. Gives back the recipe that would make the missing ones.
local function able(r) return (not tier or r.tier <= tier) and r.round <= #inj end   -- by the injectors there are
local function over(pool) return setmetatable({}, { __index = pool }) end
local function use(pool, key, n, short, maybe, path)
  local got = math.min(math.max(0, pool[key] or 0), n)
  pool[key] = (pool[key] or 0) - got; n = n - got
  if n <= 0 then return end
  local ways = {}
  if craftable[key] and CHAIN[key] then ways[1] = CHAIN[key]
  elseif craftable[key] then maybe[key] = (maybe[key] or 0) + n; return { pattern = true } end
  if FUSED[key] and able(FUSED[key]) then ways[#ways + 1] = FUSED[key] end
  if #ways == 0 or path[key] then short[key] = (short[key] or 0) + n; return end
  path[key] = true
  local picked
  for i, r in ipairs(ways) do
    local p, s, m = over(pool), {}, {}
    local times = math.ceil(n / r.out)
    for _, c in ipairs(r.parts) do use(p, c[1], times * c[2], s, m, path) end
    if not next(s) or i == #ways then
      p[key] = (p[key] or 0) + times * r.out - n
      for k, v in pairs(p) do pool[k] = v end
      for k, v in pairs(s) do short[k] = (short[k] or 0) + v end
      for k, v in pairs(m) do maybe[k] = (maybe[k] or 0) + v end
      picked = r; break
    end
  end
  path[key] = nil
  return picked
end
local function poolFor(order) return setmetatable({}, { __index = function(_, k) return free(k, order) end }) end
-- what is left after everything the queue still needs, so new orders only count what is really free
local function leftover()
  local base = poolFor()
  local pool = over(base)
  if not stock then return pool end
  for k, n in pairs(stock.inside) do pool[k] = pool[k] + n end
  for k, n in pairs(stock.crafting) do pool[k] = pool[k] + n end
  for _, o in ipairs(queue) do
    local r, n = BYID[o.id], o.want - o.made
    if n > 0 then for _, p in ipairs(r.parts) do use(pool, p[1], p[2] * math.ceil(n / r.out), {}, {}, { [r.item] = true }) end end
  end
  return pool
end
local function enough(r, times, pool)
  local p, s = over(pool), {}
  for _, c in ipairs(r.parts) do use(p, c[1], times * c[2], s, {}, { [r.item] = true }); if next(s) then return false end end
  return true
end
local function canMake(r, pool)
  if not able(r) or not enough(r, 1, pool) then return 0 end
  local lo, hi = 1, 2
  while hi <= 256 and enough(r, hi, pool) do lo, hi = hi, hi * 2 end
  hi = math.min(hi, 257)
  while hi - lo > 1 do local m = math.floor((lo + hi) / 2); if enough(r, m, pool) then lo = m else hi = m end end
  return lo * r.out
end
local function why(key)
  local r = FUSED[key]
  if r and not able(r) then return r.round > #inj and " (needs " .. r.round .. " injectors)" or " (needs " .. TIERS[r.tier] .. " injectors)" end
  return CHAIN[key] and not craftable[key] and not r and " (no pattern)" or ""
end
local function shortText(short)
  local l = {}
  for k, n in pairs(short) do l[#l + 1] = n .. " " .. pretty(k) .. why(k) end
  table.sort(l)
  return l
end
-- what stockkeep shows before you order: rows of { label, how many, note, colour }, then what is short
local function plan(r, n)
  local pool, times = leftover(), math.ceil(n / r.out)
  local rows, short, maybe = {}, {}, {}
  for i, c in ipairs(r.parts) do
    local need, have = times * c[2], math.max(0, pool[c[1]] or 0)
    local s, m = {}, {}
    local way = use(pool, c[1], need, s, m, { [r.item] = true })
    local note, col = "have " .. have, "lime"
    if next(s) then note, col = "MISSING " .. need - have, "red"
    elseif next(m) then note, col = "ME crafts " .. need - have, "yellow"
    elseif way then note = (way.fuse and "core makes " or "ME crafts ") .. need - have end
    rows[i] = { pretty(c[1]), need, note, col }
    for k, v in pairs(s) do short[k] = (short[k] or 0) + v end
    for k, v in pairs(m) do maybe[k] = (maybe[k] or 0) + v end
  end
  return { type = "plan", id = r.id, n = n, rows = rows, short = shortText(short), maybe = next(maybe) ~= nil, ready = stock ~= nil,
           need = r.tier, tier = tier, round = r.round, have = #inj, power = r.power * times }
end

------------------------------------------------------------------------------------------ asking the ME to craft
-- "making" = the ME is on it, "cant" = it won't
local function craft(name, n)
  local now, a = os.clock(), asked[name]
  n = math.max(1, math.ceil(n))
  if a and now < a.till then
    if a.bad then return "cant" end
    if now - a.at < 6 then return "making" end
    if ask(bridge, "isCrafting", { name = name }) == true then a.till, a.ran = now + 30, true; return "making" end
    if not a.ran and not a.looked then a.looked = true; return "making" end   -- it may just have finished: count again first
    if a.ran then asked[name] = nil; return "making"
    elseif a.n > 1 then n = math.min(n, math.floor(a.n / 2))   -- too big for what is in the ME: try half
    else asked[name] = { till = now + 45, bad = true }; return "cant" end
  end
  local busy = ask(bridge, "isCrafting", { name = name }) == true
  if not busy and not ask(bridge, "craftItem", { name = name, count = n }) then asked[name] = { till = now + 45, bad = true }; return "cant" end
  asked[name] = { at = now, till = now + 30, n = n, ran = busy or nil, had = stock and stock.n[name] or 0 }
  return "making"
end
-- gets n of an item into the ME. Answers "ok", a recipe the core has to make first, or nil + a note + is it bad
local nextStep
local function ensure(o, item, n, depth)
  local have = free(item, o)
  if have >= n then return "ok" end
  local way = use(poolFor(o), item, n, {}, {}, {})
  if not way then return nil, "Need " .. n - have .. " more " .. pretty(item) .. why(item), true end
  if way.fuse then return nextStep(o, way, depth + 1) end
  if way.parts and depth < 12 then
    local note, bad
    for _, c in ipairs(way.parts) do
      local s, t, b = ensure(o, c[1], math.ceil((n - have) / way.out) * c[2], depth + 1)
      if type(s) == "table" then return s end
      if not s then note, bad = note or t, bad or b end
    end
    if note then return nil, note, bad end
  end
  if craft(item, n - have) == "making" then return nil, "ME is crafting " .. pretty(item), false end
  return nil, "The ME can't craft " .. pretty(item) .. " now", true
end
function nextStep(o, r, depth)
  local first, note, bad
  local need = {}                         -- the same thing in the core and round it counts together
  for _, c in ipairs(r.parts) do need[c[1]] = (need[c[1]] or 0) + c[2] end
  for item, n in pairs(need) do
    local s, t, b = ensure(o, item, n, depth or 0)
    if type(s) == "table" then first = first or s
    elseif not s then note, bad = note or t, bad or b end
  end
  if first then return first end
  if note then return nil, note, bad end
  return r
end

------------------------------------------------------------------------------------------ the core
local function credit(name)
  local j = job; job, loaded = nil, false
  local r = j and BYID[j.id]
  if r and r.item == name and not j.sub then for _, o in ipairs(queue) do
    if o.id == j.id and o.made < o.want then
      o.made = math.min(o.want, o.made + r.out)
      if o.made >= o.want then count = count + 1; o.fin = count; o.note, o.bad = nil, nil end
      break
    end
  end end
  save(); dirty = true
end
-- takes what is finished out of the core. false = it is still in there
local function pull(l)
  local out = l[2]
  if not out then return true end
  local n = ask(bridge, "importItem", core, { name = out.name, count = out.count })
  if (tonumber(n) or 0) < 1 then say("The ME won't take the finished item. Is it full?", colors.red); return false end
  l[2] = nil
  credit(out.name)
  return true
end
-- which one of an item to use: the one with the least on it (modules, enchantments), so your best gear goes last
local function filterFor(name)
  local best, kinds = nil, stock and stock.kinds[name] or {}
  for _, k in ipairs(kinds) do if k.count > 0 and (not best or k.size < best.size) then best = k end end
  local f = { name = name, count = 1 }
  if plain(name) then f.nbtHash = "" elseif best and #kinds > 1 then f.nbtHash = best.nbt or "" end
  return f, best
end
-- what I put on the injectors goes back when nothing comes of it
local function unload()
  local jobs, ok = {}, true
  for i, p in ipairs(inj) do jobs[i] = function()
    local l = slots(p)
    if not l or l[1] and (tonumber((ask(bridge, "importItem", p, {}))) or 0) < 1 then ok = false end end end
  all(jobs)
  if ok then loaded = false; save() end
  stockAt = -1e9
end
-- one of each thing on its own injector, the others empty. true, or nil + why
local function fill(r)
  local got, jobs = {}, {}
  for i, p in ipairs(inj) do jobs[i] = function() got[i] = slots(p) end end
  all(jobs)
  local need, empty, evict = {}, {}, {}
  for i = 2, #r.parts do need[r.parts[i][1]] = r.parts[i][2] end
  for i, p in ipairs(inj) do
    if not got[i] then find(); return nil, "I lost an injector" end
    local it = got[i][1]
    if not it then empty[#empty + 1] = p
    elseif (need[it.name] or 0) > 0 and (tonumber(it.count) or 1) == 1 then need[it.name] = need[it.name] - 1
    else evict[#evict + 1] = p end
  end
  if #evict > 0 then
    local ok, j = true, {}
    for i, p in ipairs(evict) do j[i] = function() if (tonumber((ask(bridge, "importItem", p, {}))) or 0) < 1 then ok = false end end end
    all(j)
    if not ok then return nil, "The ME won't take back what is on an injector" end
    for _, p in ipairs(evict) do empty[#empty + 1] = p end
    lookAtME()
  end
  local put, bad, at = {}, nil, 0
  for i = 2, #r.parts do local name = r.parts[i][1]
    for _ = 1, need[name] or 0 do
      at = at + 1
      local p, f, kind = empty[at], filterFor(name)
      if not p then return nil, "Not enough empty injectors" end
      if kind then kind.count = kind.count - 1 end
      put[#put + 1] = function() if (tonumber((ask(bridge, "exportItem", p, f))) or 0) < 1 then bad = bad or name end end
    end
    need[name] = 0
  end
  if #put > 0 and not loaded then loaded = true; save() end
  all(put)
  if bad then return nil, "The ME Bridge can't move " .. pretty(bad) .. " here" end
  return true
end
local function millions(n) return n >= 1e9 and ("%.3gB"):format(n / 1e9) or n >= 1e6 and ("%.3gM"):format(n / 1e6) or n >= 1e3 and ("%.3gk"):format(n / 1e3) or tostring(n) end
-- makes r once. Answers true, or nil + why it can't
local function run(r, sub)
  local l = slots(core)
  if not l then find(); return nil, "I lost the core" end
  if not pull(l) then return nil, status end
  if l[1] and l[1].name ~= r.base then return nil, "Take the " .. pretty(l[1].name) .. " out of the core by hand" end
  if l[1] and not job then return nil, "Take the " .. pretty(l[1].name) .. " out of the core by hand" end
  local ok, bad = fill(r)
  if not ok then return nil, bad end
  if not job or job.id ~= r.id then job = { id = r.id, sub = sub or nil }; save() end   -- so a restart knows what is in there
  local inIt = l[1] and tonumber(l[1].count) or 0
  if inIt < r.baseN then                  -- the core's own item goes in last: it can only come out by hand
    local f = filterFor(r.base); f.count = r.baseN - inIt
    local n = tonumber((ask(bridge, "exportItem", core, f))) or 0
    if n < f.count then
      if inIt + n < 1 then job = nil; save() end
      return nil, "The ME Bridge can't move " .. pretty(r.base) .. " into the core"
    end
  end
  stockAt = -1e9
  local pulses, pulsed, last, lastAt, fullAt = 0, -1e9, -1, os.clock(), nil
  while true do
    if os.clock() - stockAt > 30 then lookAtME() end
    l = slots(core)
    if not l then find(); return nil, "I lost the core" end
    if l[2] then if pull(l) then return true end sleep(3)
    elseif not l[1] then
      sleep(0.5); l = slots(core)          -- between one look and the next it may just have finished
      if l and not l[2] and not l[1] then job = nil; save(); return nil, "Someone took it out of the core" end
    else
      local e, cap, jobs = 0, 0, {}
      for i, p in ipairs(inj) do jobs[i] = function() e = e + (tonumber((ask(p, "getEnergy"))) or 0); cap = cap + (tonumber((ask(p, "getEnergyCapacity"))) or 0) end end
      all(jobs)
      local now = os.clock()
      if cap <= 0 then                    -- not started (or stopped): injectors only want power during a craft
        fullAt = nil
        if now - pulsed > 2 then
          if pulses >= 4 then return nil, "Won't start: injectors too low, too close or blocked" end
          pulses, pulsed = pulses + 1, now
          redstone.setOutput(side, true); sleep(0.3); redstone.setOutput(side, false)
        end
      else
        pulses = 0
        if e ~= last then last, lastAt = e, now end
        if e < cap then
          fullAt = nil
          if now - lastAt > 20 then say("No power is getting to the injectors", colors.red)
          else say(("%s: charging %d%%"):format(r.label, math.floor(e / cap * 100)), colors.lime) end
        else
          fullAt = fullAt or now; say(r.label .. ": fusing", colors.lime)
          if now - fullAt > 120 then fullAt = now; redstone.setOutput(side, true); sleep(0.3); redstone.setOutput(side, false) end
        end
      end
    end
    sleep(0.5)
  end
end

local held                                -- why the thing in the core isn't going
local function worker()
  for s in pairs(SIDE) do redstone.setOutput(s, false) end
  find()
  while true do
    if problem then say(problem, colors.red); sleep(2); find()
    elseif ask(bridge, "isOnline") ~= true then say("The ME Bridge is offline (no channel or power)", colors.red); sleep(3); find()
    elseif job then                       -- something is in the core: that one first
      if not stock then lookAtME() end
      local l = slots(core)
      local ok, bad = true, nil
      if l and not l[1] and not l[2] then job = nil; save() else ok, bad = run(BYID[job.id]) end
      held = not ok and bad or nil
      if held then say(held, colors.red); sleep(3); find() end
    else
      held = nil
      if not stock or os.clock() - stockAt > 30 then lookAtME() end
      if os.clock() - foundAt > 30 then find() end   -- machines can come back without a word
      local waiting, did
      if not paused then for _, o in ipairs(queue) do if o.made < o.want and not did then
        waiting = waiting or o
        if not o.wait or os.clock() >= o.wait then
          local r, note, bad = BYID[o.id], nil, true
          if os.clock() - stockAt > 1 then lookAtME() end
          local short, pool = {}, poolFor(o)
          for _, c in ipairs(r.parts) do use(pool, c[1], c[2], short, {}, { [r.item] = true }) end
          for k, n in pairs(stock.crafting) do if short[k] then short[k] = short[k] > n and short[k] - n or nil end end
          local s
          if not able(r) then note = r.label .. (r.round > #inj and " needs " .. r.round .. " injectors, I see " .. #inj or " needs " .. TIERS[r.tier] .. " injectors")
          elseif next(short) then note = "Need " .. table.concat(shortText(short), ", ")
          else s, note, bad = nextStep(o, r) end
          if s then
            o.note, o.bad = s == r and "Making one now" or "Making " .. s.label .. " first", false
            say("Loading " .. s.label, colors.lime); dirty = true
            local ok
            ok, note = run(s, s ~= r)
            did, bad = true, true
            if ok then note = nil end
          end
          if note then o.note, o.bad, o.wait = note, bad, os.clock() + (bad and 10 or 3); dirty = true end
        end
      end end end
      if did then sleep(0)
      elseif loaded then unload(); sleep(0.5)
      elseif paused then say("Paused", colors.yellow); sleep(0.5)
      elseif waiting then say(waiting.bad and "Waiting: " .. (waiting.note or "materials") or waiting.note or "Waiting", waiting.bad and colors.orange or colors.yellow); sleep(0.5)
      else say("Ready. Order on stockkeep's Fusion page", colors.lightGray); sleep(0.5) end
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
local function order(id, n, tag)          -- tag: stockkeep ordered it for a module, so it is kept apart from your own orders
  local r, o = BYID[id], nil
  n = math.ceil(n / r.out) * r.out
  for _, q in ipairs(queue) do if q.id == id and q.tag == tag and q.made < q.want then o = q end end
  count = count + 1
  if o then o.want, o.wait = math.min(9999, o.want + n), nil
  else uid = uid + 1; queue[#queue + 1] = { id = id, want = n, made = 0, uid = uid, placed = count, tag = tag } end
  for k, a in pairs(asked) do if a.bad then asked[k] = nil end end   -- try those again now
end
local function remove(id) for k, o in ipairs(queue) do if o.uid == id then table.remove(queue, k); return end end end
local function cancel(tag) for k = #queue, 1, -1 do if queue[k].tag == tag then table.remove(queue, k) end end end
local function clearDone() for k = #queue, 1, -1 do if queue[k].made >= queue[k].want then table.remove(queue, k) end end end
local function setTier(t) tier = t; for _, o in ipairs(queue) do o.wait = nil end if problem and problem:find("^Which") then problem = "Starting" end end

------------------------------------------------------------------------------------------ this computer's own screen
local hit, scroll = {}, 0
local function draw()
  local buf = window.create(term.current(), 1, 1, term.current().getSize())
  buf.setVisible(false)
  local w, h = buf.getSize()
  hit = {}
  local function put(x, y, s, fg, bg)
    if y < 1 or y > h then return end
    buf.setCursorPos(x, y); buf.setTextColor(fg or colors.white); buf.setBackgroundColor(bg or colors.black); buf.write(s)
  end
  local function button(x, y, s, fg, bg, fn)
    s = " " .. s .. " "; put(x, y, s, fg, bg); hit[#hit + 1] = { x, y, x + #s - 1, fn }
    return x + #s + 1
  end
  buf.setBackgroundColor(colors.black); buf.clear()
  put(1, 1, (" "):rep(w), nil, colors.gray); put(2, 1, "Fusion " .. VERSION, nil, colors.gray)
  local t = link and "linked to stockkeep" or "stockkeep not found yet"
  put(w - #t, 1, t, link and colors.lime or colors.orange, colors.gray)
  put(2, 2, status:sub(1, w - 2), statusCol)
  local x = 2
  put(2, 4, "Your injectors (the lowest kind you use):", colors.lightGray)
  for i, n in ipairs(TIERS) do x = button(x, 5, n, tier == i and colors.black or colors.white, tier == i and colors.lime or colors.gray, function() setTier(i) end) end
  put(2, 6, #inj .. " injectors on the cable. 12 make everything.", #inj >= 12 and colors.lime or colors.lightGray)
  local rows = math.floor((h - 9) / 2)
  scroll = math.max(0, math.min(scroll, #queue - rows))
  put(2, 8, "Queue", colors.yellow)
  if #queue == 0 then put(2, 9, "Empty. Order on stockkeep's Fusion page.", colors.lightGray) end
  for i = 1, rows do
    local o = queue[scroll + i]; if not o then break end
    local y, done = 7 + i * 2, o.made >= o.want
    local n = o.made .. "/" .. o.want
    put(2, y, BYID[o.id].label:sub(1, w - 14), colors.white); put(w - 4 - #n, y, n, done and colors.lime or colors.white)
    button(w - 3, y, "x", colors.white, colors.red, function() remove(o.uid); save() end)
    put(4, y + 1, (done and "Done, in your ME" or o.note or "Waiting its turn"):sub(1, w - 5), done and colors.lime or o.bad and colors.orange or colors.lightGray)
  end
  x = button(2, h, paused and "Resume" or "Pause", colors.black, paused and colors.lime or colors.yellow, function() paused = not paused; save() end)
  x = button(x, h, "Clear done", colors.white, colors.gray, function() clearDone(); save() end)
  if link then button(w - 8, h, "Unlink", colors.white, colors.gray, function() link = nil; save() end) end
  buf.setCursorBlink(false); buf.setVisible(true)
end

------------------------------------------------------------------------------------------ stockkeep's Fusion page
local PROTO = "fusion"
local updateNote, updateNow = nil, false
local sentStock, sentText, sentAt, numbersAt = nil, nil, -1e9, nil
local function openModems()
  for _, n in ipairs(peripheral.getNames()) do if hasType(n, "modem") and not rednet.isOpen(n) then rednet.open(n) end end
end
local function catalogue()
  local l = {}
  for i, r in ipairs(LIST) do l[i] = { r.id, r.label, r.group, r.tier, r.out, r.power, r.round, r.item, r.parts } end
  local wired = {}
  for _, n in ipairs(peripheral.getNames()) do wired[#wired + 1] = n .. " = " .. table.concat({ peripheral.getType(n) }, ", ") end
  rednet.send(link, { type = "list", list = l, groups = GROUPS, tiers = TIERS, wired = wired }, PROTO)
end
local function numbers()                  -- per recipe: can make, in the ME
  if not stock then return end
  local l, pool = {}, leftover()
  for i, r in ipairs(LIST) do l[i] = { canMake(r, pool), stock.n[r.item] or 0 } end
  rednet.send(link, { type = "stock", n = l }, PROTO)
end
local function news()
  local q = {}
  for i, o in ipairs(queue) do
    local r, done = BYID[o.id], o.made >= o.want
    q[i] = { o.uid, r.label, o.made, o.want, done and "Done, in your ME" or o.note or "Waiting its turn", o.bad and not done or false, r.tier, o.tag or false }
  end
  return { type = "state", queue = q, status = status, bad = statusCol == colors.red, paused = paused, ack = ack, version = VERSION, oops = updateNote, tier = tier, injectors = #inj }
end
local function tell(force)
  if not link then return end
  local m = news()
  local text = textutils.serialize(m)
  if force or text ~= sentText or os.clock() - sentAt > 8 then sentText, sentAt = text, os.clock(); rednet.send(link, m, PROTO) end
  local queued = {}; for i, o in ipairs(queue) do queued[i] = o.id .. o.want - o.made end
  queued = table.concat(queued, " ")
  if stock and (force or sentStock ~= stockAt and stockAt > 0 or numbersAt ~= queued) then sentStock, numbersAt = stockAt, queued; numbers() end
end
local function heard(from, m)
  if type(m) ~= "table" then return end
  if m.type == "hello" then
    if not link then link = from; ack = 0; save(); dirty = true end
    if link == from then catalogue(); tell(true) end
  elseif from ~= link then return
  elseif m.type == "look" and BYID[m.id] and type(m.n) == "number" and m.n >= 1 and m.n <= 9999 then
    rednet.send(link, plan(BYID[m.id], m.n), PROTO)
    if os.clock() - stockAt > 5 then stockAt = -1e9 end   -- and count again
  elseif m.type == "cmd" and type(m.seq) == "number" then
    if m.seq > ack then
      ack = m.seq
      if m.what == "add" and BYID[m.id] and type(m.n) == "number" and m.n >= 1 and m.n <= 9999 and m.n % 1 == 0 then order(m.id, m.n, type(m.tag) == "string" and m.tag or nil)
      elseif m.what == "update" then updateNow, updateNote = true, nil
      elseif m.what == "remove" then remove(m.uid)
      elseif m.what == "pause" then paused = m.on == true
      elseif m.what == "tier" and TIERS[m.tier] then setTier(m.tier)
      elseif m.what == "cancel" and type(m.tag) == "string" then cancel(m.tag)
      elseif m.what == "clear" then clearDone() end
      save(); dirty = true
    end
    tell(true)
  end
end
local function radio()
  openModems()
  if link then catalogue() end            -- stockkeep may still have the list of an older version
  local timer = os.startTimer(1)
  while true do
    local e, a, b, c = os.pullEvent()
    if e == "rednet_message" and c == PROTO then heard(a, b)
    elseif e == "timer" and a == timer then
      tell()
      if updateNow then
        updateNow = false
        local ok, bad = install("fusion", shell and shell.getRunningProgram() or "startup.lua")
        if ok then os.reboot() end        -- a craft that is running carries on after the restart
        updateNote = bad; tell(true)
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
    elseif (e[1] == "peripheral" or e[1] == "peripheral_detach") and not problem then
      if e[1] == "peripheral" and isInjector(e[2]) then find() elseif e[2] == bridge or e[2] == core or e[2] == side then find()
      else for _, p in ipairs(inj) do if p == e[2] then find(); break end end end
    end
  end
end

parallel.waitForAny(ui, worker, radio)
-- end of file
