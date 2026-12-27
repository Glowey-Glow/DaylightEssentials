-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Loot Sparkles: the interact key after a fight that ended with a window open (audit 2026-12-26,
-- no. 5). A fight pauses the key (SoftTargetInteract 0). Its end gave the key back only with no NPC,
-- mail or bank window open, and closing that window didn't: the key stayed dead until the next fight.
-- Now the last window closing gives it back. The pause beside a living unit keeps its own rule (4
-- seconds and 5 yards), and nothing is written in a fight or while a window is open.
--[==[before
CV = {}
local get, set = C_CVar.GetCVar, C_CVar.SetCVar
WRITES = {}   -- the key's setting written in a fight or with a window open
OPEN = 0
C_CVar.GetCVar = function(n) if CV[n] ~= nil then return CV[n] end return get(n) end
C_CVar.SetCVar = function(n, v)
	if n == "SoftTargetInteract" and (COMBAT or OPEN > 0) then WRITES[#WRITES + 1] = tostring(v) end
	CV[n] = tostring(v)
	return set(n, v)
end
NEAR = false    -- a living player beside you, picked by the interact key
POS_Y = 0
local exists, player = UnitExists, UnitIsPlayer
UnitExists = function(u) if u == "softinteract" then return NEAR end return exists(u) end
UnitIsPlayer = function(u) if u == "softinteract" then return NEAR end return player(u) end
UnitIsGameObject = function() return false end
UnitIsDead = function() return false end
UnitPosition = function() return POS_Y, 0, 0, 0 end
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
D:Set(E, "lootSparkles.enabled", true)
Advance(8)   -- (past the start wait)
local function Key() return CV.SoftTargetInteract end
-- (As the game: the fight's lockdown begins just after PLAYER_REGEN_DISABLED.)
local function Fight(on)
	if on then
		Fire("PLAYER_REGEN_DISABLED")
		COMBAT = true
	else
		COMBAT = false
		Fire("PLAYER_REGEN_ENABLED")
	end
	Advance(0.5)
end
local MERCHANT, BANKER = 5, 8
local function Window(kind, on)
	if on then
		OPEN = OPEN + 1
		Fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", kind)
	else
		OPEN = OPEN - 1
		Fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", kind)
	end
	Advance(0.5)
end

check("the part on: the interact key works (3)", Key() == "3", Key())
Fight(true)
check("a fight pauses it (0)", Key() == "0", Key())
Window(MERCHANT, true)
Fight(false)
check("the fight ends at a merchant: still paused, no setting is written there", Key() == "0", Key())
Window(BANKER, true)
Window(MERCHANT, false)
check("one of two windows closed: still paused", Key() == "0", Key())
Window(BANKER, false)
check("the last window closed after the fight: the interact key works again", Key() == "3", Key())

-- A fight with no window: as before.
Fight(true) Fight(false)
check("a fight with no window: back at its end", Key() == "3", Key())
Fight(true)
Window(MERCHANT, true) Window(MERCHANT, false)
check("a window opened and closed in the fight: paused until the fight ends", Key() == "0", Key())
Fight(false)
check("... then back", Key() == "3", Key())

-- Beside a living unit (Near Units Too, its default): its own rule, whatever closes.
NEAR = true Fire("PLAYER_SOFT_INTERACT_CHANGED") Advance(0.1)
check("a living player picked: paused", Key() == "0", Key())
NEAR = false Fire("PLAYER_SOFT_INTERACT_CHANGED") Advance(0.1)
Window(MERCHANT, true) Window(MERCHANT, false)
check("a window closed doesn't end that pause", Key() == "0", Key())
Advance(5)
check("nor do 5 seconds on the spot", Key() == "0", Key())
POS_Y = 10 Fire("PLAYER_STOPPED_MOVING") Advance(0.1)
check("10 yards on: the interact key works again", Key() == "3", Key())

-- That pause taken over by a fight, which ends with a window open.
NEAR = true Fire("PLAYER_SOFT_INTERACT_CHANGED") Advance(0.1)
NEAR = false Fire("PLAYER_SOFT_INTERACT_CHANGED") Advance(0.1)
Fight(true)
Window(MERCHANT, true)
Fight(false)
Window(MERCHANT, false)
check("paused beside a unit, then a fight, then a window closed: the interact key works again", Key() == "3", Key())
Fight(true) Fight(false)

-- Pause the Interact Key: Never.
D:Set(E, "lootSparkles.safeCast", "off") Advance(0.5)
Fight(true)
check("Never: a fight pauses nothing", Key() == "3", Key())
Window(MERCHANT, true) Fight(false) Window(MERCHANT, false)
check("... nor does a window after it", Key() == "3", Key())
check("the key's setting was never written in a fight or with a window open", #WRITES == 0, table.concat(WRITES, ", "))

local errs = {} for i = errBefore + 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
