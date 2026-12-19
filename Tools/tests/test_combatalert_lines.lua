-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Combat Alert's three new lines, each off to start: with all three off nothing new shows. On:
--   No Target: a fight starting with no target shows "No Target" (after "+ Combat"); losing the
--     target mid-fight shows it again; out of a fight, never.
--   Group Member Died: party2 dying (UNIT_HEALTH, UnitIsDead) shows "Brann died" once, not again on
--     the next health event; alive and dead again: shown again. A feigning hunter: nothing. UNIT_DIED
--     with party3's GUID: "Kara died".
--   Aggro: in a party without the Tank role, UNIT_THREAT_SITUATION_UPDATE for the player with status
--     3 shows "Aggro" once; as Tank, nothing; solo, nothing; a secret status says nothing.
-- The three rows show on Daylight UI's real options window.
--[==[before
GROUPED = false
DEAD = {}
FEIGN = {}
GUIDS = { party1 = "Player-1-0000000A", party2 = "Player-1-0000000B", party3 = "Player-1-0000000C" }
PNAMES = { party1 = "Ayla", party2 = "Brann", party3 = "Kara" }
ROLE = "DAMAGER"
THREAT = 0
SECRET_THREAT = false
IsInGroup = function() return GROUPED end
IsInRaid = function() return false end
local guid, name = UnitGUID, UnitName
UnitGUID = function(u) if GUIDS[u] and GROUPED then return GUIDS[u] end return guid(u) end
UnitName = function(u) if PNAMES[u] and GROUPED then return PNAMES[u] end return name(u) end
UnitIsDead = function(u) return DEAD[u] == true end
UnitIsFeignDeath = function(u) return FEIGN[u] == true end
UnitIsUnit = function(a, b) return a == b end
UnitGroupRolesAssigned = function() return ROLE end
UnitThreatSituation = function() if SECRET_THREAT then return SECRET end return THREAT end
SECRET = setmetatable({}, {})
issecretvalue = function(v) return v == SECRET end
]==]
Login() Advance(2)
local D = DaylightUI
local ns = NSOF.DaylightEssentials
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local errBefore = #ERRORS
local f = _G.DaylightEssentialsCombatAlert
-- Every line the alert showed, in order (its text as each was shown).
SHOWN = {}
do
	local body = f.__kids[1]
	local fs
	for _, r in ipairs(body.__regions or {}) do if r.SetText then fs = r end end
	local set = fs.SetText
	fs.SetText = function(self, t) SHOWN[#SHOWN + 1] = t return set(self, t) end
end
local function saw(t) for _, s in ipairs(SHOWN) do if s == t then return true end end return false end
local function count(t) local n = 0 for _, s in ipairs(SHOWN) do if s == t then n = n + 1 end end return n end

for _, k in ipairs({ "noTarget", "died", "aggro" }) do
	check(k .. " is off to start (its default)", D:Get("DaylightEssentials", "combatAlert." .. k) == false)
end
-- All three off: a fight with no target, a death, aggro: only "+ Combat".
GROUPED = true
HAS_TARGET = false
COMBAT = true Fire("PLAYER_REGEN_DISABLED") Advance(3)
DEAD.party2 = true Fire("UNIT_HEALTH", "party2") Advance(3)
THREAT = 3 Fire("UNIT_THREAT_SITUATION_UPDATE", "player") Advance(3)
check("all off: only '+ Combat' shows", saw("+ Combat") and not saw("No Target") and not saw("Brann died") and not saw("Aggro"),
	table.concat(SHOWN, ", "))
COMBAT = false Fire("PLAYER_REGEN_ENABLED") Advance(3)
DEAD.party2 = nil THREAT = 0
Fire("UNIT_HEALTH", "party2") Fire("UNIT_THREAT_SITUATION_UPDATE", "player") Advance(1)

-- No Target.
D:Set("DaylightEssentials", "combatAlert.noTarget", true) Advance(0.5)
SHOWN = {}
COMBAT = true Fire("PLAYER_REGEN_DISABLED") Advance(4)
check("a fight starts with no target: '+ Combat' then 'No Target'", SHOWN[1] == "+ Combat" and saw("No Target"), table.concat(SHOWN, ", "))
HAS_TARGET = true Fire("PLAYER_TARGET_CHANGED") Advance(2)
HAS_TARGET = false Fire("PLAYER_TARGET_CHANGED") Advance(3)
check("the target lost mid-fight: 'No Target' again", count("No Target") == 2, count("No Target"))
COMBAT = false Fire("PLAYER_REGEN_ENABLED") Advance(3)
SHOWN = {}
HAS_TARGET = true Fire("PLAYER_TARGET_CHANGED") HAS_TARGET = false Fire("PLAYER_TARGET_CHANGED") Advance(3)
check("out of a fight: never", not saw("No Target"), table.concat(SHOWN, ", "))

-- Group Member Died.
D:Set("DaylightEssentials", "combatAlert.died", true) Advance(0.5)
SHOWN = {}
DEAD.party2 = true Fire("UNIT_HEALTH", "party2") Advance(2)
check("party2 dies: 'Brann died'", saw("Brann died"), table.concat(SHOWN, ", "))
Fire("UNIT_HEALTH", "party2") Advance(2)
check("... once, not on the next health event", count("Brann died") == 1, count("Brann died"))
DEAD.party2 = nil Fire("UNIT_HEALTH", "party2") Advance(1)
DEAD.party2 = true Fire("UNIT_HEALTH", "party2") Advance(2)
check("alive, then dead again: said again", count("Brann died") == 2, count("Brann died"))
DEAD.party1, FEIGN.party1 = true, true Fire("UNIT_HEALTH", "party1") Advance(2)
check("a hunter feigning death: nothing", not saw("Ayla died"))
DEAD.party3 = true Fire("UNIT_DIED", GUIDS.party3) Advance(2)
check("UNIT_DIED with party3's GUID: 'Kara died'", saw("Kara died"), table.concat(SHOWN, ", "))
Fire("UNIT_HEALTH", "player") Advance(1)
check("the player's own health event: no line for anyone else", count("Kara died") == 1)

-- Aggro.
D:Set("DaylightEssentials", "combatAlert.aggro", true) Advance(0.5)
SHOWN = {}
THREAT = 3 Fire("UNIT_THREAT_SITUATION_UPDATE", "player") Advance(2)
check("in a party, damage role, the mob turns on the player: 'Aggro'", saw("Aggro"), table.concat(SHOWN, ", "))
Fire("UNIT_THREAT_SITUATION_UPDATE", "player") Advance(2)
check("... once while it lasts", count("Aggro") == 1, count("Aggro"))
THREAT = 0 Fire("UNIT_THREAT_SITUATION_UPDATE", "player") Advance(0.5)
ROLE = "TANK" THREAT = 3 Fire("UNIT_THREAT_SITUATION_UPDATE", "player") Advance(2)
check("as Tank: nothing", count("Aggro") == 1, count("Aggro"))
-- (No role set, owner 2026-12-15: the line still fires, for the real tank too.)
ROLE, THREAT = "NONE", 0 Fire("UNIT_THREAT_SITUATION_UPDATE", "player") Advance(0.5)
THREAT = 3 Fire("UNIT_THREAT_SITUATION_UPDATE", "player") Advance(2)
check("no role set: 'Aggro' (the real tank too)", count("Aggro") == 2, count("Aggro"))
ROLE, THREAT = "DAMAGER", 0 Fire("UNIT_THREAT_SITUATION_UPDATE", "player") Advance(0.5)
GROUPED = false THREAT = 3 Fire("UNIT_THREAT_SITUATION_UPDATE", "player") Advance(2)
check("solo: nothing", count("Aggro") == 2, count("Aggro"))
GROUPED, THREAT = true, 0 Fire("UNIT_THREAT_SITUATION_UPDATE", "player") Advance(0.5)
SECRET_THREAT = true Fire("UNIT_THREAT_SITUATION_UPDATE", "player") Advance(2)
check("a secret status: nothing", count("Aggro") == 2, count("Aggro"))
SECRET_THREAT = false

-- The rows on Daylight UI's real options window.
local function Row(root, want)
	local seen = {}
	local function walk(fr)
		if seen[fr] then return nil end
		seen[fr] = true
		for _, r in ipairs({ fr:GetRegions() }) do
			if r.GetText and r:IsVisible() and r:GetText() == want then return fr end
		end
		for _, c in ipairs({ fr:GetChildren() }) do
			if c:IsVisible() then
				local a = walk(c)
				if a then return a end
			end
		end
	end
	return walk(root)
end
ns.Host.OpenOptions("combatAlert") Advance(1.5)
local win = _G.DaylightUIOptions
check("the Combat Alert page is open", win ~= nil and win:IsVisible())
for _, want in ipairs({ "More Lines", "No Target", "Group Member Died", "Aggro" }) do
	local row = win and Row(win, want)
	check("shown row '" .. want .. "'", row ~= nil and row:IsVisible())
end
D.OptionsPanel.Toggle() Advance(1)

local errs = {} for i = errBefore + 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
