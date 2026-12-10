-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- The next login, on "DPS/Tank" (after test_newpartsoff_profiles.lua: its profiles as that test's
-- logout left them). DPS/Tank is judged now, by its own record: Range Cross and Instance Reset Note
-- off by hand stay off; Repair Reminder (Warn At changed) on; Graphics Presets and Marker Keys,
-- never used, off and named. Healer, already judged, keeps its own.
--[==[before
DaylightUIDB = { version = 2, characters = { ["Tester-"] = { profile = "DPS/Tank", install = "installed" } },
	profileData = {
		["DPS/Tank"] = { general = {}, positions = {}, modules = { DaylightEssentials = {
			range = { enabled = false }, instanceReset = { enabled = false }, repairReminder = { warnAt = 0.5 },
		} } },
		["Healer"] = { general = {}, positions = {}, modules = { DaylightEssentials = {
			range = { size = 30, on = true }, newPartsOff = true,
		} } },
	} }
DaylightEssentialsSettings = { from = "dui", values = {}, movers = {} }
DaylightEssentialsDB = { oldParts = true, guide = { welcomed = true, newsSeen = "1.18.0" } }
GetBindingKey = function(action) if action == "TOGGLEGAMEMENU" then return "ESCAPE" end end
]==]
Login() Advance(2)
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
local function Lines()
	local lines = {}
	for _, m in ipairs(CHAT) do
		if tostring(m):find("Now off until turned on", 1, true) then
			lines[#lines + 1] = (tostring(m):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
		end
	end
	return lines
end
check("the active profile is DPS/Tank", DaylightUI.DB.ActiveName() == "DPS/Tank", DaylightUI.DB.ActiveName())
check("Range Cross, off by hand here: off", not on("range"))
check("Instance Reset Note, off by hand here: off", not on("instanceReset"))
check("Repair Reminder, used here (Warn At): on", on("repairReminder"))
check("Graphics Presets, Marker Keys: off", not on("graphics") and not on("markers"))
local lines = Lines()
check("one line naming the two never used", #lines == 1
	and lines[1] == "Essentials: Now off until turned on: Graphics Presets, Marker Keys.", lines[1])
local healer = DaylightUIDB.profileData["Healer"].modules.DaylightEssentials
check("Healer untouched", healer.range.on == true and healer.newPartsOff == true)
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
