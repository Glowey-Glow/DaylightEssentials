-- class: MAGE
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Buff Manners: a prompt still up after the 1.5 s look has rested (30 s after the game's last word)
-- goes once the player it shows gets the buff from someone else, or their nameplate leaves, with no
-- other event (audit 2026-12-19: both were left out of what wakes a look).
--[==[before
OTHER = true
BUFFED = false
local exists, name, guid, class = UnitExists, UnitName, UnitGUID, UnitClass
local function Is(u) return u == "nameplate1" and OTHER end
UnitExists = function(u) if u == "nameplate1" then return OTHER end return exists(u) end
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
C_Spell = C_Spell or {}
C_Spell.GetSpellName = function(id) if id == 1459 then return "Arcane Intellect" end return nil end
C_Spell.IsSpellUsable = function() return true end
C_Spell.IsSpellInRange = function() return true end
C_UnitAuras = C_UnitAuras or {}
C_UnitAuras.GetAuraDataByIndex = function(unit, i)
	if i == 1 and (unit == "player" or BUFFED) then
		return { name = "Arcane Intellect", expirationTime = 1e9, duration = 1800, sourceUnit = unit, spellId = 1459 }
	end
	return nil
end
]==]
Login() Advance(2)
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local errBefore = #ERRORS
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
local function Up()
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
local function Offer()
	OTHER, BUFFED = true, false
	Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
	Fire("PLAYER_TARGET_CHANGED") Advance(1)
end
Offer()
check("a passer-by without Arcane Intellect is offered it", Up())
Advance(60)
check("a minute with no event: still up (they are still here)", Up())
BUFFED = true
Fire("UNIT_AURA", "nameplate1", { isFullUpdate = false, addedAuras = { { name = "Arcane Intellect" } } }) Advance(1)
check("someone else buffed them: gone", not Up())
Offer()
check("offered again", Up())
Advance(60)
OTHER = false
Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1") Advance(1)
check("they walked off: gone", not Up())

local errs = {} for i = errBefore + 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
