-- class: DRUID
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Casts Left for a druid in cat form the whole time (the shown power is energy; Healing Touch: cost
-- 800, 2500 of 3000 mana = 3 casts). castsleft_case.lua checks the defaults, the page and the counts
-- (mana read as mana, by type). Then, the forms:
--   * an energy update doesn't repaint (the count stays the mana's), a mana update does;
--   * a spell whose cost is only energy (Sunfire's caster rank 414684 as the game might cost it in a
--     form) shows no number, never "Free"; Sunfire's cat rank 414689 isn't tracked at all;
--   * bear form (rage shown): the count is still the mana's.
CL_SPELL, CL_COST, CL_MAX, CL_MANA, CL_FORM = "healingTouch", 800, 3000, 2500, 3
local f = assert(io.open(ADDON_ROOT .. "/Tools/tests/castsleft_case.lua", "rb"))
local src = f:read("*a") f:close()
assert(loadstring(src, "@castsleft_case.lua"))()
local check, Text, NumberOn, Paint = CL_ADD, CL_TEXT, CL_NUMBER, CL_PAINT
local fs = NumberOn(CL_BTN)

-- An energy tick with less mana behind it: not repainted (it isn't a mana change)...
POWER[0].cur = CL_COST
POWER[3].cur = 40
Fire("UNIT_POWER_UPDATE", "player", "ENERGY") Advance(0.2)
check("cat form: an energy update leaves the count", Text(fs) == tostring(CL_WANT), Text(fs))
-- ... a mana update is.
Fire("UNIT_POWER_UPDATE", "player", "MANA") Advance(0.2)
check("cat form: a mana update repaints (1 cast left)", Text(fs) == "1", Text(fs))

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

-- Bear form: rage shown, the count is still the mana's.
SHOWN = 1
POWER[0].cur = CL_MANA
Fire("UPDATE_SHAPESHIFT_FORM") Paint()
check("bear form: the count is the mana's", Text(fs) == tostring(CL_WANT), Text(fs))
local allMana = true
for _, t in ipairs(PCT_TYPES) do if t ~= 0 then allMana = false end end
check("in every form, mana was asked for by type", allMana)
return CL_REPORT()
