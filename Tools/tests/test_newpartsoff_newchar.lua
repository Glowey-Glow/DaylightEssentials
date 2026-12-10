-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- A new character on an account where 1.18.1 ran (its What's New read, a Marker Keys key bound),
-- with Daylight UI on its unsaved stand-in profile (no saved Daylight UI data yet), key bindings
-- loaded at login. Nothing may be written while Daylight UI's setup guide is due or up: any
-- DaylightUI:Set keeps the stand-in (DaylightUI Core.lua :1040-1043 -> DB.lua :1135-1143 DB.Keep,
-- which fires ProfileKept: Installer.lua :130-137 marks the character set up), and the guide would
-- never ask. Once the player closes it, the profile is judged: Marker Keys (key bound) on.
--[==[before
DaylightEssentialsSettings = { from = "dui", values = {}, movers = {} }
DaylightEssentialsDB = { guide = { welcomed = true, newsSeen = "1.18.0" } }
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
check("Daylight UI's setup guide is up for the new character", D.API.IsSetupShown())
check("... the character isn't marked set up", D.Installer.State() == nil, tostring(D.Installer.State()))
check("... its profile is still the unsaved stand-in", D.DB.Active().unsaved == true)
check("... nothing judged yet", D:Get("DaylightEssentials", "newPartsOff") ~= true and not on("markers"))
CloseSetup() Advance(1)
check("closed: judged", D:Get("DaylightEssentials", "newPartsOff") == true)
check("... Marker Keys, key bound: on", on("markers"))
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
