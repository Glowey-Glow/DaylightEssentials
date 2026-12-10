-- class: MAGE
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Range Cross (a mage, Auto: Fireball, rank 5 on action slot 7): with a target out of range the
-- player sees the cross in the out-of-range color; ACTION_RANGE_CHECK_UPDATE for slot 7 turns it to
-- the in-range color (another slot's is ignored); Hide While in Range hides it; Only in a Fight
-- hides it out of one. Daylight UI's own repaint of the button on slot 7 (its real paint
-- dispatch) updates the cross. No target: hidden. Fireball off every bar: hidden, and the page says to put Fireball on a bar. A secret answer is drawn without
-- comparing (SetVertexColorFromBoolean). EnableActionRangeCheck / EnableSpellRangeCheck are never
-- called. The page passes Daylight UI's validation with every row. Off to start (1.18.2), and
-- the cross's own color and alpha live on a holder inside the body: Daylight UI's fade of the body
-- (here set to 0.3) is never overwritten by a draw.
--[==[before
NAMES = { [133] = "Fireball", [10148] = "Fireball", [116] = "Frostbolt", [5019] = "Shoot" }
C_Spell.GetSpellName = function(id) return NAMES[id] end
ACTIONS = { [7] = 10148 }
HasAction = function(slot) return ACTIONS[slot] ~= nil end
GetActionInfo = function(slot) if ACTIONS[slot] then return "spell", ACTIONS[slot] end end
RANGE = nil
C_ActionBar = C_ActionBar or {}
C_ActionBar.IsActionInRange = function(slot) if not HAS_TARGET or not ACTIONS[slot] then return nil end return RANGE end
IsActionInRange = C_ActionBar.IsActionInRange
ENABLES = 0
C_ActionBar.EnableActionRangeCheck = function() ENABLES = ENABLES + 1 end
C_Spell.EnableSpellRangeCheck = function() ENABLES = ENABLES + 1 end
SECRET = setmetatable({}, { __tostring = function() return "secret" end })
issecretvalue = function(v) return v == SECRET end
IsUsableAction = function() return true, false end
IsAttackAction = function() return false end
IsCurrentAction = function() return false end
IsAutoRepeatAction = function() return false end
]==]
Login() Advance(2)
-- (1.18.2: the parts new in 1.18.0 start off. The test turns its part on, as a player would.)
OFF_AT_START = {}
for _, k in ipairs({ "range" }) do
	OFF_AT_START[k] = DaylightUI:Get("DaylightEssentials", k .. ".enabled")
	DaylightUI:Set("DaylightEssentials", k .. ".enabled", true)
end
Advance(0.5)
local D, O = DaylightUI, DaylightUI.Options
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local f = _G.DaylightEssentialsRangeCross
check("the cross frame exists", f ~= nil)
local body = f and f.__kids[1]
local mark = body and body.__kids[1]
local bar = mark and mark.__regions[1]
local function color() if not bar then return nil end local r, g, b = bar:GetVertexColor() return string.format("%.2f,%.2f,%.2f", r, g, b) end
local function shown() return f ~= nil and f:IsShown() == true end
check("off to start (its default, 1.18.2); turned on here", NSOF.DaylightEssentials.defaults.range.enabled == false
	and OFF_AT_START.range == false and D:Get("DaylightEssentials", "range.enabled") == true)
check("no target yet: hidden", not shown())
HAS_TARGET = true RANGE = false
Fire("PLAYER_TARGET_CHANGED") Advance(0.1)
check("target out of range: the cross shows", shown())
check("... in the out-of-range color (red)", color() == "1.00,0.25,0.25", color())
RANGE = true Fire("ACTION_RANGE_CHECK_UPDATE", 7, true, true) Advance(0.1)
check("slot 7 comes in range: the in-range color (green)", color() == "0.30,0.90,0.40", color())
-- (Daylight UI's fade drives the body's alpha: a draw, in or out of range, never writes it.)
local bodyWrites = 0
local setAlpha = body.SetAlpha
body.SetAlpha = function(self, a) bodyWrites = bodyWrites + 1 return setAlpha(self, a) end
Fire("ACTION_RANGE_CHECK_UPDATE", 7, false, true)
Fire("ACTION_RANGE_CHECK_UPDATE", 7, true, true)
body.SetAlpha = nil
check("a draw leaves the body's alpha (the fade's) alone", bodyWrites == 0, bodyWrites)
Advance(0.1)
Fire("ACTION_RANGE_CHECK_UPDATE", 3, false, true) Advance(0.1)
check("another slot's event is ignored", color() == "0.30,0.90,0.40", color())
D:Set("DaylightEssentials", "range.hideInRange", true) Advance(0.1)
check("Hide While in Range: hidden while in range", not shown())
RANGE = false Fire("ACTION_RANGE_CHECK_UPDATE", 7, false, true) Advance(0.1)
check("... and back when out of range", shown() and color() == "1.00,0.25,0.25", color())
D:Set("DaylightEssentials", "range.hideInRange", false)
D:Set("DaylightEssentials", "range.combatOnly", true) Advance(0.1)
Fire("PLAYER_TARGET_CHANGED") Advance(0.1)
check("Only in a Fight, out of one: hidden", not shown())
COMBAT = true Fire("PLAYER_REGEN_DISABLED") Advance(0.1)
check("... in a fight: shown", shown())
COMBAT = false Fire("PLAYER_REGEN_ENABLED") D:Set("DaylightEssentials", "range.combatOnly", false) Advance(0.1)

-- Daylight UI's real paint dispatch (API.lua Report.Painted -> paintOne -> each me.Paint painter):
-- a repaint of the button on slot 7 reaches the cross, one on another slot doesn't. (Daylight UI's
-- action bars repaint a button when it goes in or out of range: Buttons.lua :488-516 -> Skin.lua
-- UpdateRange -> Skin.Painted :1086-1093. The bars' own skin doesn't build on this stand-in, so the
-- dispatch is driven here with a parts table, the one step the stand-in can't make.)
local R = DaylightUI.APIReport
check("our painter is registered with Daylight UI for action buttons", R.Painting("actionbutton") == true)
R.Parts("actionbutton", function() return {} end)
local fake = CreateFrame("Button", nil, UIParent)
RANGE = true Fire("ACTION_RANGE_CHECK_UPDATE", 7, true, true) Advance(0.1)
check("(green before the repaint)", color() == "0.30,0.90,0.40", color())
RANGE = false
R.Painted("actionbutton", fake, { slot = 7 }) Advance(0.1)
check("Daylight UI repaints slot 7's button, out of range: the cross turns red", color() == "1.00,0.25,0.25", color())
RANGE = true
R.Painted("actionbutton", fake, { slot = 3 }) Advance(0.1)
check("a repaint of another slot's button changes nothing", color() == "1.00,0.25,0.25", color())
R.Painted("actionbutton", fake, { slot = 7 }) Advance(0.1)
check("slot 7's button repainted in range: the cross turns green", color() == "0.30,0.90,0.40", color())

-- A secret answer: drawn from it, never compared.
local fromBool = 0
for _, t in ipairs(mark.__regions) do t.SetVertexColorFromBoolean = function() fromBool = fromBool + 1 end end
Fire("ACTION_RANGE_CHECK_UPDATE", 7, SECRET, true) Advance(0.1)
check("a secret answer: the colors set from it without comparing", fromBool >= 1 and shown(), fromBool)

HAS_TARGET = false Fire("PLAYER_TARGET_CHANGED") Advance(0.1)
check("no target: hidden", not shown())
HAS_TARGET = true
ACTIONS = {} Fire("ACTIONBAR_SLOT_CHANGED", 7) Advance(0.5)
Fire("PLAYER_TARGET_CHANGED") Advance(0.1)
check("Fireball off every bar: hidden", not shown())
local P
for _, part in ipairs(NSOF.DaylightEssentials.parts) do if part.key == "range" then P = part end end
check("the page says to put Fireball on a bar", P.Status():find("Put |cffffd100Fireball|r on an action bar", 1, true) ~= nil, P.Status())
ACTIONS = { [30] = 133 } Fire("ACTIONBAR_SLOT_CHANGED", 30) Advance(0.5)
-- (Slot 30 is on no shown button: the page names the hidden bar, test_rangecross_moving.lua.)
check("rank 1 on slot 30: watched again, on a hidden bar", P.Status():find("Fireball", 1, true) and P.Status():find("hidden bar", 1, true), P.Status())
check("EnableActionRangeCheck / EnableSpellRangeCheck never called by us", ENABLES == 0, ENABLES)

local page
for _, p in O.Pages() do if p.label == "Range Cross" then page = p end end
local bad = {}
if page then O.ValidatePage(page, bad) end
check("the Range Cross page is on Daylight UI's options and validates", page ~= nil and #bad == 0, table.concat(bad, "; "))
local labels = {}
for _, g in ipairs(page and page.groups or {}) do for _, it in ipairs(g.items or {}) do if type(it.label) == "string" then labels[it.label] = it end end end
for _, want in ipairs({ "On", "Range Spell", "Hide While in Range", "Only in a Fight", "Shape", "Size", "In Range", "Out of Range", "Window Position" }) do
	check("row shown: " .. want, labels[want] ~= nil)
end
local values = labels["Range Spell"] and labels["Range Spell"].choices and labels["Range Spell"].choices()
check("Range Spell lists Auto and the mage's spells", values and values.auto == "Auto" and values["133"] == "Fireball" and values["116"] == "Frostbolt")
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
