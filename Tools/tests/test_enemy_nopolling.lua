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
TICKERS = 0
local ticker = C_Timer.NewTicker
C_Timer.NewTicker = function(s, fn, n)
	local info = debug.getinfo(fn, "S")
	if info and tostring(info.source):find("EnemyNearby", 1, true) then TICKERS = TICKERS + 1 end
	return ticker(s, fn, n)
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

local errs = {} for i = errBefore + 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
