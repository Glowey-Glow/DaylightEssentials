-- class: PALADIN
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Casts Left for a paladin (Holy Light: cost 840, 3000 of 3500 mana = 3 casts): defaults,
-- the page's On row, the counts on every kind of button. The checks: castsleft_case.lua.
CL_SPELL, CL_COST, CL_MAX, CL_MANA = "holyLight", 840, 3500, 3000
local f = assert(io.open(ADDON_ROOT .. "/Tools/tests/castsleft_case.lua", "rb"))
local src = f:read("*a") f:close()
assert(loadstring(src, "@castsleft_case.lua"))()
return CL_REPORT()
