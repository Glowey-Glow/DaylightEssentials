-- class: PALADIN
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Claim 9 (the client's own data, export 1.60.1.71309, as the truth):
--  * Blessing by Class offers only the blessings Forever has: Kings, Wisdom, Might, Sanctuary.
--    Salvation (1038/25895) and Light (19977/25890) are removed by the client's hotfixes
--    (DBCache.bin push 113139, RecordRemoved).
--  * Knowing a spell is asked through C_SpellBook.IsSpellKnown: with IsPlayerSpell / IsSpellKnown
--    gone (the client only defines them with loadDeprecationFallbacks on,
--    Blizzard_DeprecatedSpellBook/Deprecated_SpellBook.lua:4) the Seal Reminder still shows.
--  * Seal of Martyrdom (407798, a paladin spell in SkillLineAbility) counts as a seal up.
local NAMES = {
	[20163] = "Seal of Fury", [1311649] = "Seal of Fury", [21084] = "Seal of Righteousness",
	[407798] = "Seal of Martyrdom", [20271] = "Judgement",
	[20217] = "Blessing of Kings", [19742] = "Blessing of Wisdom", [19740] = "Blessing of Might",
	[20911] = "Blessing of Sanctuary",
	-- (SpellName rows; 25899 "Greater Blessing of Sanctuary" has none in this client.)
	[25898] = "Greater Blessing of Kings", [25894] = "Greater Blessing of Wisdom", [25918] = "Greater Blessing of Wisdom",
	[25782] = "Greater Blessing of Might", [25916] = "Greater Blessing of Might",
}
C_Spell.GetSpellName = function(id) return NAMES[id] end   -- (Salvation, Light: nil, as this client)
IsPlayerSpell, IsSpellKnown = nil, nil                      -- loadDeprecationFallbacks off
KNOWN = { [20163] = true }
C_SpellBook = C_SpellBook or {}
C_SpellBook.IsSpellKnown = function(id) return KNOWN[id] == true end
C_SpellBook.FindSpellBookSlotForSpell = nil
UP = {}
C_UnitAuras.GetAuraDataBySpellName = function(_, name) if UP[name] then return { name = name } end return nil end
UnitIsDeadOrGhost = function() return false end
IsMounted = function() return false end
UnitOnTaxi = function() return false end
UnitInVehicle = function() return false end
Login() Advance(2)
local D = DaylightUI
local O = D.Options
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end

-- Blessing by Class: the Warrior row's choices, as the dropdown lists them.
local row
for _, page in O.Pages() do
	for _, g in ipairs(page.groups or {}) do
		for _, item in ipairs(g.items or {}) do
			if item.key == "buffManners.bless_WARRIOR" then row = item end
		end
	end
end
check("Blessing by Class rows on the paladin's page", row ~= nil)
if row then
	-- (The names are the game's, read as the files load: here the stand-in's "Spell<id>".)
	local keys, shown = {}, {}
	for _, k in ipairs(row.order or {}) do
		keys[#keys + 1] = k
		shown[#shown + 1] = row.values[k] or ("?" .. k)
	end
	local list = table.concat(keys, ",")
	check("choices: As Above, Kings, Wisdom, Might, Sanctuary, None",
		list == "auto,kings,wisdom,might,sanctuary,none", table.concat(shown, ", "))
	check("no Blessing of Salvation (1038) to pick", row.values.salvation == nil and not table.concat(shown):find("1038", 1, true))
	check("no Blessing of Light (19977) to pick", row.values.light == nil and not table.concat(shown):find("19977", 1, true))
end

-- Seal Reminder with the deprecated globals gone.
D:Set("DaylightEssentials", "sealReminder.enabled", true)
D:Set("DaylightEssentials", "sealReminder.combatOnly", false)
D:Set("DaylightEssentials", "sealReminder.notResting", false)
Advance(0.5)
local f = _G.DaylightEssentialsSealReminder
local function showing()
	if not f then
		for _, k in ipairs(UIParent.__kids) do if k.__name and k.__name:find("Seal") then f = k end end
	end
	return f and f:IsShown() == true
end
UP = {} Fire("UNIT_AURA", "player") Advance(0.5)
check("no IsPlayerSpell/IsSpellKnown, knows Seal of Fury, no seal up: Seal Missing shows", showing())
UP = { ["Seal of Martyrdom"] = true } Fire("UNIT_AURA", "player") Advance(0.5)
check("Seal of Martyrdom up: no Seal Missing", not showing())
UP = {} Fire("UNIT_AURA", "player") Advance(0.5)
check("Seal of Martyrdom gone: Seal Missing again", showing())

-- Buffs to Thank For: Greater ranks count by name; no id the client lacks (25899) is a blessing.
local ns = NSOF.DaylightEssentials
local BM
for _, p in ipairs(ns.parts) do if p.key == "buffManners" then BM = p end end
check("Buff Manners part found", BM ~= nil)
if BM then
	local db = function() return (DaylightEssentialsDB or {}).mannersSpells or {} end
	BM.ListSpell("Greater Blessing of Might", 25916, "never")
	check("Greater Blessing of Might rank 2 (25916) is Blessing of Might's switch",
		type(db()["id:19740"]) == "table" and db()["id:19740"].mode == "never")
	BM.ListSpell("Greater Blessing of Wisdom", 25918, "never")
	check("Greater Blessing of Wisdom rank 2 (25918) is Blessing of Wisdom's switch",
		type(db()["id:19742"]) == "table" and db()["id:19742"].mode == "never")
	BM.ListSpell("Spell 25899", 25899, "always")
	check("25899 (no SpellName row) is not Blessing of Sanctuary's switch", db()["id:20911"] == nil,
		tostring(db()["id:20911"] and db()["id:20911"].mode))
end

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
