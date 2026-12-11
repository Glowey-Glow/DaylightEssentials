-- class: DRUID
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Buff Manners' Thorns (Druids) choice (owner, 2026-12-10): Off, Tanks, All. All reminds for
-- everyone, in a group or not; the player only through Rebuff Me (SelfDue: off with selfTopUp off;
-- Candidate never offers the player). Tanks only players with the tank role
-- (UnitGroupRolesAssigned); Off none. The dropdown lists the three in that order, and its line says
-- the fact (no "solo or no tank": All is not a condition).
local ROLES = { party1 = "TANK", party2 = "DAMAGER" }
UnitGroupRolesAssigned = function(unit) return ROLES[unit] or "NONE" end
Login() Advance(2)
local D = DaylightUI
local O = D.Options
local ns = NSOF.DaylightEssentials
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local E = "DaylightEssentials"

local row
for _, page in O.Pages() do
	for _, g in ipairs(page.groups or {}) do
		for _, item in ipairs(g.items or {}) do
			if item.key == "buffManners.thorns" then row = item end
		end
	end
end
check("the Thorns (Druids) row is on the page", row ~= nil)
check("its choices: Off, Tanks, All", row and table.concat(row.order or {}, ",") == "off,tanks,all"
	and row.values.all ~= nil, row and table.concat(row.order or {}, ","))
check("its line: the fact, you through Rebuff Me", row and row.desc == "Tanks: players with the tank role. All: everyone, you too with Rebuff Me.",
	row and row.desc)

local BM
for _, p in ipairs(ns.parts) do if p.key == "buffManners" then BM = p end end
local b = BM and BM.ThornsEntry
check("Thorns' entry", b ~= nil and b.id == 467)
if b then
	D:Set(E, "buffManners.thorns", "off") Advance(0.2)
	check("Off: not offered", BM.Switched(b) == false)
	D:Set(E, "buffManners.thorns", "tanks") Advance(0.2)
	check("Tanks: offered", BM.Switched(b) == true)
	check("Tanks: the tank", BM.Wants(b, "party1") == true)
	check("Tanks: not a damage dealer", BM.Wants(b, "party2") == false)
	check("Tanks: not you (solo, no role)", BM.Wants(b, "player") == false)
	D:Set(E, "buffManners.thorns", "all") Advance(0.2)
	check("All: offered", BM.Switched(b) == true)
	check("All: you, solo", BM.Wants(b, "player") == true)
	check("All: a damage dealer", BM.Wants(b, "party2") == true)
	check("All: the tank too", BM.Wants(b, "party1") == true)
end

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
