-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Repair Reminder and Pet/Seal Reminder never touch: a paladin with no seal up and a chest at 10%
-- sees "Seal Missing" and "Repair: 10%" both, one above the other with a gap, at Size 1 and at the
-- largest Size (2, both lines). With frames unlocked the Pet Reminder sample stands where Seal's does
-- and clears Repair's the same way. A Repair Reminder the player moved stays where it was put.
-- (The old defaults, both held by their centers at y 80 and 110, touched at Size 1 and overlapped
-- above it.)
REAL_GEOMETRY = true
local NAMES = { [20163] = "Seal of Fury", [20271] = "Judgement" }
C_Spell.GetSpellName = function(id) return NAMES[id] end
UnitClass = function() return "Paladin", "PALADIN" end
IsPlayerSpell = function(id) return id == 20163 end
IsSpellKnown = IsPlayerSpell
C_UnitAuras.GetAuraDataBySpellName = function() return nil end
UnitIsDeadOrGhost = function() return false end
IsMounted = function() return false end
UnitOnTaxi = function() return false end
UnitInVehicle = function() return false end
IsResting = function() return false end
DUR = { [5] = { 10, 100 } }
GetInventoryItemDurability = function(slot) local d = DUR[slot] if d then return d[1], d[2] end return nil, nil end
Login() Advance(2)
local D = DaylightUI
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local ADDON = "DaylightEssentials"
D:Set(ADDON, "sealReminder.enabled", true)
D:Set(ADDON, "sealReminder.combatOnly", false)
D:Set(ADDON, "sealReminder.notResting", false)
D:Set(ADDON, "repairReminder.enabled", true)
Fire("UNIT_AURA", "player") Fire("UPDATE_INVENTORY_DURABILITY") Advance(1)
local repair, seal = _G.DaylightEssentialsRepairReminder, nil
for _, k in ipairs(UIParent.__kids) do if k.__name and k.__name:find("Seal") then seal = k end end
local function fmt(n) return n and string.format("%.1f", n) or "nil" end
-- Clear: the upper line's bottom is above the lower line's top, and they share the screen's middle.
local function clear(upper, lower)
	local b, t = upper:GetBottom(), lower:GetTop()
	return b and t and b > t, "bottom " .. fmt(b) .. " / top " .. fmt(t)
end
check("Seal Missing shows", seal ~= nil and seal:IsShown() == true)
check("Repair: 10% shows", repair ~= nil and repair:IsShown() == true)

for _, size in ipairs({ 1, 2 }) do
	D:Set(ADDON, "sealReminder.scale", size)
	D:Set(ADDON, "repairReminder.scale", size)
	Advance(1)
	check("Size " .. size .. ": both still shown", seal:IsShown() and repair:IsShown())
	check("Size " .. size .. ": the Repair line is " .. fmt(30 * size) .. " px tall", math.abs(repair:GetHeight() - 30 * size) < 0.5, fmt(repair:GetHeight()))
	local ok, d = clear(seal, repair)
	check("Size " .. size .. ": Seal Missing sits above Repair, a gap between", ok, d)
end
-- Mixed: Repair at the largest Size under a Size 1 seal line, and the other way round.
D:Set(ADDON, "sealReminder.scale", 1) D:Set(ADDON, "repairReminder.scale", 2) Advance(1)
check("Seal Size 1, Repair Size 2: still clear", (clear(seal, repair)))
D:Set(ADDON, "sealReminder.scale", 2) D:Set(ADDON, "repairReminder.scale", 1) Advance(1)
check("Seal Size 2, Repair Size 1: still clear", (clear(seal, repair)))

-- Pet Reminder's sample (frames unlocked) stands where Seal's does.
D:Set(ADDON, "petReminder.enabled", true)
D:Set(ADDON, "petReminder.scale", 2)
D:Set(ADDON, "repairReminder.scale", 2)
D.Movers.Unlock() Advance(1)
local pet = _G.DaylightEssentialsPetReminder
if not pet then for _, k in ipairs(UIParent.__kids) do if k.__name and k.__name:find("PetRem") then pet = k end end end
check("unlocked: the Pet Reminder sample shows", pet ~= nil and pet:IsShown() == true)
if pet then
	local ok, d = clear(pet, repair)
	check("Size 2: the Pet Reminder sample sits above Repair, a gap between", ok, d)
end
D.Movers.Lock() Advance(1)

-- A Repair Reminder the player moved stays where it was put, at any Size.
local KEY = "plugin." .. ADDON .. ".repairReminder"
D.DB.Positions()[KEY] = { 300, -200 }
D.Movers.Apply(KEY) Advance(1)
local function centre()
	local x, y = repair:GetCenter()
	return x and (x - UIParent:GetWidth() / 2), y and (y - UIParent:GetHeight() / 2)
end
local x, y = centre()
check("moved Repair Reminder stands where it was put (300, -200)", x and math.abs(x - 300) < 1 and math.abs(y + 200) < 1, fmt(x) .. ", " .. fmt(y))
D:Set(ADDON, "repairReminder.scale", 1) Advance(1)
x, y = centre()
check("... and stays there at Size 1", x and math.abs(x - 300) < 1 and math.abs(y + 200) < 1, fmt(x) .. ", " .. fmt(y))
D.DB.Positions()[KEY] = nil
D.Movers.Apply(KEY) Advance(1)

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
