-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- 1.18.2, last session without Daylight UI (from = "standalone"): Host saved only what differed
-- from the 1.18.0 defaults (Host.lua PLAYER_LOGOUT Strip), so no "enabled" means it was on.
--   * Range Cross: only size = 30 saved: was on and used, kept on.
--   * Repair Reminder: a table with sound = false (its default): was on, never used: off, named.
--   * Marker Keys: enabled = false saved, an order changed: off by hand, stays off.
--   * Graphics Presets, Instance Reset Note: nothing saved (never used, stripped): off, not named
--     (no trace of the part having run at all).
--[==[before
DaylightEssentialsSettings = { from = "standalone", values = {
	range = { size = 30 },
	repairReminder = { sound = false },
	markers = { enabled = false, step1 = "3" },
}, movers = {} }
DaylightEssentialsDB = {}
]==]
Login() Advance(2)
local D = DaylightUI
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local function get(k) return D:Get("DaylightEssentials", k .. ".enabled") end
check("Range Cross, used: kept on", get("range") == true, tostring(get("range")))
check("Repair Reminder, never used: off", get("repairReminder") == false, tostring(get("repairReminder")))
check("Marker Keys, off by hand: stays off", get("markers") == false, tostring(get("markers")))
check("Graphics Presets: off", get("graphics") == false, tostring(get("graphics")))
check("Instance Reset Note: off", get("instanceReset") == false, tostring(get("instanceReset")))
local lines = {}
for _, m in ipairs(CHAT) do if tostring(m):find("Now off until turned on", 1, true) then lines[#lines + 1] = m end end
local line = (lines[1] or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
check("one chat line naming Repair Reminder alone", #lines == 1 and line == "Essentials: Now off until turned on: Repair Reminder.", line)
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
