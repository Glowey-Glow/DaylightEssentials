-- class: WARRIOR
-- luacheck: ignore 113 (the runner's ADDON_ROOT)
-- Casts Left for a class without mana: nowhere in the game or the options. The checks:
-- castsleft_nomana_case.lua.
local f = assert(io.open(ADDON_ROOT .. "/Tools/tests/castsleft_nomana_case.lua", "rb"))
local src = f:read("*a") f:close()
return assert(loadstring(src, "@castsleft_nomana_case.lua"))()
