-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- 1.18.1 -> 1.19.0 with Daylight UI and two profiles (NPO-2). The last logout was on "DPS/Tank"
-- (Host's copy holds its values: Range Cross switched off there); this login is on "Healer", where
-- Range Cross was on with Size changed. Healer is judged by its own data: Range Cross on.
-- "DPS/Tank" isn't used now: nothing is decided for it, and its record survives Daylight UI's
-- logout strip (every profile, DB.lua OnLogout), so its own first login can judge it
-- (test_newpartsoff_profiles2.lua starts from exactly the shape checked at the end here).
--[==[before
DaylightUIDB = { version = 2, characters = { ["Tester-"] = { profile = "Healer", install = "installed" } },
	profileData = {
		["DPS/Tank"] = { general = {}, positions = {}, modules = { DaylightEssentials = {
			range = { enabled = false }, instanceReset = { enabled = false }, repairReminder = { warnAt = 0.5 },
		} } },
		["Healer"] = { general = {}, positions = {}, modules = { DaylightEssentials = {
			range = { size = 30 },
		} } },
	} }
DaylightEssentialsSettings = { from = "dui", values = {
	range = { enabled = false }, repairReminder = { enabled = true, warnAt = 0.5 }, graphics = { enabled = true },
	markers = { enabled = true }, instanceReset = { enabled = false },
}, movers = {} }
DaylightEssentialsDB = { guide = { welcomed = true, newsSeen = "1.18.0" } }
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
check("the active profile is Healer", DaylightUI.DB.ActiveName() == "Healer", DaylightUI.DB.ActiveName())
check("Healer: Range Cross, used there, on", on("range"))
check("Healer: Repair Reminder (never used there) off", not on("repairReminder"))
local lines = Lines()
check("one line, naming what Healer never used", #lines == 1
	and lines[1] == "Essentials: Now off until turned on: Repair Reminder, Graphics Presets, Marker Keys, Instance Reset Note.", lines[1])
Fire("PLAYER_LOGOUT")
local tank = DaylightUIDB.profileData["DPS/Tank"].modules.DaylightEssentials
check("DPS/Tank after the logout strip: Range Cross still saved as off by hand", tank.range and tank.range.enabled == false)
check("... Instance Reset Note too", tank.instanceReset and tank.instanceReset.enabled == false)
check("... Repair Reminder's changed Warn At kept", tank.repairReminder and tank.repairReminder.warnAt == 0.5)
check("... not judged yet (no mark)", tank.newPartsOff == nil)
local n = 0 for _ in pairs(tank) do n = n + 1 end
check("... nothing else saved there", n == 3, n)
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
