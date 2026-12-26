-- class: MAGE
-- (A class with mana: Casts Left has a page; a warrior has none, test_castsleft_warrior.lua.)
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Claim 7: the "Window Position" row on Essentials' pages, drawn by Daylight UI 2.5.4's real options
-- widget (Options/Widgets.lua W.button, which reads item.text as a function on each Paint): the
-- player sees "Move Window" while locked and "Lock Windows" while unlocked; a real Click unlocks.
-- Then: every page passes Daylight UI's validation, the choice tips are on their own lines with a
-- one-sentence first line, the menu's hover shows one choice's line, Casts Left has the row.
Login()
Advance(3)
local D = DaylightUI
local O = D.Options
local W = D.Widgets
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local found = {}
for _, page in O.Pages() do
	for _, g in ipairs(page.groups or {}) do
		for _, item in ipairs(g.items or {}) do
			if item.type == "button" and item.label == "Window Position" then found[#found + 1] = { page = page, item = item } end
		end
	end
end
check("Window Position rows registered on Daylight UI's pages", #found >= 1, #found .. " rows")
local bad = O.Validate({ found[1].item }, {}, {}, "")
check("the row passes Daylight UI's Options.Validate", #bad == 0, table.concat(bad, ";"))
local row = CreateFrame("Frame", nil, UIParent)
row.label = row:CreateFontString()
W.button(row, found[1].page, found[1].item)
local b = row.control
local function seen() return b.text and b.text:GetText() end
check("locked: the button reads 'Move Window'", seen() == "Move Window", seen())
b:Click() Advance(0.1)
check("Click: Daylight UI unlocked", D.Movers.unlocked == true)
b.Refresh()
check("unlocked: the button reads 'Lock Windows'", seen() == "Lock Windows", seen())
b:Click() Advance(0.1)
b.Refresh()
check("Click again: locked, 'Move Window'", D.Movers.unlocked ~= true and seen() == "Move Window", seen())
-- Daylight UI's options panel hides itself on unlock (Options/Panel.lua UnlockChanged) and comes
-- back on lock: the relabel shows when the options are opened while unlocked.

-- Every page of Essentials, as Daylight UI registered it.
local ess = {}
for _, page in O.Pages() do
	for _, g in ipairs(page.groups or {}) do
		for _, item in ipairs(g.items or {}) do
			if item.key and tostring(item.key):find("^castsLeft%.") then ess.castsLeft = page end
		end
	end
	if page.label == "Buff Manners" then ess.manners = page end
	if page.label == "Secondary Stats" then ess.stats = page end
	if page.label == "Loot Sparkles" then ess.sparkles = page end
	if page.label == "Nameplate Damage" then ess.plates = page end
end
check("the pages are found (Nameplate Damage by its new name)", ess.castsLeft and ess.manners and ess.stats and ess.sparkles and ess.plates)
local function Find(page, label)
	for _, g in ipairs(page and page.groups or {}) do
		for i, item in ipairs(g.items or {}) do
			if item.label == label then return item, g, i end
		end
	end
end
local allBad, longest, tipsLeft, longText = {}, 0, 0, nil
for _, page in O.Pages() do
	if page == ess.manners or page == ess.stats or page == ess.castsLeft or page == ess.sparkles or page == ess.plates then
		O.ValidatePage(page, allBad)
		for _, g in ipairs(page.groups or {}) do
			for _, item in ipairs(g.items or {}) do
				if item.tips then tipsLeft = tipsLeft + 1 end
				local first = type(item.desc) == "string" and item.desc:match("^[^\n]*") or ""
				if #first > longest then longest, longText = #first, first end
			end
		end
	end
end
check("those pages pass Daylight UI's Options.ValidatePage", #allBad == 0, table.concat(allBad, "; "))
check("no tips field is left for Daylight UI (all made into text)", tipsLeft == 0, tipsLeft)
check("every row's first line is one short sentence (120 or fewer)", longest <= 120, longest .. " " .. tostring(longText))

local own = Find(ess.manners, "Missing Self Buffs")
local lines = {}
for l in tostring(own and own.desc):gmatch("[^\n]+") do lines[#lines + 1] = l end
check("Missing Self Buffs: the sentence, then a line per choice and one more", #lines == 5, #lines)
check("each choice's line starts with its name, in gold", lines[2] == "|cffffd100Daylight UI|r: Daylight UI's Missing Buffs reminds you. Rebuff Me is off."
	and lines[4] == "|cffffd100Both|r: Each reminds you as set.", lines[2])
check("the dropdown has a hover for the open menu", own and type(own.hover) == "function")

-- The open menu's hover: the pointed choice's line only, on that menu row.
local menuRow = CreateFrame("Button", nil, UIParent)
menuRow.key = "manners"
local tipOwner, tipTitle, tipText
GameTooltip.SetOwner = function(_, o) tipOwner = o end
GameTooltip.IsOwned = function(_, o) return tipOwner == o end
GameTooltip.SetText = function(_, t) tipTitle = t end
GameTooltip.AddLine = function(_, t) tipText = t end
local oldFoci = GetMouseFoci
GetMouseFoci = function() return { menuRow } end
own.hover("manners")
check("pointing at a choice shows its own line beside it", tipOwner == menuRow and tipTitle == "Buff Manners"
	and tipText == "Rebuff Me reminds you. Daylight UI's reminders for these buffs go off for the whole profile.", tipText)
menuRow.key = "both"
tipOwner = nil
own.hover("manners")
check("a hover for another row's choice draws nothing", tipOwner == nil)
GetMouseFoci = oldFoci

local dock = Find(ess.stats, "Dock To")
local n = 0
for _ in tostring(dock and dock.desc):gmatch("[^\n]+") do n = n + 1 end
check("Stats' Dock To with Daylight UI: the sentence and four choice lines", n == 5, n)
check("no unlock command named on the page", not tostring(dock and dock.desc):find("unlock", 1, true))

local say = Find(ess.manners, "What to Say")
check("What to Say is dimmed while How to Thank is Off", say and say.disabled(function(k) return k == "buffManners.say" and "off" or nil end) == true
	and say.disabled(function(k) return k == "buffManners.say" and "say" or nil end) == false)

local who = Find(ess.sparkles, "Who Keeps Quest Sparkles")
check("Who Keeps Quest Sparkles is a dropdown naming both addons", who and who.type == "dropdown" and who.values.daylight == "Daylight UI" and who.values.essentials == "Essentials")

local pos, g, at = Find(ess.castsLeft, "Window Position")
check("Casts Left: Window Position in the Main Spell group, after the Main Spell dropdown", pos and g.label == "Main Spell" and g.items[at - 1].key == "castsLeft.main")
check("dimmed while Main Spell is Off", pos and pos.disabled(function(k) return k == "castsLeft.main" and "off" or nil end) == true
	and pos.disabled(function(k) return k == "castsLeft.main" and "frostbolt" or nil end) == false)
check("its text names the button, in gold, not a command", pos and pos.desc:find("Then press |cffffd100Lock Windows|r.", 1, true) ~= nil)

-- 1.20.0's new rows: their pages pass Daylight UI's real ValidatePage, and each row is a shown row on
-- its page in Daylight UI's real options window (a row taken out, or hidden by a page rule, fails).
-- (A MAGE: Pet Reminder's Fix Taunt Autocast key row shows only for a class with a pet:
-- test_pettaunt_key_dui.lua, a HUNTER.)
local ns = NSOF.DaylightEssentials
local NEW_ROWS = {
	{ "petReminder", { "Pet Taunt Autocast" } },
	{ "combatAlert", { "More Lines", "No Target", "Group Member Died", "Aggro" } },
	{ "enemyNearby", { "Rare Creatures", "Show Header" } },
	{ "xpBar", { "Party XP" } },
	{ "rankMarks", { "Spell Ranks", "On" } },
	{ "castsLeft", { "Font", "Outline", "Shadow", "Text Left / Right", "Text Up / Down", "Colors", "Own Colors",
		"Plenty", "Low", "Out", "Free" } },
}
local byId = {}
for _, page in O.Pages() do
	for _, spec in ipairs(NEW_ROWS) do
		for _, grp in ipairs(page.groups or {}) do
			for _, item in ipairs(grp.items or {}) do
				local k = item.key or (item.saves and item.saves[2])
				if type(k) == "string" and k:find("^" .. spec[1] .. "%.") then byId[spec[1]] = page end
			end
		end
	end
end
for _, spec in ipairs(NEW_ROWS) do
	local page = byId[spec[1]]
	local errsOf = page and O.ValidatePage(page, {}) or { "no page" }
	check(spec[1] .. ": its page passes Daylight UI's Options.ValidatePage", #errsOf == 0, table.concat(errsOf, "; "))
end
local taunt = Find(byId.petReminder, "Pet Taunt Autocast")
check("Pet Taunt Autocast: its two tips are lines of its text", taunt and type(taunt.desc) == "string"
	and taunt.desc:find("Dungeons and raids: warns while on. Solo outside: warns while off.", 1, true) ~= nil
	and taunt.desc:find("A button under the warning sets it, out of a fight.", 1, true) ~= nil, taunt and taunt.desc)
for _, spec in ipairs(NEW_ROWS) do
	ns.Host.OpenOptions(spec[1]) Advance(1.5)
	local win = _G.DaylightUIOptions
	check(spec[1] .. ": the options window is open on it", win ~= nil and win:IsVisible())
	for _, label in ipairs(spec[2]) do
		local shownRow = win and ns.Guide.FindText(win, label)
		check(spec[1] .. ": shown row '" .. label .. "'", shownRow ~= nil and shownRow:IsVisible())
	end
end
if _G.DaylightUIOptions and _G.DaylightUIOptions:IsShown() then D.OptionsPanel.Toggle() Advance(1) end
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
