-- Scenarios for brcontrol. Usage (from the repo folder): luajit sim/tests.lua [name-part] [-v]
-- or a share of them, e.g. "2/6" = the second sixth (sim/run.sh runs all shares at once).
local S = dofile("sim/ersim.lua")
local only, verbose, part, parts
for _, a in ipairs(arg) do if a == "-v" then verbose = true elseif a:match("^%d+/%d+$") then part, parts = a:match("(%d+)/(%d+)") else only = a end end
local PROGRAM = "brcontrol"

local L3 = { "F.F", ".F.", "F.F" }
local L5 = { "F.F.F", ".....", "F.F.F", ".....", "F.F.F" }
local L7 = { "F.F.F.F", ".F.F.F.", "F.F.F.F", ".F.F.F.", "F.F.F.F", ".F.F.F.", "F.F.F.F" }
local function small(o) o = o or {}; return S.reactor{ x = 3, z = 3, h = o.h or 3, layout = L3, moderator = o.mod or "graphite", passive = o.passive, pump = o.pump or 2000, fuel = o.fuel, refuel = o.refuel, water = o.water } end
local function medium(o) o = o or {}; return S.reactor{ x = 5, z = 5, h = o.h or 5, layout = L5, moderator = o.mod or "graphite", passive = o.passive, pump = o.pump or 5000, fuel = o.fuel, refuel = o.refuel, water = o.water } end
local function large(o) o = o or {}; return S.reactor{ x = 7, z = 7, h = o.h or 12, layout = L7, moderator = o.mod or "diamond", pump = o.pump or 20000 } end
-- 80 blades; coil counts that suit 1,800 RPM
local FIT = { gold = 63, electrum = 55, enderium = 37, ludicrite = 32 }
local function turbine(coil, o) o = o or {}; return S.turbine{ blades = o.blades or 80, shaft = o.shaft or 18, coils = o.coils or FIT[coil or "enderium"], coil = coil or "enderium", rpm = o.rpm } end
local function many(n, coil, o) local l = {}; for i = 1, n do l[i] = turbine(coil, o) end; return l end

local tests, failed, ran = {}, 0, 0
local function test(name, f) tests[#tests + 1] = { name, f } end
local problems
local function check(ok, text) if not ok then problems[#problems + 1] = text end end
local function k(n) return ("%.1fk"):format(n / 1000) end

-- watches a run: temperature, speeds, how often turbines change over
local function watch(w)
  local s = { hot = 0, over = 0, flips = 0, minRpm = 1e9, last = {}, n = 0, power = 0 }
  local before = 0
  for _, t in ipairs(w.turbines) do before = before + t.total end
  s.each = function()
    s.n = s.n + 1
    if w.reactor then s.hot = math.max(s.hot, w.reactor.fuelT) end
    for i, t in ipairs(w.turbines) do
      s.over = math.max(s.over, t.rpm())
      if s.last[i] ~= nil and s.last[i] ~= t.engaged then s.flips = s.flips + 1 end
      s.last[i] = t.engaged
      if t.engaged then s.minRpm = math.min(s.minRpm, t.rpm()) end
    end
  end
  s.mean = function() local a = 0; for _, t in ipairs(w.turbines) do a = a + t.total end; return (a - before) / (s.n * 20) end
  return s
end
local function show(w, label)
  if not verbose then return end
  local r = w.reactor
  local l = {}
  for _, t in ipairs(w.turbines) do l[#l + 1] = ("%s%s %.0frpm %.0fmB %s"):format(t.active and "on" or "off", t.engaged and "+coil" or "", t.rpm(), t.flowMax, k(t.gen)) end
  print(("   [%s] t=%.0fs rods %.1f fuel %.0fC steam %.0f water %.0f made %.0f bank %s | %s"):format(label, w.time / 20, r.cols[1].rod, r.fuelT, r.steam, r.water, r.made * 0.85,
    w.bank and ("%.0f%%"):format(100 * w.bank.energy / w.bank.max) or "-", table.concat(l, "  ", 1, math.min(3, #l))))
end
local function steady(w, seconds, per)       -- run, then watch a stretch in steady state
  w.run(seconds); show(w, "settled")
  local s = watch(w); w.run(per or 600, s.each); show(w, "after")
  return s
end
local function speedOK(w, s, what, peak)
  local far = 0
  for _, t in ipairs(w.turbines) do if t.engaged then far = math.max(far, math.abs(t.rpm() - (peak or 1800))) end end
  check(far <= (peak or 1800) * 0.06, what .. (": running %d RPM off the best speed"):format(far))
  check(s.flips == 0, what .. ": coils switched " .. s.flips .. " times while steady")
end

for _, coil in ipairs{ "gold", "electrum", "enderium", "ludicrite" } do
  test("1 turbine cold start, " .. coil, function()
    local w = S.world{ reactor = small(), turbines = many(1, coil), load = 1e9 }
    w.boot(PROGRAM)
    local s = steady(w, 1500)
    speedOK(w, s, coil); check(s.hot < 1000, "hot: " .. s.hot)
    return k(s.mean()) .. " FE/t"
  end)
end
for _, n in ipairs{ 4, 12 } do
  test(n .. " turbines cold start, all power used", function()
    local w = S.world{ reactor = n == 4 and medium() or large(), turbines = many(n), load = 1e9 }
    w.boot(PROGRAM)
    local s = steady(w, 2400)
    speedOK(w, s, n .. " turbines"); check(s.hot < 1300, "hot: " .. s.hot)
    check(s.mean() > n * 250000, "power only " .. k(s.mean()))
    return k(s.mean()) .. " FE/t"
  end)
end
test("built for 900 RPM (twice the coils)", function()
  local w = S.world{ reactor = small(), turbines = many(1, "enderium", { coils = 74 }), load = 1e9 }
  w.boot(PROGRAM); local s = steady(w, 1800); speedOK(w, s, "900", 900); return k(s.mean()) .. " FE/t"
end)
test("too few coils (would run away)", function()
  local w = S.world{ reactor = small(), turbines = many(1, "enderium", { coils = 20 }), load = 1e9 }
  w.boot(PROGRAM); local s = steady(w, 1800); speedOK(w, s, "few coils"); check(s.over < 2000, "overspeed " .. s.over); return k(s.mean()) .. " FE/t"
end)
test("far too many coils", function()
  local w = S.world{ reactor = small(), turbines = many(1, "enderium", { coils = 120 }), load = 1e9 }
  w.boot(PROGRAM); local s = steady(w, 1800); check(s.flips == 0, "coils switched " .. s.flips); check(s.mean() > 50000, "power " .. s.mean()); return k(s.mean()) .. " FE/t"
end)
test("few blades (32)", function()
  local w = S.world{ reactor = small(), turbines = many(1, "enderium", { blades = 32, coils = 14 }), load = 1e9 }
  w.boot(PROGRAM); local s = steady(w, 1800); speedOK(w, s, "few blades"); return k(s.mean()) .. " FE/t"
end)
test("reactor too small for its turbines", function()
  local w = S.world{ reactor = small(), turbines = many(4), load = 1e9 }
  w.boot(PROGRAM); local s = steady(w, 3600, 1800)
  check(s.flips == 0, "coils switched " .. s.flips); check(s.mean() > 230000, "power only " .. k(s.mean())); return k(s.mean()) .. " FE/t"
end)
test("reactor too small for even one turbine", function()
  local w = S.world{ reactor = small{ h = 1 }, turbines = many(1), load = 1e9 }
  w.boot(PROGRAM); local s = steady(w, 3600, 1800)
  check(s.flips == 0, "coils switched " .. s.flips); check(s.mean() > 80000, "power only " .. k(s.mean())); return k(s.mean()) .. " FE/t"
end)
for _, kind in ipairs{ "energizer", "matrix" } do
  test("bank (" .. kind .. "): power use rises and falls", function()
    local w = S.world{ reactor = medium(), turbines = many(4), load = 600000, bank = { kind = kind, energy = 0, max = 2e9 } }
    w.boot(PROGRAM); w.run(3600); show(w, "2 of 4 needed")
    w.unmet = 0
    for _, load in ipairs{ 0, 1000000, 100000, 1000000, 600000 } do
      local s = watch(w); w.load = load; w.run(3600, s.each); show(w, "load " .. k(load))
      check(s.flips <= 40, "load " .. k(load) .. ": " .. s.flips .. " coil switches in an hour"); check(s.hot < 1000, "hot")
      local making = 0
      for _, t in ipairs(w.turbines) do if t.active and t.engaged then making = making + 1 end end
      if load == 0 then check(making == 0, making .. " turbines still making power into a full bank") end
    end
    check(w.unmet == 0, "ran out of power: " .. k(w.unmet)); 
  end)
end
test("full bank, nobody using power", function()
  local w = S.world{ reactor = medium(), turbines = many(4, nil, { rpm = 1800 }), load = 0, bank = { energy = 2e9, max = 2e9 } }
  w.boot(PROGRAM); w.run(1200); local burnt = w.reactor.burnt
  local s = watch(w); w.run(3600, s.each); show(w, "idle")
  local idle = w.reactor.burnt - burnt
  check(s.flips == 0, "flips"); check(w.reactor.burnt - burnt < 400, "burnt " .. (w.reactor.burnt - burnt) .. " mB in an idle hour")
  for _, t in ipairs(w.turbines) do check(t.rpm() > 1600, "standby turbine only at " .. t.rpm()) end
  w.load = 1e6; w.run(3600); check(w.bank.energy > 2e8, "bank ran down"); check(w.unmet == 0, "unmet")
  return ("%.0f mB fuel in an idle hour"):format(idle)
end)
test("no bank: demand on and off, drained one after another", function()
  local w = S.world{ reactor = medium(), turbines = many(4), load = 1e6, uneven = true }
  w.boot(PROGRAM); w.run(2400); w.unmet, w.asked = 0, 0
  for i = 1, 6 do w.load = i % 2 == 1 and 0 or 700000; w.run(900); show(w, "load " .. k(w.load)) end
  check(w.unmet < w.asked * 0.01, "missed " .. ("%.1f%%"):format(100 * w.unmet / w.asked) .. " of the power")
end)
for _, at in ipairs{ 20, 200, 380, 900, 1500 } do
  test("computer restarts after " .. at .. " s", function()
    local w = S.world{ reactor = medium(), turbines = many(4), load = 1e9 }
    w.boot(PROGRAM); w.run(at); w.boot(PROGRAM); local s = steady(w, 2400); speedOK(w, s, "after restart")
  end)
end
test("computer off for 10 minutes", function()
  local w = S.world{ reactor = medium(), turbines = many(4), load = 1e9 }
  w.boot(PROGRAM); w.run(2000); w.stopComputer(); w.run(600); w.boot(PROGRAM); local s = steady(w, 1200); speedOK(w, s, "after")
end)
test("a turbine is broken up, then rebuilt", function()
  local w = S.world{ reactor = medium(), turbines = many(4), load = 1e9 }
  w.boot(PROGRAM); w.run(2000); w.turbines[2].assembled = false; local s = watch(w); w.run(600, s.each)
  check(s.hot < 1000, "hot"); check(w.reactor.steam < w.reactor.tank * 0.95, "steam tank full")
  w.turbines[2].assembled = true; w.turbines[2].rotor = 0; w.turbines[2].engaged = true; w.turbines[2].active = false
  s = steady(w, 1800); speedOK(w, s, "rebuilt")
end)
test("a turbine's modem is unplugged, then plugged in", function()
  local w = S.world{ reactor = medium(), turbines = many(4), load = 1e9 }
  w.boot(PROGRAM); w.run(2000); w.turbines[2].gone = true; w.event("peripheral_detach", "BigReactors-Turbine_1"); w.run(600)
  w.turbines[2].gone = nil; w.event("peripheral", "BigReactors-Turbine_1"); local s = steady(w, 1800); speedOK(w, s, "back")
end)
test("the reactor is broken up, then rebuilt", function()
  local w = S.world{ reactor = medium(), turbines = many(4), load = 1e9 }
  w.boot(PROGRAM); w.run(2000); w.reactor.assembled = false; w.run(600)
  w.reactor.assembled = true; for _, c in ipairs(w.reactor.cols) do c.rod = 0 end; w.reactor.active = false
  local s = steady(w, 2400); speedOK(w, s, "rebuilt"); check(s.hot < 1000, "hot")
end)
test("water supply fails, then returns", function()
  local w = S.world{ reactor = medium{ pump = 5000 }, turbines = many(4), load = 1e9 }
  w.boot(PROGRAM); w.run(2000); w.reactor.pump = 0; local s = watch(w); w.run(3600, s.each); show(w, "dry")
  check(s.hot < 1500, "dry reactor reached " .. math.floor(s.hot) .. " C")
  w.reactor.pump = 5000; s = steady(w, 3000); speedOK(w, s, "water back")
  return ("hottest %.0f C"):format(s.hot)
end)
for _, pump in ipairs{ 300, 800 } do
  test("weak water supply (" .. pump .. " mB/t for 4 turbines)", function()
    local w = S.world{ reactor = medium{ pump = pump }, turbines = many(4), load = 1e9 }
    w.boot(PROGRAM); local s = watch(w); w.run(3600, s.each); s = steady(w, 600, 3600)
    check(s.hot < 1000, "hot " .. s.hot); check(s.flips <= 4, "coils switched " .. s.flips .. " times")
    check(s.mean() > pump * 200, "power only " .. k(s.mean()))   -- (known weak spot: 300 mB/t could give about 170k); return k(s.mean()) .. " FE/t"
  end)
end
test("starts with no water at all", function()
  local w = S.world{ reactor = medium{ pump = 0, water = 0 }, turbines = many(4), load = 1e9 }
  w.boot(PROGRAM); local s = watch(w); w.run(1800, s.each); check(s.hot < 500, "dry start reached " .. math.floor(s.hot) .. " C")
end)
test("fuel runs out, then refuelled", function()
  local w = S.world{ reactor = medium(), turbines = many(4), load = 1e9 }
  w.boot(PROGRAM); w.run(2000); w.reactor.fuel = 0; w.run(1800); show(w, "no fuel")
  w.reactor.fuel = w.reactor.fuelMax; local s = steady(w, 3000); speedOK(w, s, "refuelled"); check(s.hot < 1000, "hot")
  check(s.mean() > 4 * 250000, "power only " .. k(s.mean()))
end)
test("someone changes the rods, coils and flow by hand", function()
  local w = S.world{ reactor = medium(), turbines = many(4), load = 1e9 }
  w.boot(PROGRAM); w.run(2000); for _, c in ipairs(w.reactor.cols) do c.rod = 0 end; w.turbines[1].engaged = false; w.turbines[2].flowMax = 100; w.turbines[3].active = false
  local s = steady(w, 1800); speedOK(w, s, "put back")
end)
for _, b in ipairs{ false, true } do
  test("passive reactor" .. (b and " with a bank" or ", own buffer"), function()
    local w = S.world{ reactor = medium{ passive = true }, load = 60000, bank = b and { energy = 0, max = 5e8 } or nil }
    w.boot(PROGRAM); w.run(7200); show(w, "60k"); local s = watch(w); w.unmet = 0
    for _, load in ipairs{ 0, 130000, 20000, 100000 } do w.load = load; w.run(3600, s.each); show(w, "load " .. k(load)) end
    check(w.unmet == 0, "ran out: " .. k(w.unmet)); check(s.hot < 1700, "hot " .. s.hot)
    w.load = 0; w.run(7200); local burnt = w.reactor.burnt; w.run(3600); check(w.reactor.burnt - burnt < 60, "burns " .. (w.reactor.burnt - burnt) .. " mB/h when full")
    return ("hottest %.0f C"):format(s.hot)
  end)
end
test("no reactor, no turbines, no monitor", function() local w = S.world{ monitors = 0 }; w.boot(PROGRAM); w.run(200) end)
for _, n in ipairs{ 4, 12 } do
  test("load on the server: " .. n .. " turbines", function()
    local w = S.world{ reactor = n == 4 and medium() or large(), turbines = many(n), load = n * 200000, bank = { energy = 1e9, max = 4e9 }, monitors = 3 }
    w.boot(PROGRAM); w.run(1800); w.calls, w.sets, w.monitorCalls = 0, 0, 0; w.run(3600)
    local r, s, m = w.calls / 3600, w.sets / 3600, w.monitorCalls / 3600
    check(s < 1, "settings"); check(m < 60, "monitor calls " .. m)
    return ("%.1f reads/s, %.2f settings/s, %.1f monitor calls/s"):format(r, s, m)
  end)
end

for i, t in ipairs(tests) do
  if (not part or i % parts == part % parts) and (not only or t[1]:find(only, 1, true)) then
    ran = ran + 1; problems = {}
    if verbose then print("== " .. t[1]) end
    local ok, note = pcall(t[2])
    if not ok then problems[#problems + 1] = tostring(note); note = nil end
    print((#problems == 0 and "PASS  " or "FAIL  ") .. t[1] .. (note and "   " .. note or ""))
    for _, p in ipairs(problems) do print("        " .. p) end
    if #problems > 0 then failed = failed + 1 end
  end
end
print(("%d passed, %d failed"):format(ran - failed, failed))
os.exit(failed == 0 and 0 or 1)
