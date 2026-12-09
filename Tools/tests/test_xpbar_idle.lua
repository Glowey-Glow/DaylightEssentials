-- mods: InfoPanel,Quests
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
--[==[before
REAL_GEOMETRY = true
ObjectiveTrackerManager = {}   -- (the game's tracker manager: Daylight UI's own tracker takes over from it)
QUESTS = {}                    -- the quest log: watched quest IDs, all under one zone header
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
-- XP Bar docked under Daylight UI's own quest tracker (its real InfoPanel and Quests files), when
-- nothing of the tracker shows: the list empty, the tracker hidden (Quests > Tracker in dungeons and
-- raids: Hide), or folded to its header. Empty or hidden, the bar sits where the tracker's top is
-- (its box's top: flush under the minimap's panel, the panel's own gap), as wide as the box; a
-- quest added after moves it down under the list, removed moves it back; folded, it stays under the
-- header. A player's report (2026-12-08): empty or hidden, the bar hung ~360 px under the panel,
-- under the list's last height. Only game events and the tracker's own frames move it here.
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
local API = D.API
local panel = API.GetFrame("infopanel")
local holder = API.GetFrame("questtracker")
local bar = _G.DaylightEssentialsXPBar
check("Daylight UI's tracker and panel are there, the bar shows", holder and panel and bar and bar:IsShown())
local box, view = QT.box, QT.view
local function Quests(list)
	QUESTS = list
	Fire("QUEST_LOG_UPDATE") Fire("QUEST_WATCH_LIST_CHANGED")
	Advance(3)
end
local function UnderList(tag)
	local b = box:IsShown() and box:GetBottom() or view:GetBottom()
	check(tag .. ": under the list (its box's bottom, a 4 px gap)", bar:IsShown() and near(bar:GetTop(), b - 4, 1)
		and bar:GetTop() < b, fmt(bar:GetTop(), b))
end
local function AtTop(tag)
	local want = panel:GetBottom() - GAP
	check(tag .. ": flush under the minimap's panel, the tracker's gap (" .. GAP .. ")", bar:IsShown()
		and near(bar:GetTop(), want, 0.5), fmt(bar:GetTop(), want, panel:GetBottom()))
	check(tag .. ": as wide as the tracker's box", near(bar:GetLeft(), box:GetLeft(), 0.5) and near(bar:GetRight(), box:GetRight(), 0.5),
		fmt(bar:GetLeft(), bar:GetRight(), box:GetLeft(), box:GetRight()))
end

-- Empty: the list 1 px tall, its box hidden.
Quests({})
check("empty: the box is hidden", not box:IsShown())
AtTop("empty")
-- A quest added: down under the list.
Quests({ 101, 102, 103 })
check("three quests: the box shows", box:IsShown())
UnderList("three quests")
-- Removed again: back up.
Quests({})
AtTop("removed again")
-- Folded to the header: under the header's box (the header shows).
Quests({ 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 111, 112 })
UnderList("twelve quests")
local tall = bar:GetTop()
QT.ToggleFold("quests")
Advance(3)
check("folded: the box still shows (the header)", box:IsShown() and box:GetHeight() < 80, fmt(box:GetHeight()))
UnderList("folded")
check("folded: moved up from under the long list", bar:GetTop() > tall + 100, fmt(bar:GetTop(), tall))
QT.ToggleFold("quests")
Advance(3)
UnderList("unfolded")
-- Hidden in a dungeon (Quests > Tracker in dungeons and raids: Hide): the holder hides, the list
-- keeps its last height.
D:Set("Quests", "instances", "hide")
IsInInstance = function() return true, "party" end
Fire("PLAYER_ENTERING_WORLD", false, false)
Advance(3)
check("in the dungeon: Daylight UI's tracker is hidden", not holder:IsShown())
AtTop("hidden in a dungeon")
-- Out again: back under the list.
IsInInstance = function() return false, "none" end
Fire("PLAYER_ENTERING_WORLD", false, false)
Advance(3)
check("out of the dungeon: the tracker shows again", holder:IsShown())
UnderList("back from the dungeon")
-- Without the box (Quests > box off): the list's own top, as wide as the minimap's box.
D:Set("Quests", "box", false)
Quests({})
Advance(2)
local want = panel:GetBottom() - GAP
check("box off, empty: flush under the minimap's panel", near(bar:GetTop(), want, 0.5), fmt(bar:GetTop(), want))
local ml, mr = D.MinimapSpan()
check("box off, empty: as wide as the minimap's box", near(bar:GetLeft(), ml, 0.5) and near(bar:GetRight(), mr, 0.5),
	fmt(bar:GetLeft(), bar:GetRight(), ml, mr))

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "",
	#errs, table.concat(errs, "\n--\n"))
