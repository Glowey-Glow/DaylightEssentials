-- mods: InfoPanel,Buffs,Chat,UnitFrames
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Healer Mana beside Daylight UI 3.4's own healer mana list (the real DaylightUI_UnitFrames): two
-- lists of the same healers were up together once that one was switched on. Ours steps aside where
-- that one shows (its healerMana.showIn), comes back as it is switched off, and its page says so.
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
Login() Advance(3)
local D = DaylightUI
local E = "DaylightEssentials"
local errBefore = #ERRORS

-- A party (or raid) with one priest who holds the healer role.
local RAID = false
IsInGroup = function() return true end
IsInRaid = function() return RAID end
GetNumGroupMembers = function() return 2 end
local function Them(u) return u == "party1" or (RAID and u == "raid2") end
local function Me(u) return u == "player" or (RAID and u == "raid1") end
UnitExists = function(u) return Them(u) or Me(u) end
UnitGroupRolesAssigned = function(u) return Them(u) and "HEALER" or "DAMAGER" end
UnitIsUnit = function(a, b) return a == b or (Me(a) and Me(b)) end
UnitClass = function(u) if Them(u) then return "Priest", "PRIEST", 5 end return "Warrior", "WARRIOR", 1 end
UnitName = function(u) return Them(u) and "Lift" or "Me" end
UnitIsConnected = function() return true end
UnitIsDeadOrGhost = function() return false end
-- (The game's curve constants, which Daylight UI's list reads the percent through.)
CurveConstants = CurveConstants or { ScaleTo100 = {}, ZeroToOne = {} }
UnitPowerPercent = function() return 80 end

local ours = _G.DaylightEssentialsHealerMana
local function Regroup() Fire("GROUP_ROSTER_UPDATE") Advance(1) end
local function Set(path, v) D:Set("UnitFrames", path, v) Advance(1) end
local HM = D:GetModule("UnitFrames").ns.HealerMana
local function Theirs() return #HM.Healers() > 0 end
local function Note()
	local page = D.Options.GetPage(E .. ".healerMana")
	for _, g in ipairs(page and page.groups or {}) do
		for _, item in ipairs(g.items or {}) do
			if item.type == "text" and tostring(item.label):find("steps aside", 1, true) then return not item.hidden() end
		end
	end
end

check("both lists are there", type(ours) == "table" and type(HM) == "table")
Regroup()
check("Daylight UI's list is off by default on Forever", D.API.GetSetting("UnitFrames", "healerMana.enabled") == false)
check("1. its list off: ours shows the healer", ours:IsShown() == true and not Theirs())
check("1. no note on the page", Note() == false, Note())

Set("healerMana.enabled", true)
check("2. its list on in a party: that one lists the healer", Theirs())
check("2. ours steps aside", ours:IsShown() == false)
check("2. the page says so", Note() == true, Note())

Set("healerMana.showIn", "raid")
check("3. its list in raids only: ours is back in a party", ours:IsShown() == true and not Theirs())
RAID = true Regroup()
check("3. and steps aside in a raid", ours:IsShown() == false and Theirs())
Set("healerMana.showIn", "party")
check("3. its list in parties only: ours in a raid", ours:IsShown() == true and not Theirs())
RAID = false Regroup()

Set("healerMana.showIn", "both")
check("4. both: aside again", ours:IsShown() == false)
Set("healerMana.enabled", false)
check("4. its list off again: ours is back", ours:IsShown() == true)

local errs = {} for i = errBefore + 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
check("no Lua errors", #errs == 0, #errs)
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
