-- Glowey's Essentials' welcome on first launch (the engine: Guide.lua). No main tour: its parts show
-- up in their own moments (a fight, a group, a missing pet, a key held), and each one's options page
-- has a live preview. The welcome says what it adds and what it can stand in for, and its main
-- button opens Essentials' options. A news entry may carry a What's New tour of what it adds.
local ADDON, ns = ...
local Guide = ns.Guide
if not Guide then return end
local L = ns.L

-- A keyword in the game's gold (ns.Pop's, Core.lua, which loads after this file).
local function Pop(word) return "|cffffd100" .. tostring(word) .. "|r" end

local function On(key) return type(ns.Get) == "function" and ns.Get(key) == true end

-- (The tour's steps that show a part's sample, as test mode does: ns.TourPreview, Core.lua. Off
-- in close() and in finished(), a fight's end of the tour too.)
local function Sample(keys) if ns.TourPreview then ns.TourPreview(keys) end end

-- (A step on an options page: the next step on one too keeps them open, a step off them closes
-- them. At the tour's end (nextStep nil) the engine puts them back as they were before the tour.)
local function LeaveOptions(nextStep)
	if nextStep and not nextStep.options then Guide.CloseOptions() end
end

-- Opens the options on a page at a setting's row. Daylight UI scrolls to it (OpenOption's key);
-- Glowey's settings window (/glowey) opens at the page's top, so the row is scrolled into view here,
-- once the page is drawn.
local function ShowRow(pageId, key, label)
	Guide.OpenOption(pageId, key)
	if not ns.standalone then return end
	C_Timer.After(0.1, function()
		local w = _G.GloweyOptions
		local sf = w and w.scroll
		local row = sf and Guide.FindText(w, label)
		if not (row and sf.GetVerticalScrollRange and row.GetTop and sf.GetTop) then return end
		local top, rowTop = sf:GetTop(), row:GetTop()
		if not (top and rowTop) then return end
		local want = (sf:GetVerticalScroll() or 0) + (top - rowTop) - 40
		sf:SetVerticalScroll(math.max(0, math.min(want, sf:GetVerticalScrollRange() or 0)))
	end)
end

-- What 1.17.0 adds, shown one step each: options rows pointed at on their page, the two HUD lists
-- as their samples. A step whose row or list isn't there (a part off, Daylight UI's own switch
-- missing) is left out by the engine.
local TOUR = {
	steps = {
		{ title = L["Minimal Mode"], options = true,
		  text = L["Just the bar until hovered; then the whole box opens."],
		  key = L["A controller's cursor on the bar opens it too."],
		  open = function() ShowRow("xpBar", "xpBar.minimal", L["Minimal Mode"]) end,
		  target = function() return Guide.OptionRow("xpBar.minimal", L["Minimal Mode"]) end,
		  close = LeaveOptions },
		{ title = L["Window Position"], options = true,
		  text = function() return L["%s unlocks the windows: drag a handle, right-click it to reset."]:format(Pop(L["Move Window"])) end,
		  key = function()
			-- (A class without mana has no Casts Left page: CastsLeftSpells.lua ns.HasMana.)
			if ns.HasMana() == false then return L["Every page with a window has one."] end
			return L["Every page with a window has one, Casts Left too."]
		  end,
		  open = function() ShowRow("xpBar", "xpBar.enabled", L["Window Position"]) end,
		  target = function() return Guide.OptionRow(nil, L["Window Position"]) end,
		  close = LeaveOptions },
		-- (The row shows only with Daylight UI, whose own switch does the same job.)
		{ title = L["Who Keeps Quest Sparkles"], options = true,
		  when = function() return not ns.standalone end,
		  text = L["Daylight UI or Essentials shows quest item sparkles: pick one."],
		  key = L["Point at a choice: its own line says what it does."],
		  open = function() Guide.OpenOption("lootSparkles", "lootSparkles.outlineOff") end,
		  target = function() return Guide.OptionRow(nil, L["Who Keeps Quest Sparkles"]) end,
		  close = LeaveOptions },
		{ title = L["Buff Manners"],
		  when = function() return On("buffManners.enabled") end,
		  text = L["Right-click a row: Essentials' own menu."],
		  key = L["New keys in Key Bindings, AddOns: Never Offer and Choose a Row."],
		  open = function() Sample({ buffManners = true }) end,
		  target = function() return _G.DaylightEssentialsBuffManners end,
		  close = function() Sample(nil) end },
		{ title = L["Enemy Nearby"],
		  when = function() return On("enemyNearby.enabled") end,
		  text = function() return L["Right-click a name: Essentials' own menu, to add or remove %s."]:format(Pop(L["Kill on Sight"])) end,
		  key = L["New keys in Key Bindings, AddOns: Choose a Name and Target the Top Name."],
		  open = function() Sample({ enemyNearby = true }) end,
		  target = function() return _G.DaylightEssentialsEnemyNearby end,
		  close = function() Sample(nil) end },
		{ title = L["Choose with a Controller"],
		  when = function() return On("buffManners.enabled") or On("enemyNearby.enabled") end,
		  text = L["A Choose key hands the list the D-pad, in a fight too."],
		  key = L["Up / Down step the rows; A uses one, Y opens its menu, B ends."],
		  open = function() Sample({ buffManners = On("buffManners.enabled") or nil, enemyNearby = On("enemyNearby.enabled") or nil }) end,
		  target = function()
			local list = {}
			for _, f in ipairs({ _G.DaylightEssentialsEnemyNearby, _G.DaylightEssentialsBuffManners }) do
				if f and f:IsVisible() then list[#list + 1] = f end
			end
			return list
		  end,
		  close = function() Sample(nil) end },
	},
	finished = function() Sample(nil) end,
}
ns.WhatsNewTour = TOUR   -- (for Tools/tests/test_whatsnew.lua)

-- What changed, newest first: shown once after an update ("What's New" in the options shows them
-- again).
-- (A class without mana never sees Casts Left: its 1.19.0 entry is a hidden placeholder, below, and
-- 1.17.0's doesn't name it.)
local noMana = ns.HasMana() == false
local NEWS = {
	-- (The newest: its key is the release's number, CHANGELOG.md's heading, written nowhere else in this
	-- file. No tour: the four switches are rows on Enemy Nearby's page. That they start on is said; a
	-- click during a fight is not promised.)
	{ version = "1.21.0", lines = {
		L["New switches in %s, each on by default: %s, %s, %s, %s."]:format(Pop(L["Enemy Nearby"]), Pop(L["Show When Targeted"]),
			Pop(L["Show Range"]), Pop(L["Click to Target"]), Pop(L["Show Header"])),
		L["%s: %s between chevrons beside an enemy targeting this character."]:format(Pop(L["Show When Targeted"]), Pop(L["You"])),
		L["%s: a green dot in reach, a red ring out of reach, gray when it can't tell."]:format(Pop(L["Show Range"])),
		L["%s: turn it off and left clicks on a name do nothing."]:format(Pop(L["Click to Target"])),
		L["%s: %s now finds that player."]:format(Pop(L["Kill on Sight"]), Pop(L["/kos add First Surname"])),
	} },
	-- (No tour: each new part shows on its own page. A class without mana: no Casts Left line.)
	{ version = "1.20.0", lines = {
		L["New, each off until turned on from its page: %s, %s, %s, %s, %s."]:format(Pop(L["Pet Taunt Autocast"]),
			Pop(L["Objective Line"]), Pop(L["Rare Creatures"]), Pop(L["Party XP"]), Pop(L["Spell Ranks"])),
		L["%s on Combat Alert: %s, %s, %s; each off until turned on."]:format(Pop(L["More Lines"]), Pop(L["No Target"]),
			Pop(L["Group Member Died"]), Pop(L["Aggro"])),
		L["%s: set its key on its page or in Key Bindings, AddOns."]:format(Pop(L["Fix Taunt Autocast"])),
		L["XP Bar under the tracker no longer covers a Daylight UI meter window below it, and expands while the meter is faded out."],
		-- (Last: nil for a class without mana, so no hole in the list.)
		not noMana and L["%s: font, outline, shadow, text position and own colors."]:format(Pop(L["Casts Left"])) or nil,
	} },
	noMana and { version = "1.19.0", hidden = true, lines = {} } or { version = "1.19.0", lines = {
		L["%s for every class with mana, off until turned on from its page (mages: on as before)."]:format(Pop(L["Casts Left"])),
	} },
	-- (No tour: each new part shows on its own page, with a live preview where it has a window.)
	{ version = "1.18.0", lines = {
		L["New, each off until turned on from its page: %s, %s, %s, %s, %s."]:format(Pop(L["Repair Reminder"]), Pop(L["Instance Reset Note"]),
			Pop(L["Graphics Presets"]), Pop(L["Range Cross"]), Pop(L["Marker Keys"])),
		L["%s posts in party or raid chat after the leader resets instances."]:format(Pop(L["Instance Reset Note"])),
		L["%s changes nothing until %s; %s restores the old values."]:format(Pop(L["Graphics Presets"]), Pop(L["Apply Preset"]), Pop(L["Put Back"])),
		L["%s: set its keys on its page or in Key Bindings, AddOns."]:format(Pop(L["Marker Keys"])),
	} },
	{ version = "1.17.0", tour = TOUR, lines = {
		L["%s on the XP Bar: just the bar until hovered."]:format(Pop(L["Minimal Mode"])),
		L["Right-click a row in %s or %s: Essentials' own menu."]:format(Pop(L["Buff Manners"]), Pop(L["Enemy Nearby"])),
		L["New keys (Key Bindings, AddOns): %s, %s, %s, %s."]:format(Pop(L["Buff Manners: Never Offer"]),
			Pop(L["Buff Manners: Choose a Row"]), Pop(L["Enemy Nearby: Choose a Name"]), Pop(L["Enemy Nearby: Target the Top Name"])),
		L["The Choose keys on a controller: %s steps the rows, %s uses one, %s opens its menu, %s ends."]:format(Pop("D-pad"), Pop("A"), Pop("Y"), Pop("B")),
		(noMana and L["%s on each page with a window."] or L["%s on each page with a window, Casts Left included."]):format(Pop(L["Window Position"])),
		L["%s on the Loot Sparkles page: Daylight UI or Essentials."]:format(Pop(L["Who Keeps Quest Sparkles"])),
		L["Options: short texts, with a line for each choice."],
		L["XP Bar under the minimap no longer widens when Daylight UI's meter slides out."],
	} },
	{ version = "1.11.0", lines = {
		L["Works without Daylight UI: pages in Glowey's settings (/glowey), Glowey or Blizzard Style. With Daylight UI: its language, colors and scale."],
		L["Buff Manners: several players at once (Players Listed, 3 by default), a rebuff before yours run out, and Disable When Busy for crowds."],
		L["Move Window on each window's page: unlock to drag, then lock."],
		L["Quick Loot (off by default): takes everything as the loot window opens."],
	} },
}
ns.NEWS = NEWS   -- (for Tools/tests/test_whatsnew.lua)

-- Hidden entries (a class without mana's 1.19.0) and the account-wide newest read.
-- DaylightEssentialsDB is account-wide. GloweyLib's welcome (Guide.lua, Answered) saves the newest
-- entry's version as read (NEWS[1]'s), hidden or not. When 1.19.0 was the newest, a warrior without
-- that entry saved 1.18.0 on answering the welcome of a new install, and the account's first mage got
-- the 1.19.0 card written for players updating (Tools/tests/test_whatsnew_fresh.lua). So the entry
-- stays in the list, hidden, and Guide.News below takes every hidden entry out for its call, so no
-- card and no Help heading shows one. Guide.News never marks a hidden version read itself: a warrior
-- updating from 1.17 read 1.18.0 then, and a priest on the account still got the 1.19.0 card after.
-- The newest read is never moved back either: Guide.News marks its newest entry read even when the
-- saved one is newer (Guide.lua, News), so a warrior's login turned a mage's 1.19.0 back into 1.18.0
-- and the next mage login showed the 1.19.0 card again (Tools/tests/test_whatsnew_alts.lua).
-- (Guide is this addon's own copy: Guide.lua makes one per plugin; Greet and Help call it by field.)
local function Newer(a, b)
	if type(a) ~= "string" or type(b) ~= "string" then return false end
	local pa, pb = {}, {}
	for d in a:gmatch("%d+") do pa[#pa + 1] = tonumber(d) end
	for d in b:gmatch("%d+") do pb[#pb + 1] = tonumber(d) end
	if #pa == 0 or #pb == 0 then return false end
	for i = 1, math.max(#pa, #pb) do
		local x, y = pa[i] or 0, pb[i] or 0
		if x ~= y then return x > y end
	end
	return false
end
local News = Guide.News
if type(News) == "function" then
	Guide.News = function(all)
		local db = _G.DaylightEssentialsDB
		local g = type(db) == "table" and type(db.guide) == "table" and db.guide
		local was = g and g.newsSeen
		local hidden = {}
		for i = #NEWS, 1, -1 do
			if NEWS[i].hidden then table.insert(hidden, 1, { i, table.remove(NEWS, i) }) end
		end
		local ok, r = pcall(News, all)
		for _, h in ipairs(hidden) do table.insert(NEWS, h[1], h[2]) end
		if g and Newer(was, g.newsSeen) then g.newsSeen = was end
		if not ok then geterrorhandler()(r) return end
		return r
	end
end

-- The welcome's list (ns.WelcomeTakes: for Tools/tests).
function ns.WelcomeTakes()
	local t = {
		L["On from the start: Healer Mana, Combat Timer, Combat Alert, Pet Reminder (hunters, warlocks), Cursor Cooldowns, Enemy Nearby, Secondary Stats. Windows move with Move Window on their page."],
		L["Off from the start, each turned on from its page: %s, %s, %s, %s, %s."]:format(L["Repair Reminder"], L["Instance Reset Note"],
			L["Graphics Presets"], L["Range Cross"], L["Marker Keys"]),
		L["Buff Manners: one click buffs who buffed you and players nearby, several at once, plus a rebuff before yours run out."],
		L["Halo: hold a key for a ring of actions; point and let go to use one. Set the key on the Halo page first."],
		L["Nameplate Damage (off by default): damage numbers off enemy nameplates. When on, it replaces Daylight UI's combat text and the game's floating numbers."],
	}
	-- (A class without mana has no Casts Left: CastsLeftSpells.lua ns.HasMana.)
	if ns.HasMana() ~= false then
		table.insert(t, 3, L["Casts Left: on for mages; other classes with mana turn it on from its page."])
	end
	return t
end

-- Where the settings are in Daylight UI's options, asked when the text is drawn: GloweyLib Hub's Path
-- gives the rail's own words ("Plugins > Glowey's Essentials" on Daylight UI 3.0.1 and later, where
-- each plugin has its own section under its title; "Plugins > Glowey's > Essentials" while an older
-- one folds Glowey's plugins), nil without Daylight UI (then Glowey's own window: /glowey).
function ns.SettingsPath()
	local Hub = ns.Hub
	local path = not ns.standalone and Hub and Hub.Path and Hub.Path(ADDON)
	return type(path) == "string" and path ~= "" and path or nil
end

-- The welcome's first sentence. The guide reads spec.intro as it draws the welcome (Guide.lua
-- WelcomeBody), so the spec's intro is looked up through its metatable each time: the path is
-- the one the options window shows then (the fold is decided as plugins join, after this file).
function ns.WelcomeIntro()
	local path = ns.SettingsPath()
	if path then
		return L["Small screen extras. Each has a page in Daylight UI's options (%s): live preview, settings, on/off switch."]:format(path)
	end
	return L["Small screen extras. Each has a page in Glowey's settings (/glowey): live preview, settings, on/off switch."]
end

Guide.Setup(setmetatable({
	name = "Glowey's Essentials",
	db = function() return _G.DaylightEssentialsDB end,
	-- (A player from before the welcome: anything saved besides the guide's own.)
	existing = function()
		local db = _G.DaylightEssentialsDB
		if type(db) ~= "table" then return false end
		for k in pairs(db) do
			-- (oldParts: written as the files load, Options.lua.)
			if k ~= "guide" and k ~= "updateCheck" and k ~= "oldParts" then return true end
		end
		return false
	end,
	-- (intro: ns.WelcomeIntro, through the metatable below.)
	heading = L["What It Adds:"],
	takes = function() return ns.WelcomeTakes() end,
	-- (2026-11-16: everyone gets the welcome once more with this release.)
	reset = "2026-11-16",
	news = NEWS,
	main = { label = L["Open Options"], fn = function() Guide.OpenOptions(ns.firstPage) end },
	decline = { label = L["Okay"], fn = function() end },
	-- Put Everything Back (the options' Help, Options.lua): what each part took over from Daylight UI
	-- or the game (its Taken(), Core.lua) given back by its Revert(), which turns its own hand-over
	-- off so the part's give-back puts back what it recorded. Hidden while nothing is taken.
	revert = {
		label = L["Put Everything Back"],
		-- (One sentence, then a short line each: what goes back, and what this leaves alone.)
		desc = table.concat({
			L["Gives back everything Essentials took over from Daylight UI and the game."],
			L["Missing Self Buffs goes back to Both."],
			L["Replace Other XP Bars, Turn Off Daylight UI's Combat Text and Who Keeps Quest Sparkles go back to Daylight UI and the game."],
			L["Graphics Presets puts back the graphics from before Apply."],
			L["Not here: Loot Sparkles restores the game's settings when turned off. Show Enemy Nameplates is the game's own switch."],
		}, "\n"),
		available = function()
			for _, part in ipairs(ns.parts or {}) do
				if type(part.Taken) == "function" then
					local ok, yes = pcall(part.Taken)
					if ok and yes == true then return true end
				end
			end
			return false
		end,
		fn = function()
			for _, part in ipairs(ns.parts or {}) do
				-- (Only what's taken now: a switch of a part that's off is left as the player set it.)
				local taken = type(part.Taken) == "function" and select(2, pcall(part.Taken))
				if taken == true and type(part.Revert) == "function" then
					local ok, err = pcall(part.Revert)
					if not ok then geterrorhandler()(err) end
				end
			end
		end,
	},
}, { __index = function(_, k) if k == "intro" then return ns.WelcomeIntro() end end }))
