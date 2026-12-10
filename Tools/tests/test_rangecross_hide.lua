-- class: DRUID
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Range Cross: a bar hidden or shown AFTER the slots were found, with no slot, page or form change
-- (T1-C). The button holding the slot hides: the spell is now on a hidden bar alone, so the page
-- names that, the movement events go on and stopping in range repaints. Shown again: back to the
-- plain status, events off. In a fight the buttons' OnShow/OnHide aren't hooked (protected
-- frames): that waits for the fight's end.
--[==[before
NAMES = { [5176] = "Wrath" }
C_Spell.GetSpellName = function(id) return NAMES[id] end
ACTIONS = { [3] = 5176 }
HasAction = function(slot) return ACTIONS[slot] ~= nil end
GetActionInfo = function(slot) if ACTIONS[slot] then return "spell", ACTIONS[slot] end end
RANGE = false
C_ActionBar = C_ActionBar or {}
C_ActionBar.IsActionInRange = function(slot)
	if not HAS_TARGET or not ACTIONS[slot] then return nil end
	return RANGE
end
IsActionInRange = C_ActionBar.IsActionInRange
InCombatLockdown = function() return IN_COMBAT == true end
HOOKED_IN_FIGHT = 0
for i = 1, 12 do
	local b = CreateFrame("CheckButton", "ActionButton" .. i, UIParent)
	b.action = i
	b:Show()
	local hook = b.HookScript
	b.HookScript = function(self, ...) if IN_COMBAT then HOOKED_IN_FIGHT = HOOKED_IN_FIGHT + 1 end return hook(self, ...) end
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
local SWITCH = NSOF.DaylightEssentials.defaults.range.on ~= nil and "range.on" or "range.enabled"

D:Set("DaylightEssentials", SWITCH, true) Advance(0.5)
HAS_TARGET = true RANGE = false
Fire("PLAYER_TARGET_CHANGED") Advance(0.1)
check("on shown slot 3: plain status", P.Status():find("action slot 3)", 1, true) ~= nil, P.Status())
check("... movement events off", movingOff())

-- The player hides the bar: nothing about the slots changes.
_G.ActionButton3:Hide() Advance(0.5)
check("bar hidden after the slots were found: the page names the hidden bar",
	P.Status():find("on a hidden bar", 1, true) ~= nil, P.Status())
check("... walking re-reads (movement events on)", movingOn())
RANGE = true Fire("PLAYER_STOPPED_MOVING") Advance(0.1)
check("... stopping in range draws green", shown() and color() == "0.30,0.90,0.40", color())

-- Shown again.
_G.ActionButton3:Show() Advance(0.5)
check("bar shown again: plain status", P.Status():find("action slot 3)", 1, true) ~= nil, P.Status())
check("... movement events off", movingOff())

-- In a fight: the bar hides, but no hook may be added to a protected button now; after the
-- fight the slots are found again.
ACTIONS = { [4] = 5176 }
Fire("ACTIONBAR_SLOT_CHANGED", 3) Advance(0.5)
check("moved to slot 4 (shown)", P.Status():find("action slot 4)", 1, true) ~= nil, P.Status())
IN_COMBAT = true Fire("PLAYER_REGEN_DISABLED") Advance(0.1)
_G.ActionButton4:Hide() Advance(0.5)
check("hidden in a fight: the hook added before the fight still hears it",
	P.Status():find("on a hidden bar", 1, true) ~= nil, P.Status())
-- Still in the fight, the spell goes to slot 5 (never hooked): no hook on a protected button now.
ACTIONS = { [5] = 5176 }
Fire("ACTIONBAR_SLOT_CHANGED", 4) Advance(0.5)
check("no HookScript on a button during a fight", HOOKED_IN_FIGHT == 0, HOOKED_IN_FIGHT)
IN_COMBAT = false Fire("PLAYER_REGEN_ENABLED") Advance(0.5)
_G.ActionButton5:Hide() Advance(0.5)
check("after the fight, slot 5's button hooked: hiding it names the hidden bar",
	P.Status():find("on a hidden bar", 1, true) ~= nil, P.Status())
_G.ActionButton5:Show() Advance(0.5)
check("... shown again: plain status", P.Status():find("action slot 5)", 1, true) ~= nil, P.Status())

-- No polling: nothing of Range Cross runs each frame.
check("no OnUpdate on the cross", f:GetScript("OnUpdate") == nil)

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
