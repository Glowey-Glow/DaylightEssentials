-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- 1.18.1 -> 1.18.2, last session WITHOUT Daylight UI (from = "standalone"), Daylight UI there
-- now. Host's logout strip (GloweyLib Host.lua Strip) drops every value equal to its default and
-- then the emptied table, so a part left as it was has no table at all (NPO-1, T1-A):
--   * Marker Keys: no table, Next World Marker bound to J: on (the player set it up).
--   * Graphics Presets: no table, a preset applied and not put back: on.
--   * Range Cross: size = 30: on.  Repair Reminder: enabled = false: off, not named.
--   * Instance Reset Note: no table, no trace: off, named (1.18.0's notes were read).
--[==[before
DaylightEssentialsSettings = { from = "standalone", values = {
	range = { size = 30 }, repairReminder = { enabled = false },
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
check("Marker Keys, a key bound: on", on("markers"))
check("Graphics Presets, a preset applied: on", on("graphics"))
check("Range Cross, used: on", on("range"))
check("Repair Reminder, off by hand: off", not on("repairReminder"))
check("Instance Reset Note: off", not on("instanceReset"))
local lines = Lines()
check("one chat line naming Instance Reset Note alone", #lines == 1
	and lines[1] == "Essentials: Now off until turned on: Instance Reset Note.", lines[1])
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
