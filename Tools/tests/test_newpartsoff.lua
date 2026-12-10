-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- 1.18.2: the parts new in 1.18.0 start off, but a player who had one on and used it keeps it on.
-- Last session ran with Daylight UI, so DaylightEssentialsSettings holds Host's full copy of the
-- values (from = "dui"):
--   * Range Cross on, Size changed to 30: used, kept on (written on).
--   * Repair Reminder on, every setting at its default: never used, off (the new default), named
--     in one chat line.
--   * Graphics Presets on, defaults, but a preset applied and not put back (graphicsWas): kept on.
--   * Marker Keys on, defaults, Next World Marker bound to J: kept on.
--   * Instance Reset Note switched off by hand: stays off, not named.
-- Runs once: a second call changes nothing and says nothing.
--[==[before
DaylightEssentialsSettings = { from = "dui", values = {
	range = { enabled = true, spell = "auto", shape = "cross", size = 30, inColor = { 0.3, 0.9, 0.4 },
		outColor = { 1, 0.25, 0.25 }, hideInRange = false, combatOnly = false },
	repairReminder = { enabled = true, warnAt = 0.25, notResting = false, sound = false, scale = 1 },
	graphics = { enabled = true, preset = "balanced", raid = true },
	markers = { enabled = true, focusMark = "8", step1 = "1", step2 = "2", step3 = "3", step4 = "4", step5 = "5",
		step6 = "6", step7 = "7", step8 = "8" },
	instanceReset = { enabled = false },
}, movers = {} }
DaylightEssentialsDB = { graphicsWas = { graphicsShadowQuality = "5" } }
GetBindingKey = function(action) if action == "CLICK DaylightEssentialsMarkerNext:LeftButton" then return "J" end end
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
local defaults = NSOF.DaylightEssentials.defaults
for _, k in ipairs({ "range", "repairReminder", "graphics", "markers", "instanceReset" }) do
	check(k .. ": its default is off", defaults[k].enabled == false)
end
check("Range Cross, used (Size 30): kept on", get("range") == true, tostring(get("range")))
check("Repair Reminder, never used: off", get("repairReminder") == false, tostring(get("repairReminder")))
check("Graphics Presets, a preset applied: kept on", get("graphics") == true, tostring(get("graphics")))
check("Marker Keys, a key bound: kept on", get("markers") == true, tostring(get("markers")))
check("Instance Reset Note, off by hand: stays off", get("instanceReset") == false, tostring(get("instanceReset")))
check("the Range Cross frame is drawn on (its part heard the change)",
	_G.DaylightEssentialsRangeCross ~= nil and NSOF.DaylightEssentials.Get("range.enabled") == true)
local lines = {}
for _, m in ipairs(CHAT) do if tostring(m):find("Now off until turned on", 1, true) then lines[#lines + 1] = m end end
check("one chat line", #lines == 1, #lines)
local line = (lines[1] or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
check("... it names Repair Reminder alone", line == "Essentials: Now off until turned on: Repair Reminder.", line)
check("done once: the mark is saved", DaylightEssentialsDB.newPartsOff == true)
local kept, off = NSOF.DaylightEssentials.NewPartsOff()
check("a second run changes nothing", #kept == 0 and #off == 0)
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
