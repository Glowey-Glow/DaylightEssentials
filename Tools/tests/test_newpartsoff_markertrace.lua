-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- 1.18.1 ran, but left no trace the file can read as it loads (What's New never read, nothing saved
-- in Host's copy, no preset): only a Marker Keys key, bound in 1.18.1. Read once bindings load, it
-- tells 1.18.x ran: Marker Keys stays on, the line names the other four.
--[==[before
DaylightUIDB = { version = 2, characters = { ["Tester-"] = { profile = "Healer", install = "installed" } },
	profileData = { ["Healer"] = { general = {}, positions = {}, modules = {} } } }
DaylightEssentialsSettings = { from = "dui", values = {}, movers = {} }
DaylightEssentialsDB = { guide = { welcomed = true, newsSeen = "1.17.2" } }
GetBindingKey = function(action)
	if action == "TOGGLEGAMEMENU" then return "ESCAPE" end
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
CloseSetup() Advance(1) CloseSetup() Advance(1)
check("1.18.x told by the bound key", DaylightEssentialsDB.oldParts == true)
check("Marker Keys, key bound: on", on("markers"))
check("one line naming the other four", #Lines() == 1
	and Lines()[1] == "Essentials: Now off until turned on: Range Cross, Repair Reminder, Graphics Presets, Instance Reset Note.", Lines()[1])
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
