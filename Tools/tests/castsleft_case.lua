-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Casts Left for one class, on real Daylight UI (the options page, its widgets, its settings) and the
-- real CastsLeft.lua + CastsLeftSpells.lua. Run by the test_castsleft_<class>.lua files (each a fresh
-- game, the class set as the files load: their "-- class:" line), not by itself (no test_ prefix).
--
-- The test file sets, before this runs:
--   CL_SPELL  a key of CastsLeftSpells.lua for the class (its highest rank goes on the bars)
--   CL_COST   that spell's mana cost   CL_MAX  maximum mana   CL_MANA  mana now
--
-- The game's secret-safe reads, as stand-ins that work like the client's (Blizzard_APIDocumentation
-- Generated, UnitDocumentation.lua UnitPowerPercent / UnitPowerMax, CurveUtil): UnitPowerPercent(unit,
-- powerType, unmodified, curve) is the asked power type's current / max (the shown one only when
-- powerType is nil), put through the curve; a Step curve answers the value of its last point at or
-- below x. Each call's power type is logged (PCT_TYPES).
--
-- What is checked, all as the player sees it (the text and color on the button, the shown On row):
--   1. Defaults: mage on (its "enabled", as before); every other class off (its "on", nothing saved,
--      no number anywhere).
--   2. The page: one On row shown, the class's own (the other hidden), passing Options.ValidatePage;
--      a real Click on Daylight UI's switch widget turns it on (mages: off, then on again).
--   3. On: the count on a Daylight UI bar button and on a game bar button = floor(mana / cost), in the
--      value ink; at Warn At casts the warning ink; below one cast "0" in the bad red; a mana update
--      repaints; a cost of 0 reads "Free".
--   4. Halo's icon, the game's Cooldown Manager icon and the Main Spell line show the same count; the
--      Main Spell menu lists Off and the class's own spells only.
--   5. Mana is always read as mana (PCT_TYPES all 0), whatever power is shown.
Enum.PowerType = { Mana = 0, Rage = 1, Focus = 2, Energy = 3 }
Enum.LuaCurveType = { Linear = 0, Step = 1 }
local TOKEN = { [0] = "MANA", [1] = "RAGE", [3] = "ENERGY" }
SHOWN = 0
POWER = { [0] = { cur = CL_MANA, max = CL_MAX }, [1] = { cur = 0, max = 100 }, [3] = { cur = 100, max = 100 } }
PCT_TYPES = {}
UnitPowerType = function() return SHOWN, TOKEN[SHOWN] end
UnitPower = function(_, t) return POWER[t == nil and SHOWN or t].cur end
UnitPowerMax = function(_, t) return POWER[t == nil and SHOWN or t].max end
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
UnitPowerPercent = function(_, t, _, curve)
	PCT_TYPES[#PCT_TYPES + 1] = t == nil and "nil" or t
	local p = POWER[t == nil and SHOWN or t]
	local x = p.cur / p.max
	if curve then return curve:Evaluate(x) end
	return x
end

local ns = NSOF.DaylightEssentials
local SPELLS = ns.CASTS_LEFT_SPELLS
local _, CLASS = UnitClass("player")
local ids
for _, g in ipairs(SPELLS[CLASS] or {}) do if g[1] == CL_SPELL then ids = g[2] end end
assert(ids, "no " .. tostring(CL_SPELL) .. " for " .. tostring(CLASS))
local ID = ids[#ids]
local NAME = C_Spell.GetSpellName(ids[1])
-- (Every rank has the spell's one name, as in the game; the stand-in names each id apart.)
do
	local rank, getName = {}, C_Spell.GetSpellName
	for _, id in ipairs(ids) do rank[id] = true end
	C_Spell.GetSpellName = function(id) if rank[id] then return NAME end return getName(id) end
end
-- Costs by id and by name (Halo and the Cooldown Manager ask by name).
COSTS = { [ID] = { { type = 0, cost = CL_COST } }, [NAME] = { { type = 0, cost = CL_COST } } }
C_Spell.GetSpellPowerCost = function(s) return COSTS[s] end
KNOWN = { [ID] = true }
C_SpellBook = { IsSpellKnown = function(id) return KNOWN[id] == true end }
ACTIONS = { [1] = ID, [2] = ID }
C_ActionBar = { GetSpell = function(slot) return ACTIONS[slot] end }
-- A Daylight UI bar button (slot 1) and a game bar button (slot 2).
local holder = CreateFrame("Frame", "ProbeBarHolder", UIParent)
local duiBtn = CreateFrame("Button", "DaylightUIBar1Button1", holder)
duiBtn.action = 1 duiBtn:SetSize(36, 36)
local gameBtn = CreateFrame("Button", "ActionButton1", UIParent)
gameBtn.action = 2 gameBtn:SetSize(36, 36)
-- The game's Cooldown Manager (Blizzard_CooldownViewer): one icon holding the spell.
local viewer = CreateFrame("Frame", "EssentialCooldownViewer", UIParent)
local cdmItem = CreateFrame("Frame", nil, viewer)
cdmItem:SetSize(36, 36)
cdmItem.cooldownInfo = { spellID = ID }
viewer.itemFramePool = { EnumerateActive = function()
	local done = false
	return function() if not done then done = true return cdmItem end end
end }
-- A Halo icon.
local tile = CreateFrame("Frame", nil, UIParent)
tile:SetSize(36, 36)
tile.action = { kind = "spell", id = ID, name = NAME }

Login()
Advance(3)
local D = DaylightUI
local O = D.Options
local W = D.Widgets
local E = "DaylightEssentials"
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. CLASS .. ": " .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end

-- The number over a frame: our layer over a bar button (UIParent's child set to ALL its points), or
-- the layer inside a Halo / Cooldown Manager frame.
local function NumberOn(f, under)
	local root = under or UIParent
	for _, k in ipairs(root.__kids or {}) do
		local p = k.__points and k.__points[1]
		if p and p[1] == "ALL" and p[2] == f then
			for _, r in ipairs(k.__regions or {}) do
				if r.GetText then return r end
			end
		end
	end
end
local function Text(fs) return fs and fs:GetText() or nil end
local function Shown(fs)
	local t = Text(fs)
	return t ~= nil and t ~= "" and (fs.GetAlpha == nil or fs:GetAlpha() > 0)
end
local function Ink(fs, role)
	if not fs then return false end
	local c = ns.Colors()[role]
	local r, g, b = fs:GetTextColor()
	return math.abs(r - c[1]) < 0.01 and math.abs(g - c[2]) < 0.01 and math.abs(b - c[3]) < 0.01
end
local function Paint()
	Fire("UNIT_POWER_UPDATE", "player", "MANA")
	Advance(0.2)
end

-- 1. Defaults.
local mage = CLASS == "MAGE"
local switch = mage and "castsLeft.enabled" or "castsLeft.on"
check("default: the class's switch is " .. (mage and "on" or "off"), D:Get(E, switch) == mage, tostring(D:Get(E, switch)))
if not mage then
	check("default: no number on the Daylight UI bar button", not Shown(NumberOn(duiBtn)), Text(NumberOn(duiBtn)))
	check("default: no number on the game's bar button", not Shown(NumberOn(gameBtn)), Text(NumberOn(gameBtn)))
	check("default: the mage's own switch is untouched (still its old default)", D:Get(E, "castsLeft.enabled") == true)
end

-- 2. The page, as Daylight UI registered it.
local page
for _, p in O.Pages() do
	for _, g in ipairs(p.groups or {}) do
		for _, item in ipairs(g.items or {}) do
			if item.key == "castsLeft.on" or (item.key == "castsLeft.enabled" and not page) then page = p end
		end
	end
end
check("the Casts Left page is registered", page ~= nil)
local own, other
for _, g in ipairs(page and page.groups or {}) do
	for _, item in ipairs(g.items or {}) do
		if item.type == "toggle" and item.label == "On" then
			if item.key == switch then own = { item = item, group = g } else other = { item = item, group = g } end
		end
	end
end
check("one On row for the class's switch, in the Casts Left group", own and own.group.label == "Casts Left")
check("its On row is shown", own and O.IsHidden(page, own.item) == false)
check("the other class kind's On row is hidden", other and O.IsHidden(page, other.item) == true)
local bad = {}
if page then O.ValidatePage(page, bad) end
check("the page passes Options.ValidatePage", page and #bad == 0, table.concat(bad, "; "))
check("the page speaks of mana, not mages", page and tostring(page.desc):find("current mana", 1, true) ~= nil
	and not tostring(page.desc):find("Mage", 1, true), page and page.desc)
-- A real click on Daylight UI's switch widget (no such row: the setting set directly, so the counts
-- below are still checked).
local sw
if own then
	local row = CreateFrame("Frame", nil, UIParent)
	row.label = row:CreateFontString()
	W.toggle(row, page, own.item)
	sw = row.control
else
	sw = { Click = function() D:Set(E, switch, D:Get(E, switch) ~= true) end }
end
if mage then
	sw:Click() Advance(0.5)
	check("mage: a click turns it off", D:Get(E, switch) == false)
	check("mage: off, no number", not Shown(NumberOn(duiBtn)), Text(NumberOn(duiBtn)))
end
sw:Click() Advance(0.5)
check("a click turns it on", D:Get(E, switch) == true)
Paint()

-- 3. The count.
local want = math.min(99, math.floor(CL_MANA / CL_COST))
local fs = NumberOn(duiBtn)
check("Daylight UI bar: floor(mana / cost) = " .. want, Text(fs) == tostring(want), Text(fs))
check("Daylight UI bar: in the value ink", fs and Ink(fs, want > 2 and "VALUE" or (want >= 1 and "WARN" or "BAD")))
local gfs = NumberOn(gameBtn)
check("game bar: the same count", Text(gfs) == tostring(want), Text(gfs))
POWER[0].cur = CL_COST * 2
Paint()
check("two casts' worth: 2", Text(fs) == "2", Text(fs))
check("two casts' worth: the warning ink (Warn At 2)", Ink(fs, "WARN"))
POWER[0].cur = CL_COST - 1
Paint()
check("short of one cast: 0", Text(fs) == "0", Text(fs))
check("short of one cast: the bad red", Ink(fs, "BAD"))
POWER[0].cur = CL_MANA
Paint()
check("back to full count", Text(fs) == tostring(want), Text(fs))
-- Clearcasting: a cost of nothing.
COSTS[ID] = {}
Fire("UNIT_AURA", "player") Advance(0.2)
check("a cost of nothing reads Free", Text(fs) == "Free", Text(fs))
COSTS[ID] = { { type = 0, cost = CL_COST } }
Fire("UNIT_AURA", "player") Advance(0.2)
check("the cost back: the count again", Text(fs) == tostring(want), Text(fs))
-- A rank the game costs in another power only (a druid form's rage or energy): no mana spent, so no
-- number, never "Free" (the old reading took "no mana entry" for free).
local low = ids[1] ~= ID and ids[1] or nil
if low then
	COSTS[low] = { { type = 3, cost = 40 } }
	ACTIONS[5] = low
	local b5 = CreateFrame("Button", "DaylightUIBar1Button4", holder)
	b5.action = 5 b5:SetSize(36, 36)
	Fire("ACTIONBAR_SLOT_CHANGED", 5) Advance(0.2)
	Paint()
	local t5 = Text(NumberOn(b5))
	check("a cost in energy only: no number (not Free)", t5 == nil or t5 == "", t5)
end

-- 4. Halo, the Cooldown Manager, Main Spell.
ns.CastsLeft.Halo({ tile }, 1)
Advance(0.2)
local hfs = NumberOn(tile, tile)
check("Halo icon: the same count", Text(hfs) == tostring(want), Text(hfs))
Fire("PLAYER_ENTERING_WORLD") Advance(0.5)
local over
for _, k in ipairs(cdmItem.__kids or {}) do over = over or k end
local cfs = over and NumberOn(over, over)
check("game Cooldown Manager icon: the same count", Text(cfs) == tostring(want), Text(cfs))
local mainItem
for _, g in ipairs(page.groups) do
	for _, item in ipairs(g.items) do if item.key == "castsLeft.main" then mainItem = item end end
end
local order = mainItem and mainItem.order or {}
local mine = {}
for _, g in ipairs(SPELLS[CLASS]) do mine[g[1]] = true end
local onlyMine = order[1] == "off" and #order == #SPELLS[CLASS] + 1
for i = 2, #order do if not mine[order[i]] then onlyMine = false end end
check("Main Spell lists Off and the class's own " .. #SPELLS[CLASS] .. " spells only", onlyMine, #order)
D:Set(E, "castsLeft.main", CL_SPELL) Advance(0.5)
Paint()
local main = _G.DaylightEssentialsCastsLeft
local mtext
for _, r in ipairs(main and main.__regions or {}) do if r.GetText then mtext = r:GetText() end end
for _, k in ipairs(main and main.__kids or {}) do
	for _, r in ipairs(k.__regions or {}) do if r.GetText and r:GetText() then mtext = r:GetText() end end
end
check("Main Spell line: the name and the count", main and main:IsShown() and mtext == NAME .. " " .. want, mtext)

-- 5. Mana read as mana.
local allMana = #PCT_TYPES > 0
for _, t in ipairs(PCT_TYPES) do if t ~= 0 then allMana = false end end
check("every UnitPowerPercent read asked for mana by type", allMana, #PCT_TYPES)

CL_ADD = check
CL_TEXT, CL_NUMBER, CL_PAINT, CL_WANT = Text, NumberOn, Paint, want
CL_BTN = duiBtn
CL_ID = ID
CL_SHOWN = Shown
-- Every count the player could see: the two bar buttons, Halo's icon, the game Cooldown Manager
-- icon and the Main Spell line (its text, or nil while the line is hidden).
function CL_ALL()
	local function mainText()
		if not (main and main:IsShown()) then return nil end
		local t
		for _, r in ipairs(main.__regions or {}) do if r.GetText and r:GetText() then t = r:GetText() end end
		for _, k in ipairs(main.__kids or {}) do
			for _, r in ipairs(k.__regions or {}) do if r.GetText and r:GetText() then t = r:GetText() end end
		end
		if t == "" then return nil end
		return t
	end
	local function vis(f) if Shown(f) then return Text(f) end return nil end
	return { dui = vis(NumberOn(duiBtn)), game = vis(NumberOn(gameBtn)), halo = vis(NumberOn(tile, tile)),
		cdm = vis(cfs), main = mainText() }
end
function CL_REPORT()
	local errs = {} for i = 1, #ERRORS do if not ERRORS[i]:find("SecureHandlerExecute", 1, true) then errs[#errs + 1] = ERRORS[i]:sub(1, 400) end end
	return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
		#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
end
