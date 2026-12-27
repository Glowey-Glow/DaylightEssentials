-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Enemy Nearby: a Kill on Sight player met in a fight while the list is full (audit 2026-12-26, no. 2).
-- The list can't take them until the fight ends, so nothing was said until then. Now the alert comes
-- as they are seen, once per fight, and not again as they join the list after it. Anyone else without
-- room stays silent, and a Kill on Sight player with room alerts as before.
--[==[before
PLATES = {}
local exists, name, level, class = UnitExists, UnitName, UnitLevel, UnitClass
UnitExists = function(u) if PLATES[u] then return true end return exists(u) end
UnitName = function(u) if PLATES[u] then return PLATES[u], nil end return name(u) end
UnitLevel = function(u) if PLATES[u] then return 60 end return level(u) end
UnitClass = function(u) if PLATES[u] then return "Rogue", "ROGUE" end return class(u) end
UnitIsPlayer = function(u) return u == "player" or PLATES[u] ~= nil end
UnitIsUnit = function(a, b) return a == b end
UnitCanAttack = function(_, u) return PLATES[u] ~= nil end
UnitIsFriend = function() return false end
UnitIsEnemy = function(_, u) return PLATES[u] ~= nil end
GetGuildInfo = function() return nil end
]==]
Login() Advance(2)
local D = DaylightUI
local E = "DaylightEssentials"
local ns = NSOF.DaylightEssentials
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local errBefore = #ERRORS

-- The Kill on Sight sound, counted: it plays with each Kill on Sight alert (both on to start).
local sounds = 0
ns.Host.PlayAlert = function() sounds = sounds + 1 end
local list = _G.DaylightEssentialsEnemyNearby
local alert = _G.DaylightEssentialsEnemyAlert
local function Names()
	local found = {}
	for _, row in ipairs({ list.__kids[1]:GetChildren() }) do
		if row.key and row.name and row:IsVisible() then found[#found + 1] = row.name:GetText() end
	end
	table.sort(found)
	return table.concat(found, ", ")
end
local function Listed(n) return (", " .. Names() .. ", "):find(", " .. n .. ", ", 1, true) ~= nil end
local function AlertText()
	for _, r in ipairs(alert.__kids[1].__regions or {}) do
		if r.GetText then return alert:IsShown() and r:GetText() or nil end
	end
end
local function See(unit, who) PLATES[unit] = who Fire("NAME_PLATE_UNIT_ADDED", unit) end
local function Lose(unit) Fire("NAME_PLATE_UNIT_REMOVED", unit) PLATES[unit] = nil end
local function Fight(on)
	COMBAT = on
	Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
end
-- Everyone gone, off the list, and every alert's wait (120 s) over.
local function Empty()
	for i = 1, 6 do if PLATES["nameplate" .. i] then Lose("nameplate" .. i) end end
	Advance(200, 0.1)
end
local function Fill()
	See("nameplate1", "Frostweaver") See("nameplate2", "Ironhide") See("nameplate3", "Thornpaw")
	Advance(5, 0.1)
end

D:Set(E, "enemyNearby.range", false)
D:Set(E, "enemyNearby.maxRows", 3)
SlashCmdList.GLOWEYKOS("add Shadowstep")
Advance(1)
Fill()
check("three enemies fill the list (Max Names Shown 3), with no alert", Names() == "Frostweaver, Ironhide, Thornpaw"
	and sounds == 0, Names() .. ", " .. sounds .. " sounds")

-- The fight, with no room left.
Fight(true) Advance(1)
See("nameplate4", "Shadowstep") Advance(0.3)
check("no room in a fight: 'Kill on Sight: Shadowstep' shows as they are seen", AlertText() == "Kill on Sight: Shadowstep", AlertText())
check("no room in a fight: its sound plays once", sounds == 1, sounds)
check("the list keeps its three names in the fight", Names() == "Frostweaver, Ironhide, Thornpaw", Names())
for _ = 1, 3 do
	Lose("nameplate4") Advance(1)
	See("nameplate4", "Shadowstep") Advance(1)
end
Fire("UNIT_NAME_UPDATE", "nameplate4") Advance(1)
check("no room in a fight: seen again and again, still one alert", sounds == 1, sounds)
Advance(130, 0.1)
Lose("nameplate4") See("nameplate4", "Shadowstep") Advance(1)
check("no room in a fight: one alert for the whole fight, past Time Until Same Enemy Alerts too", sounds == 1, sounds)
Fight(false) Advance(1)
check("the fight ends: on the list", Listed("Shadowstep"), Names())
check("... with no second alert", sounds == 1, sounds)
Empty()

-- The next fight is a new one.
Fill()
local before = sounds
Fight(true) Advance(1)
See("nameplate4", "Shadowstep") Advance(1)
check("no room in the next fight: alerted again, once", sounds - before == 1, sounds - before)
Fight(false) Advance(1)
Empty()

-- Room in the fight: as before.
See("nameplate1", "Frostweaver") Advance(1)
before = sounds
Fight(true) Advance(1)
See("nameplate4", "Shadowstep") Advance(1)
check("room in a fight: listed at once, one alert", Listed("Shadowstep") and sounds - before == 1, sounds - before)
Fight(false) Advance(1)
check("... and none after the fight", sounds - before == 1, sounds - before)
Empty()

-- Alert Kill on Sight Targets off: nothing said.
D:Set(E, "enemyNearby.alertKos", false)
Fill()
before = sounds
Fight(true) Advance(1)
See("nameplate4", "Shadowstep") Advance(1)
check("Alert Kill on Sight Targets off, no room: silent", sounds == before and AlertText() == nil, AlertText())
Fight(false) Advance(1)
D:Set(E, "enemyNearby.alertKos", true)
Empty()

-- Everyone else without room: silent, with Alert on All Enemies too.
D:Set(E, "enemyNearby.alertNew", true)
Fill()
Fight(true) Advance(5, 0.1)
See("nameplate5", "Nightblade") Advance(0.3)
check("Alert on All Enemies, no room in a fight: any other enemy stays silent", AlertText() == nil, AlertText())
Fight(false) Advance(1)

local errs = {} for i = errBefore + 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
