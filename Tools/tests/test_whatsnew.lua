-- mods: InfoPanel,Buffs,Chat,QoL
-- class: MAGE
-- (A class with mana: Casts Left has a page and its notes; a warrior has none, test_castsleft_warrior.lua.)
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- The 1.17.0 What's New tour (EssentialsGuide.lua) on Daylight UI's real options and the real parts:
-- the news entry carries it; each step's words are there (Title Case title, a key point of 10-90
-- letters ending in a period); each step's open() shows what its target lights (the options row, or
-- the Buff Manners / Enemy Nearby sample), its close() puts it back; when() leaves a step out with
-- its part off; the engine runs the whole tour from What's New and ends with nothing left up; the
-- card's own buttons offer Start Tour only with 1.17.0 on it, else Okay alone; and every line the tour
-- and the news use has its line in all six language files.
Login()
Advance(3)
-- (Daylight UI's own first-run setup window is up on a fresh profile: the guide waits behind it.)
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
Advance(0.5)
local D = DaylightUI
-- (Daylight UI 3.0: its own one-time "What's new in 3.0" page follows the setup guide in the same
-- window, for every account (Welcome.lua atLogin / the SetupShown OnHide hook). Ours waits behind
-- it, never on top; then the player closes it with the X, which keeps it down for the session.)
local duiNews = D.Welcome and D.Welcome.Running and D.Welcome.Running()
local essWaits = not (_G.DaylightEssentialsDB and _G.DaylightEssentialsDB.guide and _G.DaylightEssentialsDB.guide.welcomed)
if duiNews and _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
Advance(0.5)
-- (Motion off: a window closes at once, as it ends up after its fade in the game. The stand-in
-- never plays a fade to its end, so a closed window would stay up at full alpha.)
D.Motion.On = function() return false end
local E = "DaylightEssentials"
local ns = NSOF[E]
local Guide = ns.Guide
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local function text(v) if type(v) == "function" then return v() end return v end
local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function visible(t)
	if type(t) ~= "table" then return false end
	if t.IsVisible then return t:IsVisible() == true end
	for _, f in ipairs(t) do if f.IsVisible and f:IsVisible() then return true end end
	return false
end
-- What's New's card on screen (GloweyLib Guide.lua's note, a child of UIParent), and the words on the
-- buttons it shows, the main one first: "Start Tour, Okay", or "Okay" alone.
local function Card()
	for _, c in ipairs({ UIParent:GetChildren() }) do
		if c.body and c.main and c.other and c:IsShown() then return c end
	end
end
local function Buttons()
	local c, words = Card(), {}
	if not c then return "no card" end
	for _, b in ipairs({ c.main, c.other }) do
		if b:IsShown() then words[#words + 1] = plain(b.text:GetText()) end
	end
	return table.concat(words, ", ")
end
-- Okay pressed (the main button of a card without a tour): true when the card goes and no tour starts.
local function OkayCloses()
	local c = Card()
	if not c then return false end
	c.main:Click()
	return Card() == nil and not Guide.Running()
end

check("Daylight UI 3.0's What's New page in the setup window: the welcome waits behind it",
	duiNews == nil or (duiNews == true and essWaits), tostring(duiNews) .. " / " .. tostring(essWaits))
check("closed with the X: the setup window stays down", not (_G.DaylightUIInstaller and _G.DaylightUIInstaller:IsShown()))

local TOUR = ns.WhatsNewTour
check("the tour is there", type(TOUR) == "table" and type(TOUR.steps) == "table" and #TOUR.steps == 6,
	TOUR and TOUR.steps and #TOUR.steps)
local MINOR = { a = 1, an = 1, the = 1, ["and"] = 1, but = 1, ["or"] = 1, nor = 1, ["for"] = 1, of = 1, on = 1,
	["in"] = 1, at = 1, to = 1, by = 1, as = 1, per = 1, via = 1, vs = 1, with = 1 }
for i, s in ipairs(TOUR.steps) do
	local t, k, x = plain(s.title), plain(text(s.key)), plain(text(s.text))
	local cased = true
	local n = 0
	for w in t:gmatch("%S+") do
		n = n + 1
		local first = w:sub(1, 1)
		if MINOR[w] and n > 1 then cased = cased and first == first:lower() elseif first:match("%a") then cased = cased and first == first:upper() end
	end
	check("step " .. i .. " title in Title Case", t ~= "" and cased, t)
	check("step " .. i .. " key point 10-90 letters, a period at the end", #k >= 10 and #k <= 90 and k:sub(-1) == ".", k)
	local _, sentences = x:gsub("[%.!?]%s", "")
	check("step " .. i .. " text one or two sentences", x ~= "" and sentences + 1 <= 2 and not x:find(k, 1, true), x)
	check("step " .. i .. " has a target, open and close", type(s.target) == "function" and type(s.open) == "function"
		and type(s.close) == "function")
end

-- Each step alone: open() shows its target, close() puts it back.
-- (Daylight UI's own word: a window fading out counts as closed. The stand-in never ends its fade.)
local function optionsOpen() return D.OptionsPanel.IsShown() == true end
for i, s in ipairs(TOUR.steps) do
	local ok = not s.when or s.when()
	check("step " .. i .. " runs with the defaults", ok == true)
	if ok then
		local okO, errO = pcall(s.open)
		Advance(1.5)
		local wasOpen = ns.Host.OptionsShown()
		local tgt = s.target()
		check("step " .. i .. " (" .. plain(s.title) .. "): open() lights its target", okO and visible(tgt), errO or tostring(tgt))
		-- (The next step off the options: what a real run hands it, but at the end.)
		local okC, errC = pcall(s.close, TOUR.steps[4])
		Advance(1.5)
		check("step " .. i .. ": close() runs", okC, errC)
		if s.options then
			check("step " .. i .. ": the options were open, and closed after it", wasOpen and not optionsOpen())
		end
	end
end
check("no samples left up: Enemy Nearby's list hidden", not (_G.DaylightEssentialsEnemyNearby and _G.DaylightEssentialsEnemyNearby:IsShown()))
local bm = _G.DaylightEssentialsBuffManners
local bmBody = bm and bm:GetChildren()
check("no samples left up: Buff Manners' prompt empty", not (bmBody and bmBody:IsShown()))

-- when(): a part off leaves its step out; both off, the controller step too.
local byTitle = {}
for _, s in ipairs(TOUR.steps) do byTitle[plain(s.title)] = s end
D:Set(E, "buffManners.enabled", false)
Advance(0.5)
check("Buff Manners off: its step left out", byTitle["Buff Manners"].when() == false)
check("Buff Manners off: the controller step stays (Enemy Nearby)", byTitle["Choose with a Controller"].when() == true)
D:Set(E, "enemyNearby.enabled", false)
Advance(0.5)
check("both off: the controller step left out", byTitle["Choose with a Controller"].when() == false
	and byTitle["Enemy Nearby"].when() == false)
D:Set(E, "buffManners.enabled", true)
D:Set(E, "enemyNearby.enabled", true)
Advance(0.5)
ns.standalone = true
check("without Daylight UI: Who Keeps Quest Sparkles left out", byTitle["Who Keeps Quest Sparkles"].when() == false)
ns.standalone = nil

-- The whole tour through the engine: What's New offers it, it walks every step, and ends clean.
local G = _G.DaylightEssentialsDB and _G.DaylightEssentialsDB.guide
if G then G.newsSeen = "1.11.0" end
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
Guide.News(false)
Advance(0.5)
local LATEST = "1.21.0"   -- the newest entry (EssentialsGuide.lua's first)
check("after the update the news is " .. LATEST, G and G.newsSeen == LATEST, G and G.newsSeen)
check("updated from 1.11.0, so 1.17.0 (the entry with the tour) is on the card: Start Tour, then Okay",
	Buttons() == "Start Tour, Okay", Buttons())
-- The newest entry's lines: Enemy Nearby's four new switches, said to start on (and they do); a surname
-- in Kill on Sight. No word of a fight: a click there isn't promised.
local top = ns.NEWS and ns.NEWS[1]
local topText = top and plain(table.concat(top.lines, "\n")) or ""
check(LATEST .. " is the newest news", top and top.version == LATEST, top and top.version)
check(LATEST .. " has its five lines, no tour", top and #top.lines == 5 and top.tour == nil, top and #top.lines)
for _, line in ipairs({
	"New switches in Enemy Nearby, each on by default: Show When Targeted, Show Range, Click to Target, Show Header.",
	"Show When Targeted: You between chevrons beside an enemy targeting this character.",
	"Show Range: a green dot in reach, a red ring out of reach, gray when it can't tell.",
	"Click to Target: turn it off and left clicks on a name do nothing.",
	"Kill on Sight: /kos add First Surname now finds that player." }) do
	local has = topText:find(line, 1, true) ~= nil
	check(LATEST .. ": " .. line, has, not has and topText or nil)
end
check(LATEST .. " promises no click during a fight", topText ~= "" and not topText:lower():find("fight", 1, true)
	and not topText:lower():find("combat", 1, true))
local enemies
for _, part in ipairs(ns.parts or {}) do if part.key == "enemyNearby" then enemies = part.defaults end end
for _, key in ipairs({ "targetsYou", "range", "clickTarget", "header" }) do
	check("Enemy Nearby's " .. key .. " is on by default, as " .. LATEST .. " says", enemies and enemies[key] == true, enemies and enemies[key])
end
-- 1.20.0's lines: the new parts, each off until turned on; Combat Alert's More Lines; the fix key on
-- its page; Casts Left's look (a MAGE runs this: a class with mana); the XP Bar fixes.
local new = ns.NEWS and ns.NEWS[2]
local newText = new and table.concat(new.lines, "\n") or ""
check("1.20.0 is next", new and new.version == "1.20.0", new and new.version)
for _, part in ipairs({ "Pet Taunt Autocast", "Objective Line", "Rare Creatures", "Party XP", "Spell Ranks",
	"More Lines", "No Target", "Group Member Died", "Aggro", "Fix Taunt Autocast", "Casts Left" }) do
	check("1.20.0 names " .. part, newText:find(part, 1, true) ~= nil)
end
check("1.20.0 says each new part is off until turned on", newText:find("each off until turned on from its page", 1, true) ~= nil
	and newText:find("on Combat Alert:", 1, true) ~= nil)
check("1.20.0 names Casts Left's new look", newText:find("font, outline, shadow, text position and own colors", 1, true) ~= nil)
check("1.20.0 names the XP Bar fixes", newText:find("no longer covers a Daylight UI meter window", 1, true) ~= nil
	and newText:find("expands while the meter is faded out", 1, true) ~= nil)
-- 1.19.0's line: Casts Left for every class with mana, off until turned on (mages as before).
local latest = ns.NEWS and ns.NEWS[3]
local latestText = latest and table.concat(latest.lines, "\n") or ""
check("1.19.0 is after it", latest and latest.version == "1.19.0", latest and latest.version)
check("1.19.0 says Casts Left is for every class with mana, off until turned on",
	latestText:find("Casts Left", 1, true) ~= nil and latestText:find("every class with mana, off until turned on from its page", 1, true) ~= nil, latestText)
-- 1.18.0's lines: the five new parts, on from the start, Instance Reset Note speaking in group chat.
local news = ns.NEWS and ns.NEWS[4]
local newsText = news and table.concat(news.lines, "\n") or ""
check("1.18.0 is after that", news and news.version == "1.18.0", news and news.version)
for _, part in ipairs({ "Repair Reminder", "Instance Reset Note", "Graphics Presets", "Range Cross", "Marker Keys" }) do
	check("1.18.0 names " .. part, newsText:find(part, 1, true) ~= nil)
end
check("1.18.0 says each is off until turned on (1.19.0)", newsText:find("each off until turned on from its page", 1, true) ~= nil)
check("1.18.0 says Instance Reset Note posts in group chat", newsText:find("posts in party or raid chat", 1, true) ~= nil)
local ran = Guide.Run(Guide.NEWS_TOUR, false)
check("What's New starts the tour", ran == true, (function()
	local t = {}
	for _, nm in ipairs({ "DaylightUIInstaller", "DaylightUITour", "DaylightUITourAsk" }) do
		local f = _G[nm] t[#t + 1] = nm .. "=" .. tostring(f and f:IsShown())
	end
	for k, v in pairs(_G.DaylightGuides or {}) do t[#t + 1] = tostring(k) .. ":" .. tostring(v) end
	t[#t + 1] = "running=" .. tostring(Guide.Running())
	return table.concat(t, " ")
end)())
local seen = {}
for _ = 1, 12 do
	Advance(1.5)
	if not Guide.Running() then break end
	seen[#seen + 1] = true
	Guide.Next()
end
Advance(1.5)
check("the tour walked its steps and ended", not Guide.Running() and #seen == 6, #seen)
check("after it: no options", not optionsOpen())
check("after it: no Enemy Nearby sample", not (_G.DaylightEssentialsEnemyNearby and _G.DaylightEssentialsEnemyNearby:IsShown()))
check("after it: no Buff Manners sample", not (bmBody and bmBody:IsShown()))

-- What's New again (the newest three versions, none with a tour): its card has Okay alone, which closes
-- it and starts nothing. Only the card's own buttons say what a player is offered: the guide keeps the
-- tour set up above, so Guide.Run would still start it.
Guide.News(true)
Advance(0.5)
check("What's New again (" .. LATEST .. " and the two versions before it, no tour): only Okay",
	Buttons() == "Okay", Buttons())
check("its Okay closes the card, no tour starts", OkayCloses())

-- The tour as a player starts it: the card after an update from 1.11.0 (1.17.0 is on it), its Start
-- Tour pressed. True when the card offered it and the press started it.
local function StartFromCard()
	if G then G.newsSeen = "1.11.0" end
	Guide.News(false)
	Advance(0.5)
	if Buttons() ~= "Start Tour, Okay" or Guide.Running() then return false end
	Card().main:Click()
	return Guide.Running()
end

-- Skipped on an options step (the tour's end right after a step on the options): they end closed,
-- never opened again by the engine's own close at the end.
check("the card with 1.17.0 on it: its Start Tour starts the tour", StartFromCard())
Advance(1.5)
check("its first step opened the options", optionsOpen())
Guide.Skip()
Advance(1.5)
check("skipped there: the options closed", not optionsOpen())

-- Daylight UI's motion on: a closed options window fades (here it stays shown at full alpha, the
-- fade never ending, as the moment right after a step's close() in the game). Skipped on the first
-- step off the options (step 3's close() just closed them) and Done on the last: they stay closed,
-- never opened again by the engine at the end. Open before the tour: open again after it.
D.Motion.On = function() return true end
local function walkTo(n)
	local okR = StartFromCard()
	for _ = 2, n do Advance(1.5) Guide.Next() end
	Advance(1.5)
	return okR
end
check("motion on: the tour starts", walkTo(4))
check("motion on: step 4 (off the options) closed them", not optionsOpen())
Guide.Skip()
Advance(1.5)
check("motion on: skipped right after the options steps: still closed", not optionsOpen())
check("motion on: the tour starts again", walkTo(6))
Guide.Next()
Advance(1.5)
check("motion on: Done on the last step: closed", not Guide.Running() and not optionsOpen())
D.OptionsPanel.Show("DaylightEssentials." .. tostring(ns.firstPage))
Advance(0.5)
local pageBefore = D.OptionsPanel.Current()
check("motion on: options open before the tour", walkTo(2) and optionsOpen())
Guide.Skip()
Advance(1.5)
check("motion on: open again after the tour, on their page", optionsOpen() and D.OptionsPanel.Current() == pageBefore,
	tostring(D.OptionsPanel.Current()) .. " / " .. tostring(pageBefore))
D.OptionsPanel.Toggle()
D.Motion.On = function() return false end
Advance(0.5)
if optionsOpen() then D.OptionsPanel.Toggle() end

-- The options' What's New row (Help, on the first page: the newest three versions, none with a tour),
-- passing Daylight UI's Validate.
local whatsRow, firstPage
for _, p in D.Options.Pages() do
	for _, g in ipairs(p.groups or {}) do
		for _, it in ipairs(g.items or {}) do
			if g.label == "Help" and it.label == "What's New" then whatsRow, firstPage = it, p end
		end
	end
end
check("What's New row in Help, on Healer Mana's page", whatsRow and firstPage and firstPage.label == "Healer Mana"
	and whatsRow.type == "button", firstPage and firstPage.label)
local bad = {}
if firstPage then D.Options.ValidatePage(firstPage, bad) end
check("that page passes Options.ValidatePage", firstPage and #bad == 0, table.concat(bad, "; "))
if whatsRow then
	whatsRow.func()
	Advance(0.5)
	check("its button shows the card with only Okay (no tour in the newest three versions)",
		Buttons() == "Okay", Buttons())
	check("that card's Okay closes it, no tour starts", OkayCloses())
	Advance(1.5)
end

-- 1.19.0: the welcome's list says the five new parts start off, and never calls them on.
local function shownTexts(root, acc)
	acc = acc or {}
	if type(root) ~= "table" then return acc end
	for _, r in ipairs(root.__regions or {}) do
		if r.GetText and r.IsVisible and r:IsVisible() then acc[#acc + 1] = plain(r:GetText()) end
	end
	for _, k in ipairs(root.__kids or {}) do shownTexts(k, acc) end
	return acc
end
Guide.Welcome()
Advance(0.5)
local welcome = ""
for _, t in ipairs(shownTexts(UIParent)) do if t:find("Off from the start", 1, true) or t:find("On from the start", 1, true) then welcome = t end end
check("welcome shown with its list", welcome ~= "", welcome)
check("welcome: the five new parts listed as off from the start",
	welcome:find("Off from the start, each turned on from its page: Repair Reminder, Instance Reset Note, Graphics Presets, Range Cross, Marker Keys.", 1, true) ~= nil, welcome)
check("welcome: none of them said to be on from the start", not welcome:find("Also on from the start", 1, true)
	and not (welcome:match("On from the start:[^\n]*") or ""):find("Range Cross", 1, true), welcome)
Guide.Close()
Advance(1.5)

-- Every L["..."] in EssentialsGuide.lua in all six language files.
local function read(rel)
	for _, root in ipairs({ rawget(_G, "ADDON_ROOT") or ".", "E:/daylight/DaylightEssentials" }) do
		local f = io.open(root .. "/" .. rel, "rb")
		if f then local s = f:read("*a") f:close() return s end
	end
end
local src = read("EssentialsGuide.lua") or ""
local keys = {}
for k in src:gmatch('L%["(.-)"%]') do keys[k] = true end
local n = 0
for _ in pairs(keys) do n = n + 1 end
check("EssentialsGuide.lua read", n > 30, n)
for _, loc in ipairs({ "deDE", "esES", "frFR", "ruRU", "koKR", "zhCN" }) do
	local lf = read("Locales/" .. loc .. ".lua") or ""
	local have, missing = {}, {}
	for k in lf:gmatch('\nL%["(.-)"%]%s*=') do have[k] = true end
	for k in pairs(keys) do if not have[k] then missing[#missing + 1] = k end end
	table.sort(missing)
	check(loc .. ": every line of the guide", #missing == 0, table.concat(missing, " | "))
end

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
