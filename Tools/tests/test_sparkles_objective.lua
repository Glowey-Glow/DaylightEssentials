-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Loot Sparkles: Objective Line. Off to start: a sparkling quest object shows its glints and no
-- objective text. On: under the glints the player sees the object's objective as the game words it
-- on its tooltip ("Webwood Egg: 3/8", the QuestObjective line, leading " - " dropped), read once as
-- it lights (a later tooltip change isn't read until the object lights again). Without a tooltip
-- line, the quest log's unfinished objective naming it ("Webwood Egg: 3/8"). Nothing on a herb.
-- The row shows on Daylight UI's real options window, grayed while Quest Objects is off.
--[==[before
Enum = Enum or {}
Enum.TooltipDataLineType = Enum.TooltipDataLineType or {}
Enum.TooltipDataLineType.QuestObjective = 8
SOFT_ON = false
OBJECT_NAME = "Webwood Egg"
TIP_LINES = { { type = 0, leftText = "Webwood Egg" }, { type = 8, leftText = " - Webwood Egg: 3/8" } }
TIP_READS = 0
local exists = UnitExists
UnitExists = function(u) if u == "softinteract" then return SOFT_ON end return exists(u) end
UnitIsGameObject = function(u) return u == "softinteract" and SOFT_ON end
local name = UnitName
UnitName = function(u) if u == "softinteract" then return OBJECT_NAME end return name(u) end
UnitIsDead = function() return false end
C_QuestLog = C_QuestLog or {}
C_QuestLog.UnitIsRelatedToActiveQuest = function(u) return u == "softinteract" and IS_QUEST ~= false end
C_QuestLog.GetNumQuestLogEntries = function() return 1 end
C_QuestLog.GetQuestIDForLogIndex = function() return 101 end
C_QuestLog.GetQuestObjectives = function() return { { text = "Webwood Egg: 3/8", finished = false } } end
C_TooltipInfo = C_TooltipInfo or {}
C_TooltipInfo.GetUnit = function() TIP_READS = TIP_READS + 1 return { lines = TIP_LINES } end
C_NamePlate = C_NamePlate or {}
PLATE = CreateFrame("Frame", "TestSoftPlate", UIParent)
C_NamePlate.GetNamePlateForUnit = function(u) if u == "softinteract" and SOFT_ON then return PLATE end end
]==]
-- (The stand-in's SetParent only notes the parent: here it moves the frame into the new parent's
-- children too, as the game's does, so the plate's children are what's on it.)
do
	local function Methods(fn, depth)
		for i = 1, 40 do
			local n, v = debug.getupvalue(fn, i)
			if not n then return nil end
			if n == "METHODS" then return v end
			if type(v) == "function" and depth < 10 then
				local m = Methods(v, depth + 1)
				if m then return m end
			end
		end
	end
	local M = Methods(getmetatable(UIParent).__index, 0)
	local set = M.SetParent
	M.SetParent = function(s, p)
		local old = rawget(s, "__parent")
		if type(old) == "table" and rawget(old, "__kids") then
			for i, k in ipairs(old.__kids) do if k == s then table.remove(old.__kids, i) break end end
		end
		if type(p) == "table" and rawget(p, "__kids") then p.__kids[#p.__kids + 1] = s end
		return set(s, p)
	end
end
Login() Advance(2)
local D = DaylightUI
local ns = NSOF.DaylightEssentials
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local errBefore = #ERRORS
D:Set("DaylightEssentials", "lootSparkles.enabled", true)
D:Set("DaylightEssentials", "lootSparkles.glints", true)
D:Set("DaylightEssentials", "lootSparkles.questObjects", true)
Advance(8)   -- (past the start wait)

-- Every shown text under the soft target's plate.
local function Texts(root)
	local found, seen = {}, {}
	local function walk(f)
		if seen[f] then return end
		seen[f] = true
		for _, r in ipairs({ f:GetRegions() }) do
			if r.GetText and r:IsShown() and r:GetText() then found[#found + 1] = r:GetText() end
		end
		for _, c in ipairs({ f:GetChildren() }) do if c:IsShown() then walk(c) end end
	end
	walk(root)
	return found
end
local function Has(t) for _, s in ipairs(Texts(PLATE)) do if s == t then return true end end return false end
local function Glints() for _, c in ipairs({ PLATE:GetChildren() }) do if c:IsShown() then return true end end return false end
local function Light() SOFT_ON = true Fire("PLAYER_SOFT_INTERACT_CHANGED") Advance(0.5) end
local function Dark() SOFT_ON = false Fire("PLAYER_SOFT_INTERACT_CHANGED") Advance(0.5) end

check("Objective Line is off to start (its default)", D:Get("DaylightEssentials", "lootSparkles.questLine") == false)
Light()
check("a quest object lights: its glints show on the plate", Glints())
check("... and no objective text (Objective Line off)", not Has("Webwood Egg: 3/8"), table.concat(Texts(PLATE), " | "))
Dark()

D:Set("DaylightEssentials", "lootSparkles.questLine", true) Advance(0.5)
Light()
check("Objective Line on: 'Webwood Egg: 3/8' under the glints", Has("Webwood Egg: 3/8"), table.concat(Texts(PLATE), " | "))
local reads = TIP_READS
TIP_LINES[2].leftText = " - Webwood Egg: 4/8"
Fire("PLAYER_SOFT_INTERACT_CHANGED") Advance(0.5)
check("read once as it lights: the same object stays 3/8, no new tooltip read", Has("Webwood Egg: 3/8") and TIP_READS == reads,
	TIP_READS - reads)
Dark()
check("it goes with the glints", not Has("Webwood Egg: 3/8"))
Light()
check("lit again: read again (4/8)", Has("Webwood Egg: 4/8"), table.concat(Texts(PLATE), " | "))
Dark()

-- No objective line on the tooltip: the quest log's objective naming it.
TIP_LINES = { { type = 0, leftText = "Webwood Egg" } }
Fire("QUEST_LOG_UPDATE") Advance(0.2)
Light()
check("no tooltip line: the quest log's 'Webwood Egg: 3/8'", Has("Webwood Egg: 3/8"), table.concat(Texts(PLATE), " | "))
Dark()

-- The row on Daylight UI's real options window: shown, grayed while Quest Objects is off.
local function Row(root, want)
	local seen = {}
	local function walk(fr)
		if seen[fr] then return nil end
		seen[fr] = true
		for _, r in ipairs({ fr:GetRegions() }) do
			if r.GetText and r:IsVisible() and r:GetText() == want then return fr end
		end
		for _, c in ipairs({ fr:GetChildren() }) do
			if c:IsVisible() then
				local a = walk(c)
				if a then return a end
			end
		end
	end
	return walk(root)
end
ns.Host.OpenOptions("lootSparkles") Advance(1.5)
local win = _G.DaylightUIOptions
local row = win and Row(win, "Objective Line")
check("shown row 'Objective Line'", row ~= nil and row:IsVisible())
check("... not grayed with Quest Objects on", row and row.disabled ~= true)
D:Set("DaylightEssentials", "lootSparkles.questObjects", false) Advance(1)
row = win and Row(win, "Objective Line")
check("... grayed with Quest Objects off", row and row.disabled == true, row and tostring(row.disabled))
D.OptionsPanel.Toggle() Advance(1)

local errs = {} for i = errBefore + 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
