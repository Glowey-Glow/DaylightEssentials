-- class: PRIEST
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Casts Left's look rows (Font, Outline, Shadow, Text Left / Right, Text Up / Down, Own Colors) and
-- the Spell Ranks marks, on real Daylight UI and the real CastsLeft.lua. As the player sees it: the
-- font, outline and place of the number on a bar button, its color at each count (through the color
-- curve, as in a fight), and the "R2" mark on a button holding a lower rank.
--   1. Defaults reproduce the look before these rows: own colors off, the player's font, OUTLINE,
--      no shadow, the corner's own 2 px; Spell Ranks off, no mark.
--   2. The rows are on the pages, shown, and the pages pass Options.ValidatePage.
--   3. Own Colors: Plenty / Low / Out / Free colors reach the number (Out at 0 casts, Low at Warn At).
--   4. Outline Thick, Shadow, the nudge.
--   5. Spell Ranks: a lower rank (Smite Rank 2, Rank 4 known) shows R2 bottom left in the warning
--      ink; a macro holding it too; the highest rank and an item show nothing; Casts Left at the
--      bottom left moves the mark to the left middle; a subtext read later (SPELL_TEXT_UPDATE) marks.
Enum.PowerType = { Mana = 0, Rage = 1, Focus = 2, Energy = 3 }
Enum.LuaCurveType = { Linear = 0, Step = 1 }
Enum.SpellBookSpellBank = { Player = 0, Pet = 1 }
local CL_COST, CL_MAX = 380, 3000
POWER = { [0] = { cur = 1900, max = CL_MAX } }
UnitPowerType = function() return 0, "MANA" end
UnitPower = function(_, t) return POWER[t or 0].cur end
UnitPowerMax = function(_, t) return POWER[t or 0].max end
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
	local p = POWER[t or 0]
	local x = p.cur / p.max
	if curve then return curve:Evaluate(x) end
	return x
end
-- (The stand-in keeps no shadow offset: here it does, as __shadow.)
do
	local function Methods(fn, depth)
		for i = 1, 40 do
			local n, v = debug.getupvalue(fn, i)
			if not n then return nil end
			if n == "METHODS" then return v end
			if type(v) == "function" and depth < 10 then
				local mm = Methods(v, depth + 1)
				if mm then return mm end
			end
		end
	end
	local M = Methods(getmetatable(UIParent).__index, 0)
	M.SetShadowOffset = function(s, x, y) s.__shadow = { x, y } end
	M.SetShadowColor = function() end
end

local ns = NSOF.DaylightEssentials
local FLASH = 10917
local FLASH_NAME = "Flash Heal"
-- Smite: ranks 1-4 (client Spell table: 585 Rank 1, 591 Rank 2, 598 Rank 3, 984 Rank 4).
local SMITE = { [585] = 1, [591] = 2, [598] = 3, [984] = 4 }
SUBTEXT = {}
for id, n in pairs(SMITE) do SUBTEXT[id] = "Rank " .. n end
do
	local getName = C_Spell.GetSpellName
	C_Spell.GetSpellName = function(id)
		if SMITE[id] then return "Smite" end
		if id == FLASH then return FLASH_NAME end
		return getName(id)
	end
end
C_Spell.GetSpellSubtext = function(id) return SUBTEXT[id] or "" end
COSTS = { [FLASH] = { { type = 0, cost = CL_COST } }, [FLASH_NAME] = { { type = 0, cost = CL_COST } } }
C_Spell.GetSpellPowerCost = function(s) return COSTS[s] end
-- The spellbook: one line, Smite Rank 4 and Flash Heal.
BOOK = { { name = "Smite", spellID = 984, subName = "Rank 4" }, { name = FLASH_NAME, spellID = FLASH, subName = "Rank 7" } }
C_SpellBook = {
	IsSpellKnown = function(id) return id == FLASH or id == 984 end,
	GetNumSpellBookSkillLines = function() return 1 end,
	GetSpellBookSkillLineInfo = function() return { name = "Holy", itemIndexOffset = 0, numSpellBookItems = #BOOK } end,
	GetSpellBookItemInfo = function(i) return BOOK[i] end,
}
-- Slots: 1 Flash Heal (Casts Left), 2 Smite Rank 2, 3 Smite Rank 4, 4 a macro casting Smite Rank 2,
-- 5 an item, 6 Smite Rank 3 (its subtext not loaded yet).
ACTIONS = { [1] = FLASH, [2] = 591, [3] = 984, [6] = 598 }
INFO = { [1] = { "spell", FLASH }, [2] = { "spell", 591 }, [3] = { "spell", 984 }, [4] = { "macro", 591, "spell" },
	[5] = { "item", 6948 }, [6] = { "spell", 598 } }
GetActionInfo = function(slot) local i = INFO[slot] if i then return i[1], i[2], i[3] end end
HIGHEST = { [984] = true, [FLASH] = true }
C_ActionBar = { GetSpell = function(slot) return ACTIONS[slot] end,
	IsHighestSpellRank = function(id) return HIGHEST[id] == true end }
local holder = CreateFrame("Frame", "ProbeBarHolder", UIParent)
local btn = {}
for i = 1, 6 do
	btn[i] = CreateFrame("Button", "DaylightUIBar1Button" .. i, holder)
	btn[i].action = i
	btn[i]:SetSize(36, 36)
end
SUBTEXT[598] = ""   -- (not loaded yet)

Login()
Advance(3)
local D = DaylightUI
local O = D.Options
local API = D.API
local E = "DaylightEssentials"
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end

-- Our layer over a bar button: the count (its first text) and the rank mark (any text "R<n>").
local function Layer(f)
	for _, k in ipairs(UIParent.__kids or {}) do
		local p = k.__points and k.__points[1]
		if p and p[1] == "ALL" and p[2] == f then return k end
	end
end
local function Count(f)
	local l = Layer(f)
	for _, r in ipairs(l and l.__regions or {}) do
		if r.GetText and not tostring(r:GetText() or ""):match("^R%d") and r ~= (l.__rank) then return r end
	end
end
local function Mark(f)
	local l = Layer(f)
	for _, r in ipairs(l and l.__regions or {}) do
		local t = r.GetText and r:GetText()
		if type(t) == "string" and t:match("^R%d+$") then return r end
	end
end
local function Text(fs) return fs and fs:GetText() or nil end
local function Near(fs, c)
	if not fs then return false end
	local r, g, b = fs:GetTextColor()
	return math.abs(r - c[1]) < 0.01 and math.abs(g - c[2]) < 0.01 and math.abs(b - c[3]) < 0.01
end
local function Paint()
	Fire("UNIT_POWER_UPDATE", "player", "MANA")
	Advance(0.2)
end
local function Point(fs) local p = fs and fs.__points and fs.__points[1] return p and p[1], p and p[4], p and p[5] end
local function Set(k, v) D:Set(E, k, v) Advance(0.5) end

-- 1. Defaults.
for k, want in pairs({ ownColors = false, font = "general", outline = "outline", shadow = false, x = 0, y = 0 }) do
	check("default castsLeft." .. k .. " = " .. tostring(want), D:Get(E, "castsLeft." .. k) == want, tostring(D:Get(E, "castsLeft." .. k)))
end
check("default Spell Ranks off", D:Get(E, "rankMarks.on") == false, tostring(D:Get(E, "rankMarks.on")))
Set("castsLeft.on", true)
Paint()
local fs = Count(btn[1])
check("Casts Left shows 5 on Flash Heal", Text(fs) == "5", Text(fs))
local file, size, flag = fs:GetFont()
check("default font: the player's font, size 11, OUTLINE (as before)", file == API.Font() and size == 11 and flag == "OUTLINE",
	tostring(file) .. " " .. tostring(size) .. " " .. tostring(flag))
local at, px, py = Point(fs)
check("default place: TOPLEFT 2, -2 (as before)", at == "TOPLEFT" and px == 2 and py == -2, tostring(at) .. " " .. tostring(px) .. " " .. tostring(py))
check("default shadow none", not fs.__shadow or (fs.__shadow[1] == 0 and fs.__shadow[2] == 0))
check("default: plenty in the value ink", Near(fs, ns.Colors().VALUE))
check("Spell Ranks off: no mark on Smite Rank 2", Mark(btn[2]) == nil, Text(Mark(btn[2])))

-- 2. The rows.
local function PageOf(key)
	for _, p in O.Pages() do
		for _, g in ipairs(p.groups or {}) do
			for _, item in ipairs(g.items or {}) do if item.key == key then return p, item, g end end
		end
	end
end
for _, k in ipairs({ "font", "outline", "shadow", "x", "y", "ownColors", "colorPlenty", "colorLow", "colorOut", "colorFree" }) do
	local p, item = PageOf("castsLeft." .. k)
	check("row castsLeft." .. k .. " on the Casts Left page, shown", p and tostring(p.id):match("castsLeft$") ~= nil and O.IsHidden(p, item) == false,
		p and (tostring(p.id) .. " " .. tostring(O.IsHidden(p, item))))
end
local cp = PageOf("castsLeft.on")
local bad = {}
if cp then O.ValidatePage(cp, bad) end
check("Casts Left page passes ValidatePage", cp and #bad == 0, table.concat(bad, "; "))
local _, own = PageOf("castsLeft.colorOut")
check("Out color row grayed while Own Colors is off", own and type(own.disabled) == "function"
	and own.disabled(function(k) return D:Get(E, k) end) == true)
local rp, ritem = PageOf("rankMarks.on")
check("Spell Ranks page with its On row, shown", rp and rp.label == "Spell Ranks" and O.IsHidden(rp, ritem) == false)
bad = {}
if rp then O.ValidatePage(rp, bad) end
check("Spell Ranks page passes ValidatePage", rp and #bad == 0, table.concat(bad, "; "))

-- 3. Own Colors, through the curves (as in a fight).
local PLENTY, LOW, OUT, FREE = { 0.1, 0.9, 0.2 }, { 0.9, 0.1, 0.9 }, { 0.2, 0.3, 1 }, { 1, 0.5, 0 }
Set("castsLeft.colorPlenty", PLENTY) Set("castsLeft.colorLow", LOW) Set("castsLeft.colorOut", OUT) Set("castsLeft.colorFree", FREE)
Paint()
check("colors set, Own Colors off: still the value ink", Near(Count(btn[1]), ns.Colors().VALUE))
Set("castsLeft.ownColors", true)
Paint()
fs = Count(btn[1])
check("Own Colors: 5 casts in Plenty's color", Near(fs, PLENTY))
POWER[0].cur = CL_COST * 2 Paint()
check("Own Colors: 2 casts (Warn At) in Low's color", Text(fs) == "2" and Near(fs, LOW), Text(fs))
POWER[0].cur = CL_COST - 1 Paint()
check("Own Colors: 0 in Out's color", Text(fs) == "0" and Near(fs, OUT), Text(fs))
POWER[0].cur = 1900
COSTS[FLASH] = {}
Fire("UNIT_AURA", "player") Advance(0.2)
check("Own Colors: Free in Free's color", Text(fs) == "Free" and Near(fs, FREE), Text(fs))
COSTS[FLASH] = { { type = 0, cost = CL_COST } }
Fire("UNIT_AURA", "player") Advance(0.2)
Set("castsLeft.ownColors", false)
Paint()
check("Own Colors off again: the value ink", Near(fs, ns.Colors().VALUE))

-- 4. Outline, shadow, nudge.
Set("castsLeft.outline", "thick")
flag = select(3, fs:GetFont())
check("Thick Outline: THICKOUTLINE", flag == "THICKOUTLINE", flag)
Set("castsLeft.outline", "none")
flag = select(3, fs:GetFont())
check("Outline None: no flag", flag == "", flag)
Set("castsLeft.shadow", true)
check("Shadow: offset 1, -1", fs.__shadow and fs.__shadow[1] == 1 and fs.__shadow[2] == -1)
Set("castsLeft.x", 3) Set("castsLeft.y", -4)
at, px, py = Point(fs)
check("nudge 3, -4: TOPLEFT 5, -6", at == "TOPLEFT" and px == 5 and py == -6, tostring(px) .. " " .. tostring(py))

-- 5. Spell Ranks.
Set("castsLeft.x", 0) Set("castsLeft.y", 0)
Set("rankMarks.on", true)
Advance(0.5)
local m = Mark(btn[2])
check("Smite Rank 2 (Rank 4 known): R2", Text(m) == "R2", Text(m))
check("R2 in the warning ink", Near(m, ns.Colors().WARN))
at = Point(m)
check("R2 bottom left", at == "BOTTOMLEFT", at)
local mflag
if m then mflag = select(3, m:GetFont()) end
check("R2 in Casts Left's outline and shadow", mflag == "" and m.__shadow and m.__shadow[1] == 1, mflag)
check("Smite Rank 4 (highest): no mark", Mark(btn[3]) == nil, Text(Mark(btn[3])))
check("a macro casting Smite Rank 2: R2", Text(Mark(btn[4])) == "R2", Text(Mark(btn[4])))
check("an item: no mark", Mark(btn[5]) == nil)
check("Flash Heal (highest): no mark", Mark(btn[1]) == nil)
check("Smite Rank 3, subtext not loaded: no mark yet", Mark(btn[6]) == nil)
SUBTEXT[598] = "Rank 3"
Fire("SPELL_TEXT_UPDATE", 598) Advance(0.5)
check("SPELL_TEXT_UPDATE: R3", Text(Mark(btn[6])) == "R3", Text(Mark(btn[6])))
Set("castsLeft.corner", "BOTTOMLEFT")
at = Point(Mark(btn[2]))
check("Casts Left bottom left: the mark moves to the left middle", at == "LEFT", at)
Set("castsLeft.corner", "TOPLEFT")
check("Casts Left top left: the mark back bottom left", Point(Mark(btn[2])) == "BOTTOMLEFT")
-- Learned Rank 2 replaced on the bar by Rank 4: the mark goes.
INFO[2] = { "spell", 984 } ACTIONS[2] = 984
Fire("ACTIONBAR_SLOT_CHANGED", 2) Advance(0.5)
check("slot now Rank 4: no mark", Mark(btn[2]) == nil, Text(Mark(btn[2])))
Set("rankMarks.on", false)
check("Spell Ranks off: marks gone", Mark(btn[4]) == nil and Mark(btn[6]) == nil)

local errs = {} for i = 1, #ERRORS do if not ERRORS[i]:find("SecureHandlerExecute", 1, true) then errs[#errs + 1] = ERRORS[i]:sub(1, 400) end end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
