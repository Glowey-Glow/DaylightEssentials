-- mods: InfoPanel,Buffs,Chat,UnitFrames
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Claims 4 and 6: Essentials' Core wrappers on Daylight UI 2.5.4's real API.lua / Movers.lua / Plugins.lua:
-- ns.DuiFrame (API.GetFrame), ns.MoverFrame (API.GetMoverFrame), ns.SuspendMover (me.SuspendMover),
-- ns.DaylightMedia (API.Media), ns.Previewing (me.IsPreviewing); the probes removed today.
Login()
Advance(3)
local D = DaylightUI
local API = D.API
local ns = NSOF.DaylightEssentials
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
-- 4: every name Essentials asks for is in API.lua's list, and gives the frame by that name.
local names = {} for _, n in ipairs(API.FRAME_NAMES) do names[n] = true end
local want = { infopanel = "DaylightUIInfoPanelBody", meter = "DaylightUIDamageMeter", threat = "DaylightUIThreatMeter", chat = "DaylightUIChatPanel", questtracker = "DaylightUIQuestTracker" }
for n, g in pairs(want) do
	local f = ns.DuiFrame(n)
	check("ns.DuiFrame('" .. n .. "') is in API.FRAME_NAMES and is _G." .. g .. (n == "questtracker" and " (Quests module not loaded: nil)" or ""),
		names[n] == true and (n == "questtracker" and f == nil or (f ~= nil and f == _G[g])), tostring(f))
end
check("ns.DuiFrame of an unknown name: nil", ns.DuiFrame("nope") == nil)
check("module enabled: Essentials adopted by Plugins.lua (needs {1,9}, API " .. API.major .. "." .. API.minor .. ")", D:GetModule("DaylightEssentials") and D:GetModule("DaylightEssentials").enabled == true)
check("API.GlowAround exists (needs 1.9)", type(API.GlowAround) == "function")
-- 6: GetMoverFrame.
check("ns.MoverFrame('infopanel') = the panel holder's mover frame", ns.MoverFrame("infopanel") == D.Movers.Get("infopanel").frame and ns.MoverFrame("infopanel") ~= nil)
check("ns.MoverFrame of a plugin key (full key) = our frame", ns.MoverFrame("plugin.DaylightEssentials.healerMana") ~= nil and ns.MoverFrame("plugin.DaylightEssentials.healerMana") == D.Movers.Get("plugin.DaylightEssentials.healerMana").frame)
if not D:GetModule("UnitFrames") then check("ns.MoverFrame('unitframes.player') with UnitFrames not loaded: nil, no error", ns.MoverFrame("unitframes.player") == nil) end
-- SuspendMover: true, and the mover really is suspended / released.
local key = "plugin.DaylightEssentials.stats"
local r1 = ns.SuspendMover("stats", true)
check("ns.SuspendMover('stats', true) -> true and Movers entry suspended", r1 == true and D.Movers.Get(key).suspended == true, tostring(r1))
local r2 = ns.SuspendMover("stats", false)
check("ns.SuspendMover('stats', false) -> true and released", r2 == true and D.Movers.Get(key).suspended == false, tostring(r2))
-- Media.
check("ns.DaylightMedia('ui-chevron.png') = DUI.MEDIA .. file", ns.DaylightMedia("ui-chevron.png") == D.MEDIA .. "ui-chevron.png", ns.DaylightMedia("ui-chevron.png"))
check("ns.DaylightMedia('../x') refused (nil)", ns.DaylightMedia("../x") == nil)
-- Previewing.
check("me.IsPreviewing exists (so the removed DUI.testMode fallback could never run on 2.5.4)", type(ns.me.IsPreviewing) == "function")
check("ns.Previewing('stats') false while locked", ns.Previewing("stats") == false)
D.Movers.Unlock()
check("ns.Previewing('stats') true while unlocked", ns.Previewing("stats") == true)
D.Movers.Lock()
-- Test mode with the part ticked: TestPartShown('plugin.DaylightEssentials.stats').
if D:GetModule("UnitFrames") then
	for _, k in ipairs({ "unitframes.player", "unitframes.party" }) do
		local e = D.Movers.Get(k)
		check("ns.MoverFrame('" .. k .. "') = UnitFrames' mover frame", e ~= nil and ns.MoverFrame(k) == e.frame)
	end
else
	out[#out + 1] = "(UnitFrames not loaded: its mover keys not checked; run with --mods ...,UnitFrames)"
end
D.SetTestMode(true)
check("test mode, part ticked: ns.Previewing = DUI.TestPartShown", ns.Previewing("stats") == (D.TestPartShown("plugin.DaylightEssentials.stats") == true) and ns.Previewing("stats") == true)
D.SetTestMode(false)
check("Style.Slug absent in 2.5.4 (the removed probe was dead)", D.Style.Slug == nil)
local errs = {} for i = 1, #ERRORS do if not ERRORS[i]:find("DaylightUI_UnitFrames/", 1, true) then errs[#errs + 1] = ERRORS[i]:sub(1, 400) end end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
