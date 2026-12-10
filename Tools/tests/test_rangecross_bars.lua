-- class: DRUID
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Range Cross follows the bar that's shown. The game sends ACTION_RANGE_CHECK_UPDATE only for slots
-- on its shown buttons (Forever's ActionButton.lua :1180-1195 OnShow / OnHide register and drop the
-- slot's range check), so the stand-in's IsActionInRange answers only for a slot on a shown button.
-- A druid (Auto: Wrath) with Wrath on slot 1 (caster bar) and slot 73 (cat form's bar), the game's
-- main bar's buttons showing one or the other:
--   * caster form: slot 1 watched, the cross red out of range;
--   * cat form (ActionButton1 now holds slot 73; UPDATE_SHAPESHIFT_FORM, or UPDATE_BONUS_ACTIONBAR):
--     slot 73 watched, its answer drawn, the page names slot 73;
--   * Wrath also on slot 13 (page 2) only: ACTIONBAR_PAGE_CHANGED to page 2 watches slot 13.
--   * A slot on a hidden bar alone still counts when it has an answer (the first answer of any slot).
--[==[before
NAMES = { [5176] = "Wrath", [1082] = "Claw" }
C_Spell.GetSpellName = function(id) return NAMES[id] end
ACTIONS = { [1] = 5176, [73] = 5176 }
HasAction = function(slot) return ACTIONS[slot] ~= nil end
GetActionInfo = function(slot) if ACTIONS[slot] then return "spell", ACTIONS[slot] end end
-- (Only slots on a shown game button answer: the stand-in for the game's range checks.)
SHOWN_SLOTS = function()
	local on = {}
	for i = 1, 12 do
		local b = rawget(_G, "ActionButton" .. i)
		if b and b.action and b:IsVisible() then on[b.action] = true end
	end
	return on
end
RANGE = false
HAS_TARGET = true
C_ActionBar = C_ActionBar or {}
C_ActionBar.IsActionInRange = function(slot)
	if not HAS_TARGET or not ACTIONS[slot] or not SHOWN_SLOTS()[slot] then return nil end
	return RANGE
end
IsActionInRange = C_ActionBar.IsActionInRange
-- The game's main bar: twelve shown buttons on page 1 (slots 1-12).
for i = 1, 12 do
	local b = CreateFrame("CheckButton", "ActionButton" .. i, UIParent)
	b.action = i
	b:Show()
end
]==]
Login() Advance(2)
-- (1.18.2: the parts new in 1.18.0 start off. The test turns its part on, as a player would.)
OFF_AT_START = {}
for _, k in ipairs({ "range" }) do
	OFF_AT_START[k] = DaylightUI:Get("DaylightEssentials", k .. ".enabled")
	DaylightUI:Set("DaylightEssentials", k .. ".enabled", true)
end
Advance(0.5)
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
local P
for _, part in ipairs(NSOF.DaylightEssentials.parts) do if part.key == "range" then P = part end end
local function Bar(first)
	for i = 1, 12 do _G["ActionButton" .. i].action = first + i - 1 end
end

Fire("PLAYER_TARGET_CHANGED") Advance(0.1)
check("caster form: slot 1 watched", P.Status():find("action slot 1)", 1, true) ~= nil, P.Status())
check("... target out of range: the cross shows red", shown() and color() == "1.00,0.25,0.25", color())

-- Cat form: the main bar's buttons now hold slots 73-84; slot 1 is on no shown button.
Bar(73)
Fire("UPDATE_SHAPESHIFT_FORM") Advance(0.5)
check("cat form (UPDATE_SHAPESHIFT_FORM): slot 73 watched", P.Status():find("action slot 73)", 1, true) ~= nil, P.Status())
RANGE = true Fire("PLAYER_TARGET_CHANGED") Advance(0.1)
check("... its answer drawn: in range, green", shown() and color() == "0.30,0.90,0.40", color())
RANGE = false Fire("ACTION_RANGE_CHECK_UPDATE", 73, false, true) Advance(0.1)
check("... the game's event for slot 73: red", shown() and color() == "1.00,0.25,0.25", color())

-- Back to caster form through the bonus bar's event alone.
Bar(1)
Fire("UPDATE_BONUS_ACTIONBAR") Advance(0.5)
check("caster again (UPDATE_BONUS_ACTIONBAR): slot 1 watched", P.Status():find("action slot 1)", 1, true) ~= nil, P.Status())

-- Wrath only on page 2's slot 13 (and the cat bar): page 2 shown.
ACTIONS = { [13] = 5176, [73] = 5176 }
Fire("ACTIONBAR_SLOT_CHANGED", 1) Advance(0.5)
Bar(13)
Fire("ACTIONBAR_PAGE_CHANGED") Advance(0.5)
check("page 2 (ACTIONBAR_PAGE_CHANGED): slot 13 watched", P.Status():find("action slot 13)", 1, true) ~= nil, P.Status())
RANGE = true Fire("PLAYER_TARGET_CHANGED") Advance(0.1)
check("... its answer drawn: green", shown() and color() == "0.30,0.90,0.40", color())

-- A slot on no shown button: the first answer of any slot counts (the game may answer it).
local ask = C_ActionBar.IsActionInRange
C_ActionBar.IsActionInRange = function(slot) if slot == 73 then return false end return nil end
IsActionInRange = C_ActionBar.IsActionInRange
Fire("PLAYER_TARGET_CHANGED") Advance(0.1)
check("only the hidden slot answers: its answer drawn (red)", shown() and color() == "1.00,0.25,0.25", color())
C_ActionBar.IsActionInRange = ask IsActionInRange = ask

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
