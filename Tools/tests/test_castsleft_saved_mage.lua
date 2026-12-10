-- class: MAGE
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- The mage's side of test_castsleft_saved.lua: a mage on a profile where it was switched off
-- (castsLeft.enabled = false) and a priest sharing it switched theirs on (castsLeft.on = true). The
-- mage stays off (its own switch, as saved), no number; the priest's saved on is untouched. The
-- mage turns it on again: numbers show.
--[==[before
DaylightUIDB = { version = 2, characters = { ["Tester-"] = { profile = "Shared", install = "installed" } },
	profileData = {
		["Shared"] = { general = {}, positions = {}, modules = { DaylightEssentials = {
			castsLeft = { enabled = false, on = true },
		} } },
	} }
DaylightEssentialsSettings = { from = "dui", values = {}, movers = {} }
DaylightEssentialsDB = { oldParts = true, guide = { welcomed = true, newsSeen = "1.19.0" } }
]==]
Enum.PowerType = { Mana = 0 }
Enum.LuaCurveType = { Linear = 0, Step = 1 }
local FLASH = 25304   -- (Frostbolt, the highest rank)
C_Spell.GetSpellPowerCost = function() return { { type = 0, cost = 380 } } end
C_ActionBar = { GetSpell = function(slot) if slot == 1 then return FLASH end end }
UnitPower = function() return 1900 end
UnitPowerMax = function() return 3000 end
local function Curve()
	local c = { points = {} }
	function c.SetType() end
	function c.AddPoint(self, x, y) self.points[#self.points + 1] = { x, y } table.sort(self.points, function(a, b) return a[1] < b[1] end) end
	function c.Evaluate(self, x) local v for _, p in ipairs(self.points) do if p[1] <= x then v = p[2] end end return v end
	return c
end
C_CurveUtil = { CreateCurve = Curve, CreateColorCurve = Curve }
UnitPowerPercent = function(_, _, _, curve) return curve and curve:Evaluate(1900 / 3000) or 1900 / 3000 end
local btn = CreateFrame("Button", "DaylightUIBar1Button1", UIParent)
btn.action = 1 btn:SetSize(36, 36)
Login() Advance(3)
local D = DaylightUI
local E = "DaylightEssentials"
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local function Number()
	for _, k in ipairs(UIParent.__kids) do
		local p = k.__points and k.__points[1]
		if p and p[1] == "ALL" and p[2] == btn then
			for _, r in ipairs(k.__regions or {}) do if r.GetText then return r:GetText() end end
		end
	end
end
local saved = DaylightUIDB.profileData.Shared.modules.DaylightEssentials.castsLeft
check("the frostbolt id is in the mage's list", (function()
	for _, g in ipairs(NSOF.DaylightEssentials.CASTS_LEFT_SPELLS.MAGE) do
		for _, id in ipairs(g[2]) do if id == FLASH then return true end end
	end
end)() == true)
check("mage: off, as saved", D:Get(E, "castsLeft.enabled") == false)
check("mage: no number (the priest's on doesn't turn it on)", (Number() or "") == "", Number())
check("the priest's saved on is untouched", saved.on == true and D:Get(E, "castsLeft.on") == true)
D:Set(E, "castsLeft.enabled", true) Advance(0.5)
Fire("UNIT_POWER_UPDATE", "player", "MANA") Advance(0.2)
check("mage turned on: 1900 / 380 = 5", Number() == "5", Number())
check("the priest's saved on is still there", D:Get(E, "castsLeft.on") == true)
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
