-- class: MAGE
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Casts Left for a mage (Frostbolt (old code: unchanged for mages; the page row and Main Spell order are new): cost 290, 2500 of 4000 mana = 8 casts): defaults,
-- the page's On row, the counts on every kind of button. The checks: castsleft_case.lua.
CL_SPELL, CL_COST, CL_MAX, CL_MANA = "frostbolt", 290, 4000, 2500
local f = assert(io.open(ADDON_ROOT .. "/Tools/tests/castsleft_case.lua", "rb"))
local src = f:read("*a") f:close()
assert(loadstring(src, "@castsleft_case.lua"))()
return CL_REPORT()
