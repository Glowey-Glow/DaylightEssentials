-- class: PALADIN
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Casts Left for a paladin (Holy Light: cost 840, 3000 of 3500 mana = 3 casts): defaults,
-- the page's On row, the counts on every kind of button. The checks: castsleft_case.lua.
-- Then: an id with no SpellPower row (an effect or triggered id: Flash of Light 19993 / 412020 /
-- 1313342, Holy Light 19968 / 1313348, Holy Shock 25902; the shaman's Lightning Bolt 408439) is not
-- on any class's list and, on a bar with no cost (as the game answers for it), shows no number,
-- never "Free".
CL_SPELL, CL_COST, CL_MAX, CL_MANA = "holyLight", 840, 3500, 3000
local f = assert(io.open(ADDON_ROOT .. "/Tools/tests/castsleft_case.lua", "rb"))
local src = f:read("*a") f:close()
assert(loadstring(src, "@castsleft_case.lua"))()
local check, Text, NumberOn, Paint = CL_ADD, CL_TEXT, CL_NUMBER, CL_PAINT
local EFFECT_IDS = { 19993, 412020, 1313342, 19968, 1313348, 25902, 408439 }
local tracked = {}
for _, groups in pairs(NSOF.DaylightEssentials.CASTS_LEFT_SPELLS) do
	for _, g in ipairs(groups) do for _, id in ipairs(g[2]) do tracked[id] = true end end
end
local listed = {}
for _, id in ipairs(EFFECT_IDS) do if tracked[id] then listed[#listed + 1] = id end end
check("effect ids with no SpellPower row: on no list", #listed == 0, table.concat(listed, ", "))
ACTIONS[7] = 19993
COSTS[19993] = {}
local b = CreateFrame("Button", "DaylightUIBar1Button7", ProbeBarHolder)
b.action = 7 b:SetSize(36, 36)
Fire("ACTIONBAR_SLOT_CHANGED", 7) Advance(0.2)
Paint()
local t = Text(NumberOn(b))
check("Flash of Light 19993 on a bar, no cost: no number (not Free)", t == nil or t == "", t)
return CL_REPORT()
