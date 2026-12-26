-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Casts Left for a class without mana (warrior, rogue), on real Daylight UI: run by the
-- test_castsleft_<class>.lua files (their "-- class:" line), not by itself (no test_ prefix).
-- The player never meets it: no page in Daylight UI's options (nor any castsLeft row on another
-- page, so no Main Spell picker), no unlock-mode line, no window, no number on a bar button even
-- with a tracked spell on it and the saved switches on; the welcome, What's New (1.19.0 only a
-- hidden entry with no lines, no mention in 1.17.0's) and the tour's Window Position point never
-- name it.
local ns = NSOF.DaylightEssentials
local _, CLASS = UnitClass("player")
ACTIONS = { [1] = 116 }   -- (a mage's Frostbolt, tracked, on a bar)
C_ActionBar = { GetSpell = function(slot) return ACTIONS[slot] end }
C_Spell.GetSpellPowerCost = function() return { { type = 0, cost = 100 } } end
local holder = CreateFrame("Frame", "ProbeBarHolder", UIParent)
local btn = CreateFrame("Button", "DaylightUIBar1Button1", holder)
btn.action = 1 btn:SetSize(36, 36)

Login()
Advance(3)
local D = DaylightUI
local O = D.Options
local E = "DaylightEssentials"
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. CLASS .. ": " .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end

check("the class has no mana list", (ns.HasMana and ns.HasMana()) == false)
local page, rows, shownPages = nil, {}, 0
for _, p in O.Pages() do
	if p.id == "castsLeft" or p.label == "Casts Left" then page = p end
	if not (p.hidden and p.hidden(function() end)) then shownPages = shownPages + 1 end
	for _, g in ipairs(p.groups or {}) do
		for _, item in ipairs(g.items or {}) do
			if type(item.key) == "string" and item.key:find("^castsLeft%.") then rows[#rows + 1] = item.key end
		end
	end
end
check("no Casts Left page in Daylight UI's options", page == nil)
check("no castsLeft row on any page (no Main Spell picker)", #rows == 0, table.concat(rows, ", "))
check("Essentials' other pages are there", shownPages > 5, shownPages)
check("no Casts Left window", _G.DaylightEssentialsCastsLeft == nil)

-- Even with both switches on, nothing is drawn.
D:Set(E, "castsLeft.on", true) D:Set(E, "castsLeft.enabled", true) Advance(0.5)
Fire("UNIT_POWER_UPDATE", "player", "MANA") Fire("ACTIONBAR_SLOT_CHANGED", 1) Advance(0.5)
local drawn
for _, k in ipairs(UIParent.__kids or {}) do
	local p = k.__points and k.__points[1]
	if p and p[1] == "ALL" and p[2] == btn then
		for _, r in ipairs(k.__regions or {}) do if r.GetText and r:GetText() and r:GetText() ~= "" then drawn = r:GetText() end end
	end
end
check("a tracked spell on a bar, switches on: no number", drawn == nil, drawn)

local text = {}
check("the welcome's list can be read (ns.WelcomeTakes)", type(ns.WelcomeTakes) == "function")
for _, l in ipairs(ns.WelcomeTakes and ns.WelcomeTakes() or {}) do text[#text + 1] = l end
check("the welcome never names Casts Left", ns.WelcomeTakes and not table.concat(text, "\n"):find("Casts Left", 1, true))
text = {}
for _, n in ipairs(ns.NEWS) do for _, l in ipairs(n.lines or {}) do text[#text + 1] = l end end
for _, n in ipairs(ns.NEWS) do
	if n.version == "1.19.0" then
		check("What's New: 1.19.0 only a hidden entry, no lines", n.hidden == true and #(n.lines or {}) == 0, #(n.lines or {}))
	end
end
-- (1.21.0 and 1.20.0, shown to every class, lead; 1.20.0's Casts Left line is left out without mana.)
check("What's New: 1.21.0 and 1.20.0 shown first, then the hidden 1.19.0, then 1.18.0", ns.NEWS[1].version == "1.21.0" and not ns.NEWS[1].hidden
	and ns.NEWS[2].version == "1.20.0" and not ns.NEWS[2].hidden and ns.NEWS[3].version == "1.19.0" and ns.NEWS[3].hidden == true
	and ns.NEWS[4].version == "1.18.0", ns.NEWS[1] and ns.NEWS[1].version)
check("What's New never names Casts Left", not table.concat(text, "\n"):find("Casts Left", 1, true))
local key = ns.WhatsNewTour.steps[2].key
if type(key) == "function" then key = key() end
check("the tour's Window Position point doesn't name it", type(key) == "string" and not key:find("Casts Left", 1, true), key)

local errs = {} for i = 1, #ERRORS do if not ERRORS[i]:find("SecureHandlerExecute", 1, true) then errs[#errs + 1] = ERRORS[i]:sub(1, 400) end end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
