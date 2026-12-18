-- class: WARLOCK
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Buff Manners' 1.5 s look is capped (the no-live-polling rule; audit OPT-B-4). Before, it ran for
-- as long as a prompt showed someone or a warlock kept moving: a warlock running for two minutes
-- got a look every 1.5 s the whole time (80). Now it runs 20 looks at most after the game's last
-- word, then rests until the next event (here PLAYER_STARTED_MOVING), which allows 20 more.
--[==[before
-- Buff Manners' own repeating looks (the ticker's callback's file), counted as they run.
LOOKS = 0
local ticker = C_Timer.NewTicker
C_Timer.NewTicker = function(s, fn, n)
	local info = debug.getinfo(fn, "S")
	if info and tostring(info.source):find("BuffManners", 1, true) then
		local inner = fn
		fn = function(...) LOOKS = LOOKS + 1 return inner(...) end
	end
	return ticker(s, fn, n)
end
IsPlayerMoving = function() return MOVING == true end
IsSwimming = function() return false end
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
check("Buff Manners is on (its default)", D:Get(E, "buffManners.enabled") == true)
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
Advance(1)

-- A warlock starts running and keeps running for two minutes: no other word from the game.
local before = LOOKS
MOVING = true
Fire("PLAYER_STARTED_MOVING") Advance(120)
local first = LOOKS - before
check("two minutes on the move: looked at, 20 looks at most", first >= 1 and first <= 21, first)
before = LOOKS
Advance(60)
check("... then it rests (no look with no word from the game)", LOOKS == before, LOOKS - before)

-- The game says something (a stop and a new start): looks again, capped again.
MOVING = false
Fire("PLAYER_STOPPED_MOVING") Advance(0.5)
MOVING = true
Fire("PLAYER_STARTED_MOVING") Advance(120)
local second = LOOKS - before
check("after the next event: looks again, 20 at most", second >= 1 and second <= 21, second)

local errs = {} for i = errBefore + 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
