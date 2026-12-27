-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- XP Bar switched on late (audit 2026-12-26, no. 3). While it is off it hears nothing, so the XP
-- gained meanwhile was counted as the first kill's after switching on (a 100 XP kill read 5100), and
-- the quest lines stayed as they were at login. Now the XP and the quests are read anew as it comes
-- on. The session's record stays, and a setting changed while it is on starts nothing anew.
--[==[before
XP, LEVEL = 1000, 20
QUESTS, DONE = {}, {}
UnitXP = function() return XP end
UnitXPMax = function() return 10000 end
UnitLevel = function() return LEVEL end
GetXPExhaustion = function() return 0 end
IsPlayerAtEffectiveMaxLevel = function() return false end
C_QuestLog.GetNumQuestLogEntries = function() return #QUESTS, #QUESTS end
C_QuestLog.GetInfo = function(i)
	local id = QUESTS[i]
	return id and { questID = id, title = "Quest " .. id, level = 10, isHeader = false } or nil
end
C_QuestLog.IsComplete = function(id) return DONE[id] == true end
GetQuestLogRewardXP = function() return 300 end
]==]
Login() Advance(2)
local D = DaylightUI
local E = "DaylightEssentials"
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local errBefore = #ERRORS
local bar = _G.DaylightEssentialsXPBar
-- A line's value as the player reads it ("This Session" -> "100 XP, 1 Kills, 0 Quests"), or nil.
local function Line(label)
	local found
	local function walk(f)
		if f.label and f.value and f:IsVisible() and f.label:GetText() == label then found = f.value:GetText() end
		for _, c in ipairs({ f:GetChildren() }) do walk(c) end
	end
	walk(bar)
	return found
end
local function Session()
	local n = (Line("This Session") or ""):match("^([%d,]+) XP")
	return n and tonumber((n:gsub(",", ""))) or nil
end
local function Switch(on) D:Set(E, "xpBar.enabled", on) Advance(1) end
local function Kill(xp)
	XP = XP + xp
	Fire("CHAT_MSG_COMBAT_XP_GAIN", "Kobold dies, you gain " .. xp .. " experience.")
	Fire("PLAYER_XP_UPDATE", "player")
	Advance(1)
end

check("XP Bar is off to start (its default)", D:Get(E, "xpBar.enabled") == false)
D:Set(E, "xpBar.dock", "free")
D:Set(E, "xpBar.session", true)
-- 5000 XP and two quests, one of them done, while it is off.
XP = 6000 Fire("PLAYER_XP_UPDATE", "player")
QUESTS, DONE = { 101, 102 }, { [101] = true }
Fire("QUEST_LOG_UPDATE") Advance(1)
Switch(true)
check("switched on: the bar shows, nothing gained yet", bar:IsVisible() and Line("This Session") == "0 XP, 0 Kills, 0 Quests", Line("This Session"))
check("switched on: Quest Log XP counts the log as it is now", Line("Quest Log XP") == "600 (2)", Line("Quest Log XP"))
check("switched on: the finished quest is there", Line("1 Quest Ready") ~= nil, Line("1 Quest Ready"))
Kill(100)
check("first kill after switching on: This Session gains its 100 XP alone", Line("This Session") == "100 XP, 1 Kills, 0 Quests", Line("This Session"))
check("first kill after switching on: XP per Kill is 100", Line("XP per Kill") == "100", Line("XP per Kill"))

-- Off again: a level gained and a quest turned in, unheard. The session's record stays.
local was = Session()
Switch(false)
check("switched off: the bar is gone", not bar:IsVisible())
LEVEL, XP = 21, 500
QUESTS, DONE = { 102 }, {}
Fire("PLAYER_LEVEL_UP", 21) Fire("PLAYER_XP_UPDATE", "player") Fire("QUEST_LOG_UPDATE") Advance(1)
Switch(true)
check("off and on again: the session's record stays", was ~= nil and Session() == was, Session())
check("off and on again: Quest Log XP counts the log as it is now", Line("Quest Log XP") == "300 (1)", Line("Quest Log XP"))
Kill(50)
check("off and on again, a level gained meanwhile: the next kill adds its 50 XP alone", was ~= nil and Session() == was + 50,
	tostring(was) .. " to " .. tostring(Session()))

-- On all along: a setting changed between the gain and its event loses nothing.
was = Session()
XP = XP + 70
D:Set(E, "xpBar.width", 300) Advance(0.5)
Fire("PLAYER_XP_UPDATE", "player") Advance(1)
check("on all along, Width changed: the 70 XP gained still count", was ~= nil and Session() == was + 70, tostring(was) .. " to " .. tostring(Session()))
QUESTS = { 102, 103, 104 }
Fire("QUEST_LOG_UPDATE") Advance(1)
check("on all along: the quest log's own event still counts it", Line("Quest Log XP") == "900 (3)", Line("Quest Log XP"))

local errs = {} for i = errBefore + 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
