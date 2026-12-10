-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- The judgment waits (R2-2): here the key bindings aren't readable at login (no key on the probe, no
-- BINDINGS_LOADED: the 10 s fallback) and Daylight UI's What's New is up. A choice the player makes
-- in that wait must stand: Range Cross (used, Size 30) and Marker Keys (key bound), each set on
-- then off by the player, stay off when the judgment runs; Graphics Presets (a preset applied, not
-- touched) is turned on; the line names only the untouched unused parts.
--[==[before
DaylightUIDB = { version = 2, characters = { ["Tester-"] = { profile = "Healer", install = "installed" } },
	profileData = { ["Healer"] = { general = {}, positions = {}, modules = { DaylightEssentials = { range = { size = 30 } } } } } }
DaylightEssentialsSettings = { from = "dui", values = {}, movers = {} }
DaylightEssentialsDB = { guide = { welcomed = true, newsSeen = "1.18.0" }, graphicsWas = { ["graphicsView"] = 5 } }
-- (The probe's keys read as unbound; Marker Keys' own key, set in 1.18.1, reads as J.)
GetBindingKey = function(action)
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
local function set(k, v) D:Set("DaylightEssentials", Switch(k), v) end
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
check("Daylight UI's What's New is up", D.API.IsSetupShown())
check("3 s after login, while it's up: nothing judged or said", not on("range") and not on("graphics")
	and D:Get("DaylightEssentials", "newPartsOff") ~= true and #Lines() == 0)
set("range", true) set("range", false)
set("markers", true) set("markers", false)
check("player turned Range Cross off: off", not on("range"))
CloseSetup()
check("Daylight UI's window closed", not D.API.IsSetupShown())
Advance(12)
-- (Essentials' own What's New shows in the same window once it's free: closed too.)
CloseSetup() Advance(1)
check("12 s later: Range Cross still off (player's choice kept)", not on("range"))
check("12 s later: Marker Keys still off (player's choice kept)", not on("markers"))
check("Graphics Presets (preset applied, untouched): on", on("graphics"))
check("one chat line, the unused parts not touched by the player", #Lines() == 1
	and Lines()[1] == "Essentials: Now off until turned on: Repair Reminder, Instance Reset Note.", Lines()[1])
check("judged", D:Get("DaylightEssentials", "newPartsOff") == true)
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
