-- class: MAGE
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Buff Manners: the nameplates already up as the part comes on or a fight ends (audit 2026-12-26,
-- no. 23). They were read from the plate's old field alone (namePlateUnitToken), so on plates that
-- carry only unitToken nobody was found until a plate came anew. Now unitToken first, else the old
-- field; a token the game keeps secret is left alone and the other plates still count.
--[==[before
SECRET = {}
issecretvalue = function(v) return v == SECRET end
ASKED = 0       -- questions about a unit whose token is secret
PLATES = {}     -- the plates up now
C_NamePlate.GetNamePlates = function() return PLATES end
local exists, name, guid, class = UnitExists, UnitName, UnitGUID, UnitClass
local function Is(u)
	if u == SECRET then ASKED = ASKED + 1 end
	return u == "nameplate1"
end
UnitExists = function(u) if Is(u) then return true end return exists(u) end
UnitName = function(u) if Is(u) then return "Friend", nil end return name(u) end
GetUnitName = function(u) return (UnitName(u)) end
UnitGUID = function(u) if Is(u) then return "Player-1-00000002" end return guid(u) end
UnitClass = function(u) if Is(u) then return "Priest", "PRIEST", 5 end return class(u) end
UnitIsPlayer = function(u) return u == "player" or Is(u) end
UnitIsUnit = function(a, b) return a == b end
UnitIsConnected = function() return true end
UnitIsDeadOrGhost = function() return false end
UnitCanAssist = function() return true end
UnitIsVisible = function() return true end
UnitIsPVP = function() return false end
UnitLevel = function() return 60 end
UnitPowerType = function() return 0, "MANA" end
CheckInteractDistance = function() return true end
C_SpellBook = C_SpellBook or {}
C_SpellBook.IsSpellKnown = function(id) return id == 1459 end
C_Spell.GetSpellName = function(id) if id == 1459 then return "Arcane Intellect" end return nil end
C_Spell.IsSpellUsable = function() return true end
C_Spell.IsSpellInRange = function() return true end
C_UnitAuras.GetAuraDataByIndex = function(unit, i)
	if i == 1 and unit == "player" then
		return { name = "Arcane Intellect", expirationTime = 1e9, duration = 1800, sourceUnit = unit, spellId = 1459 }
	end
	return nil
end
]==]
Login() Advance(2)
local D = DaylightUI
local E = "DaylightEssentials"
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local errBefore = #ERRORS
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
-- Whether the prompt offers Friend their buff.
local function Offered()
	local seen = false
	local function walk(f)
		for _, r in ipairs({ f:GetRegions() }) do
			if r.GetText and r:IsVisible() and type(r:GetText()) == "string" and r:GetText():find("Friend", 1, true) then seen = true end
		end
		for _, c in ipairs({ f:GetChildren() }) do if c:IsVisible() then walk(c) end end
	end
	local f = _G.DaylightEssentialsBuffManners
	if f and f:IsVisible() then walk(f) end
	return seen
end
local function Plate(token, old)
	local p = CreateFrame("Frame", nil, UIParent)
	p.unitToken, p.namePlateUnitToken = token, old
	return p
end
-- The part comes on with these plates up already: no nameplate event.
local function SwitchOn(...)
	D:Set(E, "buffManners.enabled", false) Advance(1)
	PLATES = { ... }
	D:Set(E, "buffManners.enabled", true) Advance(1.5)
end
local function AFight()
	COMBAT = true Fire("PLAYER_REGEN_DISABLED") Advance(1)
	local quiet = not Offered()
	COMBAT = false Fire("PLAYER_REGEN_ENABLED") Advance(1.5)
	return quiet
end

SwitchOn()
check("no plate up: nobody offered", not Offered())

SwitchOn(Plate("nameplate1", nil))
check("a plate with only unitToken, up as the part comes on: Friend is offered", Offered())
check("no offer in a fight", AFight())
check("a plate with only unitToken, up as a fight ends: Friend is offered", Offered())

SwitchOn(Plate(nil, "nameplate1"))
check("a plate with only the old field, up as the part comes on: Friend is offered", Offered())
AFight()
check("a plate with only the old field, up as a fight ends: Friend is offered", Offered())

SwitchOn(Plate("nameplate1", "nameplate9"))
check("both fields: unitToken is the one read", Offered())

-- Secret tokens.
ASKED = 0
SwitchOn(Plate(nil, SECRET), Plate(nil, "nameplate1"))
check("a secret token beside a plain one: Friend is still offered", Offered())
check("a secret token in the old field: never asked about", ASKED == 0, ASKED)
ASKED = 0
SwitchOn(Plate(SECRET, nil), Plate(nil, "nameplate1"))
check("a secret unitToken: never asked about, Friend still offered", ASKED == 0 and Offered(), ASKED)
SwitchOn(Plate(nil, nil))
check("a plate with no token at all: nobody offered", not Offered())

local errs = {} for i = errBefore + 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
