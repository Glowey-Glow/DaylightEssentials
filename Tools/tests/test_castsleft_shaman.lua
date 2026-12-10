-- class: SHAMAN
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Casts Left for a shaman (Chain Heal: cost 400, 2600 of 3200 mana = 6 casts): defaults,
-- the page's On row, the counts on every kind of button. The checks: castsleft_case.lua.
-- Then the owner's 1.19.0 list calls, on the generated lists: combat totems in (Searing, Magma,
-- Healing Stream, Mana Spring, Stoneclaw, Grounding, Tremor), utility totems out (Windfury, Strength
-- of Earth, Grace of Air, Flametongue, the resistance totems, Sentry); friendly dispels in for the
-- healers (priest, paladin, shaman, druid), out for mage, warlock, hunter; Felfire out.
CL_SPELL, CL_COST, CL_MAX, CL_MANA = "chainHeal", 400, 3200, 2600
local f = assert(io.open(ADDON_ROOT .. "/Tools/tests/castsleft_case.lua", "rb"))
local src = f:read("*a") f:close()
assert(loadstring(src, "@castsleft_case.lua"))()
local check, S = CL_ADD, NSOF.DaylightEssentials.CASTS_LEFT_SPELLS
local function has(cls, key) for _, g in ipairs(S[cls] or {}) do if g[1] == key then return true end end return false end
local function all(cls, keys, want)
	local bad = {}
	for _, k in ipairs(keys) do if has(cls, k) ~= want then bad[#bad + 1] = k end end
	return #bad == 0, table.concat(bad, ", ")
end
check("combat totems in", all("SHAMAN", { "searingTotem", "magmaTotem", "healingStreamTotem", "manaSpringTotem",
	"stoneclawTotem", "groundingTotem", "tremorTotem", "earthbindTotem", "stoneskinTotem" }, true))
check("utility totems out", all("SHAMAN", { "windfuryTotem", "strengthOfEarthTotem", "graceOfAirTotem",
	"flametongueTotem", "fireResistanceTotem", "frostResistanceTotem", "natureResistanceTotem", "sentryTotem" }, false))
check("healers' dispels in: priest", all("PRIEST", { "dispelMagic", "cureDiseasePRIEST", "abolishDisease" }, true))
check("healers' dispels in: paladin", all("PALADIN", { "cleanse", "purify" }, true))
check("healers' dispels in: shaman", all("SHAMAN", { "cureDiseaseSHAMAN", "curePoisonSHAMAN" }, true))
check("healers' dispels in: druid", all("DRUID", { "removeCurse", "abolishPoison", "curePoisonDRUID" }, true))
check("mage: Remove Lesser Curse out, Felfire out", all("MAGE", { "removeLesserCurse", "felfire" }, false))
return CL_REPORT()
