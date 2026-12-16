-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Secondary Stats' fold tab on Daylight UI's REAL shell (owner, 2026-12-15: every fold tab of ours
-- drawn as Daylight UI draws its own, GloweyLib Host.FoldTab MINOR 19): its border half the look's,
-- at least 3 px, never more than the look's (DaylightUI_InfoPanel/Panel.lua: XP_BORDER on its tab),
-- not a fixed 3; the same after a look change; Daylight UI's chevron in its gray.
-- Fails on the old code (borderPx = 3 at the default look's 8: 3, not 4).
Login()
Advance(12)
local D = DaylightUI
local E = "DaylightEssentials"
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
D:Set(E, "stats.enabled", true)
D:Set(E, "stats.dock", "minimap")
Advance(1)
local tab = _G.DaylightEssentialsStatsTab
check("the Stats box's fold tab is made", tab ~= nil)
local Style = D.Style
local function want()
	local px = Style.BorderPx(D.API.GetFrame("infopanel")) or 8
	return math.min(px, math.max(3, math.floor(px * 0.5 + 0.5))), px
end
local w, px = want()
check("its border is Daylight UI's own fold tab's", tab and Style.BorderPx(tab) == w,
	("%s px (the look's %s)"):format(tostring(tab and Style.BorderPx(tab)), tostring(px)))
check("Daylight UI's chevron on it", tab and tab.icon and tab.icon:GetTexture() == D.API.Media("ui-chevron.png"))
-- A thicker look: the tab follows it, never past half (12 px: 6).
D:Set("general", "borderPx", 12)
D.Fire("StyleChanged")
Advance(0.5)
w, px = want()
check("after a look change to " .. tostring(px) .. " px: still Daylight UI's rule", tab and Style.BorderPx(tab) == w,
	tostring(tab and Style.BorderPx(tab)) .. " vs " .. tostring(w))

return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #ERRORS, table.concat(ERRORS, "\n--\n"))
