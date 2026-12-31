# brcontrol for All the Mods 10

Runs an Extreme Reactors reactor and its turbines from one ComputerCraft computer.
Only `brcontrol`, `update` and the `atm10` folder on this branch are for ATM 10; the other programs
are still the Minecraft 1.6.4 ones.

`atm10/stockkeep.lua` keeps an ME system stocked (needs an ME Bridge from Advanced Peripherals).
`atm10/fusion.lua` runs a Draconic Evolution Fusion Crafting Core; stockkeep's Fusion page orders from it. How to set it up is at the top of the file.
`atm10/brewer.lua` keeps potions stocked with ordinary brewing stands; stockkeep's Modules page has it brew what a module is short of. How to set it up is at the top of the file.
`atm10/seedmaker.lua` runs a Mystical Agriculture infusion altar, and an Awakening Altar on the same cable (awakened supremium armor, tools, blocks); stockkeep's Seeds page can order from
it over wireless modems. Both update themselves from `atm10/versions` when UPDATE is tapped.

**Everything here was tested in a simulator built from the mod's source code, not in the game yet.**
Try it on one small reactor first.

## What to build

Only **Reinforced** reactors and turbines have a Computer Port.

**First turbine:** 7 x 7 outside, one rotor shaft up the middle, starting at the bearing:

- 10 levels with a blade on all 4 sides of the shaft, each 2 blocks long (80 blade blocks)
- then the coils, in rings around the shaft (24 blocks fill a layer)

| Coils | Coil blocks | Outside height | FE/t at 2,000 mB/t of steam |
|---|---|---|---|
| Gold | 63 | 15 | 158,000 |
| Electrum | 55 | 15 | 197,000 |
| Platinum | 44 | 14 | 237,000 |
| Enderium | 37 | 14 | 289,000 |
| Ludicrite | 32 | 14 | 610,000 |

The coil counts suit 1,800 RPM. Twice as many run at 900 RPM for the same power. A few blocks more or
less is fine: brcontrol measures the turbine and picks the speed. `luajit sim/design.lua` prints this.

**Reactor for one turbine:** 5 x 5 x 5 outside, actively cooled, with 5 fuel columns in the 3 x 3
inside (the corners and the middle) and graphite blocks in the other 4 columns: about 2,600 mB/t of
steam. A 7 x 7 x 7 one with 9 fuel columns, one block apart, feeds 4 turbines.

**Water:** the reactor only turns 85% of its water into steam, so the loop needs topping up all the
time: about **350 mB/t for each running turbine**. Send the turbines' water back to the reactor too.
If the water stops, the loop is dry within seconds; brcontrol then puts the rods in.

**Power bank (optional):** an Energizer with a Computer Port, or a Mekanism Induction Matrix (put the
modem on an Induction Port). It is found by itself.

## Set it up

1. Put a wired modem on the reactor's Computer Port, each turbine's Computer Port, the bank's port and
   the monitors, and one on the computer. Join them with networking cable. Right-click every modem so
   it turns red.
2. On the computer:
   ```
   wget https://raw.githubusercontent.com/landonracer109/BigReactors-CC/atm10/update update
   update
   ```
   It installs brcontrol as `startup` and reboots. Run `update` again for a newer version.
3. Watch the first start. A turbine needs about 6 minutes to reach 1,800 RPM; the coils come on then.

The first monitor (by name) shows the overview, the others the turbines. Set `monitorOrder` at the top
of the program to choose.

The computer and all the machines must be in loaded chunks.

## What it does

- Makes as much steam as the turbines use, and holds each turbine at 1,800 or 900 RPM.
- With a bank: turbines stand down one at a time above 95%, come back below 60%, all at once below 25%.
- Without one: each turbine goes by its own buffer.
- Standby turbines stay at speed with their coils off.
- If the reactor or the water can't feed every turbine, only as many run as it can feed.
- A passive reactor without turbines works too: the rods follow how full the bank or buffer is.
- Water or fuel running out, machines broken up or unplugged, and restarts are all handled.

## Tests

`bash sim/run.sh` runs all scenarios (`LUAJIT=` sets the path to LuaJIT).

Known weak spot: with far too little water (under one turbine's worth) it makes less power than it could.

Still to check in the game: the peripheral names, that several turbines share the steam well through
real pipes, and the numbers in the table above.
