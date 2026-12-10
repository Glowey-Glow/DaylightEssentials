-- class: DRUID
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Range Cross with the spell only on a hidden bar (O4, D14). A slot on no shown button gets no
-- ACTION_RANGE_CHECK_UPDATE and no Daylight UI repaint, so the cross is read again when the player
-- starts or stops moving (PLAYER_STARTED_MOVING / PLAYER_STOPPED_MOVING), registered only while:
-- Range Cross is on, the spell is on a hidden bar alone, and there is a target. The page says so.
--   * Wrath on slot 1, the game's shown main bar: the two events are not registered; plain status.
--   * Wrath only on slot 25 (no shown button): with a target, both registered; the answer flips
--     while walking, and stopping draws the new color; the page names the hidden bar.
--   * No target: unregistered. Range Cross off: unregistered.
--   * Wrath back on a shown slot: unregistered.
--[==[before
NAMES = { [5176] = "Wrath", [1082] = "Claw" }
C_Spell.GetSpellName = function(id) return NAMES[id] end
ACTIONS = { [1] = 5176 }
HasAction = function(slot) return ACTIONS[slot] ~= nil end
GetActionInfo = function(slot) if ACTIONS[slot] then return "spell", ACTIONS[slot] end end
RANGE = false
C_ActionBar = C_ActionBar or {}
-- (The stand-in answers any slot holding the spell: whether the game answers a slot whose check is
-- off is the in-game question this test can't settle.)
C_ActionBar.IsActionInRange = function(slot)
	if not HAS_TARGET or not ACTIONS[slot] then return nil end
	return RANGE
end
IsActionInRange = C_ActionBar.IsActionInRange
for i = 1, 12 do
	local b = CreateFrame("CheckButton", "ActionButton" .. i, UIParent)
	b.action = i
	b:Show()
end
]==]
Login() Advance(2)
local D = DaylightUI
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local f = _G.DaylightEssentialsRangeCross
local mark = f and f.__kids[1] and f.__kids[1].__kids[1]
local bar = mark and mark.__regions[1]
local function color() if not bar then return nil end local r, g, b = bar:GetVertexColor() return string.format("%.2f,%.2f,%.2f", r, g, b) end
local function shown() return f ~= nil and f:IsShown() == true end
local function reg(e) return f ~= nil and f:IsEventRegistered(e) == true end
local function movingOn() return reg("PLAYER_STARTED_MOVING") and reg("PLAYER_STOPPED_MOVING") end
local function movingOff() return not reg("PLAYER_STARTED_MOVING") and not reg("PLAYER_STOPPED_MOVING") end
local P
for _, part in ipairs(NSOF.DaylightEssentials.parts) do if part.key == "range" then P = part end end
-- (The two limit lines' rows on the page: shown or hidden, by the row's own hidden().)
local function Limits()
	local got = {}
	for _, g in ipairs(P.page.groups) do
		for _, item in ipairs(g.items) do
			if item.type == "text" and (item.label == "Updates on target change and when starting or stopping moving."
				or item.label == "A target moving while the player stands still isn't followed.") then
				got[#got + 1] = (item.hidden and item.hidden()) and "hidden" or "shown"
			end
		end
	end
	return table.concat(got, ",")
end

D:Set("DaylightEssentials", "range.on", true) Advance(0.5)
HAS_TARGET = true
Fire("PLAYER_TARGET_CHANGED") Advance(0.1)
check("shown slot 1: watched, plain status", P.Status():find("action slot 1)", 1, true) ~= nil, P.Status())
check("... no limit lines", Limits() == "hidden,hidden", Limits())
check("... the movement events are not registered", movingOff())

-- Wrath moves to slot 25 only: no shown button holds it.
ACTIONS = { [25] = 5176 }
Fire("ACTIONBAR_SLOT_CHANGED", 1) Advance(0.5)
check("hidden slot 25 alone: the page names the hidden bar",
	P.Status():find("on a hidden bar.", 1, true) ~= nil, P.Status())
check("... and shows both limit lines (start or stop moving; a target moving while standing isn't followed)",
	Limits() == "shown,shown", Limits())
check("... with a target, both movement events registered", movingOn())
RANGE = false Fire("PLAYER_TARGET_CHANGED") Advance(0.1)
check("... out of range: red", shown() and color() == "1.00,0.25,0.25", color())
-- The player walks into range; nothing else fires until they stop.
RANGE = true
Fire("PLAYER_STOPPED_MOVING") Advance(0.1)
check("stopped moving in range: green", shown() and color() == "0.30,0.90,0.40", color())
RANGE = false
Fire("PLAYER_STARTED_MOVING") Advance(0.1)
check("started moving out of range: red", shown() and color() == "1.00,0.25,0.25", color())

HAS_TARGET = false Fire("PLAYER_TARGET_CHANGED") Advance(0.1)
check("no target: unregistered", movingOff())
HAS_TARGET = true Fire("PLAYER_TARGET_CHANGED") Advance(0.1)
check("a target again: registered", movingOn())

D:Set("DaylightEssentials", "range.on", false) Advance(0.5)
check("Range Cross off: unregistered", movingOff())
D:Set("DaylightEssentials", "range.on", true) Advance(0.5)
check("on again: registered", movingOn())

ACTIONS = { [3] = 5176 }
Fire("ACTIONBAR_SLOT_CHANGED", 25) Advance(0.5)
check("back on shown slot 3: unregistered", movingOff())
check("... plain status", P.Status():find("action slot 3)", 1, true) ~= nil, P.Status())
check("... no limit lines", Limits() == "hidden,hidden", Limits())

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
