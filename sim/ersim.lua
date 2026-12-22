-- ersim: Extreme Reactors 2 (Minecraft 1.21.1) reactor, turbines and a power bank, plus just enough
-- of CC: Tweaked to run the real brcontrol. Formulas follow the mod's source (branch 1.21):
-- ReactorLogic, TurbineLogic, TurbineData, FluidContainer. Multipliers are All the Mods 10's.
local M = {}

local POWER = 4.0 * 3.0          -- powerProductionMultiplier x reactor/turbine multiplier
local FUEL_USE = 0.8             -- fuelUsageMultiplier
local exp, cos, pi, floor, min, max, pow = math.exp, math.cos, math.pi, math.floor, math.min, math.max, math.pow

--        absorption, heat efficiency, moderation, conductivity
M.MODERATORS = {
  air = { 0.1, 0.25, 1.1, 0.05 }, water = { 0.33, 0.5, 1.33, 0.1 }, graphite = { 0.10, 0.50, 2.00, 2 },
  gold = { 0.52, 0.80, 1.45, 2 }, diamond = { 0.55, 0.85, 1.50, 3 }, enderium = { 0.60, 0.88, 1.60, 3 },
}
--        efficiency, exponent bonus, drag
M.COILS = {
  iron = { 1, 1, 1 }, gold = { 2, 1, 1.75 }, electrum = { 2.5, 1, 2 }, platinum = { 3, 1, 2.5 },
  enderium = { 3, 1.02, 3 }, ludicrite = { 5.23, 1.03939, 3.45 },
}

---------------------------------------------------------------------------------------------------
-- reactor. o: x, z, h = inside size; layout = rows of letters ("F" fuel, "." moderator); moderator

function M.reactor(o)
  local r = { x = o.x, z = o.z, h = o.h, active = o.active or false, passive = o.passive, fuelT = 20, caseT = 20,
              water = 0, steam = 0, vaporised = 0, energy = 0, made = 0, fertility = 1, burn = 0,
              waste = 0, fuelUsed = 0, burnt = 0, pump = o.pump or 0, assembled = true }
  local mod = M.MODERATORS[o.moderator or "graphite"]
  local cols, grid = {}, {}
  for zz = 1, o.z do
    grid[zz] = {}
    for xx = 1, o.x do
      local ch = o.layout[zz]:sub(xx, xx)
      grid[zz][xx] = ch
      if ch == "F" then cols[#cols + 1] = { x = xx, z = zz, rod = 100 } end
    end
  end
  local at = {}
  for i, c in ipairs(cols) do at[c.z * 100 + c.x] = c; c.i = i end
  r.cols = cols
  local rodBlocks = #cols * o.h
  local volume = o.x * o.z * o.h
  local ox, oz, oh = o.x + 2, o.z + 2, o.h + 2
  local parts = ox * oz * oh - volume + rodBlocks
  r.fuelMax = rodBlocks * 4000
  r.fuel = o.fuel or r.fuelMax
  r.tank = r.passive and 0 or min(200000, (ox * oz * oh - volume) * 1000)
  r.water = r.passive and 0 or (o.water or r.tank)
  r.energyMax = parts * 30000 * POWER
  local DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
  local ktf = 0
  for _, c in ipairs(cols) do
    for _, d in ipairs(DIRS) do
      local ch = grid[c.z + d[2]] and grid[c.z + d[2]][c.x + d[1]]
      if ch == nil or ch == "" then ktf = ktf + 0.6 elseif ch ~= "F" then ktf = ktf + mod[4] end
    end
  end
  ktf = ktf * o.h
  local ktc = 0.6 * 2 * (o.x * o.h + o.x * o.z + o.h * o.z)
  local loss = 0.001 * 2 * (ox * oh + ox * oz + oh * oz)
  local nextCol = 1

  function r.tick()
    if not r.assembled then return end
    if r.active and r.fuel > 0 then
      local c = cols[nextCol]; nextCol = nextCol % #cols + 1
      local T = r.fuelT
      local out = (100 - c.rod) / 100
      local raw = (r.fuel + floor(r.waste / 100)) * 0.01
      local scaled = pow(pow(raw, 1.05) / #cols, 1.05) * #cols * out
      raw = raw * out
      local eff = scaled * (1 - 0.95 * exp(-10 * exp(-0.0012 * T)))
      local hardness = 0.2 + 0.8 * exp(-15 * exp(-0.0025 * T))
      local fert = r.fertility <= 1 and 1 or (math.log10(r.fertility) + 1)
      local used = 0.0007 * raw / fert * FUEL_USE
      local fuelE, envE, fertAdd = 10 * eff, 0, 0
      for _, d in ipairs(DIRS) do
        local I, H = eff * 0.25, hardness
        for s = 1, 4 do
          if I <= 0.0001 then break end
          local xx, zz = c.x + d[1] * s, c.z + d[2] * s
          local ch = grid[zz] and grid[zz][xx]
          if not ch or ch == "" then break end          -- casing and beyond absorbs nothing useful
          if ch == "F" then
            local ins = at[zz * 100 + xx].rod / 100
            local base = (1 - 0.95 * exp(-10 * exp(-0.0022 * T))) * (1 - H)
            local sc = min(1, base * 0.5)
            local a = (sc + (1 - sc) * ins * 0.5) * I
            fertAdd = fertAdd + (sc - sc * ins * 0.5) * I
            I = max(0, I - a)
            H = H / (1.5 + 1.5 * ins + ins)
            fuelE = fuelE + a * 10
          else
            local a = I * mod[1] * (1 - H)
            I = max(0, I - a)
            H = H / mod[3]
            envE = envE + mod[2] * a * 10
          end
        end
      end
      r.fertility = r.fertility + fertAdd
      r.burn = used
      r.fuelUsed = r.fuelUsed + used
      r.burnt = r.burnt + used
      if r.fuelUsed >= 1 then
        local n = min(r.fuel, floor(r.fuelUsed)); r.fuelUsed = r.fuelUsed - n
        r.fuel = r.fuel - n
        if o.refuel == false then r.waste = r.waste + n else r.fuel = r.fuel + n end   -- waste out, fuel in
      end
      r.fuelT = r.fuelT + fuelE / (rodBlocks * 10)
      r.caseT = r.caseT + envE / (volume * 10)
    end
    r.fertility = max(0, r.fertility - max(0.1, r.fertility / (r.active and 20 or 4000)))
    local d = r.fuelT - r.caseT
    if d > 0.01 then
      local e = d * ktf
      r.fuelT = r.fuelT - e / (rodBlocks * 10); r.caseT = r.caseT + e / (volume * 10)
    end
    if r.passive then
      d = r.caseT - 20
      if d > 0.01 then
        local e = d * ktc * 0.2
        r.made = e * 0.5 * POWER
        r.energy = min(r.energyMax, r.energy + r.made)
        r.caseT = r.caseT - e / (volume * 10)
      end
    else
      d = r.caseT - (r.water > 0 and min(r.caseT, 100) or r.caseT)
      if d > 0.01 then
        local e = d * ktc
        local n = min(r.tank - r.steam, r.water, floor(e / 4))
        if n >= 1 then                                   -- (else the "made" reading keeps its old value)
          r.vaporised = n
          r.water = r.water - n
          r.steam = r.steam + floor(n * 0.85)
          r.caseT = r.caseT - min(e, n * 4) / (volume * 10)
        end
        r.made = r.vaporised
      end
    end
    d = r.caseT - 20
    if d > 1e-6 then r.caseT = r.caseT - max(1, d * loss) / (volume * 10) end
    r.caseT, r.fuelT = max(0, r.caseT), max(0, r.fuelT)
  end
  return r
end

---------------------------------------------------------------------------------------------------
-- turbine. o: blades (blade blocks), shaft, coils (count), coil (material)

function M.turbine(o)
  local c = M.COILS[o.coil or "enderium"]
  local t = { blades = o.blades, mass = (o.blades + o.shaft) * 10, coils = o.coils, active = o.active or false, engaged = true,
              flowMax = 2000, steam = 0, water = 0, tank = 300000, flow = 0, gen = 0, energy = 0, assembled = true,
              vent = "overflow", total = 0, steamUsed = 0, rotor = 0 }
  if o.size then
    local w, h = o.size[1], o.size[2]
    local shell = w * w * h - (w - 2) * (w - 2) * (h - 2)
    t.tank = min(300000, shell * 500)
    t.energyMax = (shell + o.blades + o.shaft) * 20000 * POWER
  else t.energyMax = 600 * 20000 * POWER end
  local I = o.blades * t.mass
  local ind, bonus, drag = c[1] * 0.33, max(1, c[2]), c[3] * 0.1
  local friction, bladeDrag = t.mass * 0.01, 0.00025 * o.blades
  t.rotor = (o.rpm or 0) * I
  function t.rpm() return t.rotor / I end
  function t.tick()
    if not t.assembled then return end
    local v = t.active and min(t.flowMax, t.steam) or 0
    if v <= 0 and t.rotor <= 0 then return end
    local rpm = t.rpm()
    local lift = 0
    if v > 0 then
      local s = min(o.blades * 25, v)
      lift = s * 10
      if s < v then
        local need = floor(v / 25)
        lift = lift + (v - s) * 10 * (1 - (need - o.blades) / need)
      end
      t.bladeEff = lift / (v * 10)
    end
    local torque = t.engaged and rpm * drag * o.coils or 0
    local e = pow(torque, bonus) * ind
    if e > 0 then
      local eff = 0.25 * cos(rpm / (45.5 * pi)) + 0.75
      if rpm < 500 then eff = min(0.5, eff) end
      t.gen = e * eff * POWER                              -- (keeps its old value with the coils off)
      t.energy = min(t.energyMax, t.energy + t.gen)
      t.total = t.total + t.gen
    end
    t.rotor = max(0, t.rotor + lift - torque - rpm * bladeDrag - friction)
    if v > 0 then
      t.steam = t.steam - v
      t.water = min(t.tank, t.water + v)
      t.flow = v
      t.steamUsed = t.steamUsed + v
    end
  end
  return t
end

---------------------------------------------------------------------------------------------------
-- the world: pipes between them, the load, and the computer

function M.world(o)
  local w = { reactor = o.reactor, turbines = o.turbines or {}, bank = o.bank, load = o.load or 0, time = 0,
              calls = 0, sets = 0, monitorCalls = 0, unmet = 0, asked = 0, monitors = o.monitors or 1 }
  local later, timers, queue = {}, {}, {}
  local names = {}

  local function share(amount, list, room, give)           -- the mod splits fluid equally over ports
    local left = amount
    for _ = 1, 4 do
      local open = {}
      for _, x in ipairs(list) do if room(x) > 0 then open[#open + 1] = x end end
      if #open == 0 or left < 1 then break end
      local each = max(1, floor(left / #open))
      for _, x in ipairs(open) do
        local n = min(each, room(x), left); give(x, n); left = left - n
      end
    end
    return amount - left
  end

  local function physics()
    local r = w.reactor
    if r then
      if r.assembled and not r.passive then r.water = min(r.tank, r.water + r.pump) end
      r.tick()
    end
    local live = {}
    for _, t in ipairs(w.turbines) do if t.assembled then live[#live + 1] = t end end
    if r and not r.passive and r.assembled then
      r.steam = r.steam - share(r.steam, live, function(t) return t.tank - t.steam end, function(t, n) t.steam = t.steam + n end)
    end
    for _, t in ipairs(live) do
      t.tick()
      if r and r.assembled and not r.passive then
        local n = min(t.water, r.tank - r.water); t.water = t.water - n; r.water = r.water + n
      end
    end
    -- power: everything pushes into the bank (if any), the load draws from it
    local sources = {}
    for _, t in ipairs(live) do sources[#sources + 1] = t end
    if r and r.passive and r.assembled then sources[#sources + 1] = r end
    local need = w.load
    w.asked = w.asked + need
    if w.bank then
      local b = w.bank
      for _, s in ipairs(sources) do
        local n = min(s.energy, b.max - b.energy); s.energy = s.energy - n; b.energy = b.energy + n
      end
      local n = min(need, b.energy); b.energy = b.energy - n; need = need - n
    end
    if o.uneven then                                       -- one source after another
      for _, s in ipairs(sources) do local n = min(need, s.energy); s.energy = s.energy - n; need = need - n end
    else
      need = need - share(need, sources, function(s) return s.energy end, function(s, n) s.energy = s.energy - n end)
    end
    w.unmet = w.unmet + need
  end

  -- peripherals: reads answer at once, writes happen on the next tick and never report an error;
  -- a machine that isn't complete answers every read with an empty table
  local function machine(obj, reads, writes)
    local p = {}
    for name, f in pairs(reads) do
      p[name] = function(...)
        w.calls = w.calls + 1
        if obj.gone then error("Peripheral not attached", 0) end
        if not obj.assembled then return {} end
        return f(...)
      end
    end
    for name, f in pairs(writes) do
      p[name] = function(...)
        w.sets = w.sets + 1
        if obj.gone then error("Peripheral not attached", 0) end
        local a = { ... }
        later[#later + 1] = function() if obj.assembled then pcall(f, unpack(a)) end end
      end
    end
    p.mbIsAssembled = function() w.calls = w.calls + 1; if obj.gone then error("Peripheral not attached", 0) end; return obj.assembled end
    return p
  end

  if w.reactor then
    local r = w.reactor
    names["BigReactors-Reactor_0"] = { "BigReactors-Reactor", r, machine(r, {
      getVariant = function() return "reinforced" end,
      getActive = function() return r.active end, isActivelyCooled = function() return not r.passive end,
      getNumberOfControlRods = function() return #r.cols end,
      getControlRodLevel = function(i) return r.cols[i + 1] and r.cols[i + 1].rod end,
      getFuelTemperature = function() return r.fuelT end, getCasingTemperature = function() return r.caseT end,
      getFuelAmount = function() return r.fuel end, getFuelAmountMax = function() return r.fuelMax end,
      getWasteAmount = function() return r.waste end, getFuelConsumedLastTick = function() return r.burn end,
      getFuelReactivity = function() return 100 * (r.fertility <= 1 and 1 or math.log10(r.fertility) + 1) end,
      getHotFluidProducedLastTick = function() return r.passive and 0 or r.made end,
      getEnergyProducedLastTick = function() return r.passive and r.made or 0 end,
      getHotFluidAmount = function() return r.steam end, getHotFluidAmountMax = function() return r.tank end,
      getCoolantAmount = function() return r.water end, getCoolantAmountMax = function() return r.tank end,
      getEnergyStored = function() return r.energy end, getEnergyCapacity = function() return r.energyMax end,
    }, {
      setActive = function(v) assert(type(v) == "boolean"); r.active = v end,
      setAllControlRodLevels = function(v) assert(v >= 0 and v <= 100); for _, c in ipairs(r.cols) do c.rod = floor(v + 0.5) end end,
      setControlRodLevel = function(i, v) assert(v >= 0 and v <= 100); r.cols[i + 1].rod = floor(v + 0.5) end,
      setControlRodsLevels = function(m)
        local n = 0; for _ in pairs(m) do n = n + 1 end
        assert(n == #r.cols, "Invalid levels count")
        for i = 1, n do r.cols[i].rod = floor(m[i - 1]) end
      end,
    }) }
  end
  for i, t in ipairs(w.turbines) do
    names["BigReactors-Turbine_" .. (i - 1)] = { "BigReactors-Turbine", t, machine(t, {
      getVariant = function() return "reinforced" end,
      getActive = function() return t.active end, getRotorSpeed = t.rpm,
      getEnergyProducedLastTick = function() return t.gen end, getEnergyStored = function() return t.energy end,
      getEnergyCapacity = function() return t.energyMax end, getFluidFlowRate = function() return t.flow end,
      getFluidFlowRateMax = function() return t.flowMax end, getFluidFlowRateMaxMax = function() return 2000 end,
      getInputAmount = function() return t.steam end, getInductorEngaged = function() return t.engaged end,
      getNumberOfBlades = function() return t.blades end, getRotorMass = function() return t.mass end,
    }, {
      setActive = function(v) assert(type(v) == "boolean"); t.active = v end,
      setInductorEngaged = function(v) assert(type(v) == "boolean"); t.engaged = v end,
      setFluidFlowRateMax = function(v) t.flowMax = max(0, min(2000, floor(v + 0.5))) end,
      setVentOverflow = function() end,
    }) }
  end
  if w.bank then
    local b = w.bank; b.assembled = true
    if b.kind == "matrix" then
      names["inductionPort_0"] = { "inductionPort", b, machine(b, { isFormed = function() return b.assembled end,
        getEnergy = function() return b.energy * 2.5 end, getMaxEnergy = function() return b.max * 2.5 end }, {}) }
    else
      names["BigReactors-Energizer_0"] = { "BigReactors-Energizer", b, machine(b, {
        getEnergyStored = function() return b.energy end, getEnergyCapacity = function() return b.max end }, {}) }
    end
  end
  for i = 1, w.monitors do
    local scale, cx, cy = 1, 1, 1
    local m = { assembled = true, rows = {} }
    local p = {}
    local BW, BH = 6, 4
    local function size() return floor((BW - 0.3125) / (scale * 6 / 64) + 0.5), floor((BH - 0.3125) / (scale * 9 / 64) + 0.5) end
    local function n(f) return function(...) w.monitorCalls = w.monitorCalls + 1; return f(...) end end
    p.getSize = size; p.isColour = function() return true end
    p.setTextScale = n(function(s) assert(s >= 0.5 and s <= 5); scale = s end)
    p.setTextColour = n(function(c) assert(type(c) == "number") end); p.setBackgroundColour = p.setTextColour
    p.clear = n(function() m.rows = {} end)
    p.setCursorPos = n(function(x, y) cx, cy = x, y end)
    p.write = n(function(s)
      local W = size(); local row = m.rows[cy] or string.rep(" ", W)
      m.rows[cy] = (row:sub(1, cx - 1) .. s .. row:sub(cx + #s)):sub(1, W); cx = cx + #s
    end)
    names["monitor_" .. (i - 1)] = { "monitor", m, p }
  end
  w.names = names

  -- the computer
  local co, waiting
  function w.boot(path, args)
    timers, queue, waiting = {}, {}, nil
    local id = 0
    local files = w.files or {}; w.files = files
    local env = setmetatable({}, { __index = _G })
    env._G = env
    env.os = { clock = function() return w.time / 20 - (w.bootAt or 0) end, time = function() return 12 end, day = function() return 1 end,
      startTimer = function(s) id = id + 1; timers[id] = w.time + max(1, floor(s * 20 + 0.5)); return id end,
      pullEventRaw = function(f) return coroutine.yield(f) end, pullEvent = function(f) return coroutine.yield(f) end,
      getComputerLabel = function() end, getComputerID = function() return 1 end }
    env.peripheral = {
      getNames = function() local l = {}; for k, v in pairs(names) do if not v[2].gone then l[#l + 1] = k end end; return l end,
      getType = function(k) return names[k] and not names[k][2].gone and names[k][1] or nil end,
      wrap = function(k) return names[k] and not names[k][2].gone and names[k][3] or nil end,
      getMethods = function(k) local l = {}; for m in pairs(names[k][3]) do l[#l + 1] = m end; return l end }
    env.fs = { exists = function(p) return files[p] ~= nil end, delete = function(p) files[p] = nil end,
      open = function(p, m) if m == "r" then if not files[p] then return nil end
          return { readAll = function() return files[p] end, close = function() end } end
        w.fileWrites = (w.fileWrites or 0) + 1
        return { write = function(s) files[p] = s end, close = function() end } end }
    env.colours = setmetatable({}, { __index = function() return 32768 end }); env.colors = env.colours
    env.keys = { q = 81 }
    w.term = {}
    env.term = setmetatable({ write = function(s) w.term[#w.term + 1] = s end, clear = function() w.term = {} end }, { __index = function() return function() end end })
    env.print = function(...) w.term[#w.term + 1] = table.concat({ ... }, " ") end
    env.sleep = function() end
    local h = assert(io.open(path, "r")); local src = h:read("*a"); h:close()
    local f = assert(loadstring(src, "=brcontrol")); setfenv(f, env)
    w.bootAt = w.time / 20
    co = coroutine.create(f)
    local ok, err = coroutine.resume(co, unpack(args or {}))
    if not ok then error("program crashed: " .. tostring(err)) end
  end
  function w.stopComputer() co = nil end
  local function feed(...)
    if not co then return end
    if coroutine.status(co) == "dead" then error("program ended") end
    local ok, err = coroutine.resume(co, ...)
    if not ok then error("program crashed: " .. tostring(err)) end
  end
  function w.event(...) feed(...) end

  function w.run(seconds, each)
    for _ = 1, seconds * 20 do
      w.time = w.time + 1
      local l = later; later = {}
      for i = 1, #l do l[i]() end
      physics()
      for tid, at in pairs(timers) do if at <= w.time then timers[tid] = nil; feed("timer", tid) end end
      if each and w.time % 20 == 0 then each(w) end
      for _, line in ipairs(w.term or {}) do if tostring(line):find("Error:", 1, true) then error("brcontrol shows " .. table.concat(w.term, "|")) end end
    end
  end
  return w
end

return M
