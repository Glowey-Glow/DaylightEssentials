-- mods: InfoPanel,Quests
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
--[==[before
REAL_GEOMETRY = true
ObjectiveTrackerManager = {}
QUESTS = { 101, 102, 103 }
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
-- XP Bar docked with a guide window in the quest tracker's place (Addon Skins' Replace Tracker),
-- on Daylight UI's real InfoPanel and Quests files. A player's report (2026-12-08): Polestar's
-- guide docked there and hidden, the bar hung ~300 px under the minimap's panel, under the guide
-- that wasn't seen. Hidden in each way Polestar hides it, or OpenXP's card hidden, the bar sits
-- where the tracker's top is (flush under the panel, the panel's own gap); shown again, under the
-- guide. Stand-ins, shaped after the real code:
--   Polestar: its layer PolestarUIParent (Core/Init.lua:503) holds the window PolestarGuideFrame
--     (UI/GuideFrame.lua:3873); "hide Polestar" is the layer's SetShown (Init.lua applyLayer), the
--     window keeping its own shown flag; closing it, a fight (ui.combat "hide"), a dungeon or a
--     flight is the window's own SetShown (UI/GuideFrameWindow.lua GF.ApplyVisibility).
--   Addon Skins' Replace Tracker (Packs/RXPGuides.lua Stash, OnHolder; Packs/PolestarDock.lua
--     Dock, Apply): the tracker holder's parts moved into a hidden frame, the holder left shown,
--     the guide hung on the holder by its top corners at the box's top; the window no longer
--     shown, the parts go back and the guide goes home.
UnitLevel = function() return 20 end
UnitXP = function() return 4000 end
UnitXPMax = function() return 10000 end
IsPlayerAtEffectiveMaxLevel = function() return false end
GetXPExhaustion = function() return 0 end
Login()
Advance(3)
local D = DaylightUI
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local function near(a, b, d) return type(a) == "number" and type(b) == "number" and math.abs(a - b) <= (d or 1) end
local function fmt(...) local t = {} for i = 1, select("#", ...) do t[#t + 1] = string.format("%.1f", (select(i, ...)) or -1) end return table.concat(t, " ") end

local QT = NSOF["DaylightUI_Quests"].Tracker
local GAP = NSOF["DaylightUI_InfoPanel"].Panel.GAP
D:Set("Quests", "box", true)
D:Set("DaylightEssentials", "xpBar.enabled", true)
Advance(2)
local panel = D.API.GetFrame("infopanel")
local holder = D.API.GetFrame("questtracker")
local bar = _G.DaylightEssentialsXPBar
local box, view = QT.box, QT.view
check("the tracker shows its box, the bar under it", box:IsShown() and near(bar:GetTop(), box:GetBottom() - 4, 1),
	fmt(bar:GetTop(), box:GetBottom()))
local boxTop, boxL, boxR = box:GetTop(), box:GetLeft(), box:GetRight()

-- Addon Skins' Replace Tracker, its stash and its give-back.
local stash = CreateFrame("Frame", nil, UIParent)
stash:Hide()
local stashed = {}
local function PutAway()
	for _, k in ipairs({ holder:GetChildren() }) do stashed[#stashed + 1] = k end
	for _, k in ipairs(stashed) do
		k:SetParent(stash)
		for i, c in ipairs(holder.__kids) do if c == k then table.remove(holder.__kids, i) break end end
		stash.__kids[#stash.__kids + 1] = k
	end
end
local function GiveBack()
	for _, k in ipairs(stashed) do
		k:SetParent(holder)
		for i, c in ipairs(stash.__kids) do if c == k then table.remove(stash.__kids, i) break end end
		holder.__kids[#holder.__kids + 1] = k
	end
	stashed = {}
end
local function HangOnHolder(f)
	-- (Its top-left and top-right at the box's corners, as offsets from the holder's top-left.)
	local hl, ht = holder:GetLeft(), holder:GetTop()
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", holder, "TOPLEFT", boxL - hl, boxTop - ht)
	f:SetPoint("TOPRIGHT", holder, "TOPLEFT", boxR - hl, boxTop - ht)
end
local function GoHome(f)
	f:ClearAllPoints()
	f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -64, -240)
end
local function AtTop(tag)
	local want = panel:GetBottom() - GAP
	check(tag .. ": flush under the minimap's panel, the tracker's gap (" .. GAP .. ")", bar:IsShown()
		and near(bar:GetTop(), want, 0.5), fmt(bar:GetTop(), want))
	check(tag .. ": as wide as the tracker's box", near(bar:GetLeft(), boxL, 0.5) and near(bar:GetRight(), boxR, 0.5),
		fmt(bar:GetLeft(), bar:GetRight(), boxL, boxR))
end
local function UnderGuide(tag, g)
	check(tag .. ": under the guide (a 4 px gap)", bar:IsShown() and near(bar:GetTop(), g:GetBottom() - 4, 1),
		fmt(bar:GetTop(), g:GetBottom()))
end

-- Polestar's window docked in the tracker's place.
local layer = CreateFrame("Frame", "PolestarUIParent", UIParent)
layer:SetAllPoints(UIParent)
local guide = CreateFrame("Frame", "PolestarGuideFrame", layer)
guide:SetSize(boxR - boxL, 300)
PutAway()
HangOnHolder(guide)
guide:Show()
Fire("QUEST_LOG_UPDATE")   -- (anything that places the bar again: the window's own hooks take it from here)
Advance(2)
check("docked: the tracker's parts put away, the holder still shown", holder:IsShown() and not view:IsVisible())
UnderGuide("Polestar docked", guide)

-- Hide Polestar: the layer hides, the window keeps its shown flag (Addon Skins keeps it docked:
-- PolestarDock.lua Apply reads IsShown).
layer:Hide()
Advance(1)
check("Polestar hidden: the window shown but not seen", guide:IsShown() and not guide:IsVisible())
AtTop("Polestar hidden")
layer:Show()
Advance(1)
UnderGuide("Polestar shown again", guide)

-- The window closed (or a fight, a dungeon, a flight): its own hide. Before Addon Skins gives the
-- tracker back (its next frame), then after.
guide:Hide()
Advance(0.01)
AtTop("window closed, the tracker still put away")
GiveBack()
GoHome(guide)
Fire("QUEST_LOG_UPDATE")
Advance(2)
check("given back: under the tracker's box", near(bar:GetTop(), box:GetBottom() - 4, 1), fmt(bar:GetTop(), box:GetBottom()))
-- Opened again: docked again.
PutAway()
HangOnHolder(guide)
guide:Show()
Advance(1)
UnderGuide("window opened again", guide)
guide:Hide()
GiveBack()
GoHome(guide)
Advance(1)

-- OpenXP's card in the tracker's place, the same both ways (its parent hidden, its own hide).
local cardParent = CreateFrame("Frame", nil, UIParent)
cardParent:SetAllPoints(UIParent)
local card = CreateFrame("Frame", "OpenXPCard", cardParent)
card:SetSize(boxR - boxL, 250)
PutAway()
HangOnHolder(card)
card:Show()
Fire("QUEST_LOG_UPDATE")
Advance(2)
UnderGuide("OpenXP's card docked", card)
cardParent:Hide()
Advance(1)
AtTop("OpenXP's card's parent hidden")
cardParent:Show()
Advance(1)
UnderGuide("OpenXP's card seen again", card)
card:Hide()
Advance(0.01)
AtTop("OpenXP's card hidden")
card:Show()
Advance(1)
UnderGuide("OpenXP's card shown again", card)

-- Addon Skins' Glowey's Docker for RestedXP (its Packs/RXPDocker.lua: a plain frame on UIParent, made
-- as it is first docked), under the tracker and in its place; hidden, the tracker is back.
GiveBack()
card:Hide()
Advance(1)
local docker = CreateFrame("Frame", "GloweysDockerRXP", UIParent)
docker:SetSize(boxR - boxL, 220)
docker:Hide()
PutAway()
HangOnHolder(docker)
docker:Show()
Fire("QUEST_LOG_UPDATE")
Advance(2)
UnderGuide("Glowey's Docker for RestedXP docked", docker)
docker:SetHeight(260)
Advance(1)
UnderGuide("taller with its step", docker)
docker:Hide()
Advance(0.01)
AtTop("Glowey's Docker hidden")
docker:Show()
Advance(1)
UnderGuide("shown again", docker)

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "",
	#errs, table.concat(errs, "\n--\n"))
