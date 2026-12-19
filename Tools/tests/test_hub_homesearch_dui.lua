-- mods: InfoPanel,Buffs,Chat
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Daylight UI 3.0's Home search with two of Glowey's plugins joined (the owner's setup), on the
-- installed Daylight UI (3.0.2, API 1.30+). Since API 1.30 every page a plugin registers lands in
-- that plugin's own section (DaylightUI Options/Registry.lua addPage: page.section =
-- Options.PluginSection(owner).id), so GloweyLib Hub MINOR 6 no longer folds them into one
-- "Glowey's" entry (Hub.lua I.Forced). What a player gets, checked here:
-- - Essentials' pages are in Essentials' own section, labeled with its RegisterPlugin title, and
--   the second plugin's in its own; no empty "Glowey's" section is made.
-- - Home lists hits from Options.Search (Options/Home.lua) and opens one with
--   OptionsPanel.OpenResult (Panel.Show -> Options.GetPage): an Essentials setting is found and
--   its page opens; so is the other plugin's; the window's own search box finds them too.
-- - The settings path the welcome names is that section: "Plugins > <title>" (Hub.Path).
-- (Before Hub MINOR 6 this test asserted the fold, which can't happen on API 1.30+.)
local E = "DaylightEssentials"
local ns = NSOF[E]
local D = DaylightUI
-- (A second member joins before login, as a second plugin does at its file load.)
ns.Hub.Join({ addon = "GloweyHubSecond", dui = D, plugin = { title = "Hub Second", short = "Second" },
	module = { label = "Hub Second", defaults = { stripes = false }, options = { pages = { { id = "main", label = "Hub Second",
		groups = { { label = "Look", items = { { type = "toggle", key = "stripes", label = "Zebra Stripes",
			desc = "Draws stripes." } } } } } } } },
	words = { open = "Open", pages = "Pages" } })
Login()
Advance(3)
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
Advance(0.5)
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
Advance(0.5)

local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local O, P = D.Options, D.OptionsPanel
local api = rawget(D, "API")
check("installed Daylight UI is API 1.30 or newer (each plugin's pages in its own section)",
	type(api) == "table" and api.major == 1 and (tonumber(api.minor) or 0) >= 30,
	type(api) == "table" and (tostring(api.major) .. "." .. tostring(api.minor)) or "no API")
check("the plugins don't fold (Hub.Active false)", ns.Hub.Active(D) == false)

local own = O.PluginSection(E)
local mine = O.GetPage(E .. ".halo")
check("Essentials' Halo page is listed", mine ~= nil)
check("in Essentials' own section", mine and mine.section == own.id, mine and tostring(mine.section) .. " / " .. tostring(own.id))
check("that section is labeled with Essentials' title", own.label == "Glowey's Essentials", tostring(own.label))
local count = 0
for _, p in ipairs(own.pages or {}) do if p.owner == E then count = count + 1 end end
check("all of Essentials' pages are in it (more than the overview)", count > 1, count .. " pages")
-- (The stand-in second plugin is joined from this test, not from an addon folder of its own, so
-- Daylight UI files its page under its module's section, not "plugin:<folder>": only "not in
-- Essentials' section and not under a hub" is asserted.)
local sp = O.GetPage("GloweyHubSecond.main")
check("the other plugin's page is listed apart from Essentials'", sp and sp.section ~= own.id
	and sp.section ~= "plugin:GloweyHub", sp and tostring(sp.section))
check("no \"Glowey's\" plugin is registered", D.Plugins.Find("GloweyHub") == nil)

-- The Essentials row to look for: Halo's "Bar With a Controller" switch.
local function hitFor(q, label)
	local hits = O.Search(q)
	for _, h in ipairs(hits) do
		if h.item and h.item.label == label then return h, #hits end
	end
	return nil, #hits
end
P.Show("home")
Advance(0.5)
local h, n = hitFor("bar with a controller", "Bar With a Controller")
check("Home's search (Options.Search) finds an Essentials setting", h ~= nil, n .. " hits")
check("on Essentials' own page", h and h.page.id == E .. ".halo", h and h.page.id)
local h2 = hitFor("zebra", "Zebra Stripes")
check("and the other plugin's", h2 ~= nil)

-- Picking a hit opens its page at the setting (Panel.OpenResult), not Home.
if h then
	P.OpenResult(h.page.id, { h.item.key })
	Advance(0.5)
	check("a hit opens its page", P.Current() == h.page.id, tostring(P.Current()) .. " / " .. tostring(h.page.id))
else
	check("a hit opens its page", false, "no hit")
end
-- The window's own search box (OptionsPanel.Search) finds them too.
P.Search("zebra")
Advance(0.2)
check("the search box finds the other plugin's setting", hitFor("zebra", "Zebra Stripes") ~= nil)
P.Search("")
Advance(0.5)
if P.IsShown() then P.Toggle() end
Advance(0.5)

-- The settings path the player is sent to: the rail's own words (Hub.Path, GloweyLib Hub MINOR 6).
local path = ns.SettingsPath and ns.SettingsPath()
check("settings path names Essentials' section", path == "Plugins > Glowey's Essentials", tostring(path))
local intro = ns.WelcomeIntro and ns.WelcomeIntro() or ""
check("the welcome's first sentence carries that path",
	intro:find("(Plugins > Glowey's Essentials)", 1, true) ~= nil, intro)
check("and never the old fixed 'Plugins > Essentials'", not intro:find("Plugins > Essentials", 1, true))
-- The welcome as drawn (GloweyLib Guide's note: it reads spec.intro as it draws, through the spec's
-- metatable, EssentialsGuide.lua).
if _G.DaylightUIInstaller and _G.DaylightUIInstaller:IsShown() then _G.DaylightUIInstaller:Hide() end
ns.Guide.Welcome()
Advance(0.5)
local body
for _, c in ipairs({ UIParent:GetChildren() }) do
	if c.body and c.main and c:IsShown() then body = c.body:GetText() end
end
body = tostring(body or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
check("the welcome note shows the path", body:find("(Plugins > Glowey's Essentials)", 1, true) ~= nil, body:sub(1, 120))

out[#out + 1] = (#fails == 0 and "PASS" or "FAIL") .. ": " .. checks .. " checks, " .. #fails .. " failed"
	.. (#fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "")
out[#out + 1] = "other errors: " .. #(ERRORS or {})
return table.concat(out, "\n")
