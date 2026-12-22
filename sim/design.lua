-- Works out Reinforced turbines for a full 2,000 mB/t of steam at 1,800 RPM, from the mod's formulas.
-- Four blades per shaft level, `long` blocks each; coils in square rings round the shaft.
local S = dofile("sim/ersim.lua")
print("coil        size       blades      shaft coils  ring layout          RPM    FE/t")
for _, coil in ipairs{ "gold", "electrum", "platinum", "enderium", "ludicrite" } do
  for _, long in ipairs{ 2, 4 } do
    local levels = 80 / (4 * long)
    local inside = 2 * long + 1
    local best
    for n = 5, 160 do
      -- rings: 8 blocks touch the shaft, 24 in a 5x5 ring layer
      local per = inside >= 5 and 24 or 8
      local layers = math.ceil(n / per)
      local shaft = levels + layers
      local t = S.turbine{ blades = 80, shaft = shaft, coils = n, coil = coil, rpm = 1800, active = true }
      for _ = 1, 40000 do t.steam = 4000; t.water = 0; t.energy = 0; t.tick() end
      local d = math.abs(t.rpm() - 1800)
      if not best or d < best.d then best = { d = d, n = n, layers = layers, shaft = shaft, rpm = t.rpm(), gen = t.gen } end
    end
    local side, high = inside + 2, best.shaft + 2
    print(("%-10s %2dx%2dx%-3d  80 (%2d x4)  %3d   %3d   %d layer(s) of 24    %5.0f  %8.0f"):format(coil, side, side, high, levels, best.shaft, best.n, best.layers, best.rpm, best.gen))
  end
end
