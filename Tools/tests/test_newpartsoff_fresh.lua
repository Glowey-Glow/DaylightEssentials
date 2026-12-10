-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- 1.18.2 on a fresh install (no saved data): the five new parts are off, nothing is turned on, no
-- chat line (nothing was ever on), and nothing is written: no 1.18.0/1.18.1 ran, so there is
-- nothing to carry over (a write would also keep Daylight UI's unsaved stand-in profile and drop its
-- setup guide for this new character). Other parts keep their own defaults (Stats on).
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
for _, k in ipairs({ "range", "repairReminder", "graphics", "markers", "instanceReset" }) do
	check(k .. ": off", not on(k))
end
check("Range Cross: no cross shown", not (_G.DaylightEssentialsRangeCross and _G.DaylightEssentialsRangeCross:IsShown()))
check("Stats keeps its own default (on)", D:Get("DaylightEssentials", "stats.enabled") == true)
Advance(12)
check("no chat line", #Lines() == 0, #Lines())
check("nothing written: no mark", D:Get("DaylightEssentials", "newPartsOff") ~= true)
check("Daylight UI's profile is still its unsaved stand-in (its setup guide not skipped)", D.DB.Active().unsaved == true)
check("no 1.18.0/1.18.1 on this account", DaylightEssentialsDB.oldParts == false)
check("still a new player: the welcome isn't skipped (Options.lua's record doesn't count as saved data)",
	not (type(DaylightEssentialsDB.guide) == "table" and DaylightEssentialsDB.guide.welcomed == true))
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
