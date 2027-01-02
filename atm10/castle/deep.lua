-- deep: the 5x5 is dug and built, this was its program. All that's left of it: it brings the turtle the program of the rebuild, crew.lua.
-- The 2.3 that did the work is in the history of this file.
local V = "2.4"
local n = tonumber((os.getComputerLabel() or ""):match("^castle(%d+)$") or "")
if not n then print("deep " .. V .. ": my name should be castle and my number: label set castle12"); return end
if peripheral.getType("bottom") ~= "modem" then print("deep " .. V .. ": bring me back to the modem of my home spot, then run: deep"); return end
local WEB = { "https://raw.githubusercontent.com/landonracer109/BigReactors-CC/atm10/atm10/castle/crew.lua", "https://cdn.jsdelivr.net/gh/landonracer109/BigReactors-CC@atm10/atm10/castle/crew.lua" }
local text
for try = 1, 1000 do
  local r = http.get(WEB[try % 2 + 1]); text = r and r.readAll(); if r then r.close() end
  if text and #text > 20000 and text:find('\nlocal V = "', 1, true) and load(text) then break end
  text = nil; print("Getting the new program. Try " .. try); sleep(math.min(60, 5 * try))
end
if not text then return end
local function write(f, t) local h = fs.open(f, "w"); h.write(t); h.close(); return fs.getSize(f) >= #t end
if not fs.exists("crew.state") then
  for _, f in ipairs(fs.list("")) do if not fs.isReadOnly(f) and not fs.isDir(f) and f ~= "deep.lua" and (f:match("^castle") or f:match("^deep") or f == "crew.lua") then fs.delete(f) end end
  if not write("crew.lua", text) then print("My disk is full."); return end
end
write("startup.lua", fs.exists("crew.state") and 'shell.run("crew")' or 'shell.run("crew", "' .. n .. '")')
fs.delete("deep.lua"); os.reboot()
