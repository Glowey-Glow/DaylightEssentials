-- mods: ActionBars
-- class: MAGE
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Casts Left's number dims with the icon on Daylight UI's REAL action buttons (owner, 2026-12-15: keep
-- the icon SetAlpha hook, CastsLeft.lua BarLayer, and test that a Daylight UI update can't silently
-- break it). Daylight UI's own buttons (DaylightUI_ActionBars Buttons.Make) come from the game's
-- ActionBarButtonTemplate, whose icon is btn.icon (Forever actionbuttontemplate.xml:23, parentKey
-- "icon"); the stand-in builds that texture as the template does. The fade is Daylight UI's own: its
-- range event and Skin.setTint (Skin.lua icon:SetAlpha), out of range = Skin.OUT_OF_RANGE.
--[==[before
local make = CreateFrame
CreateFrame = function(kind, name, parent, template, ...)
	local f = make(kind, name, parent, template, ...)
	if type(template) == "string" and template:find("ActionBarButtonTemplate", 1, true) then
		f.icon = f:CreateTexture(name and (name .. "Icon") or nil, "BACKGROUND")
	end
	return f
end
]==]
Enum.PowerType = { Mana = 0, Rage = 1, Focus = 2, Energy = 3 }
Enum.LuaCurveType = { Linear = 0, Step = 1 }
local function Curve(color)
	local c = { points = {} }
	function c.SetType(self, t) self.kind = t end
	function c.AddPoint(self, x, y)
		self.points[#self.points + 1] = { x, y }
		table.sort(self.points, function(a, b) return a[1] < b[1] end)
	end
	function c.Evaluate(self, x)
		local v = color and nil or 0
		for _, p in ipairs(self.points) do if p[1] <= x + 1e-12 then v = p[2] end end
		return v
	end
	return c
end
C_CurveUtil = { CreateCurve = function() return Curve(false) end, CreateColorCurve = function() return Curve(true) end }
UnitPowerType = function() return 0, "MANA" end
UnitPower = function() return 2500 end
UnitPowerMax = function() return 4000 end
UnitPowerPercent = function(_, _, _, curve) local x = 2500 / 4000 if curve then return curve:Evaluate(x) end return x end
local ns = NSOF.DaylightEssentials
local ids
for _, g in ipairs(ns.CASTS_LEFT_SPELLS.MAGE) do if g[1] == "frostbolt" then ids = g[2] end end
local ID = ids[#ids]
C_Spell.GetSpellPowerCost = function() return { { type = 0, cost = 290 } } end
C_SpellBook = { IsSpellKnown = function(id) return id == ID end }
ACTIONS = { [1] = ID }
C_ActionBar = C_ActionBar or {}
C_ActionBar.GetSpell = function(slot) return ACTIONS[slot] end
HasAction = function(slot) return ACTIONS[slot] ~= nil end
GetActionInfo = function(slot) if ACTIONS[slot] then return "spell", ACTIONS[slot] end end
INRANGE = true
IsActionInRange = function() return INRANGE end
C_ActionBar.IsActionInRange = IsActionInRange
Login() Advance(3)
-- (The game's ActionBarActionButtonMixin:UpdateAction keeps btn.action = its slot; the stand-in has no mixin.)
for f in DaylightUI.API.Frames("actionbutton") do local i = DaylightUI.API.ButtonInfo(f) if i and i.slot then rawset(f, "action", i.slot) end end
DaylightUI:Set("DaylightEssentials", "castsLeft.enabled", true)
Fire("ACTIONBAR_SLOT_CHANGED", 1) Fire("UNIT_POWER_UPDATE", "player", "MANA") Advance(1)
local AB = NSOF.DaylightUI_ActionBars
local API = DaylightUI.API
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local btn
for f in API.Frames("actionbutton") do
	local info = API.ButtonInfo(f)
	if info and info.slot == 1 and not btn then btn = f end
end
check("Daylight UI's real button for slot 1", btn ~= nil and btn:GetName() == "DaylightUIBar1Button1", btn and btn:GetName())
local icon = btn and AB.Skin.IconOf(btn)
check("its icon is the template's btn.icon (what Casts Left follows)", type(icon) == "table" and icon == rawget(btn, "icon"))
local layer
for _, k in ipairs(UIParent.__kids or {}) do
	local p = k.__points and k.__points[1]
	if p and p[1] == "ALL" and p[2] == btn then layer = k end
end
check("Casts Left's number is over the button", layer ~= nil)
local function A(x) return type(x) == "table" and x:GetAlpha() or -1 end
check("in range: icon and number at full", A(icon) == 1 and A(layer) == 1, A(icon) .. " " .. A(layer))
INRANGE = false
Fire("ACTION_RANGE_CHECK_UPDATE", 1, false, true) Advance(1)
local faded = A(icon)
check("Daylight UI fades the icon out of range", faded < 1 and math.abs(faded - (AB.Skin.OUT_OF_RANGE or faded)) < 1e-6, faded)
check("the number fades with it", math.abs(A(layer) - faded) < 1e-6, A(layer) .. " vs " .. faded)
INRANGE = true
Fire("ACTION_RANGE_CHECK_UPDATE", 1, true, true) Advance(1)
check("back in range: both at full again", A(icon) == 1 and math.abs(A(layer) - 1) < 1e-6, A(icon) .. " " .. A(layer))
out[#out + 1] = (#fails == 0 and "PASS: " or "FAIL: ") .. checks .. " checks, " .. #fails .. " failed"
out[#out + 1] = "other errors: 0"
return table.concat(out, "\n")
