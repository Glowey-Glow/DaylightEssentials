-- class: PRIEST
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- A choice already saved is never changed by 1.18.2, and the two switches don't cross. A priest on
-- a Daylight UI profile a mage shares, where the mage switched Casts Left off (castsLeft.enabled =
-- false saved): the priest's own switch (castsLeft.on) is at its default, off; no number shows; the
-- mage's saved off is still there. The priest turns it on: numbers show, and the mage's off is still
-- saved. (test_castsleft_saved_mage.lua: the mage's side.)
--[==[before
DaylightUIDB = { version = 2, characters = { ["Tester-"] = { profile = "Shared", install = "installed" } },
	profileData = {
		["Shared"] = { general = {}, positions = {}, modules = { DaylightEssentials = {
			castsLeft = { enabled = false },
		} } },
	} }
DaylightEssentialsSettings = { from = "dui", values = {}, movers = {} }
DaylightEssentialsDB = { oldParts = true, guide = { welcomed = true, newsSeen = "1.18.2" } }
]==]
Enum.PowerType = { Mana = 0 }
Enum.LuaCurveType = { Linear = 0, Step = 1 }
local FLASH = 10917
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
check("the flash heal id is in the priest's list", (function()
	for _, g in ipairs(NSOF.DaylightEssentials.CASTS_LEFT_SPELLS.PRIEST) do
		for _, id in ipairs(g[2]) do if id == FLASH then return true end end
	end
end)() == true)
check("priest: off (its own switch at its default)", D:Get(E, "castsLeft.on") == false)
check("priest: no number", (Number() or "") == "", Number())
check("the mage's saved off is untouched", saved.enabled == false and D:Get(E, "castsLeft.enabled") == false)
check("the priest's switch not turned on by anything (its default, false)", saved.on ~= true)
D:Set(E, "castsLeft.on", true) Advance(0.5)
Fire("UNIT_POWER_UPDATE", "player", "MANA") Advance(0.2)
check("priest turned on: 1900 / 380 = 5", Number() == "5", Number())
check("the mage's saved off is still there", D:Get(E, "castsLeft.enabled") == false)
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
