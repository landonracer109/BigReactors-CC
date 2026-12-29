-- up: gives this one turtle the newest 5x5 program, wherever it is, and lets it go on where it was. For a turtle that's stuck and can't come home for the update.
--   hold Ctrl+T until the program stops, then:  wget run https://raw.githubusercontent.com/landonracer109/BigReactors-CC/atm10/atm10/castle/up.lua
local URL, WANT = "https://raw.githubusercontent.com/landonracer109/BigReactors-CC/atm10/atm10/castle/deep.lua", "1.7"
if not turtle or not fs.exists("deep.plan") then printError("This is not one of the 5x5 turtles."); return end
for try = 1, 10 do
  local r = http.get(URL); local t = r and r.readAll(); if r then r.close() end
  if t and t:find('local V = "' .. WANT .. '"', 1, true) and load(t) then
    if fs.exists("deep.lua") then fs.delete("deep.lua") end
    local h = fs.open("deep.lua", "w"); h.write(t); h.close()
    if fs.getSize("deep.lua") < #t then printError("Not enough room on my disk."); return end
    print("I have " .. WANT .. " now. Restarting."); sleep(1); os.reboot()
  end
  print("Trying again (" .. try .. ")"); sleep(3)
end
printError("GitHub doesn't give me " .. WANT .. ". Run me again in a few minutes.")
