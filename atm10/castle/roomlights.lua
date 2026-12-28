-- roomlights: moves the lights of the new room parts onto the pattern of the old rooms, floors and ceilings.
-- One turtle does it, when the crew has finished all rooms. Set it over the open 2x2 shaft, facing any way, with inside:
-- 1 furnace, 2 stacks of coal, 256 glowstone, 64 deepslate tiles, 64 stone bricks. Then run:  roomlights
-- It only ever swaps light <-> tile/brick at a light spot of the new parts; inside the old 2x2 it changes nothing.
-- Stopped halfway? Put it back over the shaft and run it again: it skips what is right already.
local V = "1.0"
local TILE, BRICK, LAMP, FURN = "minecraft:deepslate_tiles", "minecraft:stone_bricks", "minecraft:glowstone", "minecraft:furnace"
local FLOORS, TOP, SIZE = { 54, 44, 34, 24, 4, -6, -16, -26, -36, -56 }, 63, 48
local COAL = { ["minecraft:coal"] = true, ["minecraft:charcoal"] = true }
local DX, DZ = { [0] = -1, 0, 1, 0 }, { [0] = 0, -1, 0, 1 }   -- 0 west, 1 north, 2 east, 3 south
local NAMES = { west = 0, north = 1, east = 2, south = 3 }
local x, y, z, f
local function stop(t) printError(t); error("", 0) end
local function count(name) local n = 0; for i = 1, 16 do local d = turtle.getItemDetail(i); if d and d.name == name then n = n + d.count end end return n end
local function pick(name) for i = 1, 16 do local d = turtle.getItemDetail(i); if d and d.name == name then turtle.select(i); return true end end end
local function refuel(want)
  for i = 1, 16 do
    local d = turtle.getItemDetail(i)
    if d and COAL[d.name] and turtle.getFuelLevel() < want then turtle.select(i); turtle.refuel(math.min(d.count, math.ceil((want - turtle.getFuelLevel()) / 80))) end
  end
  turtle.select(1)
end

-- one move; a mob or a player in the way gets time to leave. false when a block is there
local GO = { f = { turtle.forward, turtle.detect }, u = { turtle.up, turtle.detectUp }, d = { turtle.down, turtle.detectDown } }
local function go(s)
  local tries = 0
  while not GO[s][1]() do
    if GO[s][2]() then return false end
    tries = tries + 1
    if turtle.getFuelLevel() == 0 then refuel(500); if turtle.getFuelLevel() == 0 then print("Out of fuel: put coal in me."); sleep(5) end
    elseif tries == 10 then print("Something is in my way, waiting for it to move.") end
    sleep(0.5)
  end
  return true
end
local function must(s) local told; while not go(s) do if not told then told = true; print("A block is in my way in the shaft. Please take it out.") end sleep(3) end end
local function face(w) while f ~= w do if (f + 1) % 4 == w then turtle.turnRight(); f = (f + 1) % 4 else turtle.turnLeft(); f = (f + 3) % 4 end end end

print("roomlights " .. V)
if turtle.getFuelLevel() == "unlimited" then turtle.getFuelLevel = function() return 1e6 end end
if fs.exists("castle.state") then stop("I belong to the castle crew. Use another turtle.") end
if turtle.detectDown() then stop("There's a block under me. Put me over the open shaft.") end
-- which way do I look: a furnace I place above me looks back at me
if turtle.detectUp() then stop("Something is right above me. I need that spot free for a moment.") end
if not pick(FURN) then stop("Put one furnace in me.") end
for _ = 1, 10 do if turtle.placeUp() then break end sleep(0.5) end
do local is, b = turtle.inspectUp()
  if not is or b.name ~= FURN then stop("I couldn't place my furnace above me.") end
  turtle.digUp(); local d = b.state and NAMES[b.state.facing]; if not d then stop("I can't tell which way I look.") end
  f = (d + 2) % 4
end
refuel(12000)
while turtle.getFuelLevel() < 10000 do
  print(("Fuel %d of 10000: put %d more coal in me."):format(turtle.getFuelLevel(), math.ceil((10000 - turtle.getFuelLevel()) / 80))); sleep(5); refuel(12000)
end
for _, q in ipairs({ { LAMP, 200, "glowstone" }, { TILE, 32, "deepslate tiles" }, { BRICK, 32, "stone bricks" } }) do
  while count(q[1]) < q[2] do print(("I have %d %s and need %d: put more in me."):format(count(q[1]), q[3], q[2])); sleep(5) end
end

-- where am I: in the ceiling of the top room the 2x2 hole has a rim, so two sides are closed
local deep = 0
local function lost(why) for _ = 1, deep do must("u") end stop(why .. " I changed nothing.") end
for _ = 1, 3 do must("d"); deep = deep + 1 end
local shut = {}
for _ = 1, 4 do shut[f] = turtle.detect(); face((f + 1) % 4) end
if shut[0] == shut[2] or shut[1] == shut[3] then lost("I'm not in the 2x2 shaft, or it isn't at the height I expected.") end
x, z = shut[2] and 31 or 30, shut[3] and 31 or 30
while go("d") do deep = deep + 1; if deep > 140 then break end end
local _, under = turtle.inspectDown()
if deep ~= 64 - FLOORS[#FLOORS] - 1 or type(under) ~= "table" or under.name ~= TILE and under.name ~= LAMP then lost("The bottom of the shaft isn't where I expected it (" .. deep .. " down).") end
y = FLOORS[#FLOORS] + 1
local sx, sy, sz = x, y + deep, z

local function lampAt(cx, cz) cx, cz = cx % 16, cz % 16; return (cx == 3 or cx == 12) and (cz == 2 or cz == 8 or cz == 13) end
local solid, low, high, D, goal          -- columns I can't get through; the room's lowest and highest air; the way there
local function ahead()                -- one cell on, at whatever height fits
  local from = y
  while true do
    if go("f") then x, z = x + DX[f], z + DZ[f]; return true end
    if y >= high or not go("u") then break end
    y = y + 1
  end
  while y > from and go("d") do y = y - 1 end
  while y > low and go("d") do y = y - 1; if go("f") then x, z = x + DX[f], z + DZ[f]; return true end end
  return false
end
local function on(a, b) return a >= 0 and a < SIZE and b >= 0 and b < SIZE end
local function goTo(tx, tz)
  while x ~= tx or z ~= tz do
    if goal ~= tz * SIZE + tx then
      goal = tz * SIZE + tx; D = { [goal] = 0 }; local Q, q = { { tx, tz } }, 1
      while Q[q] do
        local cx, cz = Q[q][1], Q[q][2]; q = q + 1
        for w = 0, 3 do local nx, nz = cx + DX[w], cz + DZ[w]; local k = nz * SIZE + nx
          if on(nx, nz) and not D[k] and not solid[k] then D[k] = D[cz * SIZE + cx] + 1; Q[#Q + 1] = { nx, nz } end end
      end
    end
    local d = D[z * SIZE + x]; if not d then goal = nil; return false end
    local way
    for i = 0, 3 do local w = (f + i) % 4; local nx, nz = x + DX[w], z + DZ[w]
      if not way and on(nx, nz) and D[nz * SIZE + nx] == d - 1 then way = w end end
    face(way)
    if not ahead() then local k = (z + DZ[f]) * SIZE + x + DX[f]; goal = nil; if k == tz * SIZE + tx then return false end solid[k] = true end
  end
  return true
end
local function toHeight(h) while y < h and go("u") do y = y + 1 end while y > h and go("d") do y = y - 1 end return y == h end

local UP = { look = turtle.inspectUp, dig = turtle.digUp, put = turtle.placeUp }
local DOWN = { look = turtle.inspectDown, dig = turtle.digDown, put = turtle.placeDown }
local made, was, left = 0, 0, 0
local function layer(r, S, h, plain)     -- one floor or one ceiling
  local L = {}
  for cx = 0, SIZE - 1 do for cz = 0, SIZE - 1 do if cx > 31 or cz > 31 then
    if lampAt(cx, cz) then L[#L + 1] = { cx, cz, LAMP } elseif S == DOWN and cx % 8 == 7 and cz % 8 == 7 or S == UP and cx % 8 == 3 and cz % 8 == 3 then L[#L + 1] = { cx, cz, plain } end
  end end end
  while #L > 0 do
    local b, bd; for i, p in ipairs(L) do local d = math.abs(p[1] - x) + math.abs(p[2] - z); if not bd or d < bd then b, bd = i, d end end
    local p = table.remove(L, b); local want, now = p[3], p[3] == LAMP and plain or LAMP
    local ok = goTo(p[1], p[2]) and toHeight(h)
    local is, q = S.look()
    if ok and is and q.name == want then was = was + 1
    elseif ok and (not is or q.name == now) then
      while count(want) == 0 do print("I'm out of " .. want:gsub("^.*:", ""):gsub("_", " ") .. ": put some in me."); sleep(5) end
      if is then turtle.select(1); S.dig() end
      local done
      for _ = 1, 20 do pick(want); if S.put() then done = true break end sleep(0.5) end
      if done then made = made + 1 else left = left + 1; if pick(now) then S.put() end end
    else left = left + 1; print(("Skipped %d,%d in room %d: %s is there."):format(p[1], p[2], r, is and q.name or "something")) end
  end
end
for r = #FLOORS, 1, -1 do
  local t = r == 1 and TOP or FLOORS[r - 1]
  low, high, solid, goal = FLOORS[r] + 1, t - 3, {}, nil
  while y < low do must("u"); y = y + 1 end
  print(("Room %d of %d: %d changed so far"):format(#FLOORS + 1 - r, #FLOORS, made))
  layer(r, DOWN, low, TILE); layer(r, UP, high, BRICK)
  while not goTo(sx, sz) do print("I can't get back to the shaft: please clear a way."); solid, goal = {}, nil; sleep(5) end
end
while y < sy do must("u"); y = y + 1 end
print(("Done. %d changed, %d were right already%s."):format(made, was, left > 0 and ", " .. left .. " skipped" or ""))
