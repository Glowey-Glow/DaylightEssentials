-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- A later session of a 1.19.0 install (no 1.18.x ever: DaylightEssentialsDB.oldParts = false, saved
-- by the first). The player bound a Marker Keys key and set Range Cross' Size, both left off: the
-- bound key is not taken for 1.18.x now, nothing is judged or turned on, nothing said.
--[==[before
DaylightUIDB = { version = 2, characters = { ["Tester-"] = { profile = "Healer", install = "installed" } },
	profileData = { ["Healer"] = { general = {}, positions = {}, modules = { DaylightEssentials = { range = { size = 30 } } } } } }
DaylightEssentialsSettings = { from = "dui", values = { range = { size = 30 } }, movers = {} }
DaylightEssentialsDB = { oldParts = false, guide = { welcomed = true, newsSeen = "1.19.0" } }
GetBindingKey = function(action)
	if action == "TOGGLEGAMEMENU" then return "ESCAPE" end
	if action == "CLICK DaylightEssentialsMarkerNext:LeftButton" then return "J" end
end
]==]
Login() Advance(3)
local D = DaylightUI
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
-- (The switch the player sees: the page's On row, whichever key it saves.)
local function Switch(key)
	for _, part in ipairs(NSOF.DaylightEssentials.parts) do
		if part.key == key then
			for _, g in ipairs(part.page.groups) do
				for _, item in ipairs(g.items) do
					if item.type == "toggle" and item.label == "On" then return item.key end
				end
			end
		end
	end
end
local function on(k) return D:Get("DaylightEssentials", Switch(k)) == true end
-- (The player closes Daylight UI's window with Escape, as many times as it shows another page.)
local function CloseSetup()
	for _ = 1, 5 do
		if not D.API.IsSetupShown() then return end
		local f = _G.DaylightUIInstaller
		local fn = f and (f.GetScript and f:GetScript("OnKeyDown") or f.__scripts and f.__scripts.OnKeyDown)
		if fn then fn(f, "ESCAPE") end
		Advance(1)
	end
end
local function Lines()
	local lines = {}
	for _, m in ipairs(CHAT) do
		if tostring(m):find("Now off until turned on", 1, true) then
			lines[#lines + 1] = (tostring(m):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
		end
	end
	return lines
end
CloseSetup() Advance(1) CloseSetup() Advance(12)
check("still no 1.18.x", DaylightEssentialsDB.oldParts == false)
check("Range Cross (Size set, left off): off", not on("range"))
check("Marker Keys (key bound, left off): off", not on("markers"))
check("nothing written, nothing said", D:Get("DaylightEssentials", "newPartsOff") ~= true and #Lines() == 0)
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
