-- class: DRUID
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Casts Left for a druid (Healing Touch: cost 800, 2500 of 3000 mana = 3 casts). castsleft_case.lua
-- checks the defaults, the page and the counts in caster form. Then the forms, as the player sees
-- them on every place a count shows (both bar buttons, Halo, the game Cooldown Manager, Main Spell):
--   * in a fight, cat form (energy shown): every count is gone, and a mana update brings none back;
--   * caster form again: every count is back;
--   * bear form (rage shown) and dire bear: gone; moonkin, tree, travel (mana shown): back;
--   * should UnitPowerType ever fail, the form id decides (GetShapeshiftFormID: 1 cat, 5 bear,
--     8 dire bear off; 31 moonkin on);
--   * a spell whose cost is only energy (Sunfire's caster rank 414684 as the game might cost it in a
--     form) shows no number, never "Free"; Sunfire's cat rank 414689 isn't tracked at all.
CL_SPELL, CL_COST, CL_MAX, CL_MANA = "healingTouch", 800, 3000, 2500
local f = assert(io.open(ADDON_ROOT .. "/Tools/tests/castsleft_case.lua", "rb"))
local src = f:read("*a") f:close()
assert(loadstring(src, "@castsleft_case.lua"))()
local check, Text, NumberOn, Paint = CL_ADD, CL_TEXT, CL_NUMBER, CL_PAINT
local want = tostring(CL_WANT)

local PLACES = { "dui", "game", "halo", "cdm", "main" }
local function every(expect)
	local a = CL_ALL()
	local bad = {}
	for _, k in ipairs(PLACES) do
		local v = a[k]
		local ok
		if expect == nil then ok = v == nil else ok = v ~= nil and (v == expect or v:find(expect, 1, true) ~= nil) end
		if not ok then bad[#bad + 1] = k .. "=" .. tostring(v) end
	end
	return #bad == 0, table.concat(bad, " ")
end
-- The Main Spell line on, so all five places are checked.
DaylightUI:Set("DaylightEssentials", "castsLeft.main", CL_SPELL) Advance(0.5)
Paint()
check("caster: a count on every place", every(want))

local function shift(power, form)
	SHOWN = power
	FORM = form
	Fire("UPDATE_SHAPESHIFT_FORM")
	Fire("UNIT_DISPLAYPOWER", "player")
	Advance(0.2)
end
GetShapeshiftFormID = function() return FORM end

-- Mid-fight: into cat form.
COMBAT = true Fire("PLAYER_REGEN_DISABLED") Advance(0.2)
shift(3, 1)
check("fight, cat form: no count anywhere", every(nil))
Paint()
check("fight, cat form: a mana update brings none back", every(nil))
shift(0, nil)
check("fight, back to caster: every count back", every(want))
shift(1, 5)
check("bear form: no count anywhere", every(nil))
shift(1, 8)
check("dire bear form: no count anywhere", every(nil))
shift(0, 31)
check("moonkin form (mana shown): every count back", every(want))
shift(0, 2)
check("tree form (mana shown): every count", every(want))
shift(0, 3)
check("travel form (mana shown): every count", every(want))
COMBAT = false Fire("PLAYER_REGEN_ENABLED") Advance(0.2)

-- UnitPowerType failing: the form id decides.
local upt, failed = UnitPowerType, nil
-- (Only for Casts Left: Daylight UI's own code calls it bare, DaylightUI/CombatText/Feed.lua usesMana.)
UnitPowerType = function(...)
	if debug.traceback():find("CastsLeft.lua", 1, true) then failed = (failed or 0) + 1 error("no") end
	return upt(...)
end
shift(3, 1)
check("no power type, form 1 (cat): no count", every(nil))
shift(1, 8)
check("no power type, form 8 (dire bear): no count", every(nil))
shift(0, 31)
check("no power type, form 31 (moonkin): every count", every(want))
UnitPowerType = upt
check("the power type did fail for Casts Left", (failed or 0) > 0, failed)
shift(0, nil)

-- Sunfire: its caster rank costed only in energy, and its cat rank.
local SPELLS = NSOF.DaylightEssentials.CASTS_LEFT_SPELLS.DRUID
local sunfire
for _, g in ipairs(SPELLS) do if g[1] == "sunfire" then sunfire = g[2] end end
local function has(list, id) for _, x in ipairs(list or {}) do if x == id then return true end end return false end
check("Sunfire's caster rank 414684 is tracked", has(sunfire, 414684))
check("Sunfire's bear and cat ranks (414687 rage, 414689 energy) are not", not has(sunfire, 414687) and not has(sunfire, 414689))
COSTS[414684] = { { type = 3, cost = 40 } }
COSTS[414689] = { { type = 3, cost = 40 } }
ACTIONS[3], ACTIONS[4] = 414684, 414689
local b3 = CreateFrame("Button", "DaylightUIBar1Button2", ProbeBarHolder)
b3.action = 3 b3:SetSize(36, 36)
local b4 = CreateFrame("Button", "DaylightUIBar1Button3", ProbeBarHolder)
b4.action = 4 b4:SetSize(36, 36)
Fire("ACTIONBAR_SLOT_CHANGED", 3) Advance(0.2)
Paint()
local t3 = Text(NumberOn(b3))
check("a cost of energy only: no number (not Free)", t3 == nil or t3 == "", t3)
check("Sunfire's cat rank: no number", (Text(NumberOn(b4)) or "") == "", Text(NumberOn(b4)))
local allMana = true
for _, t in ipairs(PCT_TYPES) do if t ~= 0 then allMana = false end end
check("in every form, mana was asked for by type", allMana)
return CL_REPORT()
