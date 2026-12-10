-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Marker Keys' key is read only once the game has loaded the key bindings (NPO-4). Here the
-- stand-in answers nothing at login (no binding loaded yet); BINDINGS_LOADED then brings them,
-- Next World Marker on J: Marker Keys stays on, and nothing was decided before.
--[==[before
BINDS_READY = false
GetBindingKey = function(action)
	if not BINDS_READY then return nil end
	if action == "TOGGLEGAMEMENU" then return "ESCAPE" end
	if action == "CLICK DaylightEssentialsMarkerNext:LeftButton" then return "J" end
end
DaylightEssentialsSettings = { from = "standalone", values = {}, movers = {} }
DaylightEssentialsDB = { guide = { welcomed = true, newsSeen = "1.18.0" } }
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
check("bindings not loaded yet: nothing decided", D:Get("DaylightEssentials", "newPartsOff") ~= true and #Lines() == 0)
BINDS_READY = true
Fire("BINDINGS_LOADED") Advance(0.5)
check("after BINDINGS_LOADED: Marker Keys, bound, on", on("markers"))
check("... the others off and named", #Lines() == 1
	and Lines()[1] == "Essentials: Now off until turned on: Range Cross, Repair Reminder, Graphics Presets, Instance Reset Note.", Lines()[1])
check("... judged", D:Get("DaylightEssentials", "newPartsOff") == true)
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
