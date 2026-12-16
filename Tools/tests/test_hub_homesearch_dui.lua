-- mods: InfoPanel,Buffs,Chat
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Daylight UI 3.0's Home search with Glowey's plugins folded into the "Glowey's" hub (two or more
-- joined: the owner's setup). Home lists hits from Options.Search (DaylightUI Options/Home.lua:773)
-- and opens one with OptionsPanel.OpenResult (Home.lua:702, Panel.lua:1295 -> Panel.Show ->
-- Options.GetPage). Both walk only shown pages (Registry.lua:185-221), and the hub hides a folded
-- plugin's pages unless it's the open one or a search is on (GloweyLib Hub.lua). Before Hub MINOR 5
-- only the window's own search box (OptionsPanel.Search) counted as a search: Home found none of
-- the folded plugins' settings, and a hit could not open its page.
local E = "DaylightEssentials"
local ns = NSOF[E]
local D = DaylightUI
-- (A second member joins before login, as a second plugin does at its file load: both fold.)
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
local mod = D:GetModule(E)
check("Essentials folded into the hub", mod and mod.section == "plugin:GloweyHub", mod and tostring(mod.section))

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
local h2 = hitFor("zebra", "Zebra Stripes")
check("and the other folded plugin's", h2 ~= nil)
check("after the search: the folded pages are listed again only for the open plugin",
	O.GetPage(h and h.page.id or (E .. ".halo")) == nil)

-- Picking a hit opens its page at the setting (Panel.OpenResult), not Home.
if h then
	P.OpenResult(h.page.id, { h.item.key })
	Advance(0.5)
	check("a hit opens its page", P.Current() == h.page.id, tostring(P.Current()) .. " / " .. tostring(h.page.id))
	check("its page stays openable (the plugin is the open one)", O.GetPage(h.page.id) ~= nil)
else
	check("a hit opens its page", false, "no hit")
end
-- The window's own search box (OptionsPanel.Search, MINOR 3) still lists them.
P.Search("zebra")
Advance(0.2)
check("the search box still finds the folded pages", hitFor("zebra", "Zebra Stripes") ~= nil)
P.Search("")
Advance(0.5)
if P.IsShown() then P.Toggle() end
Advance(0.5)

out[#out + 1] = (#fails == 0 and "PASS" or "FAIL") .. ": " .. checks .. " checks, " .. #fails .. " failed"
	.. (#fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "")
out[#out + 1] = "other errors: " .. #(ERRORS or {})
return table.concat(out, "\n")
