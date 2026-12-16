-- mods: InfoPanel,Quests
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
--[==[before
REAL_GEOMETRY = true
ObjectiveTrackerManager = {}
QUESTS = {}
C_QuestLog.GetNumQuestLogEntries = function() return #QUESTS + (#QUESTS > 0 and 1 or 0), #QUESTS end
C_QuestLog.GetInfo = function(i)
	if #QUESTS == 0 then return nil end
	if i == 1 then return { isHeader = true, title = "Elwynn Forest" } end
	local id = QUESTS[i - 1]
	return id and { questID = id, title = "Quest " .. id, level = 10 } or nil
end
C_QuestLog.GetNumQuestWatches = function() return #QUESTS end
C_QuestLog.GetQuestIDForQuestWatchIndex = function(i) return QUESTS[i] end
C_QuestLog.GetLogIndexForQuestID = function(id) for i, q in ipairs(QUESTS) do if q == id then return i + 1 end end end
C_QuestLog.GetTitleForQuestID = function(id) return "Quest " .. id end
C_QuestLog.GetQuestObjectives = function()
	return { { text = "0/8 Wolves", finished = false, numFulfilled = 0, numRequired = 8, type = "monster" } }
end
]==]
-- XP Bar docked under Daylight UI's own quest tracker (its real InfoPanel and Quests files) with a
-- damage meter window of the player's own (API.AddMeterWindow) moved to the screen's bottom right,
-- under the tracker: the box never draws over the window. A player's report (2026-12-15): the
-- window's rows showed through the box's bottom rows (Time to Level ... Rested XP). The window
-- fading out of combat (meter fade "ooc", to nothing): only faded out completely does the whole box
-- show over its spot, back to the bar alone the moment it fades in (mouseover, a fight); a
-- window shown only in a fight frees the room out of it and takes it back when the fight starts.
-- (The stand-in answers Daylight UI's version as 2.5.4 for every test; this one runs on 3.0's files,
-- the version the XP Bar's fade hooks were read in: said so here.)
do
	local meta = C_AddOns.GetAddOnMetadata
	C_AddOns.GetAddOnMetadata = function(name, field)
		if name == "DaylightUI" and field == "Version" then return "3.0" end
		return meta(name, field)
	end
end
UnitLevel = function() return 20 end
UnitXP = function() return 4000 end
UnitXPMax = function() return 10000 end
IsPlayerAtEffectiveMaxLevel = function() return false end
GetXPExhaustion = function() return 2000 end
Login()
Advance(3)
local D = DaylightUI
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local function fmt(...) local t = {} for i = 1, select("#", ...) do t[#t + 1] = string.format("%.1f", (select(i, ...)) or -1) end return table.concat(t, " ") end

D:Set("Quests", "box", true)
D:Set("DaylightEssentials", "xpBar.enabled", true)
-- (The player's meter fade: its own, out of combat, all the way out.)
D:Set("InfoPanel", "meter.ownFade", true)
D:Set("InfoPanel", "meter.fade.mode", "ooc")
D:Set("InfoPanel", "meter.fade.delay", 0)
D:Set("InfoPanel", "meter.fade.alpha", 0)
Advance(2)
local API = D.API
local bar = _G.DaylightEssentialsXPBar
local holder = API.GetFrame("questtracker")
check("the tracker and the bar are there", holder and bar and bar:IsShown())
QUESTS = { 101, 102, 103 }
Fire("QUEST_LOG_UPDATE") Fire("QUEST_WATCH_LIST_CHANGED")
Advance(3)
local QT = NSOF["DaylightUI_Quests"].Tracker
local list = QT.box:IsShown() and QT.box or QT.view
local fullH = bar:GetHeight()
check("three quests: the bar hangs under the list, the whole box (rows too)", bar:IsShown() and bar:GetTop() < list:GetBottom()
	and fullH > 40, fmt(bar:GetTop(), list:GetBottom(), fullH))

-- A damage meter window of the player's own, moved by its mover to the screen's bottom right, its
-- top 40 px under the list's bottom: room for the bar alone, not the whole box.
local id = API.AddMeterWindow("damage")
Advance(2)
local win = API.GetMeterWindow(id)
check("the meter window is made and shows", win and win:IsShown(), tostring(id))
local key = "infopanel.meter." .. id
local function MoveWindow(gapUnder)
	local w, h = win:GetWidth(), win:GetHeight()
	local ui = UIParent:GetEffectiveScale()
	local s = win:GetEffectiveScale() / ui
	local top = list:GetBottom() * list:GetEffectiveScale() / ui - gapUnder
	local x = UIParent:GetWidth() / 2 - w * s / 2 - 10
	local y = top - h * s / 2 - UIParent:GetHeight() / 2
	D.DB.Positions()[key] = { x, y }
	D.Movers.Apply(key)
	Advance(2)
end
-- Whether the window can be seen: shown and not faded all the way out.
local function Seen() return win:IsVisible() and win:GetAlpha() > 0 end
local function Overlap(tag)
	local s1, s2 = bar:GetEffectiveScale(), win:GetEffectiveScale()
	local bl, br, bt, bb = bar:GetLeft() * s1, bar:GetRight() * s1, bar:GetTop() * s1, bar:GetBottom() * s1
	local wl, wr, wt, wb = win:GetLeft() * s2, win:GetRight() * s2, win:GetTop() * s2, win:GetBottom() * s2
	local across = bl < wr and br > wl
	check(tag .. ": the window is under the bar's span (a real overlap test)", across, fmt(bl, br, wl, wr))
	local clear = not bar:IsVisible() or not Seen() or bb >= wt
	check(tag .. ": the bar's box never overlaps the meter window while it can be seen", clear,
		("bar %s  window %s  barShown=%s winAlpha=%.2f"):format(fmt(bl, br, bt, bb), fmt(wl, wr, wt, wb),
			tostring(bar:IsVisible()), win:GetAlpha()))
	return bb, wt
end
local function Whole(tag)
	check(tag .. ": the whole box", bar:IsShown() and math.abs(bar:GetHeight() - fullH) < 1, fmt(bar:GetHeight(), fullH))
end
local function BarAlone(tag)
	check(tag .. ": the bar alone", bar:IsShown() and bar:GetHeight() < fullH - 10, fmt(bar:GetHeight(), fullH))
end
-- Every few frames of a fade: while any of the window can be seen, the bar alone and clear of it.
local function Through(tag, seconds)
	local bad, worst = 0, ""
	for _ = 1, math.floor(seconds / 0.05) do
		Advance(0.05, 0.05)
		if Seen() and win:GetAlpha() > 0.15 then
			local s1, s2 = bar:GetEffectiveScale(), win:GetEffectiveScale()
			if bar:IsVisible() and bar:GetBottom() * s1 < win:GetTop() * s2 then
				bad = bad + 1
				worst = fmt(win:GetAlpha(), bar:GetBottom() * s1, win:GetTop() * s2)
			end
		end
	end
	check(tag .. ": never over the window while it shows (alpha over 0.15)", bad == 0, bad .. " " .. worst)
end

MoveWindow(40)

-- The mouse on the window: it shows; the bar alone, clear of it.
MOUSE[win] = true
Advance(2)
check("mouse on the window: it shows", win:GetAlpha() > 0.9, fmt(win:GetAlpha()))
local bb, wt = Overlap("mouse on the window")
BarAlone("mouse on the window")
check("mouse on the window: a gap over the window", bar:IsShown() and bb - wt >= 2, fmt(bb, wt))

-- The mouse gone, out of combat: the meter fades all the way out (its own fade, "ooc", alpha 0).
-- Part way, still the bar alone; at nothing, the whole box (the player's ask, 2026-12-15).
MOUSE[win] = nil
Advance(0.3, 0.05)
check("fading out: part way", win:GetAlpha() > 0.1 and win:GetAlpha() < 1, fmt(win:GetAlpha()))
BarAlone("fading out, part way")
Advance(2)
check("out of combat: the meter faded out (alpha only, still shown)", win:IsShown() and win:GetAlpha() == 0,
	fmt(win:GetAlpha()))
Whole("faded out completely")

-- The mouse back on it: back to the bar alone as it fades in, never over it.
MOUSE[win] = true
Through("mouse back on", 1)
BarAlone("mouse back on")
Overlap("mouse back on")
MOUSE[win] = nil
Advance(3)
Whole("mouse gone, faded out again")

-- A fight: the meter fades back in, the bar alone and clear of it from the first frames.
COMBAT = true
Fire("PLAYER_REGEN_DISABLED")
Through("the fight starting", 1)
check("in the fight: the meter back in", win:GetAlpha() > 0.9, fmt(win:GetAlpha()))
BarAlone("in the fight")
Overlap("in the fight")
COMBAT = false
Fire("PLAYER_REGEN_ENABLED")
Advance(3)
Whole("after the fight, faded out")

-- Moved further down (room for the whole box): the whole box, shown or faded.
MoveWindow(fullH + 30)
MOUSE[win] = true
Advance(2)
Overlap("window moved further down, shown")
Whole("window moved further down, shown")
MOUSE[win] = nil
Advance(3)
Whole("window moved further down, faded")

-- Shown only in a fight (the window's In Combat): hidden out of it, the box takes its room; the fight
-- starting shows it, the box makes room again.
MoveWindow(40)
D:Set("InfoPanel", "meters.windows." .. id .. ".inCombat", true)
Advance(3)
check("in-combat only, out of the fight: the window is hidden", not win:IsShown())
Whole("window hidden")
COMBAT = true
Fire("PLAYER_REGEN_DISABLED")
Through("in-combat only window, the fight starting", 1)
check("the fight: the window shows", win:IsShown())
BarAlone("in-combat only window, in the fight")
Overlap("in-combat only window, in the fight")
COMBAT = false
Fire("PLAYER_REGEN_ENABLED")
Advance(5)
check("after the fight: the window hidden again", not win:IsShown())
Whole("after the fight")

-- The player's own layout (2026-12-15, after the first fix): Polestar's guide docked on the tracker
-- with a Journey card joined under it (its child, Polestar_Skins' Atlas), the meter window under
-- that. The gap under the guide counts the card (GuideBelow); the first fix also put that whole
-- gap between the box and the meter, so with room for the bar it showed nothing at all.
D:Set("InfoPanel", "meters.windows." .. id .. ".inCombat", false)
Advance(3)
local hl, ht = holder:GetLeft(), holder:GetTop()
local bl0, br0, bt0 = list:GetLeft(), list:GetRight(), list:GetTop()
local layer = CreateFrame("Frame", "PolestarUIParent", UIParent)
layer:SetAllPoints(UIParent)
local guide = CreateFrame("Frame", "PolestarGuideFrame", layer)
guide:SetSize(br0 - bl0, 200)
guide:SetPoint("TOPLEFT", holder, "TOPLEFT", bl0 - hl, bt0 - ht)
guide:SetPoint("TOPRIGHT", holder, "TOPLEFT", br0 - hl, bt0 - ht)
local journey = CreateFrame("Frame", nil, guide)
journey:SetPoint("TOPLEFT", guide, "BOTTOMLEFT", 0, -2)
journey:SetPoint("TOPRIGHT", guide, "BOTTOMRIGHT", 0, -2)
journey:SetHeight(90)
journey:Show()
guide:Show()
Fire("QUEST_LOG_UPDATE")
Advance(3)
list = journey   -- (the window goes under the card: MoveWindow measures from it)
local stripH = 26
for _, room in ipairs({ stripH + 14, fullH + 14 }) do
	MoveWindow(room)
	local tag = room < fullH and "guide + Journey card, room for the bar" or "guide + Journey card, room for the box"
	MOUSE[win] = true
	Advance(2)
	check(tag .. ": the bar shows", bar:IsShown())
	check(tag .. ": under the Journey card", bar:IsShown() and bar:GetTop() <= journey:GetBottom() - 3,
		fmt(bar:GetTop(), journey:GetBottom()))
	if room < fullH then BarAlone(tag) else Whole(tag) end
	Overlap(tag)
	MOUSE[win] = nil
	Advance(3)
	Whole(tag .. ", faded out")
	COMBAT = true
	Fire("PLAYER_REGEN_DISABLED")
	Through(tag .. ", a fight starting", 1)
	if room < fullH then BarAlone(tag .. ", in a fight") else Whole(tag .. ", in a fight") end
	Overlap(tag .. ", in a fight")
	COMBAT = false
	Fire("PLAYER_REGEN_ENABLED")
	Advance(3)
end


local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "",
	#errs, table.concat(errs, "\n--\n"))
