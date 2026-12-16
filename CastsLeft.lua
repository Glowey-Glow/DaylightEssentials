-- Casts Left: for every class with mana (mage, priest, paladin, shaman, druid, warlock, hunter:
-- ChrClassesXPowerTypes PowerType 0 on build 1.60.1.71346; warriors and rogues have none), how many
-- more times your mana lets you cast each of your attack, heal, control and defense spells, as a
-- small number on its button: on Daylight UI's action bars, the game's own bars, Halo's icons and
-- the Cooldown Manager's icons (Daylight UI's, else the game's own), and another bar addon's buttons
-- handed over through GloweyEssentialsAPI (end of this file). Long buffs, armors, auras,
-- aspects, forms, conjures, teleports, portals, summons and utility totems have none.
-- Mages keep the switch they always had ("enabled", on to start). Every other class has its own,
-- "on", off to start (Essentials' new parts start off): the page shows the one for your class.
--   * Colors: the value ink, the warning ink once you're down to Warn At casts, the bad red at 0.
--   * Only Show When Low: the number stays hidden until you're down to Show at casts.
--   * Only in a Fight: no numbers out of one.
--   * Corner: where on the button the number sits.
--   * Free: a cast that costs nothing just now (Clearcasting) reads "Free".
--   * Main Spell: one spell's count as a larger line of its own ("Frostbolt 14"), moved with
--     /dui unlock, for watching one spell without looking at the bars.
--
-- In a fight the game keeps your mana secret from addons: it can't be compared, divided or turned
-- into text by an addon's own code (Daylight UI's player power bar says the same,
-- DaylightUI_UnitFrames\PowerBar.lua:221). What stays readable: a spell's cost
-- (C_Spell.GetSpellPowerCost, no secrecy flag: Blizzard_APIDocumentationGenerated
-- \SpellDocumentation.lua), your maximum mana (secret only for units that aren't player-controlled:
-- SecretPredicatesDocumentation.lua, SecretWhenUnitPowerMaxRestricted), and which spell a button
-- holds (C_ActionBar.GetSpell). So for each cost two step curves are made, from your mana as a
-- fraction of its maximum: one to the number of casts (the step to k casts sits at
-- (k x cost) / max), one to the color, whose alpha also hides the number above Show at. The game
-- reads the (maybe secret) mana through them (UnitPowerPercent with a curve, as Healer Mana and
-- Daylight UI's own bars do) and the answers go straight into the text's own formatting and color.
-- Nothing secret is ever looked at here, so it works the same in a fight and out of one. Counts
-- stop at 99.
--
-- The spells: CastsLeftSpells.lua, made by Tools/castsleft_spells.py from this client's own tables
-- (SkillLineAbility / SpellName / SpellPower / SpellMisc / SpellDuration / SpellEffect), every rank;
-- the script's header holds the rule (in: what costs mana and can be cast in a fight; out: long
-- buffs, toggles, conjures, teleports, summons, utility totems, resurrections, imbues, utility;
-- friendly dispels for the healer classes only).
--
-- Druid forms (owner's call, 1.19.0): in a form whose shown power isn't mana (cat: energy; bear and
-- dire bear: rage) every count goes, on the bars, Halo, the Cooldown Manager and the Main Spell line,
-- and comes back in caster form or a form that shows mana (moonkin, tree, travel, aquatic). Told on
-- UPDATE_SHAPESHIFT_FORM and UNIT_DISPLAYPOWER, no polling (ReadManaShown below). Mana itself is
-- always asked for by its own type (UnitPowerPercent with Enum.PowerType.Mana), never the shown
-- power; a power update for energy or rage is skipped. A spell whose cost has no mana entry (a
-- form's own rank, e.g. Sunfire's cat and bear ranks) has no number: it spends no mana. ("Free"
-- stays for a cost of 0.)
--
-- Look (all set to reproduce the look before they existed): Font (API.FontRow; "general" is the
-- player's font, API.FontFile), Outline (the OUTLINE it always had), Shadow (off), a nudge on X and
-- Y, and Own Colors (off: the look's inks as before) for Plenty / Low / Out / Free. The colors feed
-- the color curves (CurvesFor), which are made again on any setting change, so they hold in a fight
-- with secret mana too.
--
-- Spell Ranks (its own page, off to start, for every class): a button holding a lower rank than the
-- best the player knows shows "R3" in the warning ink. Rank n is the last number of the spell's
-- subtext (C_Spell.GetSpellSubtext; the client's Spell.NameSubtext reads "Rank 3"), so it reads in
-- every language; the spell from GetActionInfo ("spell", or a macro's "spell" subtype, as Blizzard's
-- ActionButton.lua:1038-1052 reads it). Not shown when C_ActionBar.IsHighestSpellRank says it is the
-- highest (ActionBarFrameDocumentation.lua:815; Forever's camelot ActionButtonUtilOverrides.lua:5
-- calls it on spellbook spells), nor unless the spellbook holds a higher rank of the same name
-- (C_SpellBook.GetSpellBookItemInfo subName): whichever "highest" the game means, only a rank below
-- one the player knows is marked. It sits where nothing else is: bottom left, or the middle of the
-- left edge while Casts Left sits bottom left or Daylight UI shows spell costs (ActionBars
-- look.costs). Same text layer, font, outline and shadow as Casts Left. Read again on the bar
-- events, SPELLS_CHANGED, LEARNED_SPELL_IN_SKILL_LINE, UPDATE_MACROS and SPELL_TEXT_UPDATE.
--
-- What it costs: nothing for a class without mana (no page either: Options.lua), or with it off. With it on: on a mana change,
-- two curve reads by the game per spell on your bars and a text set per button; the curves are made
-- again only when a cost, your maximum mana or a setting changes (a buff, a level, gear, a new
-- spell). What sits on the bars is looked at again when a bar changes. No timers.

-- luacheck: read globals C_ActionBar C_SpellBook UnitPowerType GetShapeshiftFormID GetActionInfo
local _, ns = ...
if ns.off then return end

local L = ns.L

local API = ns.API
local KEY = "castsLeft"
local G = ns.Reader(KEY)
local Safe = ns.Safe
local FrameNum = ns.FrameNum   -- (a frame's width, level or scale, plain, else the fallback)

local P = ns.Part({ key = KEY, label = L["Casts Left"] })

-- Spell Ranks: its own part and page (every class), drawn on Casts Left's text layer.
local RKEY = "rankMarks"
local RG = ns.Reader(RKEY)
local Ranks = ns.Part({ key = RKEY, label = L["Spell Ranks"] })
Ranks.defaults = { on = false }
Ranks.page = { id = RKEY, label = L["Spell Ranks"],
	desc = L["A lower rank than the best known shows R and its number."],
	groups = {
		{ label = L["Spell Ranks"], items = {
			{ type = "toggle", key = RKEY .. ".on", label = L["On"],
			  desc = L["Marks old ranks on the action bars, like R3."] },
		} },
	} }
local function RankOn() return RG("on") == true end

-- The spells, by class and name (every rank: the name is what the Main Spell picker lists), from
-- CastsLeftSpells.lua. The first id names it in the game's language. Every class's are known (a
-- saved Main Spell from a profile another class shares still has its name); the picker lists the
-- player's own class only (MAIN_ORDER).
local SPELLS = ns.CASTS_LEFT_SPELLS or {}
local TRACKED, GROUP_OF, CLASS_OF = {}, {}, {}
for cls, groups in pairs(SPELLS) do
	for _, g in ipairs(groups) do
		GROUP_OF[g[1]] = g[2]
		CLASS_OF[g[1]] = cls
		for _, id in ipairs(g[2]) do TRACKED[id] = true end
	end
end

-- The player's class token, once the game says it (Login; asked again until then).
local class
local function ClassNow()
	if class then return class end
	local ok, _, token = pcall(UnitClass, "player")
	if ok and Safe(token) and type(token) == "string" then return token end
	return nil
end
-- A class that spends mana (CastsLeftSpells.lua has its list).
local function ManaClass(token) return token ~= nil and SPELLS[token] ~= nil end

local function SpellName(id)
	if C_Spell and C_Spell.GetSpellName then
		local ok, name = pcall(C_Spell.GetSpellName, id)
		if ok and Safe(name) and type(name) == "string" and name ~= "" then return name end
	end
	return nil
end

-- The Main Spell picker's choices: each spell by its name in the game's language. MAIN_ORDER (the
-- list the menu shows, Off first, then the player's class's spells by name) is filled again at
-- login: the same table, read by Daylight UI's and Host's dropdowns each time they draw.
local MAIN_VALUES = { off = L["Off"] }
for key, ids in pairs(GROUP_OF) do MAIN_VALUES[key] = SpellName(ids[1]) or key end
local MAIN_ORDER = {}
local function FillOrder()
	wipe(MAIN_ORDER)
	local token = ClassNow()
	local keys = {}
	for key, cls in pairs(CLASS_OF) do
		-- (Class not known yet: every list. A class without mana: none, only Off; it has no page.)
		if cls == token or (token == nil) then keys[#keys + 1] = key end
	end
	table.sort(keys, function(a, b) return tostring(MAIN_VALUES[a]) < tostring(MAIN_VALUES[b]) end)
	MAIN_ORDER[1] = "off"
	for _, key in ipairs(keys) do MAIN_ORDER[#MAIN_ORDER + 1] = key end
end
FillOrder()

local CORNERS = { TOPLEFT = L["Top Left"], TOPRIGHT = L["Top Right"], BOTTOMLEFT = L["Bottom Left"], CENTER = L["Middle"] }

P.defaults = {
	-- Mages: the switch they always had, on to start. Every other class with mana: "on", off to
	-- start (new to them in 1.19.0). Two keys, so a choice saved by either is never changed, and a
	-- profile a mage and a priest share keeps each one's own.
	enabled = true,
	on = false,
	bars = true,
	halo = true,
	cdm = true,
	size = 11,
	corner = "TOPLEFT",
	warnAt = 2,
	lowOnly = false,
	lowAt = 5,
	combatOnly = false,
	main = "off",
	mainScale = 1,
	font = "general",
	outline = "outline",
	shadow = false,
	x = 0,
	y = 0,
	ownColors = false,
	colorPlenty = { 1, 1, 1 },
	colorLow = { 1, 0.82, 0.25 },
	colorOut = { 1, 0.3, 0.3 },
	colorFree = { 0.45, 0.75, 1 },
}

local OUTLINES = { none = L["None"], outline = L["Outline"], thick = L["Thick Outline"] }
local OUTLINE_FLAG = { none = "", outline = "OUTLINE", thick = "THICKOUTLINE" }

-- The font picker (Daylight UI's, each font in itself; Host's list without it).
local fontRow
if API.FontRow then
	local ok, row = pcall(API.FontRow, KEY .. ".font", L["Font"], L["The font of the numbers."])
	if ok and type(row) == "table" then fontRow = row end
end
local function ColorsOff(get) return get(KEY .. ".ownColors") ~= true end

P.page = { id = KEY, label = L["Casts Left"],
	desc = L["Casts left on current mana, on each spell's button."],
	-- (A class without mana has no page: Daylight UI unlists it; without Daylight UI, Options.lua
	-- leaves it out of Host's list.)
	hidden = function() return ns.HasMana and ns.HasMana() == false end,
	groups = {
		{ label = L["Casts Left"], items = {
			-- (One On row shows: the mage's switch for a mage, the other one for every other class.)
			{ type = "toggle", key = KEY .. ".enabled", label = L["On"],
			  desc = L["Attacks, heals, control and defense. Red 0: not enough mana."],
			  hidden = function() return ClassNow() ~= "MAGE" end },
			{ type = "toggle", key = KEY .. ".on", label = L["On"],
			  desc = L["Attacks, heals, control and defense. Red 0: not enough mana."],
			  hidden = function() return ClassNow() == "MAGE" end },
			{ type = "toggle", key = KEY .. ".bars", label = L["On Action Bars"] },
			{ type = "toggle", key = KEY .. ".halo", label = L["On Halo"] },
			{ type = "toggle", key = KEY .. ".cdm", label = L["On the Cooldown Manager"],
			  desc = L["Daylight UI's icons, or the game's without it."] },
			{ type = "toggle", key = KEY .. ".combatOnly", label = L["Only in a Fight"] },
		} },
		{ label = L["Look"], items = {
			{ type = "dropdown", key = KEY .. ".corner", label = L["Corner"], values = CORNERS },
			{ type = "slider", key = KEY .. ".size", label = L["Text Size"], min = 8, max = 18, step = 1 },
			{ type = "dropdown", key = KEY .. ".outline", label = L["Outline"], values = OUTLINES,
			  order = { "none", "outline", "thick" } },
			{ type = "toggle", key = KEY .. ".shadow", label = L["Shadow"] },
			{ type = "slider", key = KEY .. ".x", label = L["Text Left / Right"], min = -10, max = 10, step = 1, unit = "px" },
			{ type = "slider", key = KEY .. ".y", label = L["Text Up / Down"], min = -10, max = 10, step = 1, unit = "px" },
			{ type = "slider", key = KEY .. ".warnAt", label = L["Warn At (Casts)"], min = 0, max = 5, step = 1,
			  desc = L["Warning color at this many casts, red at 0. 0: red only."] },
			{ type = "toggle", key = KEY .. ".lowOnly", label = L["Only Show When Low"],
			  desc = L["Hidden until a spell is down to %s."]:format(ns.Pop(L["Show At (Casts)"])) },
			{ type = "slider", key = KEY .. ".lowAt", label = L["Show At (Casts)"], min = 1, max = 20, step = 1 },
		} },
		{ label = L["Colors"], items = {
			{ type = "toggle", key = KEY .. ".ownColors", label = L["Own Colors"],
			  desc = L["Off: the look's colors."] },
			{ type = "color", key = KEY .. ".colorPlenty", label = L["Plenty"], disabled = ColorsOff },
			{ type = "color", key = KEY .. ".colorLow", label = L["Low"], disabled = ColorsOff,
			  desc = L["At %s or fewer."]:format(ns.Pop(L["Warn At (Casts)"])) },
			{ type = "color", key = KEY .. ".colorOut", label = L["Out"], disabled = ColorsOff,
			  desc = L["Not enough mana."] },
			{ type = "color", key = KEY .. ".colorFree", label = L["Free"], disabled = ColorsOff },
		} },
		{ label = L["Main Spell"], items = {
			{ type = "dropdown", key = KEY .. ".main", label = L["Main Spell"], values = MAIN_VALUES, order = MAIN_ORDER,
			  desc = L["One spell's casts left, in a larger line of its own."] },
			{ type = "slider", key = KEY .. ".mainScale", label = L["Size"], min = 0.7, max = 2, step = 0.05, unit = "%" },
		} },
	} }

-- (The font row after Text Size, where the picker exists.)
if fontRow then
	for _, g in ipairs(P.page.groups) do
		for i, item in ipairs(g.items) do
			if item.key == KEY .. ".size" then
				table.insert(g.items, i + 1, fontRow)
				break
			end
		end
	end
end

local MANA = Enum and Enum.PowerType and Enum.PowerType.Mana or 0
local CAP = 99

-- The bars: Daylight UI's own (DaylightUI_ActionBars\Buttons.lua: "DaylightUIBar<n>Button<i>"),
-- then the game's (each Daylight UI bar keeps one of these hidden as its twin, Bars.lua).
local BAR_NAMES = {}
for n = 1, 8 do BAR_NAMES[#BAR_NAMES + 1] = "DaylightUIBar" .. n .. "Button" end
for _, name in ipairs({ "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton",
	"MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button" }) do
	BAR_NAMES[#BAR_NAMES + 1] = name
end

local driver                                          -- the event frame
local spots = setmetatable({}, { __mode = "k" })      -- owner -> { fs, spell = id or name, kind, scale }
local costs = {}                                      -- spell -> its mana cost now (0: free), when known
local curves = {}                                     -- cost -> { count = curve, color = curve }
local curvesMax                                       -- the maximum mana the curves were made for
local mainFrame, mainText                             -- the Main Spell line
local MAIN_W, MAIN_H = 200, 30
local MAIN_DEFAULT = { "CENTER", UIParent, "CENTER", 0, -150 }

-- On: a class with mana, by its own switch (a mage's "enabled", any other class's "on").
local function On()
	if not ManaClass(class) then return false end
	if class == "MAGE" then return G("enabled") and true or false end
	return G("on") == true
end
-- Mana is the shown power (not a druid's cat, bear or dire bear form, where it shows energy or rage
-- and every count is taken off, till a form that shows mana again: caster, moonkin, tree, travel,
-- aquatic). Read from UnitPowerType("player"), which the API documentation gives no secrecy flag
-- (UnitDocumentation.lua: only its arguments are AllowedWhenUntainted; UnitPower carries
-- SecretWhenUnitPowerRestricted), as Daylight UI's druid bars read it (DruidBars.lua :179-180),
-- on UNIT_DISPLAYPOWER and UPDATE_SHAPESHIFT_FORM (DruidBars.lua :506). Should it ever come back
-- secret: the form instead, GetShapeshiftFormID() (Forever's own Blizzard code calls it), against
-- the forms the client lists for cat and bear (SpellShapeshiftForm 1 Cat, 5 Bear, 8 Dire Bear;
-- DaylightUI DruidBars.lua :38 KIND_OF: only bear and cat give rage or energy). Kept, read again
-- only on those two events (and at login / a setting change).
local NO_MANA_FORM = { [1] = true, [5] = true, [8] = true }
local manaShown = true
local function ReadManaShown()
	local ok, t = pcall(UnitPowerType, "player")
	if ok and Safe(t) and type(t) == "number" then return t == MANA end
	if type(GetShapeshiftFormID) == "function" then
		local okF, f = pcall(GetShapeshiftFormID)
		if okF and Safe(f) then return not (type(f) == "number" and NO_MANA_FORM[f]) end
	end
	return manaShown
end
local function Showing() return On() and manaShown and not (G("combatOnly") and not InCombatLockdown()) end

-- ---------------------------------------------------------------------------------------------
-- Costs and curves
-- ---------------------------------------------------------------------------------------------

-- The spell's mana cost now, or nil when the game won't say (as Daylight UI's UnitFrames reads it:
-- the mana entry, unless it asks for an aura you don't have). 0 when it costs nothing just now (no
-- cost at all: Clearcasting). nil, too, when it costs only another power (a druid form's rage or
-- energy rank): it spends no mana, so it has no count, never "Free".
local function CostOf(spell)
	local api = C_Spell and C_Spell.GetSpellPowerCost
	if type(api) ~= "function" then return nil end
	local ok, list = pcall(api, spell)
	if not ok then return nil end
	if type(list) ~= "table" then return 0 end
	local other = false
	for _, c in ipairs(list) do
		if type(c) == "table" and Safe(c.type) and c.type ~= MANA and Safe(c.cost) and type(c.cost) == "number" and c.cost > 0 then
			other = true
		end
	end
	for _, c in ipairs(list) do
		if type(c) == "table" and Safe(c.type) and c.type == MANA then
			local aura, has = c.requiredAuraID, c.hasRequiredAura
			local needsAura = Safe(aura) and type(aura) == "number" and aura ~= 0
			if not (needsAura and Safe(has) and has ~= true) then
				local cost = c.cost
				if Safe(cost) and type(cost) == "number" then return cost end
				return nil
			end
		end
	end
	if other then return nil end
	return 0
end

local function MaxMana()
	local max = UnitPowerMax("player", MANA)
	if Safe(max) and type(max) == "number" and max > 0 then return max end
	return nil
end

-- Own Colors: each ink's own pick.
local OWN = { VALUE = "colorPlenty", WARN = "colorLow", BAD = "colorOut" }
local function Own(key)
	if G("ownColors") ~= true then return nil end
	local c = G(key)
	if type(c) == "table" and type(c[1]) == "number" and type(c[2]) == "number" and type(c[3]) == "number" then return c end
	return nil
end
local function Ink(role)
	local c = (OWN[role] and Own(OWN[role])) or ns.Colors()[role]
	if type(c) == "table" then return c[1], c[2], c[3] end
	return 1, 1, 1
end

-- Where on the mana scale (0 to 1) you have exactly k casts' worth: half a point early, as mana is
-- whole numbers, so exactly k casts' worth always reads k.
local function At(k, cost, max) return math.max(0, math.min(1, (k * cost - 0.5) / max)) end

-- The two curves for a cost at the maximum mana now. Count: a step up at each cast's worth.
-- Color: the bad red below one cast, the warning ink up to Warn At casts, the value ink above;
-- its alpha is 0 above Show At casts when Only Show When Low is on.
local function CurvesFor(cost)
	local max = MaxMana()
	if not max then return nil end
	if curvesMax ~= max then
		wipe(curves)
		curvesMax = max
	end
	local c = curves[cost]
	if c ~= nil then return c or nil end
	curves[cost] = false
	local U = C_CurveUtil
	if not (U and U.CreateCurve and U.CreateColorCurve and CreateColor and Enum and Enum.LuaCurveType) then return nil end
	local okC, count = pcall(U.CreateCurve)
	local okK, color = pcall(U.CreateColorCurve)
	if not (okC and count and okK and color) then return nil end
	pcall(count.SetType, count, Enum.LuaCurveType.Step)
	pcall(color.SetType, color, Enum.LuaCurveType.Step)
	count:AddPoint(0, 0)
	for k = 1, CAP do
		local x = (k * cost - 0.5) / max
		if x > 1 then break end
		count:AddPoint(x, k)
	end
	-- The color's steps, each with the alpha it has there: (casts from, ink).
	local warnAt = G("warnAt") or 2
	local hideAbove = G("lowOnly") and (G("lowAt") or 5) or nil
	local steps = { { 0, "BAD" } }
	if warnAt >= 1 then steps[#steps + 1] = { 1, "WARN" } end
	steps[#steps + 1] = { warnAt + 1, "VALUE" }
	local marks = {}
	for _, s in ipairs(steps) do marks[#marks + 1] = { s[1], s[2] } end
	if hideAbove then marks[#marks + 1] = { hideAbove + 1, false } end
	table.sort(marks, function(a, b) return a[1] < b[1] end)
	local ink = "BAD"
	for _, m in ipairs(marks) do
		if m[2] then ink = m[2] end
		-- (A step past full mana is never reached: left out.)
		if m[1] * cost - 0.5 <= max then
			local hidden = hideAbove and m[1] > hideAbove
			local r, g, b = Ink(ink)
			color:AddPoint(At(m[1], cost, max), CreateColor(r, g, b, hidden and 0 or 1))
		end
	end
	c = { count = count, color = color }
	curves[cost] = c
	return c
end

-- ---------------------------------------------------------------------------------------------
-- The numbers
-- ---------------------------------------------------------------------------------------------

local RankPlace   -- (below)
local function Place(s)
	local corner = G("corner") or "TOPLEFT"
	local x = (corner == "TOPLEFT" or corner == "BOTTOMLEFT") and 2 or (corner == "TOPRIGHT" and -2 or 0)
	local y = (corner == "TOPLEFT" or corner == "TOPRIGHT") and -2 or (corner == "BOTTOMLEFT" and 2 or 0)
	s.fs:ClearAllPoints()
	s.fs:SetPoint(corner, s.owner, corner, x + (G("x") or 0), y + (G("y") or 0))
	if s.rank then RankPlace(s) end
end

-- The font file: the Font row's pick ("general": the player's font, API.FontFile), else the font.
local function FontFile()
	local key = G("font")
	if type(API.FontFile) == "function" and type(key) == "string" then
		local ok, file = pcall(API.FontFile, key)
		if ok and type(file) == "string" and file ~= "" then return file end
	end
	return API.Font()
end

local function Font(fs, scale)
	local size = math.floor((G("size") or 11) * (scale or 1) + 0.5)
	local flag = OUTLINE_FLAG[G("outline") or "outline"] or "OUTLINE"
	if not fs:SetFont(FontFile(), size, flag) and not fs:SetFont(API.Font(), size, flag) then
		fs:SetFontObject("NumberFontNormalSmall")
	end
	if G("shadow") == true then
		fs:SetShadowColor(0, 0, 0, 1)
		fs:SetShadowOffset(1, -1)
	else
		fs:SetShadowOffset(0, 0)
	end
end

-- Fading with the button. Daylight UI fades a bar button three ways, and the number follows each:
--   * Its icon dims by itself (out of range, short of mana, Opacity on Cooldown, a form that's off):
--     Daylight UI sets the icon's alpha, not the button's (DaylightUI_ActionBars\Skin.lua, setTint).
--   * The whole bar fades (its fade choices: mouseover, out of a fight...): the fade engine sets the
--     bar holder's alpha, and draws the holder "as one picture" (DaylightUI\Fade.lua, Fade.Whole:
--     SetIsFrameBuffer with flattened layers). Text added to a button afterwards didn't fade with
--     that picture: it stayed bright where the faded bar had been.
--   * The bar is put away (parked under a hidden frame) or the button hides.
-- So a bar's number isn't drawn inside the bar at all: it sits on a layer of ours over the button,
-- parented to UIParent (outside any bar's picture), at the button's strata, above it, at its scale.
-- Its alpha is worked out here: the icon's alpha times the button's and every frame's it sits in up
-- to UIParent (whose own fade, the AFK screen, reaches the layer by itself). Each of those frames'
-- SetAlpha is hooked (once each), and the button's OnShow and OnHide, so it's worked
-- out again exactly when one changes (during a fade, each step the engine paints), never on a
-- clock. A secret alpha is skipped (the last plain one stays). A frame not hooked yet is hooked
-- only out of a fight: one met in a fight (a bar moved under another frame) waits for its end
-- (CastsLeft.followLater, then a look at the bars), the frames already hooked keep working.
-- (Daylight UI's API.Attach holder would sit inside the bar's one-picture fade, where text added
-- afterwards was seen staying bright: so the layer stays outside, and these hooks stay.)
-- The Cooldown Manager's and Halo's numbers stay on their icons: those fade by their own alpha or
-- hide, which a child follows (CdmRows.lua: item:SetAlpha(0); pieces hide or their layout fades).
local function IconOf(btn)
	local icon = rawget(btn, "icon") or rawget(btn, "Icon")
	if type(icon) == "table" and type(icon.SetAlpha) == "function" then return icon end
	return nil
end

local function Alpha(f)
	local ok, a = pcall(f.GetAlpha, f)
	if ok and Safe(a) and type(a) == "number" then return a end
	return nil
end

local Sync
local CastsLeft = {}
ns.CastsLeft = CastsLeft
local under = setmetatable({}, { __mode = "k" })   -- a frame -> { spot = true } of the numbers over it
local function Follow(f, s)
	local list = under[f]
	if not list then
		if InCombatLockdown() then
			CastsLeft.followLater = true
			return
		end
		list = setmetatable({}, { __mode = "k" })
		under[f] = list
		hooksecurefunc(f, "SetAlpha", function(self)
			local l = under[self]
			if l then for spot in pairs(l) do Sync(spot) end end
		end)
	end
	list[s] = true
end

-- Every frame from the button up to (not with) UIParent, followed.
local function FollowChain(s)
	local f = s.owner
	while type(f) == "table" and f ~= UIParent and f.GetParent do
		Follow(f, s)
		f = f:GetParent()
	end
end

Sync = function(s)
	local layer, btn = s.layer, s.owner
	if s.kind ~= "bar" or not (layer and btn) then return end
	local shown = btn:IsVisible() == true
	layer:SetShown(shown)
	if not shown then return end
	local a = s.iconAlpha or 1
	local f = btn
	while type(f) == "table" and f ~= UIParent and f.GetParent do
		local fa = Alpha(f)
		if fa then a = a * fa end
		f = f:GetParent()
	end
	layer:SetAlpha(a)
	-- (Its strata, level and scale too: a bar's look or a /dui unlock can change them.)
	local okS, strata = pcall(btn.GetFrameStrata, btn)
	if okS and Safe(strata) and type(strata) == "string" then
		local okM, mine = pcall(layer.GetFrameStrata, layer)
		if not (okM and Safe(mine)) or mine ~= strata then layer:SetFrameStrata(strata) end
	end
	layer:SetFrameLevel(math.min(9000, FrameNum(btn, "GetFrameLevel", 1) + 520))
	local bs, us = FrameNum(btn, "GetEffectiveScale"), FrameNum(UIParent, "GetEffectiveScale")
	if bs and us and us > 0 then
		local want = bs / us
		if math.abs(FrameNum(layer, "GetScale", 1) - want) > 0.001 then layer:SetScale(want) end
	end
end

local function BarLayer(s, btn)
	local layer = CreateFrame("Frame", nil, UIParent)
	layer:SetAllPoints(btn)
	s.layer = layer
	local icon = IconOf(btn)
	if icon then
		s.iconAlpha = Alpha(icon) or 1
		hooksecurefunc(icon, "SetAlpha", function(_, v)
			if Safe(v) and type(v) == "number" then
				s.iconAlpha = v
				Sync(s)
			end
		end)
	end
	FollowChain(s)
	-- (Moved under another frame, a bar laid out again or parked: its new frames are followed as it
	-- shows, and on each look at the bars (ScanBars). No hook on the button's own SetParent.)
	btn:HookScript("OnShow", function()
		FollowChain(s)
		Sync(s)
	end)
	btn:HookScript("OnHide", function() Sync(s) end)
	return layer
end

local PaintSpot   -- (below: one spot painted on its own, as its button shows)
local function Spot(owner, host, scale, kind)
	local s = spots[owner]
	if s then return s end
	s = { scale = scale, kind = kind, owner = owner }
	local layer
	if kind == "bar" then
		layer = BarLayer(s, owner)
	else
		layer = CreateFrame("Frame", nil, host)
		layer:SetAllPoints(host)
		layer:SetFrameLevel(FrameNum(host, "GetFrameLevel", 1) + 1)
		s.layer = layer
	end
	local fs = layer:CreateFontString(nil, "OVERLAY")
	fs:SetJustifyH("LEFT")
	s.fs = fs
	Font(fs, scale)
	Place(s)
	spots[owner] = s
	if kind == "bar" then Sync(s) end
	-- (A hidden button is skipped by a paint, so it's painted as it shows: a bar paged in, the
	-- Halo ring opening, a Cooldown Manager icon coming back. Hooked on the frame the text is on,
	-- which shows with its button. OnShow only, never a mouse script.)
	if host.HookScript then pcall(host.HookScript, host, "OnShow", function() PaintSpot(s) end) end
	return s
end

-- One spell's count and color now, worked out once a paint and shared by its buttons. (The
-- answer tables are kept per spell and filled again: a paint makes no tables.)
local answers = {}
local function Read(spell, cache)
	local r = cache[spell]
	if r then return r end
	r = answers[spell]
	if r then wipe(r) else r = {} answers[spell] = r end
	cache[spell] = r
	local cost = costs[spell]
	if cost == nil then
		cost = CostOf(spell)
		costs[spell] = cost or false
	end
	if not cost then return r end
	if cost <= 0 then
		r.free = true
		return r
	end
	local c = CurvesFor(cost)
	if c and UnitPowerPercent then
		local ok, n = pcall(UnitPowerPercent, "player", MANA, false, c.count)
		if ok then r.n = n end
		local okC, col = pcall(UnitPowerPercent, "player", MANA, false, c.color)
		if okC and type(col) == "table" and col.GetRGBA then r.col = col end
		return r
	end
	-- (A client without curves: the plain numbers while they can be read.)
	local cur, max = UnitPower("player", MANA), MaxMana()
	if Safe(cur) and type(cur) == "number" and max then
		r.n = math.min(CAP, math.floor(cur / cost))
		r.plain = true
	end
	return r
end

-- Writes r into a text: the count (or "Free"), in its color, shown or hidden by its alpha.
local function Write(fs, r, prefix)
	if r.free then
		fs:SetText(prefix and (prefix .. " " .. L["Free"]) or L["Free"])
		local own = Own("colorFree")
		if own then fs:SetTextColor(own[1], own[2], own[3]) else fs:SetTextColor(API.Accent()) end
		fs:SetAlpha(1)
		return true
	end
	if type(r.n) == "nil" then return false end
	-- (Formatted by the game itself: a secret count is fine here.)
	local ok
	if prefix then
		ok = pcall(fs.SetFormattedText, fs, "%s %.0f", prefix, r.n)
	else
		ok = pcall(fs.SetFormattedText, fs, "%.0f", r.n)
	end
	if not ok then return false end
	if r.col then
		local okA = pcall(fs.SetTextColor, fs, r.col:GetRGBA())
		if not okA then pcall(fs.SetTextColor, fs, r.col:GetRGB()) end
	elseif r.plain then
		local n = r.n
		local warnAt = G("warnAt") or 2
		fs:SetTextColor(Ink(n < 1 and "BAD" or (n <= warnAt and "WARN" or "VALUE")))
		fs:SetAlpha((G("lowOnly") and n > (G("lowAt") or 5)) and 0 or 1)
		return true
	end
	fs:SetAlpha(1)
	return true
end

local function PaintOne(s, cache, showing)
	local fs = s.fs
	if not (showing and s.spell) then
		-- (Emptied once, not on every paint.)
		if not s.blank then
			fs:SetText("")
			s.blank = true
		end
		return
	end
	-- (A hidden button, such as the game's own twin under a Daylight UI bar or a closed Halo, waits
	-- for its OnShow.)
	if not s.owner:IsVisible() then return end
	s.blank = false
	if not Write(fs, Read(s.spell, cache)) then fs:SetText("") end
end

-- The Main Spell: the rank you know best, asked by name (the game answers for the highest one).
local function Knows(id)
	return ns.SpellKnown(id)
end

-- (Looked up again only when the spells or the setting change: mainSpell = nil.)
local mainSpell
local function MainSpell()
	if mainSpell ~= nil then return mainSpell or nil end
	mainSpell = false
	local key = G("main")
	local ids = key and GROUP_OF[key]
	if not ids then return nil end
	for i = #ids, 1, -1 do
		if Knows(ids[i]) then
			mainSpell = ids[i]
			return mainSpell
		end
	end
	return nil
end

local function PaintMain(cache, showing)
	if not mainFrame then return end
	local preview = ns.Previewing(KEY)
	local spell = MainSpell()
	if not (showing and spell) and not preview then
		mainFrame:Hide()
		return
	end
	-- (Named by its first rank: every rank has the name.)
	local ids = GROUP_OF[G("main")] or GROUP_OF[MAIN_ORDER[2]]
	local name = ids and SpellName(ids[1]) or L["Main Spell"]
	local scale = G("mainScale") or 1
	if mainFrame:GetScale() ~= scale then mainFrame:SetScale(scale) end
	if spell and Write(mainText, Read(spell, cache), name) then
		mainFrame:Show()
	elseif preview then
		mainText:SetFormattedText("%s %d", name, 14)
		mainText:SetTextColor(Ink("VALUE"))
		mainText:SetAlpha(1)
		mainFrame:Show()
	else
		mainFrame:Hide()
	end
end

local paintCache = {}
local hidAll = false   -- the last paint showed nothing (Only in a Fight, out of one)
local function Paint()
	local showing = Showing()
	-- (Nothing shows and nothing did: a mana change has nothing to do.)
	if not showing and hidAll and not ns.Previewing(KEY) then return end
	hidAll = not showing
	wipe(paintCache)
	for _, s in pairs(spots) do PaintOne(s, paintCache, showing) end
	PaintMain(paintCache, showing)
end

local CdmSoon   -- (below: a Cooldown Manager icon shown again may hold another spell now)
function PaintSpot(s)
	if s.kind == "cdm" then CdmSoon() end
	if not s.spell or not Showing() then return end
	wipe(paintCache)
	PaintOne(s, paintCache, true)
end

-- ---------------------------------------------------------------------------------------------
-- Which spell each button holds
-- ---------------------------------------------------------------------------------------------

local function SlotOf(btn)
	local slot = rawget(btn, "action")
	if type(slot) ~= "number" and type(btn.CalculateAction) == "function" then
		local ok, s = pcall(btn.CalculateAction, btn)
		if ok then slot = s end
	end
	if Safe(slot) and type(slot) == "number" and slot > 0 then return slot end
	return nil
end

local function SpellOn(slot)
	local A = C_ActionBar
	if not (A and A.GetSpell) then return nil end
	local ok, id = pcall(A.GetSpell, slot)
	if ok and Safe(id) and type(id) == "number" and TRACKED[id] then return id end
	return nil
end

-- ---------------------------------------------------------------------------------------------
-- Spell Ranks
-- ---------------------------------------------------------------------------------------------

-- The last number in a spell's subtext ("Rank 3", "Rang 3", "Ранг 3"), or nil.
local function RankNum(text)
	if type(text) ~= "string" or not Safe(text) then return nil end
	local last
	for d in text:gmatch("%d+") do last = d end
	return last and tonumber(last) or nil
end

-- The best rank the player knows of each spell, by name (the spellbook), read again after
-- SPELLS_CHANGED / LEARNED_SPELL_IN_SKILL_LINE / SPELL_TEXT_UPDATE.
local bestRank, bookStale = {}, true
local function ReadBook()
	bookStale = false
	wipe(bestRank)
	local B = C_SpellBook
	if not (B and B.GetNumSpellBookSkillLines and B.GetSpellBookSkillLineInfo and B.GetSpellBookItemInfo) then return end
	local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
	local okN, lines = pcall(B.GetNumSpellBookSkillLines)
	if not okN or not Safe(lines) or type(lines) ~= "number" then return end
	for i = 1, lines do
		local okL, line = pcall(B.GetSpellBookSkillLineInfo, i)
		if okL and type(line) == "table" and Safe(line.itemIndexOffset) and Safe(line.numSpellBookItems)
			and type(line.itemIndexOffset) == "number" and type(line.numSpellBookItems) == "number" then
			for j = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
				local okI, item = pcall(B.GetSpellBookItemInfo, j, bank)
				if okI and type(item) == "table" and Safe(item.name) and type(item.name) == "string" then
					local n = RankNum(item.subName)
					if not n and type(item.spellID) == "number" and C_Spell and C_Spell.GetSpellSubtext then
						local okS, sub = pcall(C_Spell.GetSpellSubtext, item.spellID)
						if okS then n = RankNum(sub) end
					end
					if n and n > (bestRank[item.name] or 0) then bestRank[item.name] = n end
				end
			end
		end
	end
end

-- A button's spell rank when it is below the best known (a number), else nil.
local function RankOf(slot)
	if type(GetActionInfo) ~= "function" then return nil end
	local ok, kind, id, sub = pcall(GetActionInfo, slot)
	if not ok or not Safe(kind) or not Safe(id) or not Safe(sub) then return nil end
	local spell = (kind == "spell" and id) or (kind == "macro" and sub == "spell" and id) or nil
	if type(spell) ~= "number" then return nil end
	local A = C_ActionBar
	if A and A.IsHighestSpellRank then
		local okH, high = pcall(A.IsHighestSpellRank, spell)
		if okH and Safe(high) and high == true then return nil end
	end
	if not (C_Spell and C_Spell.GetSpellSubtext) then return nil end
	local okS, subtext = pcall(C_Spell.GetSpellSubtext, spell)
	local n = okS and RankNum(subtext)
	local name = SpellName(spell)
	if not (n and name) then return nil end
	if bookStale then ReadBook() end
	local best = bestRank[name]
	if best and best > n then return n end
	return nil
end

-- Where the mark sits: bottom left, or the middle of the left edge when Casts Left sits bottom
-- left or Daylight UI draws spell costs at the bottom (ActionBars look.costs with look.costPos
-- "bottomleft" or "bottom": DaylightUI_ActionBars Skin.lua:284 COST_POS, Defaults.lua:182).
local function RankCorner()
	local corner = On() and G("bars") and (G("corner") or "TOPLEFT") or nil
	local costBelow = false
	if not ns.standalone and type(API.GetSetting) == "function" then
		local ok, v = pcall(API.GetSetting, "ActionBars", "look.costs")
		if ok and v == true then
			local okP, pos = pcall(API.GetSetting, "ActionBars", "look.costPos")
			costBelow = not (okP and pos == "topleft")
		end
	end
	if corner == "BOTTOMLEFT" or costBelow then return "LEFT" end
	return "BOTTOMLEFT"
end
ns.RankCorner = RankCorner

RankPlace = function(s)
	local at = RankCorner()
	s.rank:ClearAllPoints()
	s.rank:SetPoint(at, s.owner, at, 2 + (G("x") or 0), (at == "BOTTOMLEFT" and 2 or 0) + (G("y") or 0))
end

local function SetRank(s, n)
	if not n then
		if s.rank then s.rank:SetText("") end
		return
	end
	if not s.rank then
		s.rank = s.layer:CreateFontString(nil, "OVERLAY")
		s.rank:SetJustifyH("LEFT")
		Font(s.rank, (s.scale or 1) * 0.85)
		RankPlace(s)
	end
	s.rank:SetText(L["R%d"]:format(n))
	-- (The look's warning ink: Casts Left's Own Colors are its counts', not this mark's.)
	local c = ns.Colors().WARN
	if type(c) == "table" then s.rank:SetTextColor(c[1], c[2], c[3]) else s.rank:SetTextColor(1, 0.82, 0.25) end
end

local pendingMake = false
local function LookAt(btn, want, ranks)
	if type(btn) ~= "table" or not btn.GetObjectType then return end
	local slot = (want or ranks) and SlotOf(btn)
	local spell = want and slot and SpellOn(slot)
	local rank = ranks and slot and RankOf(slot)
	local s = spots[btn]
	if (spell or rank) and not s then
		-- (Text made out of a fight only: these are the game's secure buttons.)
		if InCombatLockdown() then
			pendingMake = true
		else
			s = Spot(btn, rawget(btn, "TextOverlayContainer") or btn, 1, "bar")
		end
	end
	if s then
		s.spell = spell
		SetRank(s, rank)
		FollowChain(s)
		Sync(s)
	end
end

-- Other addons' action buttons, handed over through GloweyEssentialsAPI (below): each provider is
-- a function returning a list of action buttons (any frame with an "action" field or a
-- CalculateAction method, as the game's ActionBarButtonTemplate has: FX Blizzard_ActionBar\Shared\
-- ActionButton.lua:539-545). Nothing here unless another addon hands some over.
local providers = {}
CastsLeft.providers = providers

local function ScanBars()
	local want = On() and G("bars")
	local ranks = RankOn()
	for _, prefix in ipairs(BAR_NAMES) do
		for i = 1, 12 do LookAt(_G[prefix .. i], want, ranks) end
	end
	for _, fn in ipairs(providers) do
		local ok, list = pcall(fn)
		if ok and type(list) == "table" then
			for _, btn in ipairs(list) do LookAt(btn, want, ranks) end
		end
	end
end

-- Halo's icons, as its ring opens (Halo.lua OnShow): tiles[k].action = { kind, id, name }.
function CastsLeft.Halo(tiles, shown)
	if type(tiles) ~= "table" then return end
	local want = On() and G("halo")
	for k, t in ipairs(tiles) do
		local a = k <= (shown or 0) and t.action or nil
		local spell
		if want and type(a) == "table" and a.kind == "spell" and TRACKED[a.id] then spell = a.name or a.id end
		local s = spots[t]
		if spell and not s then s = Spot(t, t, (t.base or 36) / 36, "halo") end
		if s then s.spell = spell end
	end
	if want then Paint() end
end

-- ---------------------------------------------------------------------------------------------
-- The Cooldown Manager
-- ---------------------------------------------------------------------------------------------
-- Daylight UI's own Cooldown Manager: each placed piece is a frame of kind "cdmpiece", told by its
-- API (FrameMade, FrameUnitChanged, FrameRemoved); API.CooldownPieceInfo names its spell and
-- shape, and the number goes on API.Attach's holder, never on Daylight UI's own parts
-- (DaylightUI/API.md, "The Cooldown Manager"). Icons only: a bar has no corner for it.
-- Without it, the game's own viewers (Blizzard_CooldownViewer: EssentialCooldownViewer,
-- UtilityCooldownViewer): each icon is a pooled item whose cooldownInfo names its spell
-- (CooldownViewerItemData.lua:192-266), read only, with the number on a frame of ours over it
-- (above its cooldown swipe). No hooks on the game's own methods (Daylight UI found they broke
-- its calls: DaylightUI_ActionBars\Cooldowns.lua:819-829): the viewers' OnShow and
-- OnSizeChanged, an item's OnShow (a pooled item shown again may hold another spell), and the
-- game's callbacks for its Cooldown Manager settings and Edit Mode.
-- A spell a Daylight UI piece shows is left off the game's item: a placed game icon sits inside
-- the piece, which has the number already.
-- A piece names one rank of its spell: the count is asked by the spell's name, as Halo's are,
-- which the game answers for the rank you know.

local GROUP_KEY = {}
for key, ids in pairs(GROUP_OF) do
	for _, id in ipairs(ids) do GROUP_KEY[id] = key end
end

local CDM_VIEWERS = { "EssentialCooldownViewer", "UtilityCooldownViewer" }
local pieces = setmetatable({}, { __mode = "k" })   -- Daylight UI piece frame -> { group, spell }
local pieceGroups = {}                              -- group -> true while a piece shows it
local overs = setmetatable({}, { __mode = "k" })    -- game item -> our frame over it

local function CdmOn() return On() and G("cdm") and true or false end
local function PlainID(v) return Safe(v) and type(v) == "number" and v or nil end

local function GroupsNow()
	wipe(pieceGroups)
	for _, p in pairs(pieces) do pieceGroups[p.group] = true end
end

-- One of Daylight UI's pieces placed, changed or taken away (gone: true).
local function Piece(frame, gone)
	local id
	if not gone and API and type(API.CooldownPieceInfo) == "function" then
		local ok, info = pcall(API.CooldownPieceInfo, frame)
		if ok and type(info) == "table" and info.shape == "icon" then id = PlainID(info.spellID) end
	end
	local group = id and GROUP_KEY[id]
	pieces[frame] = group and { group = group, spell = SpellName(id) or id } or nil
	GroupsNow()
	local s = spots[frame]
	if group and CdmOn() and not s and API and type(API.Attach) == "function" then
		local ok, holder = pcall(API.Attach, frame)
		if ok and type(holder) == "table" and holder.CreateFontString then
			s = Spot(frame, holder, FrameNum(frame, "GetWidth", 36) / 36, "cdm")
		end
	end
	if s then
		-- (The piece's size can change with its group's look.)
		local scale = FrameNum(frame, "GetWidth", 36) / 36
		if scale > 0 and math.abs(scale - (s.scale or 1)) > 0.01 then
			s.scale = scale
			Font(s.fs, scale)
		end
		s.spell = group and CdmOn() and pieces[frame].spell or nil
	end
	CdmSoon()
end

local function ItemSpell(item)
	local info = rawget(item, "cooldownInfo")
	if type(info) ~= "table" then return nil end
	return PlainID(info.overrideSpellID) or PlainID(info.spellID)
end

local function ScanCdm()
	local want = CdmOn()
	for _, name in ipairs(CDM_VIEWERS) do
		local v = _G[name]
		local pool = type(v) == "table" and rawget(v, "itemFramePool")
		if type(pool) == "table" and type(pool.EnumerateActive) == "function" then
			for item in pool:EnumerateActive() do
				local id = want and ItemSpell(item)
				local group = id and GROUP_KEY[id]
				if group and pieceGroups[group] then group = nil end
				local s = spots[item]
				if group and not s then
					local over = overs[item]
					if not over then
						over = CreateFrame("Frame", nil, item)
						over:SetAllPoints(item)
						over:SetFrameLevel(FrameNum(item, "GetFrameLevel", 1) + 5)
						overs[item] = over
					end
					s = Spot(item, over, FrameNum(item, "GetWidth", 36) / 36, "cdm")
				end
				if s then s.spell = group and (SpellName(id) or id) or nil end
			end
		end
	end
end

local cdmSoon = false
local function CdmNow()
	cdmSoon = false
	if not pcall(ScanCdm) then return end
	-- (Each shown icon, by itself: the other buttons didn't change.)
	local showing = Showing()
	wipe(paintCache)
	for _, s in pairs(spots) do
		if s.kind == "cdm" then PaintOne(s, paintCache, showing) end
	end
end
function CdmSoon()
	if cdmSoon or not driver then return end
	cdmSoon = true
	C_Timer.After(0, CdmNow)
end

local hookedViewers = setmetatable({}, { __mode = "k" })
local function HookViewers()
	local all = true
	for _, name in ipairs(CDM_VIEWERS) do
		local v = _G[name]
		if type(v) ~= "table" or not v.HookScript then
			all = false
		elseif not hookedViewers[v] then
			hookedViewers[v] = true
			pcall(v.HookScript, v, "OnShow", function() CdmSoon() end)
			pcall(v.HookScript, v, "OnSizeChanged", function() CdmSoon() end)
		end
	end
	return all
end

local cdmStarted = false
local CDM_OWNER = {}   -- (our name on the game's callbacks)
local function StartCdm()
	if cdmStarted then return end
	cdmStarted = true
	-- Daylight UI's pieces (it tells of every one already made, too).
	local me = ns.me
	if me and type(me.On) == "function" then
		for _, e in ipairs({ "FrameMade", "FrameUnitChanged", "FrameRemoved" }) do
			local gone = e == "FrameRemoved"
			pcall(me.On, e, function(kind, frame, _, isPreview)
				if kind ~= "cdmpiece" or isPreview or type(frame) ~= "table" then return end
				Piece(frame, gone)
			end)
		end
	end
	-- The game's viewers, now or when their addon loads.
	if not HookViewers() then
		local wait = CreateFrame("Frame")
		wait:RegisterEvent("ADDON_LOADED")
		wait:SetScript("OnEvent", function(self, _, name)
			if name ~= "Blizzard_CooldownViewer" then return end
			self:UnregisterEvent("ADDON_LOADED")
			HookViewers()
			CdmSoon()
		end)
	end
	local R = _G.EventRegistry
	if type(R) == "table" and type(R.RegisterCallback) == "function" then
		for _, e in ipairs({ "CooldownViewerSettings.OnDataChanged", "EditMode.Exit" }) do
			pcall(R.RegisterCallback, R, e, function() CdmSoon() end, CDM_OWNER)
		end
	end
	CdmSoon()
end

-- ---------------------------------------------------------------------------------------------
-- The Main Spell line
-- ---------------------------------------------------------------------------------------------

local function BuildMain()
	if mainFrame then return end
	mainFrame = CreateFrame("Frame", "DaylightEssentialsCastsLeft", UIParent)
	mainFrame:SetSize(MAIN_W, MAIN_H)
	mainFrame:SetFrameStrata("MEDIUM")
	mainFrame:SetClampedToScreen(true)
	mainFrame:Hide()
	mainText = API.Text(mainFrame, "head", "CENTER")
	mainText:SetPoint("CENTER", mainFrame, "CENTER", 0, 0)
	mainFrame:SetPoint(unpack(MAIN_DEFAULT))
	ns.me.RegisterMover(mainFrame, KEY, L["Main Spell"], MAIN_DEFAULT)
end

-- ---------------------------------------------------------------------------------------------
-- When to look
-- ---------------------------------------------------------------------------------------------

local scanSoon, costSoon = false, false
local function ScanNow()
	scanSoon = false
	ScanBars()
	pcall(ScanCdm)
	Paint()
end
local function ScanSoon()
	if scanSoon then return end
	scanSoon = true
	C_Timer.After(0, ScanNow)
end
local function CostNow()
	costSoon = false
	-- (Every cost read again; the curves stay for any cost already met. Most aura changes, such
	-- as a shield's absorb ticking down, change no cost: then nothing is painted.)
	local changed = false
	for spell, was in pairs(costs) do
		local now = CostOf(spell) or false
		if now ~= was then
			costs[spell] = now
			changed = true
		end
	end
	if changed then Paint() end
end
local function CostSoon()
	if costSoon then return end
	costSoon = true
	C_Timer.After(0, CostNow)
end

local function OnEvent(_, event, unit, kind)
	if event == "UNIT_POWER_UPDATE" then
		if unit ~= "player" or (Safe(kind) and kind ~= "MANA") then return end
		Paint()
	elseif event == "UNIT_MAXPOWER" then
		if unit == "player" then Paint() end
	elseif event == "UNIT_DISPLAYPOWER" or event == "UPDATE_SHAPESHIFT_FORM" then
		-- (A form: every count off while it shows energy or rage, back with mana.)
		if event == "UNIT_DISPLAYPOWER" and unit ~= "player" then return end
		local now = ReadManaShown()
		if now ~= manaShown then
			manaShown = now
			hidAll = false
			Paint()
		end
	elseif event == "UNIT_AURA" then
		CostSoon()
	elseif event == "SPELLS_CHANGED" or event == "PLAYER_LEVEL_UP" then
		mainSpell = nil
		wipe(costs)
		bookStale = true
		ScanSoon()
	elseif event == "LEARNED_SPELL_IN_SKILL_LINE" or event == "SPELL_TEXT_UPDATE" then
		bookStale = true
		ScanSoon()
	elseif event == "PLAYER_REGEN_DISABLED" then
		Paint()
	elseif event == "PLAYER_REGEN_ENABLED" then
		-- (Text or frame hooks put off in the fight: a look at the bars makes and hooks them.)
		if pendingMake or CastsLeft.followLater then
			pendingMake = false
			CastsLeft.followLater = nil
			ScanSoon()
		else
			Paint()
		end
	else
		ScanSoon()
	end
end

local EVENTS = { "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "PLAYER_ENTERING_WORLD",
	"SPELLS_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "UPDATE_SHAPESHIFT_FORM" }
local UNIT_EVENTS = { "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_AURA", "UNIT_DISPLAYPOWER" }

-- Heard only by a class with mana, with it on. (The Cooldown Manager's watch starts the first time
-- it's on: nothing at all is set up for a class that leaves it off.)
-- Spell Ranks' own (with the bar events above, for Spell Ranks alone too).
local RANK_EVENTS = { "LEARNED_SPELL_IN_SKILL_LINE", "UPDATE_MACROS", "SPELL_TEXT_UPDATE" }
local listening, listeningBars, listeningRanks = false, false, false
local function Listen()
	if not driver then return end
	local on, ranks = On(), RankOn()
	if on and not listening then StartCdm() end
	if on ~= listening then
		listening = on
		for _, e in ipairs(UNIT_EVENTS) do
			if on then pcall(driver.RegisterUnitEvent, driver, e, "player") else pcall(driver.UnregisterEvent, driver, e) end
		end
	end
	local bars = on or ranks
	if bars ~= listeningBars then
		listeningBars = bars
		for _, e in ipairs(EVENTS) do
			if bars then pcall(driver.RegisterEvent, driver, e) else pcall(driver.UnregisterEvent, driver, e) end
		end
	end
	if ranks ~= listeningRanks then
		listeningRanks = ranks
		for _, e in ipairs(RANK_EVENTS) do
			if ranks then pcall(driver.RegisterEvent, driver, e) else pcall(driver.UnregisterEvent, driver, e) end
		end
	end
end

function P.Login()
	local _, token = UnitClass("player")
	class = Safe(token) and token or nil
	FillOrder()
	-- (The event frame for every class: Spell Ranks works without mana too. On() is false for a
	-- class without mana, so Casts Left itself does nothing there.)
	driver = CreateFrame("Frame")
	driver:SetScript("OnEvent", OnEvent)
	-- (A class without mana has no Casts Left at all: no page, no unlock-mode line.)
	if ns.HasMana() ~= false then
		-- (Its Main Spell line can be placed from any mana class's character in unlock mode.)
		ns.me.RegisterTestPart(KEY, L["Casts Left"])
		if ManaClass(class) then
			manaShown = ReadManaShown()
			BuildMain()
		elseif ns.Previewing(KEY) then
			BuildMain()
			PaintMain({}, false)
		end
	end
	Listen()
	if On() or RankOn() then ScanSoon() end
end

-- Spell Ranks switched: the bars looked at again (the marks come or go).
function Ranks.Setting()
	if not driver then return end
	Listen()
	bookStale = true
	ScanBars()
end

-- Daylight UI's spell costs shown or hidden: the marks move out of their way.
if ns.me and type(ns.me.On) == "function" then
	ns.me.On("SettingChanged", function(scope, path)
		if scope ~= "ActionBars" or (path ~= "look.costs" and path ~= "look.costPos" and path ~= nil and path ~= "") then return end
		for _, s in pairs(spots) do if s.rank then RankPlace(s) end end
	end)
end

function P.Setting()
	if not driver then return end
	manaShown = ReadManaShown()
	Listen()
	mainSpell = nil
	hidAll = false
	-- (A look setting: the curves are made again with it.)
	wipe(curves)
	for _, s in pairs(spots) do
		Font(s.fs, s.scale)
		if s.rank then Font(s.rank, (s.scale or 1) * 0.85) end
		Place(s)
	end
	ScanBars()
	for frame in pairs(pieces) do Piece(frame) end
	pcall(ScanCdm)
	if not (On() and G("halo")) then
		for _, s in pairs(spots) do
			if s.kind == "halo" then s.spell = nil end
		end
	end
	Paint()
end

-- A new look: the fonts, and the curves' colors.
function P.Style()
	if not driver then return end
	wipe(curves)
	hidAll = false
	for _, s in pairs(spots) do
		Font(s.fs, s.scale)
		if s.rank then Font(s.rank, (s.scale or 1) * 0.85) end
	end
	-- (The marks' warning ink, again.)
	if RankOn() then ScanBars() end
	Paint()
end

function P.Preview()
	if not mainFrame and ns.Previewing(KEY) then BuildMain() end
	if mainFrame then PaintMain({}, Showing()) end
end

-- ---------------------------------------------------------------------------------------------
-- For other addons: GloweyEssentialsAPI
-- ---------------------------------------------------------------------------------------------
-- A bar addon whose buttons Casts Left does not know by name hands them over:
--   GloweyEssentialsAPI.AddActionButtons(fn) -> true   fn() returns a list of its action buttons
--                                  (frames from the game's ActionBarButtonTemplate, or any with an
--                                  "action" field holding their action slot). Asked on every look
--                                  at the bars, so a list that grows is followed.
--   GloweyEssentialsAPI.ActionButtonsChanged()     its buttons were made, rebuilt or given other
--                                  slots without an ACTIONBAR_SLOT_CHANGED: one look, next frame.
-- Casts Left and Spell Ranks then mark those buttons as they mark the game's, by their own switches.
local function ButtonsChanged()
	if driver then ScanSoon() end
end
rawset(_G, "GloweyEssentialsAPI", {
	version = 1,
	AddActionButtons = function(fn)
		if type(fn) ~= "function" then return false end
		providers[#providers + 1] = fn
		ButtonsChanged()
		return true
	end,
	ActionButtonsChanged = ButtonsChanged,
})
