-- class: WARLOCK
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Casts Left for a warlock (Shadow Bolt: cost 380, 2000 of 2800 mana = 5 casts): defaults,
-- the page's On row, the counts on every kind of button. The checks: castsleft_case.lua.
CL_SPELL, CL_COST, CL_MAX, CL_MANA = "shadowBolt", 380, 2800, 2000
local f = assert(io.open(ADDON_ROOT .. "/Tools/tests/castsleft_case.lua", "rb"))
local src = f:read("*a") f:close()
assert(loadstring(src, "@castsleft_case.lua"))()
return CL_REPORT()
