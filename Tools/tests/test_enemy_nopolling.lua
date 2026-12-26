-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Enemy Nearby without a ticker (the no-live-polling rule; audit COUNTER-OPT-1). Before, a 1 s
-- C_Timer.NewTicker re-read every nameplate, the target and the focus for as long as any enemy
-- player's plate was up, and 60 s after. Now:
-- - an enemy player whose plate stays up for 90 s stays listed and bright (past the 60 s Shown After
--   Out of Sight) with at most a look or two at the plate, and no Enemy Nearby timer runs then;
-- - once the plate goes, the name dims within 12 s, leaves the list after 60 s, and from then on
--   no Enemy Nearby timer is set at all;
-- - a plate whose name can't be read yet ("Unknown") is looked at again at most 5 times after the
--   last event, and listed at once when UNIT_NAME_UPDATE brings its name.
-- All of that with Show Range off, and never a ticker. The one exception, allowed by the owner: with
-- Show Range on, exactly one ticker of 0.25 s, only while the list is seen and a listed name has a live
-- unit; canceled when the plate goes, the list is hidden, or the switch or the part is turned off. No
-- C_Timer.After of its own, and still no look at the plate's name.
--[==[before
UNKNOWNOBJECT = "Unknown"
PLATES = {}
LOOKS = {}
local exists, name, level, class = UnitExists, UnitName, UnitLevel, UnitClass
UnitExists = function(u) if PLATES[u] then return true end return exists(u) end
UnitName = function(u)
	if PLATES[u] then
		LOOKS[u] = (LOOKS[u] or 0) + 1
		return PLATES[u].name, nil
	end
	return name(u)
end
UnitLevel = function(u) if PLATES[u] then return PLATES[u].level end return level(u) end
UnitClass = function(u) if PLATES[u] then return "Rogue", "ROGUE" end return class(u) end
UnitIsPlayer = function(u) return u == "player" or PLATES[u] ~= nil end
UnitIsUnit = function(a, b) return a == b end
UnitCanAttack = function(_, u) return PLATES[u] ~= nil end
UnitIsFriend = function() return false end
UnitIsEnemy = function(_, u) return PLATES[u] ~= nil end
GetGuildInfo = function() return nil end
-- Enemy Nearby's own timers (the callback's file), counted.
TIMERS = 0
local after = C_Timer.After
C_Timer.After = function(s, fn)
	local info = debug.getinfo(fn, "S")
	if info and tostring(info.source):find("EnemyNearby", 1, true) then TIMERS = TIMERS + 1 end
	return after(s, fn)
end
-- Its tickers: how many were ever made (TICKERS), how many run now (RUNNING), the last one's seconds.
TICKERS, RUNNING, EVERY = 0, 0, nil
local ticker = C_Timer.NewTicker
C_Timer.NewTicker = function(s, fn, n)
	local info = debug.getinfo(fn, "S")
	local real = ticker(s, fn, n)
	if not (info and tostring(info.source):find("EnemyNearby", 1, true)) then return real end
	TICKERS, RUNNING, EVERY = TICKERS + 1, RUNNING + 1, s
	local on = true
	return { Cancel = function()
		if on then on, RUNNING = false, RUNNING - 1 end
		return real:Cancel()
	end }
end
-- Its range questions, counted (level 3: past this function and the pcall it is asked through). Other
-- files get the answer they got before.
ASKED = 0
C_Spell = C_Spell or {}
local inRange = C_Spell.IsSpellInRange
C_Spell.IsSpellInRange = function(...)
	local info = debug.getinfo(3, "S")
	if info and tostring(info.source):find("EnemyNearby", 1, true) then
		ASKED = ASKED + 1
		return true
	end
	if inRange then return inRange(...) end
	return true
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
check("Enemy Nearby is on (its default), Shown After Out of Sight 60 s",
	D:Get(E, "enemyNearby.enabled") == true and D:Get(E, "enemyNearby.keep") == 60)
check("Show Range is on (its default), and no ticker runs with nobody listed",
	D:Get(E, "enemyNearby.range") == true and TICKERS == 0, TICKERS)
-- (Off for everything up to the last part.)
D:Set(E, "enemyNearby.range", false) Advance(1)
local list = _G.DaylightEssentialsEnemyNearby
local function Row(key)
	for _, c in ipairs({ list.__kids[1]:GetChildren() }) do
		if c.key == key and c:IsShown() then return c end
	end
end
local function Listed(key) return list:IsVisible() and Row(key) ~= nil end

-- An enemy player's plate stays up for 90 s.
PLATES.nameplate1 = { name = "Shadowstep", level = 60 }
Fire("NAME_PLATE_UNIT_ADDED", "nameplate1") Advance(1)
check("the player is listed", Listed("shadowstep"))
local looks0, timers0 = LOOKS.nameplate1 or 0, TIMERS
Advance(90)
check("in sight for 90 s: still listed", Listed("shadowstep"))
local row = Row("shadowstep")
check("... and bright", row and row:GetAlpha() == 1, row and row:GetAlpha())
check("... with no look at the plate meanwhile (was one a second)", (LOOKS.nameplate1 or 0) - looks0 <= 1,
	(LOOKS.nameplate1 or 0) - looks0)
check("... and no Enemy Nearby timer meanwhile", TIMERS - timers0 == 0 and TICKERS == 0,
	(TIMERS - timers0) .. " timers, " .. TICKERS .. " tickers")

-- The plate goes.
Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1") PLATES.nameplate1 = nil
Advance(12)
row = Row("shadowstep")
check("out of sight 12 s: dimmed", row and row:GetAlpha() < 1, row and row:GetAlpha())
-- (Back before it left the list: bright at once, with no timer asking for it. Then gone again.)
PLATES.nameplate1 = { name = "Shadowstep", level = 60 }
Fire("NAME_PLATE_UNIT_ADDED", "nameplate1") Advance(1)
row = Row("shadowstep")
check("back in sight: bright again", row and row:GetAlpha() == 1, row and row:GetAlpha())
Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1") PLATES.nameplate1 = nil
timers0 = TIMERS
Advance(12)
Advance(50)
check("out of sight 62 s: off the list", not Listed("shadowstep"))
local fading = TIMERS - timers0
check("fading and leaving took a bounded number of timers", fading > 0 and fading <= 20, fading)
timers0 = TIMERS
Advance(120)
check("with nobody listed: no Enemy Nearby timer at all", TIMERS - timers0 == 0, TIMERS - timers0)

-- A plate not readable yet.
PLATES.nameplate2 = { name = "Unknown", level = 58 }
Fire("NAME_PLATE_UNIT_ADDED", "nameplate2") Advance(30)
local looks = LOOKS.nameplate2 or 0
check("a name not readable yet: looked at again 5 times at most", looks >= 2 and looks <= 6, looks)
timers0 = TIMERS
Advance(30)
check("... then left until an event", (LOOKS.nameplate2 or 0) == looks and TIMERS == timers0,
	(LOOKS.nameplate2 or 0) - looks)
PLATES.nameplate2.name = "Frostweaver"
Fire("UNIT_NAME_UPDATE", "nameplate2") Advance(0.5)
check("its name comes (UNIT_NAME_UPDATE): listed", Listed("frostweaver"))
check("Show Range off all along: never a ticker, never a range question", TICKERS == 0 and ASKED == 0,
	TICKERS .. " tickers, " .. ASKED .. " questions")

-- Show Range on.
Advance(6)   -- (past the timer a newly listed name leaves)
-- (Whatever the class, it knows its attacks.)
NSOF.DaylightEssentials.SpellKnown = function() return true end
D:Set(E, "enemyNearby.range", true) Advance(1)
check("Show Range on, a listed name in sight: one ticker", TICKERS == 1 and RUNNING == 1,
	TICKERS .. " made, " .. RUNNING .. " running")
check("... of 0.25 s", EVERY == 0.25, EVERY)
looks0, timers0 = LOOKS.nameplate2 or 0, TIMERS
local asked = ASKED
check("... and it asks", asked > 0, asked)
Advance(90)
check("... again and again", ASKED > asked, ASKED - asked)
check("in sight for 90 s more: still that one ticker", TICKERS == 1 and RUNNING == 1, TICKERS .. " made, " .. RUNNING .. " running")
check("... no other Enemy Nearby timer", TIMERS - timers0 == 0, TIMERS - timers0)
check("... and no look at the plate's name", (LOOKS.nameplate2 or 0) - looks0 <= 1, (LOOKS.nameplate2 or 0) - looks0)
-- (A second name in sight: the same ticker asks for both.)
PLATES.nameplate3 = { name = "Ironhide", level = 60 }
Fire("NAME_PLATE_UNIT_ADDED", "nameplate3") Advance(1)
check("two names in sight: one ticker for both", Listed("ironhide") and TICKERS == 1 and RUNNING == 1, TICKERS .. " made, " .. RUNNING .. " running")
Fire("NAME_PLATE_UNIT_REMOVED", "nameplate3") PLATES.nameplate3 = nil
Advance(0.5)
check("one of them gone: it still runs", TICKERS == 1 and RUNNING == 1, TICKERS .. " made, " .. RUNNING .. " running")

-- The list hidden, then back.
list:Hide()
check("the list hidden: canceled", RUNNING == 0, RUNNING)
asked = ASKED
Advance(3)   -- (less than the 5 s after which the gone name's first dimming draws, and shows, the list)
check("... and nothing is asked meanwhile", RUNNING == 0 and ASKED == asked, ASKED - asked)
list:Show() Advance(0.5)
check("the list back: one ticker again", TICKERS == 2 and RUNNING == 1, TICKERS .. " made, " .. RUNNING .. " running")

-- No live unit: the name is still listed, with nothing to ask.
Fire("NAME_PLATE_UNIT_REMOVED", "nameplate2") PLATES.nameplate2 = nil
check("its plate gone: canceled at once", RUNNING == 0, RUNNING)
asked = ASKED
Advance(5)
check("... still listed, no ticker, nothing asked", Listed("frostweaver") and RUNNING == 0 and ASKED == asked,
	RUNNING .. " running, " .. (ASKED - asked) .. " questions")

-- The switch, then the whole part, turned off with a name in sight.
PLATES.nameplate2 = { name = "Frostweaver", level = 58 }
Fire("NAME_PLATE_UNIT_ADDED", "nameplate2") Advance(1)
check("its plate back: one ticker", RUNNING == 1, RUNNING)
D:Set(E, "enemyNearby.range", false) Advance(0.5)
check("Show Range turned off: canceled", RUNNING == 0, RUNNING)
D:Set(E, "enemyNearby.range", true) Advance(0.5)
check("on again: one ticker", RUNNING == 1, RUNNING)
D:Set(E, "enemyNearby.enabled", false) Advance(0.5)
check("Enemy Nearby turned off: canceled", RUNNING == 0, RUNNING)

local errs = {} for i = errBefore + 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
