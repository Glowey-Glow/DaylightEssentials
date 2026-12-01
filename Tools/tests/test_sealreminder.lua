-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Claim 8 (Seal Reminder): a paladin who knows only Seal of Fury (a rank Forever has: 20163) gets the
-- reminder, and with Seal of Fury up (aura 1311649) "Seal Missing" does not show; with no seal up it
-- does. Seal ids and names as Daylight UI's own spell data for Forever (DaylightUI_ActionBars
-- CdmSpells.lua: the Seal of Fury group 1311649, 1311656, 20163, 20419, 20421-20423).
local NAMES = {}
local groups = {
	["Seal of Righteousness"] = { 21084, 20154, 20287, 20288, 20289, 20290, 20291, 20292, 20293 },
	["Seal of the Crusader"] = { 21082, 20162, 20305, 20306, 20307, 20308 },
	["Seal of Command"] = { 20375, 20915, 20918, 20919, 20920 },
	["Seal of Light"] = { 20165, 20347, 20348, 20349 },
	["Seal of Wisdom"] = { 20166, 20356, 20357 },
	["Seal of Justice"] = { 20164 },
	["Seal of Fury"] = { 1311649, 1311656, 20163, 20419, 20421, 20422, 20423 },
}
for name, ids in pairs(groups) do for _, id in ipairs(ids) do NAMES[id] = name end end
NAMES[20271] = "Judgement"
C_Spell.GetSpellName = function(id) return NAMES[id] end   -- (later games' seals: nil, as this game)
UnitClass = function() return "Paladin", "PALADIN" end
KNOWN = { [20163] = true }
IsPlayerSpell = function(id) return KNOWN[id] == true end
IsSpellKnown = IsPlayerSpell
UP = {}
C_UnitAuras.GetAuraDataBySpellName = function(_, name) if UP[name] then return { name = name } end return nil end
UnitIsDeadOrGhost = function() return false end
IsMounted = function() return false end
UnitOnTaxi = function() return false end
UnitInVehicle = function() return false end
Login() Advance(2)
local D = DaylightUI
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
D:Set("DaylightEssentials", "sealReminder.enabled", true)
D:Set("DaylightEssentials", "sealReminder.combatOnly", false)
D:Set("DaylightEssentials", "sealReminder.notResting", false)
Advance(0.5)
local f = _G.DaylightEssentialsSealReminder
local function showing()
	if not f then
		for _, k in ipairs(UIParent.__kids) do if k.__name and k.__name:find("Seal") then f = k end end
	end
	return f and f:IsShown() == true
end
UP = {} Fire("UNIT_AURA", "player") Advance(0.5)
check("knows only Seal of Fury (20163), no seal up: Seal Missing shows", showing(), f and f.__name)
UP = { ["Seal of Fury"] = true } Fire("UNIT_AURA", "player") Advance(0.5)
check("Seal of Fury up: no Seal Missing", not showing())
UP = { ["Seal of Righteousness"] = true } Fire("UNIT_AURA", "player") Advance(0.5)
check("Seal of Righteousness up: no Seal Missing", not showing())
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
