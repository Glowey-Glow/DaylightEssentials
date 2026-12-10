-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- 1.18.2 on a fresh install (no saved data): the five new parts are off, nothing is written, no
-- chat line, and the once-mark is set. The other parts keep their own defaults (Stats on).
Login() Advance(2)
local D = DaylightUI
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
for _, k in ipairs({ "range", "repairReminder", "graphics", "markers", "instanceReset" }) do
	check(k .. ": off", D:Get("DaylightEssentials", k .. ".enabled") == false)
end
check("Range Cross: no cross shown", not (_G.DaylightEssentialsRangeCross and _G.DaylightEssentialsRangeCross:IsShown()))
check("Stats keeps its own default (on)", D:Get("DaylightEssentials", "stats.enabled") == true)
local n = 0
for _, m in ipairs(CHAT) do if tostring(m):find("Now off until turned on", 1, true) then n = n + 1 end end
check("no chat line", n == 0, n)
check("the once-mark is set", type(DaylightEssentialsDB) == "table" and DaylightEssentialsDB.newPartsOff == true)
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
