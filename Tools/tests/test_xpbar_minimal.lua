-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- XP Bar's Minimal Mode, on Daylight UI 2.5.4's real options and the real XPBar.lua: the switch is
-- on the XP Bar page (off to start, passes Daylight UI's Options.Validate, one sentence); on, the box
-- is the bar's height with its rows hidden; the mouse on it opens the whole box (downward: docked,
-- its top corners stay on the tracker), leaving closes it only after a short delay that a new hover
-- cancels; off, the box is as before and the hover changes nothing. On, the open box holds exactly
-- the hover tooltip's lines (its heading is the bar), in its order and gaps, and no tooltip shows;
-- off, the tooltip shows as ever.
UnitLevel = function() return 20 end
UnitXP = function() return 4000 end
UnitXPMax = function() return 10000 end
IsPlayerAtEffectiveMaxLevel = function() return false end
GetXPExhaustion = function() return 1500 end
Login()
Advance(3)
local D = DaylightUI
-- The tooltip, read: its lines since its last SetOwner, and how often it was shown.
local tip = { shows = 0, lines = {} }
local tipShow = GameTooltip.Show
GameTooltip.SetOwner = function() tip.lines = {} end
GameTooltip.AddLine = function(_, t) tip.lines[#tip.lines + 1] = { t } end
GameTooltip.AddDoubleLine = function(_, l, r) tip.lines[#tip.lines + 1] = { l, r } end
GameTooltip.Show = function(self, ...)
	tip.shows = tip.shows + 1
	if tipShow then return tipShow(self, ...) end
end
local O = D.Options
local E = "DaylightEssentials"
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end

-- The switch on Daylight UI's page.
local item, page
for _, p in O.Pages() do
	for _, g in ipairs(p.groups or {}) do
		for _, it in ipairs(g.items or {}) do
			if it.key == "xpBar.minimal" then item = it end
			if it.key == "xpBar.enabled" then page = p end
		end
	end
end
check("Minimal Mode is on the XP Bar page", item and page and page.label == "XP Bar" and item.type == "toggle"
	and item.label == "Minimal Mode", page and page.label)
local bad = O.Validate({ item }, page and page.defaults or {}, {}, "")
check("the row passes Daylight UI's Options.Validate", item and #bad == 0, table.concat(bad, ";"))
local pageBad = {}
O.ValidatePage(page, pageBad)
check("the XP Bar page passes Options.ValidatePage", #pageBad == 0, table.concat(pageBad, "; "))
check("its text is one short sentence", item and type(item.desc) == "string" and not item.desc:find("\n")
	and #item.desc <= 120, item and item.desc)
check("off to start", D:Get(E, "xpBar.minimal") == false, tostring(D:Get(E, "xpBar.minimal")))
check("dimmed while the XP Bar is off", item ~= nil and item.disabled(function(k) if k == "xpBar.enabled" then return false end end) == true
	and item.disabled(function(k) if k == "xpBar.enabled" then return true end end) == false)

-- The box, free.
D:Set(E, "xpBar.enabled", true)
D:Set(E, "xpBar.dock", "free")
Advance(1)
local frame = _G.DaylightEssentialsXPBar
local body = frame and frame:GetChildren()
local content = body and select(2, body:GetChildren())
local function shownRows()
	local n = 0
	for i, kid in ipairs({ content:GetChildren() }) do
		if i > 1 and kid:IsShown() then n = n + 1 end   -- (the first is the bar)
	end
	return n
end
local PAD, BAR, BAR_GAP, ROW_H, GAP = 6, 14, 5, 17, 14
-- The rows showing, in order (top down), as { label, value }.
local function boxRows()
	local t = {}
	for i, kid in ipairs({ content:GetChildren() }) do
		if i > 1 and kid:IsShown() then
			local _, _, _, _, y = kid:GetPoint(1)
			t[#t + 1] = { kid.label:GetText(), kid.value:GetText(), y = y, w = (kid.label:GetStringWidth() or 0) + GAP
				+ (kid.value:GetStringWidth() or 0) }
		end
	end
	table.sort(t, function(a, b) return a.y > b.y end)
	return t
end
check("the box shows", frame and frame:IsShown())
local fullH, fullRows = body:GetHeight(), shownRows()
check("off: the whole box, rows shown", fullRows > 0 and fullH > PAD * 2 + BAR, fullRows .. " rows, h=" .. fullH)
local enter, leave = body:GetScript("OnEnter"), body:GetScript("OnLeave")
local shows0 = tip.shows
enter(body) Advance(1)
check("off: the hover changes nothing", body:GetHeight() == fullH and shownRows() == fullRows)
check("off: the hover shows the tooltip", tip.shows == shows0 + 1, tip.shows - shows0)
-- The tooltip's lines: its heading, then its two-sided lines with blank ones between the groups.
local tipLines = tip.lines
local want, blanks = {}, 0
for i, l in ipairs(tipLines) do
	if i > 1 then
		if l[2] ~= nil then want[#want + 1] = l elseif l[1] == " " then blanks = blanks + 1 end
	end
end
check("off: the tooltip as it was (heading, This Level first, three gaps)", tipLines[1] and tipLines[1][1] == "Level 20"
	and want[1] and want[1][1] == "This Level" and blanks == 3 and #want >= 10, #tipLines .. " lines")
leave(body) Advance(1)
check("off: leaving changes nothing", body:GetHeight() == fullH and shownRows() == fullRows)

D:Set(E, "xpBar.minimal", true)
Advance(1)
check("on: the box is the bar's height", body:GetHeight() == PAD * 2 + BAR, body:GetHeight())
check("on: the frame fits it", math.abs(frame:GetHeight() - (PAD * 2 + BAR) * body:GetScale()) < 0.01, frame:GetHeight())
check("on: no row shows", shownRows() == 0, shownRows())
check("on: the bar still shows", frame:IsShown() and content:GetChildren():IsShown())
-- Open: the tooltip's lines, in the box, in order, its gaps kept; no tooltip.
local openH = PAD * 2 + BAR + BAR_GAP + (#want + blanks) * ROW_H
local function isOpen() return body:GetHeight() == openH and shownRows() == #want end
local showsOn = tip.shows
enter(body)
check("OnEnter: the whole box at once, the tooltip's lines", isOpen(), body:GetHeight() .. " vs " .. openH .. ", "
	.. shownRows() .. " rows vs " .. #want)
local got = boxRows()
local same, diff = #got == #want, ""
for i = 1, math.max(#got, #want) do
	local a, b = got[i] or {}, want[i] or {}
	if a[1] ~= b[1] or a[2] ~= b[2] then
		same = false
		diff = diff .. string.format(" #%d box %s=%s tip %s=%s;", i, tostring(a[1]), tostring(a[2]), tostring(b[1]), tostring(b[2]))
	end
end
check("on, open: the same labels and values as the tooltip, in its order", same, diff)
local fits = true
for _, r in ipairs(got) do if r.w > body:GetWidth() - PAD * 2 then fits = false end end
check("on, open: every line fits the box (nothing cut)", fits, body:GetWidth())
check("on, open: no tooltip", tip.shows == showsOn, tip.shows - showsOn)
leave(body) Advance(0.15)
check("OnLeave: still open just after (no flicker at the edge)", isOpen())
enter(body) Advance(1)
check("back on before the delay: stays open", isOpen())
check("on: still no tooltip", tip.shows == showsOn, tip.shows - showsOn)
leave(body) Advance(0.6)
check("OnLeave, after the delay: the bar again", body:GetHeight() == PAD * 2 + BAR and shownRows() == 0, body:GetHeight())
enter(body)
frame:Hide()
frame:Show()
D:Set(E, "xpBar.barHeight", 20) Advance(1)
check("put away while open: back as the bar (Bar Height followed)", body:GetHeight() == PAD * 2 + 20 and shownRows() == 0, body:GetHeight())
D:Set(E, "xpBar.barHeight", 14) Advance(1)

-- Docked under a tracker: opens downward, its top corners where they were.
local tracker = CreateFrame("Frame", "ObjectiveTrackerFrame", UIParent)
tracker:SetSize(250, 300)
tracker:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -20, -200)
tracker.GetBottom = function() return 600 end
tracker:Show()
D:Set(E, "xpBar.dock", "tracker")
Advance(1)
local function points()
	local t = {}
	for i = 1, frame:GetNumPoints() do
		local p, rel, rp, x, y = frame:GetPoint(i)
		t[#t + 1] = string.format("%s>%s:%s:%.2f:%.2f", p, rel == tracker and "tracker" or tostring(rel), rp, x or 0, y or 0)
	end
	return table.concat(t, " ")
end
local closed = points()
check("docked: hung by its top corners under the tracker", closed:find("TOPLEFT>tracker:BOTTOMLEFT", 1, true)
	and closed:find("TOPRIGHT>tracker:BOTTOMRIGHT", 1, true), closed)
local closedH = frame:GetHeight()
enter(body)
check("docked, hovered: taller, its top where it was (opens downward)", frame:GetHeight() > closedH and points() == closed,
	points() .. " h " .. closedH .. "->" .. frame:GetHeight())
leave(body) Advance(0.6)
check("docked, left: the bar again", frame:GetHeight() == closedH and points() == closed)
check("Minimal Mode on: the tooltip never showed (free and docked)", tip.shows == showsOn, tip.shows - showsOn)
-- No room under the tracker to open (just the bar's): the bar stays, and only then the tooltip has the details.
tracker.GetBottom = function() return UIParent:GetBottom() + 40 end
D:Set(E, "xpBar.barHeight", 14) Advance(1)
local lowH = frame:GetHeight()
enter(body)
check("docked, no room to open: the bar stays, the tooltip has the details", frame:GetHeight() == lowH and shownRows() == 0
	and tip.shows == showsOn + 1, frame:GetHeight() .. " " .. (tip.shows - showsOn))
leave(body) Advance(0.6)
check("docked, no room, left: the bar again", frame:GetHeight() == lowH and shownRows() == 0)
tracker.GetBottom = function() return 600 end

-- Off again: as before.
D:Set(E, "xpBar.dock", "free")
D:Set(E, "xpBar.minimal", false)
Advance(1)
check("off again: the whole box", body:GetHeight() == fullH and shownRows() == fullRows, body:GetHeight())
local showsOff = tip.shows
enter(body) Advance(1)
check("off again: the hover shows the tooltip, the box unchanged", tip.shows == showsOff + 1 and body:GetHeight() == fullH
	and shownRows() == fullRows, tip.shows - showsOff)
leave(body) Advance(1)

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
