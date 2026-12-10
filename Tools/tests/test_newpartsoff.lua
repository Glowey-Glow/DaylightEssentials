-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- 1.18.1 -> 1.18.2 with Daylight UI, one profile. Daylight UI saved only what differed from the
-- 1.18.1 defaults (DB.lua OnLogout), so the profile holds:
--   * Range Cross: size = 30 (on, used): turned on.
--   * Instance Reset Note: enabled = false (switched off by hand): stays off, not named.
--   * Repair Reminder: nothing (on, never used): off, named in one chat line.
--   * Graphics Presets: nothing, but a preset applied and not put back (graphicsWas): on.
--   * Marker Keys: nothing, but Next World Marker bound to J: on.
-- Host's copy (DaylightEssentialsSettings, from = "dui") is left out of the verdict: it holds
-- whichever profile logged out last. 1.18.0's notes were read (newsSeen), so the line is said.
-- Runs once per profile: the mark is saved in the profile; a second call changes nothing.
--[==[before
DaylightUIDB = { version = 2, characters = { ["Tester-"] = { profile = "DPS/Tank", install = "installed" } },
	profileData = { ["DPS/Tank"] = { general = {}, positions = {}, modules = { DaylightEssentials = {
		range = { size = 30 }, instanceReset = { enabled = false },
	} } } } }
DaylightEssentialsSettings = { from = "dui", values = {
	range = { enabled = true, size = 30 }, repairReminder = { enabled = true }, graphics = { enabled = true },
	markers = { enabled = true }, instanceReset = { enabled = false },
}, movers = {} }
DaylightEssentialsDB = { graphicsWas = { graphicsShadowQuality = "5" }, guide = { welcomed = true, newsSeen = "1.18.0" } }
GetBindingKey = function(action)
	if action == "TOGGLEGAMEMENU" then return "ESCAPE" end
	if action == "CLICK DaylightEssentialsMarkerNext:LeftButton" then return "J" end
end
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
local defaults = NSOF.DaylightEssentials.defaults
for _, k in ipairs({ "range", "repairReminder", "graphics", "markers", "instanceReset" }) do
	check(k .. ": the On switch defaults to off", Switch(k) and defaults[k][Switch(k):match("%.(.+)$")] == false, Switch(k))
end
check("Range Cross, used (Size 30): on", on("range"))
check("Repair Reminder, never used: off", not on("repairReminder"))
check("Graphics Presets, a preset applied: on", on("graphics"))
check("Marker Keys, a key bound: on", on("markers"))
check("Instance Reset Note, off by hand: stays off", not on("instanceReset"))
check("the Range Cross frame heard it (drawn on)", _G.DaylightEssentialsRangeCross ~= nil and NSOF.DaylightEssentials.Get(Switch("range")) == true)
local lines = Lines()
check("one chat line", #lines == 1, #lines)
check("... it names Repair Reminder alone", lines[1] == "Essentials: Now off until turned on: Repair Reminder.", lines[1])
local kept, off = NSOF.DaylightEssentials.NewPartsOff()
check("a second run changes nothing", #kept == 0 and #off == 0)
Fire("PLAYER_LOGOUT")
local saved = DaylightUIDB.profileData["DPS/Tank"].modules.DaylightEssentials
check("after logout the profile keeps the off by hand", saved.instanceReset and saved.instanceReset.enabled == false)
check("... and the kept-on parts", saved.range and saved.range.on == true and saved.graphics and saved.graphics.on == true
	and saved.markers and saved.markers.on == true)
check("... and its mark (judged once)", saved.newPartsOff == true)
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
