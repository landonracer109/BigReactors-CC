-- Seed Maker 1.13 : pick a Mystical Agriculture seed or augment, pick how many, the computer runs the altar.
-- Needs: an ME Bridge, an Infusion Altar and its 8 Infusion Pedestals, all on this computer's wired
-- network, and a redstone block touching the altar (it keeps the altar switched on).
-- Everything comes out of the ME and the finished seeds go back into the ME.
-- A better augment (Haste III) is made from the one before it: if the ME has none, that one is made first.
-- With an Awakening Altar too (4 Awakening Pedestals, 4 Essence Vessels, a redstone block, all on the same
-- wired network) it makes awakened supremium armor, tools and blocks. It makes the blocks an armor piece
-- needs by itself; the Cognizant Dust has to be in the ME.
-- Magical Soil (goes under the farmland of allthemodium, vibranium and unobtainium seeds) is on the list too.
-- With a wireless modem on it, stockkeep's Seeds page shows and orders everything from far away.
-- Save it as startup.lua so it starts by itself. A monitor is used too if there is one.
local VERSION = "1.13"
local STATE = "seedmaker.db"

-- every seed in the pack: essence tier, seed, what goes on the other four pedestals
-- (# = any item with that tag, @soul = full soul jars, @xp = full experience capsules)
local DATA = [[
1 air mysticalagriculture:air_agglomeratio
1 deepslate minecraft:deepslate
1 dirt minecraft:dirt
1 earth mysticalagriculture:earth_agglomeratio
1 fire mysticalagriculture:fire_agglomeratio
1 ice minecraft:ice
1 inferium @craft
1 stone minecraft:stone
1 water mysticalagriculture:water_agglomeratio
1 wood #minecraft:logs
2 aluminum #c:ingots/aluminum
2 amethyst minecraft:amethyst_shard
2 apatite #c:gems/apatite
2 armadillo @soul:6
2 basalt #chisel:basalt
2 chicken @soul:8
2 coal minecraft:coal
2 coral mysticalagriculture:coral_agglomeratio
2 cow @soul:8
2 dye mysticalagriculture:dye_agglomeratio
2 fish @soul:6
2 grains_of_infinity enderio:grains_of_infinity
2 honey mysticalagriculture:honey_agglomeratio
2 kivi xycraft_world:kivi
2 limestone #mysticalagriculture:material/limestone
2 marble #mysticalagriculture:material/marble
2 menril integrateddynamics:menril_berries
2 nature mysticalagriculture:nature_agglomeratio
2 nether mysticalagriculture:nether_agglomeratio
2 pig @soul:8
2 rubber #c:rubbers
2 saltpeter #mysticalagriculture:material/saltpeter
2 sheep @soul:8
2 silicon #c:silicon
2 slime @soul:12
2 squid @soul:6
2 sulfur #c:dusts/sulfur
2 turtle @soul:6
2 unexplored_wood #regions_unexplored:logs
3 aquamarine astralsorcery:aquamarine
3 azure_silver #c:ingots/azure_silver
3 black_quartz #c:gems/black_quartz
3 brass allthecompressed:brass_block_1x
3 bronze allthecompressed:bronze_block_1x
3 certus_quartz allthecompressed:certus_quartz_block_1x
3 conductive_alloy allthecompressed:conductive_alloy_block_1x
3 copper minecraft:copper_ingot
3 copper_alloy allthecompressed:copper_alloy_block_1x
3 creeper @soul:10
3 crimson_iron #c:ingots/crimson_iron
3 darkstone forbidden_arcanus:darkstone
3 glowstone #c:dusts/glowstone
3 graphite bigreactors:graphite_block
3 iron #c:ingots/iron
3 ironwood twilightforest:ironwood_ingot
3 lead #c:ingots/lead
3 nether_quartz #c:gems/quartz
3 obsidian minecraft:obsidian
3 phantom @soul:6
3 prismarine mysticalagriculture:prismarine_agglomeratio
3 quartz_enriched_iron refinedstorage:quartz_enriched_iron
3 rabbit @soul:6
3 redstone #c:dusts/redstone
3 redstone_alloy allthecompressed:redstone_alloy_block_1x
3 sculk minecraft:sculk
3 silver #c:ingots/silver
3 skeleton @soul:10
3 sky_stone ae2:sky_stone_block
3 spider @soul:10
3 steeleaf twilightforest:steeleaf_ingot
3 tin #c:ingots/tin
3 xychorium_gem #c:gems/xychorium
3 zinc #c:ingots/zinc
3 zombie @soul:10
4 blaze @soul:10
4 blazing_crystal allthecompressed:blazing_crystal_block_1x
4 breeze @soul:4
4 compressed_iron allthecompressed:compressed_iron_block_1x
4 constantan allthecompressed:constantan_block_1x
4 dark_steel allthecompressed:dark_steel_block_1x
4 electrum allthecompressed:electrum_block_1x
4 end mysticalagriculture:end_agglomeratio
4 enderman @soul:8
4 energetic_alloy allthecompressed:energetic_alloy_block_1x
4 energized_steel allthecompressed:energized_steel_block_1x
4 experience @xp:1200
4 fiery_ingot twilightforest:fiery_ingot
4 fluix allthecompressed:fluix_block_1x
4 fluorite #c:gems/fluorite
4 ghast @soul:4
4 gold #c:ingots/gold
4 hop_graphite #c:dusts/hop_graphite
4 invar allthecompressed:invar_block_1x
4 knightmetal twilightforest:knightmetal_ingot
4 lapis_lazuli #c:gems/lapis
4 nickel #c:ingots/nickel
4 osmium #c:ingots/osmium
4 peridot #c:gems/peridot
4 pulsating_alloy allthecompressed:pulsating_alloy_block_1x
4 refined_glowstone mekanism:block_refined_glowstone
4 refined_obsidian mekanism:block_refined_obsidian
4 ruby #c:gems/ruby
4 sapphire #c:gems/sapphire
4 soularium allthecompressed:soularium_block_1x
4 soulium mysticalagriculture:soulium_dust
4 starmetal astralsorcery:starmetal_ingot
4 steel allthecompressed:steel_block_1x
4 uranium #c:ingots/uranium
5 cyanite bigreactors:cyanite_block
5 diamond #c:gems/diamond
5 draconium #c:ingots/draconium
5 emerald #c:gems/emerald
5 end_steel allthecompressed:end_steel_block_1x
5 enderium #c:ingots/enderium
5 entro allthecompressed:entro_block_1x
5 iridium #c:ingots/iridium
5 netherite minecraft:netherite_ingot
5 niotic_crystal allthecompressed:niotic_crystal_block_1x
5 platinum #c:ingots/platinum
5 rock_crystal #astralsorcery:rock_crystal
5 sky_steel allthecompressed:sky_steel_block_1x
5 spirited_crystal allthecompressed:spirited_crystal_block_1x
5 uraninite powah:uraninite
5 vibrant_alloy allthecompressed:vibrant_alloy_block_1x
5 wither_skeleton @soul:8
5 yellorium #c:ingots/yellorium
6 awakened_draconium #c:ingots/draconium_awakened
6 dragon_egg mysticalagradditions:dragon_scale
6 nether_star minecraft:nether_star
6 nitro_crystal allthecompressed:nitro_crystal_block_1x
7 allthemodium #c:storage_blocks/allthemodium
7 unobtainium #c:storage_blocks/unobtainium
7 vibranium #c:storage_blocks/vibranium
]]
-- every augment: essence tier, augment, the one it is made from (- = Unattuned Augment), what goes on the other four pedestals
local AUGMENTS = [[
1 absorption_i - 4 minecraft:golden_apple
1 health_boost_i - 2 minecraft:golden_apple 2 minecraft:wither_skeleton_skull
1 luck_i - 4 minecraft:gold_ingot
1 nausea_resistance - 2 #c:leathers 2 minecraft:milk_bucket
1 pathing_aoe_i - 4 minecraft:iron_shovel
2 absorption_ii absorption_i 4 minecraft:golden_apple
2 blindness_resistance - 2 minecraft:torch 2 minecraft:glowstone
2 health_boost_ii health_boost_i 2 minecraft:golden_apple 2 minecraft:wither_skeleton_skull
2 jump_boost_i - 4 minecraft:rabbit_foot
2 mining_aoe_i - 4 minecraft:iron_pickaxe
2 night_vision - 4 minecraft:golden_carrot
2 pathing_aoe_ii pathing_aoe_i 4 minecraft:iron_shovel
2 speed_i - 4 minecraft:sugar
2 tilling_aoe_i - 4 minecraft:iron_hoe
2 water_breathing - 4 minecraft:pufferfish
3 absorption_iii absorption_ii 4 minecraft:golden_apple
3 attack_aoe_i - 4 minecraft:iron_sword
3 fire_resistance - 4 minecraft:magma_cream
3 haste_i - 4 minecraft:redstone
3 health_boost_iii health_boost_ii 2 minecraft:golden_apple 2 minecraft:wither_skeleton_skull
3 jump_boost_ii jump_boost_i 4 minecraft:rabbit_foot
3 luck_ii luck_i 4 minecraft:gold_ingot
3 mining_aoe_ii mining_aoe_i 4 minecraft:iron_pickaxe
3 no_fall_damage - 2 #c:gems/diamond 2 #minecraft:wool
3 pathing_aoe_iii pathing_aoe_ii 4 minecraft:diamond_shovel
3 slow_falling - 4 minecraft:phantom_membrane
3 slowness_resistance - 2 minecraft:rabbit_foot 2 minecraft:sugar
3 speed_ii speed_i 4 minecraft:sugar
3 step_assist - 4 #minecraft:stairs
3 strength_i - 2 minecraft:quartz_block 2 minecraft:iron_sword
3 tilling_aoe_ii tilling_aoe_i 4 minecraft:iron_hoe
3 weakness_resistance - 2 minecraft:quartz_block 2 minecraft:iron_axe
4 absorption_iv absorption_iii 4 minecraft:golden_apple
4 attack_aoe_ii attack_aoe_i 4 minecraft:iron_sword
4 haste_ii haste_i 4 minecraft:redstone
4 health_boost_iv health_boost_iii 2 minecraft:golden_apple 2 minecraft:wither_skeleton_skull
4 hunger_resistance - 2 minecraft:pumpkin_pie 2 minecraft:mushroom_stew
4 jump_boost_iii jump_boost_ii 4 minecraft:rabbit_foot
4 mining_aoe_iii mining_aoe_ii 4 minecraft:diamond_pickaxe
4 mining_fatigue_resistance - 2 #c:ingots/gold 2 minecraft:golden_pickaxe
4 pathing_aoe_iv pathing_aoe_iii 4 minecraft:diamond_shovel
4 poison_resistance - 4 minecraft:milk_bucket
4 speed_iii speed_ii 4 minecraft:sugar
4 strength_ii strength_i 2 minecraft:quartz_block 2 minecraft:iron_sword
4 tilling_aoe_iii tilling_aoe_ii 4 minecraft:diamond_hoe
5 absorption_v absorption_iv 4 minecraft:golden_apple
5 attack_aoe_iii attack_aoe_ii 4 minecraft:diamond_sword
5 flight - 4 minecraft:nether_star
5 haste_iii haste_ii 4 minecraft:redstone
5 health_boost_v health_boost_iv 2 minecraft:golden_apple 2 minecraft:wither_skeleton_skull
5 luck_iii luck_ii 4 minecraft:gold_ingot
5 mining_aoe_iv mining_aoe_iii 4 minecraft:diamond_pickaxe
5 strength_iii strength_ii 2 minecraft:quartz_block 2 minecraft:diamond_sword
5 tilling_aoe_iv tilling_aoe_iii 4 minecraft:diamond_hoe
5 wither_resistance - 2 minecraft:wither_skeleton_skull 2 minecraft:nether_star
]]
-- what the Awakening Altar makes: essence of each element, what it is made from, what goes on the four pedestals (dust, gems, ingots)
local AWAKE = [[
10 mysticalagriculture:supremium_block 4 0 0
40 mysticalagriculture:supremium_helmet 0 2 2
40 mysticalagriculture:supremium_chestplate 0 2 2
40 mysticalagriculture:supremium_leggings 0 2 2
40 mysticalagriculture:supremium_boots 0 2 2
40 mysticalagriculture:supremium_sword 0 2 2
40 mysticalagriculture:supremium_pickaxe 0 2 2
40 mysticalagriculture:supremium_axe 0 2 2
40 mysticalagriculture:supremium_shovel 0 2 2
40 mysticalagriculture:supremium_hoe 0 2 2
40 mysticalagriculture:supremium_bow 0 2 2
40 mysticalagriculture:supremium_crossbow 0 2 2
40 mysticalagriculture:supremium_shears 0 2 2
40 mysticalagriculture:supremium_fishing_rod 0 2 2
40 mysticalagriculture:supremium_scythe 0 2 2
40 mysticalagriculture:supremium_sickle 0 2 2
40 mysticalagriculture:supremium_watering_can 0 0 4
40 mysticalagradditions:supremium_paxel 0 2 2
20 mysticalagriculture:supremium_upgrade 0 0 4
]]
local ESSENCE = { "mysticalagriculture:inferium_essence", "mysticalagriculture:prudentium_essence",
  "mysticalagriculture:tertium_essence", "mysticalagriculture:imperium_essence",
  "mysticalagriculture:supremium_essence", "mysticalagradditions:insanium_essence",
  "mysticalagradditions:insanium_block" }
local TIERCOL = { colors.yellow, colors.lime, colors.orange, colors.lightBlue, colors.red, colors.purple, colors.cyan }
local BLANK = "mysticalagriculture:unattuned_augment"
local BASE, SOULBASE = "mysticalagriculture:prosperity_seed_base", "mysticalagriculture:soulium_seed_base"
local JAR, CAPSULE = "mysticalagriculture:soul_jar", "mysticalagriculture:experience_capsule"
local ALTAR, PEDESTAL = "mysticalagriculture:infusion_altar", "mysticalagriculture:infusion_pedestal"

local UPPER = { Ii = "II", Iii = "III", Iv = "IV", Aoe = "AOE" }
local function pretty(id)
  id = id:gsub("^#", ""):gsub("^.*[:/]", ""):gsub("_1x$", "")
  return (id:gsub("_", " "):gsub("(%a)(%w*)", function(a, b) local w = a:upper() .. b; return UPPER[w] or w end))
end
-- how the ME makes the parts (from the pack's recipes): what, how many it takes, of what.
-- Fluix as in the reaction chamber (16 of each make 64), steel as in Mekanism's infuser.
-- Only used when the ME has a pattern for "what". A name with # is any item with that tag.
local CHAIN = {}
for what, n, from in ([[
ae2:fluix_block 4 ae2:fluix_crystal
ae2:quartz_block 4 ae2:certus_quartz_crystal
ae2:fluix_crystal 0.25 ae2:charged_certus_quartz_crystal
ae2:fluix_crystal 0.25 #c:gems/quartz
ae2:fluix_crystal 0.25 #c:dusts/redstone
ae2:charged_certus_quartz_crystal 1 ae2:certus_quartz_crystal
#c:ingots/steel 1 alltheores:steel_dust
alltheores:steel_dust 1 mekanism:enriched_iron
alltheores:steel_dust 0.125 mekanism:enriched_carbon
mekanism:enriched_iron 1 #c:ingots/iron
mekanism:enriched_iron 0.125 mekanism:enriched_carbon
mekanism:enriched_carbon 1 minecraft:coal
allthecompressed:blazing_crystal_block_1x 9 powah:blazing_crystal_block
allthecompressed:brass_block_1x 9 alltheores:brass_block
allthecompressed:bronze_block_1x 9 alltheores:bronze_block
allthecompressed:certus_quartz_block_1x 9 ae2:quartz_block
allthecompressed:compressed_iron_block_1x 9 pneumaticcraft:compressed_iron_block
allthecompressed:conductive_alloy_block_1x 9 enderio:conductive_alloy_block
allthecompressed:constantan_block_1x 9 alltheores:constantan_block
allthecompressed:dark_steel_block_1x 9 enderio:dark_steel_block
allthecompressed:electrum_block_1x 9 alltheores:electrum_block
allthecompressed:end_steel_block_1x 9 enderio:end_steel_block
allthecompressed:energetic_alloy_block_1x 9 enderio:energetic_alloy_block
allthecompressed:energized_steel_block_1x 9 powah:energized_steel_block
allthecompressed:entro_block_1x 9 extendedae:entro_block
allthecompressed:fluix_block_1x 9 ae2:fluix_block
allthecompressed:invar_block_1x 9 alltheores:invar_block
allthecompressed:niotic_crystal_block_1x 9 powah:niotic_crystal_block
allthecompressed:nitro_crystal_block_1x 9 powah:nitro_crystal_block
allthecompressed:pulsating_alloy_block_1x 9 enderio:pulsating_alloy_block
allthecompressed:redstone_alloy_block_1x 9 enderio:redstone_alloy_block
allthecompressed:sky_steel_block_1x 9 megacells:sky_steel_block
allthecompressed:soularium_block_1x 9 enderio:soularium_block
allthecompressed:spirited_crystal_block_1x 9 powah:spirited_crystal_block
allthecompressed:steel_block_1x 9 alltheores:steel_block
allthecompressed:vibrant_alloy_block_1x 9 enderio:vibrant_alloy_block
alltheores:brass_block 9 #c:ingots/brass
alltheores:bronze_block 9 #c:ingots/bronze
alltheores:constantan_block 9 #c:ingots/constantan
alltheores:electrum_block 9 #c:ingots/electrum
alltheores:invar_block 9 #c:ingots/invar
alltheores:steel_block 9 #c:ingots/steel
bigreactors:cyanite_block 9 bigreactors:cyanite_ingot
bigreactors:graphite_block 9 bigreactors:graphite_ingot
enderio:conductive_alloy_block 9 enderio:conductive_alloy_ingot
enderio:dark_steel_block 9 enderio:dark_steel_ingot
enderio:end_steel_block 9 enderio:end_steel_ingot
enderio:energetic_alloy_block 9 enderio:energetic_alloy_ingot
enderio:pulsating_alloy_block 9 enderio:pulsating_alloy_ingot
enderio:redstone_alloy_block 9 enderio:redstone_alloy_ingot
enderio:soularium_block 9 enderio:soularium_ingot
enderio:vibrant_alloy_block 9 enderio:vibrant_alloy_ingot
extendedae:entro_block 4 #c:gems/entro
megacells:sky_steel_block 9 #c:ingots/sky_steel
mekanism:block_refined_glowstone 9 #c:ingots/refined_glowstone
mekanism:block_refined_obsidian 9 #c:ingots/refined_obsidian
pneumaticcraft:compressed_iron_block 9 #c:ingots/compressed_iron
powah:blazing_crystal_block 9 powah:crystal_blazing
powah:energized_steel_block 9 powah:steel_energized
powah:niotic_crystal_block 9 powah:crystal_niotic
powah:nitro_crystal_block 9 powah:crystal_nitro
powah:spirited_crystal_block 9 powah:crystal_spirited
mysticalagriculture:prudentium_essence 4 mysticalagriculture:inferium_essence
mysticalagriculture:tertium_essence 4 mysticalagriculture:prudentium_essence
mysticalagriculture:imperium_essence 4 mysticalagriculture:tertium_essence
mysticalagriculture:supremium_essence 4 mysticalagriculture:imperium_essence
mysticalagradditions:insanium_essence 4 mysticalagriculture:supremium_essence
mysticalagradditions:insanium_block 9 mysticalagradditions:insanium_essence
mysticalagradditions:insanium_farmland 1 mysticalagradditions:insanium_essence
mysticalagradditions:insanium_farmland 1 minecraft:farmland
mysticalagriculture:prosperity_seed_base 4 mysticalagriculture:prosperity_shard
mysticalagriculture:prosperity_seed_base 1 minecraft:wheat_seeds
mysticalagriculture:soulium_seed_base 1 mysticalagriculture:prosperity_seed_base
mysticalagriculture:soulium_seed_base 2 mysticalagriculture:soulium_dust
mysticalagriculture:prosperity_ingot 4 mysticalagriculture:prosperity_shard
mysticalagriculture:prosperity_ingot 1 #c:ingots/iron
mysticalagriculture:prosperity_gemstone 4 mysticalagriculture:prosperity_shard
mysticalagriculture:prosperity_gemstone 1 #c:gems/diamond
mysticalagriculture:supremium_block 9 mysticalagriculture:supremium_essence
minecraft:diamond_helmet 5 #c:gems/diamond
minecraft:diamond_chestplate 8 #c:gems/diamond
minecraft:diamond_leggings 7 #c:gems/diamond
minecraft:diamond_boots 4 #c:gems/diamond
minecraft:diamond_axe 3 #c:gems/diamond
minecraft:diamond_axe 2 minecraft:stick
mysticalagriculture:unattuned_augment 6 mysticalagriculture:prosperity_shard
mysticalagriculture:unattuned_augment 3 #c:ingots/iron
minecraft:iron_sword 2 #c:ingots/iron
minecraft:iron_sword 1 minecraft:stick
minecraft:iron_pickaxe 3 #c:ingots/iron
minecraft:iron_pickaxe 2 minecraft:stick
minecraft:iron_axe 3 #c:ingots/iron
minecraft:iron_axe 2 minecraft:stick
minecraft:iron_shovel 1 #c:ingots/iron
minecraft:iron_shovel 2 minecraft:stick
minecraft:iron_hoe 2 #c:ingots/iron
minecraft:iron_hoe 2 minecraft:stick
minecraft:diamond_sword 2 #c:gems/diamond
minecraft:diamond_sword 1 minecraft:stick
minecraft:diamond_pickaxe 3 #c:gems/diamond
minecraft:diamond_pickaxe 2 minecraft:stick
minecraft:diamond_shovel 1 #c:gems/diamond
minecraft:diamond_shovel 2 minecraft:stick
minecraft:diamond_hoe 2 #c:gems/diamond
minecraft:diamond_hoe 2 minecraft:stick
minecraft:golden_pickaxe 3 #c:ingots/gold
minecraft:golden_pickaxe 2 minecraft:stick
minecraft:golden_apple 8 #c:ingots/gold
minecraft:golden_apple 1 minecraft:apple
minecraft:quartz_block 4 #c:gems/quartz
minecraft:glowstone 4 #c:dusts/glowstone
]]):gmatch("(%S+) ([%d%.]+) (%S+)") do CHAIN[what] = CHAIN[what] or {}; table.insert(CHAIN[what], { from, tonumber(n) }) end
-- what the ME makes out of an essence: what, how many, from how many, of what. When the ME has a pattern for one of these
-- I count the essence, and that's all there is ("+": there may be other ways to get it, so then I can't be sure).
local GROWN = {}
for what, out, per, from, more in ([[
ae2:certus_quartz_crystal 6 8 certus_quartz
#c:gems/quartz 12 8 nether_quartz
#c:gems/diamond 1 9 diamond
#c:gems/emerald 1 9 emerald
#c:gems/lapis 12 8 lapis_lazuli
#c:dusts/redstone 12 8 redstone
#c:dusts/glowstone 12 8 glowstone
minecraft:coal 12 8 coal
#c:ingots/draconium 1 8 draconium
minecraft:amethyst_shard 20 8 amethyst
#c:ingots/iron 6 8 iron +
#c:ingots/gold 4 8 gold +
minecraft:copper_ingot 6 8 copper +
]]):gmatch("(%S+) (%d+) (%d+) (%S+)( ?%+?)\n") do GROWN[what] = { tonumber(out), tonumber(per), "mysticalagriculture:" .. from .. "_essence", more ~= "" } end
-- the lists show materials first, then mob drops, then everything else
local GROUPS = { "Materials", "Mob drops", "Other", "Augments", "Awakened" }
local GROUP = {}
for id in ("nether_star dragon_egg experience prismarine"):gmatch("%S+") do GROUP[id] = 2 end
for id in ("air earth fire water dirt stone deepslate ice wood unexplored_wood basalt limestone marble kivi darkstone coral dye honey nature nether end menril sculk"):gmatch("%S+") do GROUP[id] = 3 end
local function tagName(tag)               -- c:ingots/iron reads better as "Iron Ingot"
  local kind, what = tag:match("^c:(%a+)s/(.+)$")
  if tag:find("^c:storage_blocks/") then return pretty(tag) .. " Block"
  elseif kind == "ingot" or kind == "dust" then return pretty(what) .. " " .. pretty(kind)
  elseif tag:find("logs$") then return "Any Log"
  elseif tag == "minecraft:wool" then return "Any Wool" elseif tag == "minecraft:stairs" then return "Any Stairs" elseif tag == "c:leathers" then return "Leather" end
  return pretty(tag)
end
local SEEDS, BYID = {}, {}
for t, id, mat in DATA:gmatch("(%d) (%S+) (%S+)") do
  local s = { id = id, tier = tonumber(t), label = pretty(id), item = "mysticalagriculture:" .. id .. "_seeds",
              essence = ESSENCE[tonumber(t)], base = BASE }
  if mat:sub(1, 6) == "@soul:" then
    s.base, s.souls, s.matName = SOULBASE, tonumber(mat:sub(7)), "Full " .. s.label .. " Soul Jar"
    s.mat = JAR
  elseif mat:sub(1, 4) == "@xp:" then s.mat, s.xp, s.matName = CAPSULE, tonumber(mat:sub(5)), "Full Experience Capsule"
  elseif mat == "@craft" then s.craft = true
  elseif mat:sub(1, 1) == "#" then s.tag, s.matName = mat:sub(2), pretty(mat)
  else s.mat, s.matName = mat, (mat:find("^allthecompressed:") and "Compressed " or "") .. pretty(mat) end
  if s.tag then s.matName = tagName(s.tag) end
  s.group, s.each, s.mats, s.full = GROUP[id] or s.souls and 2 or 1, 4, { s }, s.label .. " Seeds"
  SEEDS[#SEEDS + 1] = s; BYID[id] = s
end
do                                        -- not a seed, but the same altar makes it: the ATM metals only grow with this under their farmland
  local s = { id = "magical_soil", tier = 7, label = "Magical Soil", full = "Magical Soil", item = "kubejs:magical_soil", essence = ESSENCE[7], base = "mysticalagradditions:insanium_farmland",
              group = 1, each = 4, single = true, soil = true, mat = "mysticalagradditions:dragon_scale", matName = "Dragon Scale" }
  s.mats = { s }; SEEDS[#SEEDS + 1] = s; BYID[s.id] = s
end
local ALTARMADE, PLAIN, WOKEN = {}, {}, {}           -- augments the altar makes for the next one; items only taken when they are not enchanted, named or worn
for t, id, from, mats in AUGMENTS:gmatch("(%d) (%S+) (%S+) ([^\n]+)") do
  local s = { id = id .. "_augment", tier = tonumber(t), label = pretty(id), item = "mysticalagriculture:" .. id .. "_augment", essence = ESSENCE[tonumber(t)],
              base = from == "-" and BLANK or "mysticalagriculture:" .. from .. "_augment", below = from ~= "-" and from .. "_augment" or nil, group = 4, aug = true, single = true, mats = {} }
  s.full = s.label .. " Augment"
  for n, what in mats:gmatch("(%d) (%S+)") do
    local m = { each = tonumber(n) }
    if what:sub(1, 1) == "#" then m.tag, m.matName = what:sub(2), tagName(what:sub(2)) else m.mat, m.matName, m.plain = what, pretty(what), true; PLAIN[what] = true end
    s.mats[#s.mats + 1] = m
  end
  CHAIN[s.item] = { { s.base, 1 }, { s.essence, 4 } }
  for _, m in ipairs(s.mats) do table.insert(CHAIN[s.item], { m.tag and "#" .. m.tag or m.mat, m.each }) end
  SEEDS[#SEEDS + 1] = s; BYID[s.id] = s; PLAIN[s.item] = true
end
-- the Awakening Altar's things, and how the ME makes what they are made from
local MA = "mysticalagriculture:"
local ELEMENTS = { MA .. "air_essence", MA .. "earth_essence", MA .. "water_essence", MA .. "fire_essence" }
local DUST, GEM, INGOT, AWESS = MA .. "cognizant_dust", MA .. "awakened_supremium_gemstone", MA .. "awakened_supremium_ingot", MA .. "awakened_supremium_essence"
local BLOCK                               -- the awakened block: 9 awakened essence, and every gem or ingot takes 2
do
  local function made(what, ...) CHAIN[what] = { ... } end
  for each, base, dust, gems, ingots in AWAKE:gmatch("(%d+) (%S+) (%d) (%d) (%d)") do
    local id = base:gsub("^.*:", "")
    local s = { id = "awakened_" .. id, tier = 5, label = "Awakened " .. pretty((id:gsub("^supremium_", ""))), item = base:gsub("supremium_", "awakened_supremium_"), base = base,
                wake = tonumber(each), group = 5, single = true, mats = {} }
    s.full = pretty(s.id); BLOCK = BLOCK or s
    for _, m in ipairs({ { DUST, dust }, { GEM, gems }, { INGOT, ingots } }) do
      if m[2] ~= "0" then s.mats[#s.mats + 1] = { mat = m[1], matName = pretty(m[1]), each = tonumber(m[2]), plain = true } end end
    SEEDS[#SEEDS + 1] = s; BYID[s.id] = s; WOKEN[s.item] = true    -- a worn or enchanted one is fine: the altar keeps its enchantments and augments
    local from = "minecraft:" .. ((id:find("bow$") or id:find("shears") or id:find("rod$")) and "" or "diamond_") .. id:gsub("^supremium_", "")
    if gems == "2" and not id:find("paxel") and not id:find("scythe") and not id:find("sickle") then for _, t in ipairs({ "inferium", "prudentium", "tertium", "imperium", "supremium" }) do
      local now = MA .. t .. id:sub(10)
      made(now, { from, 1 }, { MA .. t .. "_gemstone", 2 }, { MA .. t .. "_ingot", 2 }); from = now
    end end
  end
  for _, t in ipairs({ "inferium", "prudentium", "tertium", "imperium", "supremium", "awakened_supremium" }) do
    for _, k in ipairs({ "gemstone", "ingot" }) do made(MA .. t .. "_" .. k, { MA .. "prosperity_" .. k, 1 }, { MA .. t .. "_essence", 2 }) end end
  made(AWESS, { BLOCK.item, 1 / 9 })
  made(BLOCK.item, { BLOCK.base, 1 }, { DUST, 4 }, { ELEMENTS[1], 10 }, { ELEMENTS[2], 10 }, { ELEMENTS[3], 10 }, { ELEMENTS[4], 10 })
  ALTARMADE[BLOCK.item] = true
end
for _, s in ipairs(SEEDS) do if s.below then ALTARMADE[s.base] = true; s.below = BYID[s.below] end end
table.sort(SEEDS, function(a, b) if a.group ~= b.group then return a.group < b.group end return a.label < b.label end)

------------------------------------------------------------------------------------------ saved queue
local queue, paused = {}, false
local link, ack, uid = nil, 0, 0          -- the stockkeep computer that may order, its last order, order numbers
local function save()
  local f = fs.open(STATE .. ".new", "w"); if not f then return end
  f.write(textutils.serialize({ queue = queue, paused = paused, link = link, ack = ack })); f.close()
  fs.delete(STATE); fs.move(STATE .. ".new", STATE)
end
do
  if not fs.exists(STATE) and fs.exists(STATE .. ".new") then fs.move(STATE .. ".new", STATE) end
  local f = fs.exists(STATE) and fs.open(STATE, "r")
  local d = f and textutils.unserialize(f.readAll() or ""); if f then f.close() end
  if type(d) == "table" and type(d.queue) == "table" then
    paused, link, ack = d.paused == true, tonumber(d.link), tonumber(d.ack) or 0
    for _, o in ipairs(d.queue) do if BYID[o.id] and tonumber(o.want) then
      uid = uid + 1; queue[#queue + 1] = { id = o.id, want = o.want, made = tonumber(o.made) or 0, uid = uid, sub = BYID[o.sub] and o.sub or nil } end end
  end
end

------------------------------------------------------------------------------------------ machines
local bridge, altar, peds, problem = nil, nil, {}, "Starting"
local wake = { peds = {}, vessels = {}, all = {}, problem = "No Awakening Altar on the cable" }   -- the Awakening Altar and what stands round it
local status, statusCol = "Starting", colors.lightGray
local dirty = true
local function say(t, c) if t ~= status or c ~= statusCol then status, statusCol, dirty = t, c or colors.lightGray, true end end
local function hasType(name, t)
  for _, x in ipairs({ peripheral.getType(name) }) do if x == t then return true end end
  return false
end
local SIDE = { top = true, bottom = true, left = true, right = true, front = true, back = true }
local function find()
  bridge, altar, peds = nil, nil, {}
  wake.altar, wake.peds, wake.vessels, wake.all = nil, {}, {}, {}
  local wakes = 0
  local altars, seen, touching = 0, {}, false
  for _, n in ipairs(peripheral.getNames()) do if not seen[n] then
    seen[n] = true
    if hasType(n, "me_bridge") then if SIDE[n] then touching = true else bridge = bridge or n end   -- one that only touches me can't reach the pedestals
    elseif hasType(n, ALTAR) then altar = altar or n; altars = altars + 1
    elseif hasType(n, PEDESTAL) then peds[#peds + 1] = n
    elseif hasType(n, MA .. "awakening_altar") then wake.altar = wake.altar or n; wakes = wakes + 1; wake.all[#wake.all + 1] = n
    elseif hasType(n, MA .. "awakening_pedestal") then wake.peds[#wake.peds + 1] = n; wake.all[#wake.all + 1] = n
    elseif hasType(n, MA .. "essence_vessel") then wake.vessels[#wake.vessels + 1] = n; wake.all[#wake.all + 1] = n end
  end end
  table.sort(peds); table.sort(wake.peds); table.sort(wake.vessels)
  if wakes == 0 then wake.problem = "No Awakening Altar on the cable"
  elseif wakes > 1 then wake.problem = "I see " .. wakes .. " Awakening Altars. Connect just one"
  elseif #wake.peds ~= 4 then wake.problem = "I see " .. #wake.peds .. " of 4 Awakening Pedestals"
  elseif #wake.vessels ~= 4 then wake.problem = "I see " .. #wake.vessels .. " of 4 Essence Vessels"
  else wake.problem = nil end
  if not bridge then problem = touching and "Put a wired modem on the ME Bridge, on this cable" or "I can't find the ME Bridge"
  elseif altars == 0 then problem = "I can't find the Infusion Altar"
  elseif altars > 1 then problem = "I see " .. altars .. " altars. Connect just one"
  elseif #peds ~= 8 then problem = "I see " .. #peds .. " of 8 pedestals"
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

------------------------------------------------------------------------------------------ what the ME has
local stock, stockAt = nil, -1e9          -- item name -> count, tag -> { name -> count }, full jars
local function fullKey(it)                -- "pig 8" for a jar with 8 pig souls, "xp 1200" for a capsule
  local c = type(it.components) == "table" and it.components or {}
  local j = c[JAR]
  if type(j) == "table" and j.type then return tostring(j.type):gsub("^.*:", "") .. " " .. ("%g"):format(tonumber(j.souls) or 0) end
  if c[CAPSULE] then return "xp " .. ("%g"):format(tonumber(c[CAPSULE]) or 0) end
end
local wantTags, kinds = {}, {}           -- kinds: every item seen so far that has the tag
for _, s in ipairs(SEEDS) do for _, m in ipairs(s.mats) do if m.tag then wantTags[m.tag] = true; kinds[m.tag] = {} end end end
local asked = {}                          -- what the ME was asked for -> { at, till, target, n, bad, ran, key }
local craftable, craftAt = {}, -1e9       -- names and "#tag"s the ME has a pattern for
local function tagsOf(it, fn)
  if type(it.tags) == "table" then for k, v in pairs(it.tags) do
    local tag = (type(k) == "string" and k or tostring(v)):gsub("^minecraft:item/", "")
    if wantTags[tag] and not (tag == "minecraft:stairs" and it.name:find("^rechiseled:")) then fn(tag) end   -- not the castle's
  end end
end
for _, l in pairs(CHAIN) do for _, c in ipairs(l) do local t = c[1]:match("^#(.+)"); if t then wantTags[t] = true; kinds[t] = kinds[t] or {} end end end
local function lookAtME()
  local l, pats
  local inside = {}                       -- already on the pedestals and in the altar
  local jobs = { function() l = ask(bridge, "getItems") end }
  if os.clock() - craftAt > 60 then jobs[2] = function() pats = ask(bridge, "getCraftableItems") end end
  for i = 1, #peds + 1 do jobs[#jobs + 1] = function() inside[i] = ask(peds[i] or altar, "list") or {} end end
  local round = {}                        -- the same for the Awakening Altar: name -> its slots
  for _, n in ipairs(wake.all) do jobs[#jobs + 1] = function() round[n] = ask(n, "list") or {} end end
  local crafting = {}                     -- crafts running right now: their materials have left the ME already
  for _, a in pairs(asked) do if a.target then
    jobs[#jobs + 1] = function() if ask(bridge, "isCrafting", { name = a.target }) == true then crafting[a.key] = a.n end end end end
  all(jobs)
  if type(l) ~= "table" then return false end
  if type(pats) == "table" then
    craftable, craftAt = {}, os.clock()
    for _, it in pairs(pats) do if type(it) == "table" and it.name then
      craftable[it.name] = true; tagsOf(it, function(t) craftable["#" .. t] = true end) end end
    for name in pairs(ALTARMADE) do craftable[name] = true end
  end
  local s = { n = {}, plain = {}, tag = {}, full = {}, inside = inside, round = round, crafting = crafting }
  for _, it in pairs(l) do if type(it) == "table" and it.name then
    local c = tonumber(it.count) or 0
    local key = fullKey(it)
    if key then
      s.full[key] = s.full[key] or { count = 0, nbt = it.nbt, name = it.name }
      s.full[key].count = s.full[key].count + c
    elseif not (PLAIN[it.name] and it.nbt and it.nbt ~= "") then
      s.n[it.name] = (s.n[it.name] or 0) + c
      if not it.nbt or it.nbt == "" then s.plain[it.name] = (s.plain[it.name] or 0) + c end
      tagsOf(it, function(tag) kinds[tag][it.name] = true; s.tag[tag] = s.tag[tag] or {}; s.tag[tag][it.name] = (s.tag[tag][it.name] or 0) + c end)
    end
  end end
  stock, stockAt, dirty = s, os.clock(), true
  for name, a in pairs(asked) do if a.target and not a.ran then   -- seen crafting, or there is more of it now: it worked
    a.ran = crafting[a.key] ~= nil or (s.n[a.target] or 0) > a.had or nil end end
  return true
end
local function matKey(s) return s.souls and s.id .. " " .. ("%g"):format(s.souls) or s.xp and "xp " .. ("%g"):format(s.xp) end
local function keyOf(m) return matKey(m) or m.tag and "#" .. m.tag or m.mat end
local function matCount(s)                -- how many of the material, and the fullest kind of it
  if not stock then return 0 end
  if s.souls or s.xp then local f = stock.full[matKey(s)]; return f and f.count or 0, f end
  if s.tag then
    local n, best, bestN = 0, nil, 0
    for name, c in pairs(stock.tag[s.tag] or {}) do n = n + c
      if c > bestN or c == bestN and best and name < best then best, bestN = name, c end end
    return n, best
  end
  return stock.n[s.mat] or 0, s.mat
end
local function label(name) return (name:find("^allthecompressed:") and "Compressed " or "") .. pretty(name) end
-- what one seed takes: { key, label, how many, how many the ME has }
local function parts(s)
  local st = stock and stock.n or {}
  if s.craft then return { { s.essence, "Inferium Essence", 8, st[s.essence] or 0 }, { "minecraft:wheat_seeds", "Wheat Seeds", 1, st["minecraft:wheat_seeds"] or 0 } } end
  local l = {}
  if s.wake then for i, e in ipairs(ELEMENTS) do l[i] = { e, label(e), s.wake, st[e] or 0 } end
  else l[1] = { s.essence, label(s.essence), 4, st[s.essence] or 0 } end
  for _, m in ipairs(s.mats) do l[#l + 1] = { keyOf(m), m.matName, m.each, (matCount(m)) } end
  l[#l + 1] = { s.base, label(s.base), 1, st[s.base] or 0 }
  return l
end
local making                              -- the seed being made
-- how much of it was already on the pedestals and in the altar when the ME was last counted
local function insideOf(s)
  local c, ps, k = {}, parts(s), matKey(s)
  for i, l in pairs(stock.inside) do
    if i > #peds and l[2] and l[2].name == s.item then
      c = {}; for _, p in ipairs(ps) do c[p[1]] = p[3] end
      return c
    end
    local n = l[1] and l[1].name
    local key = n and ((i > #peds or n == s.essence) and n or k and (n == JAR or n == CAPSULE) and k)
    if n and not key then for _, m in ipairs(s.mats) do if m.tag and kinds[m.tag][n] or n == m.mat then key = keyOf(m) end end end
    if key then c[key] = (c[key] or 0) + 1 end
  end
  return c
end
local function onHand(key)
  if not stock then return 0 end
  if key:sub(1, 1) == "#" then local n = 0; for _, c in pairs(stock.tag[key:sub(2)] or {}) do n = n + c end return n end
  return stock.full[key] and stock.full[key].count or stock.n[key] or 0
end
-- what is in the ME, item by item, as it is first asked for
local function everything()
  return setmetatable({}, { __index = function(t, key) local n = onHand(key); rawset(t, key, n); return n end })
end
-- uses n of an item: the ready ones first, then what the ME would make them from
local function take(pool, key, n)
  local have = math.min(math.max(0, pool[key]), n)
  pool[key] = pool[key] - have; n = n - have
  if n > 0 and craftable[key] and CHAIN[key] then for _, c in ipairs(CHAIN[key]) do take(pool, c[1], n * c[2]) end end
  local e = n > 0 and craftable[key] and GROWN[key]
  if e then pool[e[3]] = pool[e[3]] - math.min(pool[e[3]], math.ceil(n / e[1]) * e[2]) end
end
-- what is left after everything the queue still needs, so new orders only count what is really free
local function leftover()
  local pool = everything()
  for key, n in pairs(stock and stock.crafting or {}) do pool[key] = pool[key] + n end
  -- what is on the pedestals gets used or goes back into the ME; a finished seed in the altar isn't counted as made yet
  if stock and not stock.loaded then for i, l in pairs(stock.inside) do
    local n = l[1] and l[1].name
    if n == JAR or n == CAPSULE then
      local k = making and matKey(making); if k then pool[k] = pool[k] + 1 end
    elseif n then
      pool[n] = pool[n] + 1
      for tag, names in pairs(kinds) do if names[n] then pool["#" .. tag] = pool["#" .. tag] + 1 end end
    end
    if i > #peds and l[2] then for _, s in ipairs(SEEDS) do if s.item == l[2].name then
      for _, p in ipairs(parts(s)) do pool[p[1]] = pool[p[1]] + p[3] end end end end
  end end
  for _, l in pairs(stock and stock.round or {}) do for _, it in pairs(l) do pool[it.name] = pool[it.name] + it.count end end
  local gone = stock and stock.loaded       -- this one's items have left the ME already
  for _, o in ipairs(queue) do local s = BYID[o.id]; if s.single then pool[s.item] = math.max(0, pool[s.item] - o.made) end end
  for _, o in ipairs(queue) do
    local s, n = BYID[o.id], o.want - o.made
    if n > 0 and gone == s then n, gone = n - 1, nil
    elseif n > 0 and gone and o.sub == gone.id then pool[gone.item] = pool[gone.item] + 1; gone = nil end   -- this one is on its way to the ME
    if n > 0 then for _, p in ipairs(parts(s)) do take(pool, p[1], p[3] * n) end end
  end
  return pool
end
-- how far one item goes: { ready, { what it is made from in the end }, how many there can be }
-- a "what" is { label, how many for one, how many there are, the ME has a pattern I don't know, no pattern }
local function reach(pool, key, name)
  local list, at, seen = {}, {}, {}
  local function walk(k)
    if seen[k] then return seen[k] end       -- used in two places (coal in steel): what there is counts once
    local need = {}; seen[k] = need
    if craftable[k] and CHAIN[k] then
      for _, c in ipairs(CHAIN[k]) do for l, u in pairs(walk(c[1])) do need[l] = (need[l] or 0) + u * c[2] end end
    else
      if not at[k] then at[k] = { k == key and name or k:sub(1, 1) == "#" and tagName(k:sub(2)) or label(k), 0, 0, craftable[k] == true and not (GROWN[k] and not GROWN[k][4]), CHAIN[k] ~= nil and not craftable[k] }; list[#list + 1] = at[k]
        local e = craftable[k] and GROWN[k]; if e then at[k][3] = math.floor(pool[e[3]] / e[2]) * e[1] end end
      need[k] = 1
    end
    for l, u in pairs(need) do at[l][3] = at[l][3] + pool[k] * u end
    return need
  end
  for l, u in pairs(walk(key)) do at[l][2] = u end
  local most = math.huge
  for _, l in ipairs(list) do most = math.min(most, math.floor(l[3] / l[2] + 1e-6)) end
  for _, l in ipairs(list) do l[3] = math.floor(l[3] * 1000 + .01) / 1000 end
  return { pool[key], list, most }
end
-- "ok" = ready, "craft" = the ME has all it takes, "maybe" = the ME has a pattern but I can't check it,
-- "short" + { how many, of what, no pattern }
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
-- for the screens: per part { key, label, each, reach }, and how many seeds that is enough for
local function outlook(s, pool, memo)
  pool, memo = pool or leftover(), memo or {}
  local l, most = parts(s), math.huge
  for _, p in ipairs(l) do
    memo[p[1]] = memo[p[1]] or reach(pool, p[1], p[2])
    p[4] = memo[p[1]]; most = math.min(most, math.floor(p[4][3] / p[3]))
  end
  return l, most
end

------------------------------------------------------------------------------------------ asking the ME to craft
-- "making" = the ME is on it, "cant" = no pattern or it is missing something
local function craft(name, count, tag)
  local now, a = os.clock(), asked[name]
  count = math.max(1, math.ceil(count))
  if a and now < a.till then
    if a.bad then return "cant" end
    if now - a.at < 6 then return "making" end
    if ask(bridge, "isCrafting", { name = a.target }) == true then a.till, a.ran = now + 30, true; return "making" end
    if not a.ran and not a.looked then a.looked = true; return "making", true end   -- it may just have finished: count again first
    if a.ran then asked[name] = nil; return "making", true  -- that job is over: look at the ME again before asking for more
    elseif a.n > 4 then count = math.min(count, math.floor(a.n / 2))  -- too big for what is in the ME: try half
    else asked[name] = { till = now + 45, bad = true }; return "cant" end
  end
  local target
  local l = ask(bridge, "getCraftableItems", { name = tag and "#" .. tag or name })
  if type(l) == "table" then for _, it in pairs(l) do
    if type(it) == "table" and it.name and (not target or it.name < target) then target = it.name end
  end end
  if not target then asked[name] = { till = now + 45, bad = true }; return "cant" end
  local busy = ask(bridge, "isCrafting", { name = target }) == true
  if not busy and not ask(bridge, "craftItem", { name = target, count = count }) then
    asked[name] = { till = now + 45, bad = true }; return "cant"
  end
  asked[name] = { at = now, till = now + 30, target = target, n = count, ran = busy or nil, had = stock and stock.n[target] or 0, key = tag and "#" .. tag or name }
  return "making"
end

------------------------------------------------------------------------------------------ the altar
local function credit(item)
  local forNext
  local w = WOKEN[item] == true    -- each altar has its own
  for _, o in ipairs(queue) do if o.sub and w == (BYID[o.sub].wake ~= nil) then forNext = forNext or BYID[o.sub].item == item; o.sub = nil end end
  if not forNext then for _, o in ipairs(queue) do
    if BYID[o.id].item == item and o.made < o.want then
      o.made = o.made + 1
      if o.made >= o.want then o.doneAt = os.clock() end
      break
    end
  end end
  if w then stockAt = -1e9
  elseif stock then stock.n[item] = (stock.n[item] or 0) + 1; stock.loaded, stock.inside = nil, {} end
  save(); dirty = true
end
local function slots(name)
  local l = ask(name, "list")
  return type(l) == "table" and l or nil
end
-- takes a finished seed out of the altar. true = altar has nothing finished in it any more
local function pull(l, from)
  local out = l[2]
  if not out then return true end
  local n = ask(bridge, "importItem", from or altar, { name = out.name })
  if (tonumber(n) or 0) < 1 then say("The ME won't take the finished seed. Is it full?", colors.red); return false end
  l[2] = nil
  credit(out.name)
  return true
end

-- puts what is missing on the pedestals. Returns "ok", "short" + item + how many, or "bad" + why
local function fill(s, left, any)
  local got, jobs = {}, {}
  for i, p in ipairs(peds) do jobs[i] = function() got[i] = slots(p) end end
  all(jobs)
  local needE, need, empty, evict, back = 4, {}, {}, {}, {}
  for i, m in ipairs(s.mats) do need[i] = m.each end
  for i, p in ipairs(peds) do
    if not got[i] then return "bad", "I lost a pedestal" end
    local it, fits = got[i][1], nil
    if it and not s.souls and not s.xp then for k, m in ipairs(s.mats) do
      if not fits and need[k] > 0 and (it.name == m.mat or m.tag and kinds[m.tag][it.name]) then fits = k end end end
    if not it then empty[#empty + 1] = p
    elseif it.name == s.essence and needE > 0 then needE = needE - 1
    elseif fits then need[fits] = need[fits] - 1
    else evict[#evict + 1] = p; back[#back + 1] = i end
  end
  if #evict > 0 then
    local ok, j = true, {}
    for i, p in ipairs(evict) do j[i] = function() if (tonumber((ask(bridge, "importItem", p, {}))) or 0) < 1 then ok = false end end end
    all(j)
    if not ok then return "bad", "The ME won't take back what is on a pedestal" end
    for _, p in ipairs(evict) do empty[#empty + 1] = p end
    for _, i in ipairs(back) do           -- these are in the ME again
      local l = stock and stock.inside[i]
      local n = l and l[1] and l[1].name
      if n == got[i][1].name and n ~= JAR and n ~= CAPSULE then
        stock.inside[i], stock.n[n] = nil, (stock.n[n] or 0) + 1
        for tag, names in pairs(kinds) do if names[n] then stock.tag[tag] = stock.tag[tag] or {}; stock.tag[tag][n] = (stock.tag[tag][n] or 0) + 1 end end
      end
    end
  end
  local plan = {}
  for _ = 1, needE do plan[#plan + 1] = { name = s.essence, count = 1 } end
  local missE, miss = 0, {}
  for k, m in ipairs(s.mats) do
    local _, kind = matCount(m); miss[k] = 0
    for _ = 1, need[k] do
      if not kind then miss[k] = miss[k] + 1
      elseif m.souls or m.xp then plan[#plan + 1] = { name = kind.name, nbtHash = kind.nbt, mat = k }
      else plan[#plan + 1] = { name = any and m.tag and "#" .. m.tag or kind, nbtHash = m.plain and "" or nil, mat = k } end
    end
  end
  local put = {}
  for i, w in ipairs(plan) do
    put[#put + 1] = function()
      local n = ask(bridge, "exportItem", empty[i], { name = w.name, nbtHash = w.nbtHash, count = 1 })
      if (tonumber(n) or 0) < 1 then if w.mat then miss[w.mat] = miss[w.mat] + 1 else missE = missE + 1 end end
    end
  end
  all(put)
  if missE > 0 then return "short", s.essence, (left - 1) * 4 + missE end
  for k, m in ipairs(s.mats) do if miss[k] > 0 then return "short", m.mat or m.tag, (left - 1) * m.each + miss[k], m end end
  return "ok"
end

-- something ran out: have the ME craft it if it can. Sets the note on the order.
local function supply(o, name, count, m)    -- m = the material it is, nil for the essence and the base
  if m and (m.souls or m.xp) then
    o.note, o.bad, o.wait = "Need " .. count .. "x " .. m.matName, true, os.clock() + 30; dirty = true; return
  end
  local have = m and (matCount(m)) or stock and stock.n[name] or 0
  local nice = m and m.matName or label(name)
  local far = reach(everything(), m and m.tag and "#" .. m.tag or name, nice)
  local verdict, short = judge(far, count)
  if have >= count then                     -- it is there, but it doesn't get here
    o.note, o.bad, o.wait = "The ME Bridge can't move " .. nice .. " here", true, os.clock() + 5; dirty = true; return
  end
  local ask4 = math.max(1, count - have)
  if verdict == "short" and far[3] > have then ask4 = math.min(ask4, far[3] - have) end   -- as many as there is stuff for
  local r, over = craft(name, ask4, m and m.tag)
  if over then lookAtME(); o.wait = nil; return end
  if r == "making" then o.note, o.bad = "ME is crafting " .. nice, false
  elseif short then o.note, o.bad = "Need " .. short[1] .. " more " .. short[2] .. (short[3] and " (no pattern)" or ""), true
  else o.note, o.bad = "Need " .. math.max(1, count - have) .. " more " .. nice, true end
  o.wait = os.clock() + (r == "making" and 3 or 15)
  dirty = true
end

local function makeInferium(o, s)         -- not an altar seed: a plain crafting recipe, so the ME does it
  local left = o.want - o.made
  if not o.start then
    lookAtME(); o.start = stock and stock.n[s.item] or 0; o.madeBefore = o.made
  end
  lookAtME()
  local now = stock and stock.n[s.item] or 0
  local made = math.min(o.want, math.max(o.made, o.madeBefore + now - o.start))
  if made ~= o.made then o.made = made; save(); dirty = true end
  if o.made >= o.want then o.doneAt = os.clock(); return end
  local r = craft(s.item, left)
  if r == "making" then o.note, o.bad = "ME is crafting them", false
  else o.note, o.bad = "Needs an ME pattern: 8 inferium + wheat seeds", true end
  o.wait = os.clock() + (r == "making" and 3 or 30); dirty = true
end

local holding                             -- the order whose seed base sits in an altar that won't start
-- augments ordered for themselves are yours for as long as they are on the queue list: the next one up doesn't use them
local function kept(item) local n = 0; for _, q in ipairs(queue) do if BYID[q.id].item == item then n = n + q.made end end return n end
local function free(item) return math.max(0, (stock and stock.n[item] or 0) - kept(item)) end
local function makeOne(o, s)
  local left = o.want - o.made
  local l = slots(altar)
  if not l then return find() end
  if l[2] then
    if not pull(l) then sleep(3); return end
    left = o.want - o.made
    if left < 1 then return end
  end
  -- the augment it is made from comes first when the ME has none
  local top = s
  if l[1] then
    local c = s
    while c and c.base ~= l[1].name do c = c.below end
    if not c then
      o.note, o.bad, o.wait = "Take the " .. label(l[1].name) .. " out of the altar by hand", true, os.clock() + 3
      dirty = true; return
    end
    s = c
  else
    local looked
    while stock and free(s.base) < 1 do
      if not looked then looked = true; lookAtME(); s = top; left = o.want - o.made   -- count again before saying it's gone
      elseif s.below then left = math.max(1, left - free(s.base)); s = s.below
      else return supply(o, s.base, left) end
    end
  end
  if not l[1] then holding = nil end
  if holding == o then say(o.note or "The altar won't start", colors.red)
  else o.note, o.bad = s == top and "Making one now" or "Making " .. s.label .. " first", false; say("Making " .. s.full, colors.lime) end
  local r, what, n, m = fill(s, left)
  if r == "short" then
    if not lookAtME() then return find() end
    r, what, n, m = fill(s, left, true) -- the ME may hold another kind, or it just arrived
  end
  if r == "bad" then o.note, o.bad, o.wait = what, true, os.clock() + 3; dirty = true; find(); return end
  if r == "short" then return supply(o, what, n, m) end
  if not l[1] then                         -- the seed base goes in last: that is what sets the altar off
    for _, q in ipairs(queue) do q.sub = nil end
    if s ~= top then o.sub = s.id end
    if s.aug then save() end               -- so a restart knows what this one is for
    local got = ask(bridge, "exportItem", altar, { name = s.base, count = 1, nbtHash = s.aug and "" or nil })
    if (tonumber(got) or 0) < 1 then o.sub = nil; lookAtME(); return supply(o, s.base, left) end
    if stock then stock.n[s.base] = math.max(0, (stock.n[s.base] or 1) - 1) end
  end
  -- all of it arrived, so what the ME was asked for did get made, even if it was too quick to be seen
  local all4 = { s.base, s.essence }; for _, m in ipairs(s.mats) do all4[#all4 + 1] = m.mat or m.tag end
  for _, k in ipairs(all4) do if asked[k] and not asked[k].bad then asked[k].ran = true end end
  if stock then
    local c = insideOf(s)
    stock.n[s.essence] = math.max(0, (stock.n[s.essence] or 0) - 4 + (c[s.essence] or 0))
    for _, s in ipairs(s.mats) do
    local take = s.each - (c[keyOf(s)] or 0)
    local _, kind = matCount(s)
    if type(kind) == "table" then kind.count = math.max(0, kind.count - take)
    elseif kind and s.tag then
      while take > 0 and kind do
        local n = math.min(take, stock.tag[s.tag][kind]); if n < 1 then break end
        stock.tag[s.tag][kind], take = stock.tag[s.tag][kind] - n, take - n; _, kind = matCount(s)
      end
    elseif kind then stock.n[kind] = math.max(0, (stock.n[kind] or 0) - take) end
    end
    stock.loaded, stock.inside = s, {}
  end
  dirty = true
  sleep(4.5)
  local t = os.clock()
  while os.clock() - t < 20 do
    l = slots(altar)
    if not l then return find() end
    if l[2] then holding = nil; pull(l); return end
    if not l[1] then return end            -- someone took it out
    sleep(0.2)
  end
  holding = o
  o.note, o.bad, o.wait = "Altar won't start: put a redstone block against it", true, os.clock() + 3
  dirty = true
end

-- the Awakening Altar. Nothing is moved until the ME has all of it; the thing itself goes in last, that sets the altar off.
local function makeWake(o, s)
  local function note(t, wait, isBad) o.note, o.bad, o.wait = t, isBad ~= false, os.clock() + wait; dirty = true end
  if wake.problem then find(); if wake.problem then return note(wake.problem, 10) end end
  local l = slots(wake.altar)
  if not l then return find() end
  if l[2] then
    if not pull(l, wake.altar) then sleep(3) end
    return
  end
  if os.clock() - stockAt > 2 and not lookAtME() then return find() end
  local top, left = s, o.want - o.made
  local function out(item) local n = 0; for _, n1 in ipairs(wake.peds) do for _, it in pairs(stock.round[n1] or {}) do if it.name == item then n = n + it.count end end end return n end
  local function has(item) return (stock.n[item] or 0) + out(item) end
  if l[1] and l[1].name ~= s.base then
    if l[1].name ~= BLOCK.base then return note("Take the " .. label(l[1].name) .. " out of the Awakening Altar by hand", 3) end
    s = BLOCK
  elseif not l[1] and s ~= BLOCK then     -- enough awakened essence for this one's gems and ingots?
    local function short(n)
      local ess = (stock.n[AWESS] or 0) + 9 * free(BLOCK.item) + (stock.crafting[AWESS] or 0)
      for _, m in ipairs(s.mats) do ess = ess - 2 * math.max(0, m.each * n - has(m.mat) - (stock.crafting[m.mat] or 0)) end
      return -ess
    end
    if short(1) > 0 then
      sleep(1); lookAtME()                -- the ME may have been in the middle of crafting them: count again
      if short(1) > 0 then left = math.max(1, math.ceil(short(left) / 9)); s = BLOCK end
    end
  end
  if holding ~= o then o.note, o.bad = s == top and "Collecting what it takes" or "Making an awakened block first", false; dirty = true end
  -- is all of it there?
  if not l[1] and (stock.n[s.base] or 0) < 1 then return supply(o, s.base, s == top and left or 1) end
  local inV, spare = {}, {}
  for _, v in ipairs(wake.vessels) do
    local it = (stock.round[v] or {})[1]
    if not it then spare[#spare + 1] = v
    else
      local mine
      for _, e in ipairs(ELEMENTS) do if it.name == e and not inV[e] then inV[e], mine = { v, it.count }, true end end
      if not mine then if (tonumber((ask(bridge, "importItem", v, {}))) or 0) < 1 then return note("The ME won't take back what is in a vessel", 5) end; stockAt = -1e9; return end
    end
  end
  for _, e in ipairs(ELEMENTS) do
    local miss = s.wake - (inV[e] and inV[e][2] or 0)
    if (stock.n[e] or 0) < miss then return note("Need " .. miss - (stock.n[e] or 0) .. " more " .. label(e), 10) end
  end
  for _, m in ipairs(s.mats) do if has(m.mat) < m.each then
    -- never let the ME take a block you ordered for yourself
    if m.mat ~= DUST and not stock.crafting[m.mat] and (stock.n[AWESS] or 0) + 9 * free(BLOCK.item) < 2 * (m.each - has(m.mat)) then return note("Counting the ME again", 2, false) end
    supply(o, m.mat, m.each - out(m.mat), m)
    if m.mat ~= DUST then sleep(1); stockAt = -1e9 end    -- that craft takes essence out of the ME: the next order counts again
    return
  end end
  local need, empty = {}, {}
  for _, m in ipairs(s.mats) do need[m.mat] = m.each end
  for _, p in ipairs(wake.peds) do
    local it = (stock.round[p] or {})[1]
    if not it then empty[#empty + 1] = p
    elseif (need[it.name] or 0) > 0 then need[it.name] = need[it.name] - 1
    else if (tonumber((ask(bridge, "importItem", p, {}))) or 0) < 1 then return note("The ME won't take back what is on a pedestal", 5) end; stockAt = -1e9; return end
  end
  local put = {}
  for _, e in ipairs(ELEMENTS) do
    local v = inV[e] or { table.remove(spare), 0 }
    if v[2] < s.wake then put[#put + 1] = function() ask(bridge, "exportItem", v[1], { name = e, count = s.wake - v[2] }) end end
  end
  for what, n in pairs(need) do for _ = 1, n do local p = table.remove(empty)
    put[#put + 1] = function() ask(bridge, "exportItem", p, { name = what, count = 1 }) end end end
  if #put > 0 then
    all(put)
    if not lookAtME() then return find() end -- did it all arrive?
    local got, want = {}, {}
    for _, n in ipairs(wake.all) do if n ~= wake.altar then for _, it in pairs(stock.round[n] or {}) do got[it.name] = (got[it.name] or 0) + it.count end end end
    for _, e in ipairs(ELEMENTS) do want[e] = s.wake end
    for _, m in ipairs(s.mats) do want[m.mat] = m.each end
    for what, n in pairs(want) do if (got[what] or 0) < n then
      if slots(wake.altar) == nil then return find() end
      return note("The ME Bridge can't move " .. label(what) .. " here", 3) end end
  end
  if not l[1] then
    for _, q in ipairs(queue) do if q.sub and BYID[q.sub].wake then q.sub = nil end end
    if s ~= top then o.sub = s.id end
    save()                                -- so a restart knows what this one is for
    if (tonumber((ask(bridge, "exportItem", wake.altar, { name = s.base, count = 1, nbtHash = (stock.plain[s.base] or 0) > 0 and "" or nil }))) or 0) < 1 then o.sub = nil; stockAt = -1e9; return note("The ME Bridge can't move " .. label(s.base) .. " here", 3) end
  end
  for _, k in ipairs({ s.base, GEM, INGOT }) do if asked[k] and not asked[k].bad then asked[k].ran = true end end
  stockAt = -1e9
  o.note, o.bad = s == top and "Making one now" or "Making an awakened block first", false; dirty = true
  say("Making " .. s.full, colors.lime)
  sleep(4.5)
  local t = os.clock()
  while os.clock() - t < 8 do
    l = slots(wake.altar)
    if not l then return find() end
    if l[2] then pull(l, wake.altar); return end
    if not l[1] then return end
    sleep(0.2)
  end
  note("Put a redstone block on the Awakening Altar", 3); say(o.note, colors.red); sleep(2)
end

local function worker()
  find()
  while true do
    if problem then
      say(problem, colors.red); sleep(2); find()
    elseif ask(bridge, "isOnline") ~= true then
      say("The ME Bridge is offline (no channel or power)", colors.red); sleep(3); find()
    else
      if not stock or os.clock() - stockAt > 30 then lookAtME() end
      local o, waiting
      local held = false
      for _, x in ipairs(queue) do if x == holding and x.made < x.want then held = true end end
      for _, x in ipairs(queue) do if x.made < x.want and (not held or x == holding or BYID[x.id].wake) then
        waiting = waiting or x
        if not x.wait or os.clock() >= x.wait then o = x; break end
      end end
      if paused then say("Paused", colors.yellow); sleep(0.5)
      elseif o then
        o.wait = nil
        local s = BYID[o.id]
        making = not s.craft and not s.wake and s or nil
        if s.wake then makeWake(o, s) elseif s.craft then makeInferium(o, s) else makeOne(o, s) end
        sleep(0)
      elseif waiting then say("Waiting: " .. (waiting.note or "materials"), waiting.bad and colors.orange or colors.yellow); sleep(0.5)
      else
        local l = slots(altar)
        if l and l[2] then pull(l) end
        l = wake.altar and slots(wake.altar)
        if l and l[2] then pull(l, wake.altar) end
        say("Ready. Pick something to make", colors.lightGray); sleep(0.5)
      end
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

------------------------------------------------------------------------------------------ screens
local view = { page = "seeds", search = "", group = 0, pick = nil, n = 14, typed = false }
local screens = {}
local function screenList()
  local t = { { t = term.current(), name = "term", scroll = {} } }
  for _, n in ipairs(peripheral.getNames()) do if hasType(n, "monitor") then
    local m = peripheral.wrap(n); m.setTextScale(0.5)
    t[#t + 1] = { t = m, name = n, scroll = {} }
  end end
  screens, dirty = t, true
end
local function shown()
  local r = {}
  for _, s in ipairs(SEEDS) do
    if (view.group == 0 or s.group == view.group) and (view.search == "" or s.label:lower():find(view.search:lower(), 1, true)) then r[#r + 1] = s end
  end
  if view.search ~= "" then                -- names that start with it come first
    local a, b = {}, {}
    for _, s in ipairs(r) do local l = s.label:lower():find(view.search:lower(), 1, true) == 1 and a or b; if s.label:lower() == view.search:lower() then table.insert(l, 1, s) else l[#l + 1] = s end end
    for _, s in ipairs(b) do a[#a + 1] = s end
    r = a
  end
  return r
end
local function short(n) return n >= 1e6 and ("%.1fM"):format(n / 1e6) or n >= 1e4 and ("%dk"):format(n / 1e3) or tostring(n) end

local function draw(sc)
  local buf = window.create(sc.t, 1, 1, sc.t.getSize())
  buf.setVisible(false)
  local w, h = buf.getSize()
  sc.hit = {}
  local rowBg
  buf.setPaletteColor(colors.brown, 0x2C2C36)   -- every other row, so the eye can follow a line
  local function put(x, y, s, fg, bg)
    if y < 1 or y > h then return end
    buf.setCursorPos(x, y); buf.setTextColor(fg or colors.white); buf.setBackgroundColor(bg or rowBg or colors.black); buf.write(s)
  end
  local function button(x, y, s, fg, bg, fn, wide)
    s = " " .. s .. " "; put(x, y, s, fg, bg)
    sc.hit[#sc.hit + 1] = { x, y, x + (wide or #s) - 1, y, fn }
    return x + #s + 1
  end
  local function bar(y, bg) put(1, y, (" "):rep(w), nil, bg) end
  local function stripe(i, y, tall) rowBg = i % 2 == 0 and colors.brown or nil; for d = 0, tall - 1 do bar(y + d) end end
  buf.setBackgroundColor(colors.black); buf.clear()
  bar(1, colors.gray)
  put(2, 1, "Seed Maker", colors.white, colors.gray)
  local todo = 0
  for _, o in ipairs(queue) do todo = todo + math.max(0, o.want - o.made) end
  local qs = "Queue " .. todo
  local x = w - #qs - 2 - 8
  button(x, 1, "Seeds", view.page == "seeds" and colors.black or colors.white, view.page == "seeds" and colors.lime or colors.gray, function() view.page, view.pick = "seeds", nil end)
  button(x + 8, 1, qs, view.page == "queue" and colors.black or colors.white, view.page == "queue" and colors.lime or colors.gray, function() view.page, view.pick = "queue", nil end)
  put(2, 2, status:sub(1, w - 2), statusCol)

  if view.pick then
    local s = view.pick
    put(2, 4, s.full, TIERCOL[s.tier])
    local row = 6
    local l, most = outlook(s)
    local lacks, maybe, crafts
    for _, p in ipairs(l) do
      local n = p[3] * view.n
      local v, why = judge(p[4], n)
      local t, c = "have " .. short(p[4][1]), colors.lime
      if not stock then t, c = "...", colors.gray
      elseif v == "short" then t, c = "MISSING " .. n - math.max(p[4][1], p[4][3]), colors.red; lacks = lacks or why
      elseif v == "maybe" then t, c, maybe = "ME crafts " .. n - p[4][1], colors.yellow, true
      elseif v == "craft" then t, c, crafts = "ME crafts " .. n - p[4][1], colors.lime, true end
      put(3, row, ("%dx %s"):format(n, p[2]):sub(1, w - #t - 5), colors.white); put(w - #t - 1, row, t, c); row = row + 1
    end
    if not stock then put(3, row, "Looking in the ME...", colors.gray)
    elseif lacks then
      put(3, row, ("%s of %d now. Short %d %s%s"):format(short(most), view.n, lacks[1], lacks[2], lacks[3] and " (no pattern)" or ""):sub(1, w - 3), colors.red)
    elseif maybe then put(3, row, "OK if the ME can craft the yellow ones.", colors.yellow)
    elseif crafts then put(3, row, "Ready: the ME has all it takes to craft the rest.", colors.lime)
    else put(3, row, "Ready: everything is in the ME.", colors.lime) end
    row = row + 1
    put(3, row, "How many?", colors.lightGray)
    put(13, row, tostring(view.n) .. (view.typed and "_" or ""), colors.yellow); row = row + 1
    local function set(n) return function() view.n, view.typed = math.max(1, math.min(9999, n)), false end end
    x = 3
    for _, d in ipairs({ -16, -4, -1, 1, 4, 16 }) do x = button(x, row, (d > 0 and "+" or "") .. d, colors.white, colors.gray, set(view.n + d)) end
    row = row + 2; x = 3
    for _, d in ipairs(s.single and { 1, 2, 3, 4, 8, 16 } or { 6, 8, 14, 16, 28, 64 }) do x = button(x, row, tostring(d), colors.white, view.n == d and colors.green or colors.gray, set(d)) end
    row = row + 2
    x = button(3, row, "Make " .. view.n, colors.black, colors.lime, function() view.add() end)
    button(x + 1, row, "Back", colors.white, colors.gray, function() view.pick = nil end)
    if row + 2 <= h then put(3, h, "Items your queue needs are not counted as yours.", colors.gray) end
  elseif view.page == "seeds" then
    put(2, 3, "Find: ", colors.lightGray); put(8, 3, view.search .. "_", colors.yellow)
    if view.search ~= "" then button(10 + #view.search, 3, "x", colors.white, colors.red, function() view.search = "" end) end
    x = 2
    local tabs = w >= 62 and GROUPS or { "Mats", "Mobs", "Other", "Augments", "Awakened" }
    for g = 0, #GROUPS do x = button(x, 4, g == 0 and "All" or tabs[g], colors.white, view.group == g and colors.green or colors.gray, function() view.group = g; sc.scroll.seeds = 0 end) end
    local list, pool, memo = shown(), leftover(), {}
    local rows = h - 6
    local top = math.max(0, math.min(sc.scroll.seeds or 0, #list - rows)); sc.scroll.seeds, sc.rows = top, rows
    local cw = math.min(w, 54)            -- numbers stay near the names on a wide screen
    put(2, 5, "Seed", colors.lightGray); put(cw - 20, 5, "can make", colors.lightGray); put(cw - 9, 5, "in the ME", colors.lightGray)
    for i = 1, rows do
      local s = list[top + i]
      if not s then break end
      local y = 5 + i
      stripe(i, y, 1)
      put(1, y, "\149", TIERCOL[s.tier]); put(3, y, s.label:sub(1, cw - 24), colors.white)
      local c; if stock then c = select(2, outlook(s, pool, memo)) end
      local a = c and short(c) or "-"
      put(cw - 12 - #a, y, a, c and c > 0 and colors.lime or colors.gray)
      local b = stock and short(stock.n[s.item] or 0) or "-"
      put(cw - #b, y, b, b == "0" and colors.gray or colors.lightBlue)
      sc.hit[#sc.hit + 1] = { 1, y, w, y, function() view.pick, view.n, view.typed = s, s.single and 1 or 14, false; stockAt = -1e9 end }
    end
    rowBg = nil
    if #list == 0 then put(3, 7, "No seed matches that", colors.lightGray) end
    x = button(2, h, "Up", colors.white, colors.gray, function() sc.scroll.seeds = top - rows end)
    x = button(x, h, "Down", colors.white, colors.gray, function() sc.scroll.seeds = top + rows end)
    put(x + 1, h, ("%d-%d of %d"):format(#list == 0 and 0 or top + 1, math.min(#list, top + rows), #list), colors.lightGray)
    button(w - 9, h, "Refresh", colors.white, colors.gray, function() stockAt = -1e9 end)
  else
    local each = 2
    local rows = math.floor((h - 4) / each)
    local top = math.max(0, math.min(sc.scroll.queue or 0, #queue - rows)); sc.scroll.queue, sc.rows = top, rows
    if #queue == 0 then put(3, 5, "Nothing queued. Go to Seeds and pick some.", colors.lightGray) end
    for i = 1, rows do
      local o = queue[top + i]
      if not o then break end
      local s, y = BYID[o.id], 2 + i * each
      local done = o.made >= o.want
      stripe(i, y, each)
      put(2, y, s.full, TIERCOL[s.tier])
      local t = o.made .. "/" .. o.want
      put(w - 5 - #t, y, t, done and colors.lime or colors.white)
      button(w - 3, y, "x", colors.white, colors.red, function() for k, q in ipairs(queue) do if q == o then table.remove(queue, k); save(); break end end end)
      local note = done and "Done, in your ME" or o.note or "Waiting its turn"
      put(4, y + 1, note:sub(1, w - 5), done and colors.lime or o.bad and colors.orange or colors.lightGray)
    end
    rowBg = nil
    x = button(2, h, paused and "Resume" or "Pause", colors.black, paused and colors.lime or colors.yellow, function() paused = not paused; save() end)
    x = button(x, h, "Clear done", colors.white, colors.gray, function()
      for k = #queue, 1, -1 do if queue[k].made >= queue[k].want then table.remove(queue, k) end end; save() end)
    if link then button(w - 10, h, "Unlink", colors.white, colors.gray, function() link = nil; save() end) end
    if #queue > rows then
      x = button(x, h, "Up", colors.white, colors.gray, function() sc.scroll.queue = top - rows end)
      button(x, h, "Down", colors.white, colors.gray, function() sc.scroll.queue = top + rows end)
    end
  end
  buf.setCursorBlink(false)
  buf.setVisible(true)
end

-- what every button does, here or from stockkeep
local function order(id, n)
  local o
  for _, q in ipairs(queue) do if q.id == id and q.made < q.want then o = q end end
  if o then o.want, o.wait = math.min(9999, o.want + n), nil
  else uid = uid + 1; queue[#queue + 1] = { id = id, want = n, made = 0, uid = uid } end
  for k, a in pairs(asked) do if a.bad then asked[k] = nil end end   -- try those again now
end
function view.add()
  local s = view.pick
  if not s or view.n < 1 then return end
  order(s.id, view.n)
  save(); view.pick, view.page = nil, "queue"
end

------------------------------------------------------------------------------------------ stockkeep's Seeds page
local PROTO = "seedmaker"
local updateNote, updateNow = nil, false
local sentStock, sentText, sentAt = nil, nil, -1e9
local function openModems()
  for _, n in ipairs(peripheral.getNames()) do if hasType(n, "modem") and not rednet.isOpen(n) then rednet.open(n) end end
end
local function catalogue(aug, wakes)        -- only a stockkeep that knows augments and awakened things gets them (they are the last ones on the list)
  local l = {}
  for i, s in ipairs(SEEDS) do if s.wake and wakes or not s.wake and (aug or not s.aug) then l[i] = { s.id, s.label, s.tier, s.craft and "Inferium Essence" or label(s.essence or ELEMENTS[1]),
    s.craft and "Wheat Seeds" or s.matName, not s.craft and label(s.base) or false, s.group }
    if s.single then local e = {}; for k, p in ipairs(parts(s)) do e[k] = { p[2], p[3] } end; e[#e][3] = s.below ~= nil; l[i][8] = e end end end
  local wired = {}
  for _, n in ipairs(peripheral.getNames()) do wired[#wired + 1] = n .. " = " .. table.concat({ peripheral.getType(n) }, ", ") end
  rednet.send(link, { type = "list", seeds = l, wired = wired, problem = problem }, PROTO)
end
local function numbers()                  -- per seed: can make, in the ME, essence, material, base
  if not stock then return end
  local l, pool, memo, all, at = {}, leftover(), {}, {}, {}
  for i, s in ipairs(SEEDS) do
    local ps, most = outlook(s, pool, memo)
    local t = { most, stock.n[s.item] or 0 }
    for k, p in ipairs(ps) do
      if not at[p[1]] then
        all[#all + 1] = p[4]; at[p[1]] = #all
      end
      t[k + 2] = at[p[1]]
    end
    l[i] = t
  end
  rednet.send(link, { type = "stock", n2 = l, parts = all }, PROTO)
end
local function news()
  local q = {}
  for i, o in ipairs(queue) do
    q[i] = { o.uid, BYID[o.id].label, o.made, o.want, o.made >= o.want and "Done, in your ME" or o.note or "Waiting its turn", o.bad and o.made < o.want or false, BYID[o.id].tier, (BYID[o.id].wake or BYID[o.id].soil) and "wake" or BYID[o.id].aug }
  end
  return { type = "state", queue = q, status = status, bad = statusCol == colors.red, paused = paused, ack = ack, version = VERSION, oops = updateNote }
end
local function tell(force)
  if not link then return end
  local m = news()
  local text = textutils.serialize(m)
  local changed = text ~= sentText
  if force or changed or os.clock() - sentAt > 8 then
    sentText, sentAt = text, os.clock(); rednet.send(link, m, PROTO)
  end
  if stock and (force or changed or sentStock ~= stockAt) then sentStock = stockAt; numbers() end
end
local function heard(from, m)
  if type(m) ~= "table" then return end
  if m.type == "hello" then
    if not link then link = from; ack = 0; save(); dirty = true end
    if link == from then catalogue(m.aug == true, m.wake == true); tell(true) end
  elseif m.type == "cmd" and from == link and type(m.seq) == "number" then
    if m.seq > ack then
      ack = m.seq
      if m.what == "add" and BYID[m.id] and type(m.n) == "number" and m.n >= 1 and m.n <= 9999 and m.n % 1 == 0 then order(m.id, m.n)
      elseif m.what == "update" then updateNow, updateNote = true, nil
      elseif m.what == "look" then if os.clock() - stockAt > 5 then stockAt = -1e9 end
      elseif m.what == "remove" then for k, o in ipairs(queue) do if o.uid == m.uid then table.remove(queue, k); break end end
      elseif m.what == "pause" then paused = m.on == true
      elseif m.what == "clear" then for k = #queue, 1, -1 do if queue[k].made >= queue[k].want then table.remove(queue, k) end end end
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
        local ok, why = install("seedmaker", shell and shell.getRunningProgram() or "startup.lua")
        if ok then os.reboot() end        -- a seed being made carries on after the restart
        updateNote = why; tell(true)
      end
      timer = os.startTimer(1)
    elseif e == "peripheral" then openModems() end
  end
end

local function click(sc, x, y)
  if not sc or not sc.hit then return end
  for i = #sc.hit, 1, -1 do local z = sc.hit[i]
    if x >= z[1] and x <= z[3] and y >= z[2] and y <= z[4] then z[5](); dirty = true; return end end
end
local function ui()
  screenList()
  local timer = os.startTimer(0.25)
  while true do
    local e = { os.pullEvent() }
    if e[1] == "timer" and e[2] == timer then
      if dirty then dirty = false; for _, sc in ipairs(screens) do pcall(draw, sc) end end
      timer = os.startTimer(0.25)
    elseif e[1] == "mouse_click" then click(screens[1], e[3], e[4])
    elseif e[1] == "monitor_touch" then for _, sc in ipairs(screens) do if sc.name == e[2] then click(sc, e[3], e[4]) end end
    elseif e[1] == "mouse_scroll" then
      local k = view.page; screens[1].scroll[k] = (screens[1].scroll[k] or 0) + e[2] * 3; dirty = true
    elseif e[1] == "char" then
      if view.pick then
        if e[2]:match("%d") then view.n = view.typed and math.min(9999, view.n * 10 + tonumber(e[2])) or tonumber(e[2]); view.typed = true end
      elseif #view.search < 20 then view.page = "seeds"; view.search = view.search .. e[2]; for _, sc in ipairs(screens) do sc.scroll.seeds = 0 end end
      dirty = true
    elseif e[1] == "key" then
      if e[2] == keys.backspace then
        if view.pick then view.n, view.typed = math.floor(view.n / 10), true else view.search = view.search:sub(1, -2) end; dirty = true
      elseif e[2] == keys.enter then
        if view.pick then view.add() else local l = shown(); if view.page == "seeds" and l[1] and view.search ~= "" then view.pick, view.n, view.typed = l[1], l[1].single and 1 or 14, false end end; dirty = true
      end
    elseif e[1] == "term_resize" or e[1] == "monitor_resize" then screenList()
    elseif e[1] == "peripheral" or e[1] == "peripheral_detach" then
      if e[1] == "peripheral" and hasType(e[2], "monitor") or e[1] == "peripheral_detach" then screenList() end
      if not problem and e[1] == "peripheral_detach" then
        if e[2] == bridge or e[2] == altar then find() else for _, p in ipairs(peds) do if p == e[2] then find() break end end
          for _, p in ipairs(wake.all) do if p == e[2] then find() break end end end
      end
    end
  end
end

parallel.waitForAny(ui, worker, radio)
-- end of file
