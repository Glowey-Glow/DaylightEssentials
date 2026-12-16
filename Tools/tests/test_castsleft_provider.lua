-- class: MAGE
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- GloweyEssentialsAPI: another bar addon hands Casts Left its action buttons (frames named as Casts
-- Left does not know them, holding their slot in .action as the game's ActionBarButtonTemplate does:
-- Blizzard_ActionBar\Shared\ActionButton.lua:539-545). Checked as the player sees it: the count on
-- the handed-over button, nothing on a button nobody handed over, a button made later followed after
-- ActionButtonsChanged, and a provider that raises or answers nonsense changes nothing else.
-- Fails on the old code: there is no GloweyEssentialsAPI, and no number on such a button.
Enum.PowerType = { Mana = 0, Rage = 1, Focus = 2, Energy = 3 }
Enum.LuaCurveType = { Linear = 0, Step = 1 }
SHOWN = 0
POWER = { [0] = { cur = 2500, max = 4000 } }
UnitPowerType = function() return 0, "MANA" end
UnitPower = function() return POWER[0].cur end
UnitPowerMax = function() return POWER[0].max end
local function Curve(color)
	local c = { points = {} }
	function c.SetType(self, t) self.kind = t end
	function c.AddPoint(self, x, y) self.points[#self.points + 1] = { x, y } table.sort(self.points, function(a, b) return a[1] < b[1] end) end
	function c.Evaluate(self, x)
		local v = color and nil or 0
		for _, p in ipairs(self.points) do if p[1] <= x + 1e-12 then v = p[2] end end
		return v
	end
	return c
end
C_CurveUtil = { CreateCurve = function() return Curve(false) end, CreateColorCurve = function() return Curve(true) end }
UnitPowerPercent = function(_, _, _, curve)
	local x = POWER[0].cur / POWER[0].max
	if curve then return curve:Evaluate(x) end
	return x
end

local ns = NSOF.DaylightEssentials
local ids
for _, g in ipairs(ns.CASTS_LEFT_SPELLS.MAGE) do if g[1] == "frostbolt" then ids = g[2] end end
local ID = ids[#ids]
C_Spell.GetSpellPowerCost = function(s) if s == ID then return { { type = 0, cost = 290 } } end end
C_SpellBook = { IsSpellKnown = function(id) return id == ID end }
ACTIONS = { [3] = ID, [4] = ID, [5] = ID }
C_ActionBar = { GetSpell = function(slot) return ACTIONS[slot] end }

-- Another bar addon's buttons, shaped as EllesmereUIActionBars makes them (EUI_ActionBars_Secure.lua
-- GetOrCreateButton: CheckButton "EABButton<slot>" from ActionBarButtonTemplate; the slot lands in
-- .action through the template's UpdateAction).
local bar = CreateFrame("Frame", "OtherBar", UIParent)
local handed = CreateFrame("CheckButton", "EABButton3", bar)
handed.action = 3 handed:SetSize(36, 36)
local stranger = CreateFrame("CheckButton", "SomeoneElsesButton4", bar)
stranger.action = 4 stranger:SetSize(36, 36)

local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local function NumberOn(f)
	for _, k in ipairs(UIParent.__kids or {}) do
		local p = k.__points and k.__points[1]
		if p and p[1] == "ALL" and p[2] == f then
			for _, r in ipairs(k.__regions or {}) do
				if r.GetText then return r end
			end
		end
	end
end
local function Text(fs) return fs and fs:GetText() or nil end

local api = rawget(_G, "GloweyEssentialsAPI")
check("GloweyEssentialsAPI is there, version 1", type(api) == "table" and api.version == 1)
api = api or { AddActionButtons = function() return false end, ActionButtonsChanged = function() end }

Login()
Advance(3)
check("before anything is handed over: no number on the other addon's button", Text(NumberOn(handed)) == nil, Text(NumberOn(handed)))

local list = { handed }
check("a provider is taken", api.AddActionButtons(function() return list end) == true)
check("not a function: refused", api.AddActionButtons("no") == false)
check("a provider that raises is taken (and must not stop the others)", api.AddActionButtons(function() error("boom") end) == true)
check("a provider that answers nonsense is taken", api.AddActionButtons(function() return 42 end) == true)
Advance(0.5)
-- 2500 / 290 = 8 casts
check("the handed-over button shows the count", Text(NumberOn(handed)) == "8", Text(NumberOn(handed)))
check("a button nobody handed over stays bare", Text(NumberOn(stranger)) == nil, Text(NumberOn(stranger)))

-- A button the other addon makes later (a bar revealed): told, it is followed.
local later = CreateFrame("CheckButton", "EABButton5", bar)
later.action = 5 later:SetSize(36, 36)
list[#list + 1] = later
api.ActionButtonsChanged()
Advance(0.5)
check("a button made later is followed after ActionButtonsChanged", Text(NumberOn(later)) == "8", Text(NumberOn(later)))

-- Mana falls: the handed-over buttons repaint like the game's.
POWER[0].cur = 580
Fire("UNIT_POWER_UPDATE", "player", "MANA")
Advance(0.2)
check("a mana update repaints them (580 / 290 = 2)", Text(NumberOn(handed)) == "2", Text(NumberOn(handed)))

-- Another spell put on the slot: the slot is read again.
ACTIONS[3] = nil
Fire("ACTIONBAR_SLOT_CHANGED", 3)
Advance(0.5)
local t = Text(NumberOn(handed))
check("an emptied slot: no count", t == nil or t == "", t)

local errs = {}
for i = 1, #ERRORS do if not ERRORS[i]:find("SecureHandlerExecute", 1, true) then errs[#errs + 1] = ERRORS[i]:sub(1, 400) end end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #errs, table.concat(errs, "\n--\n"))
