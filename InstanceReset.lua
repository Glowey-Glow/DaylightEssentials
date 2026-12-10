-- Instance Reset Note: after the group leader resets instances, one line tells the group which
-- ones ("Instances reset: The Deadmines, The Stockade."), and which couldn't be and why ("Not reset:
-- Scarlet Monastery (players inside)."). On to start (the owner's call, 2026-12-08): it speaks in
-- group chat, so 1.18.0's What's New and the welcome say so.
--
-- How it knows: the game's own line for each reset, "%s has been reset." (INSTANCE_RESET_SUCCESS),
-- and for each refusal (INSTANCE_RESET_FAILED: players inside, _FAILED_OFFLINE: someone offline,
-- _FAILED_ZONING: someone zoning in; GlobalStrings), read from CHAT_MSG_SYSTEM. The reset itself
-- isn't hooked. The names that come within a second of the first make one line (a reset of several
-- instances sends one system line each). Each string's pattern is made once and kept until the
-- string changes.
-- Where it goes: party chat (raid chat in a raid, instance chat in an instance group), only while
-- you lead the group (only the leader resets, and only the leader's client gets the lines). When the
-- game won't let addons send (C_ChatInfo.InChatMessagingLockdown, Forever's ChatInfo
-- documentation; Daylight UI's meter report checks the same, InfoPanel Report.lua), or it refuses
-- the send (ADDON_ACTION_BLOCKED / ADDON_ACTION_FORBIDDEN naming this addon), the line shows in
-- your own chat instead.
-- The game's hourly instance limit isn't counted: the client has no Lua handler for its message
-- (TRANSFER_ABORT_TOO_MANY_INSTANCES appears in no Interface file), so it can't be told reliably.
-- What it costs: up to four pattern matches per system line while on. No timers but the
-- one-second gather and the one-second hold of the line sent.

-- luacheck: read globals C_ChatInfo LE_PARTY_CATEGORY_HOME LE_PARTY_CATEGORY_INSTANCE UnitIsGroupLeader
local ADDON, ns = ...
if ns.off then return end

local L = ns.L

local KEY = "instanceReset"
local G = ns.Reader(KEY)
local Safe = ns.Safe

local P = ns.Part({ key = KEY, label = L["Instance Reset Note"] })

P.defaults = {
	-- 1.19.0: "on" is the switch (new parts start off); "enabled" was the 1.18.0-1.18.1 switch, kept
	-- at its old default with no row, only as the record Options.lua NewPartsOff reads.
	on = false,
	enabled = true,
}

P.page = { id = KEY, label = L["Instance Reset Note"],
	desc = L["Tells the group which instances were reset."],
	groups = {
		{ label = L["Instance Reset Note"], items = {
			{ type = "toggle", key = KEY .. ".on", label = L["On"],
			  tips = { { "row", L["Group leader only: one line per reset."] },
				{ "row", L["When addons can't chat, the line shows only to you."] } } },
		} },
	} }

-- The game's "%s has been reset." as a pattern with one capture (its words escaped).
local function Pattern(fmt)
	if type(fmt) ~= "string" or fmt == "" then return nil end
	-- (The game's %s and %1$s held aside, every other magic character escaped, then the capture.)
	local p = fmt:gsub("%%%d%$s", "\001"):gsub("%%s", "\001")
	p = p:gsub("([%^%$%(%)%.%[%]%*%+%-%?%%])", "%%%1")
	p = p:gsub("\001", "(.+)")
	return "^" .. p .. "$"
end
P.Pattern = Pattern

local frame
local batch, failed, gathering = {}, {}, false
local lastLine, lastId = nil, 0   -- the last line sent (shown to you if the send is refused), its number

-- The game's lines read: global string name -> the reason added to a refused name (nil: reset).
local LINES = { { "INSTANCE_RESET_SUCCESS" }, { "INSTANCE_RESET_FAILED", L["%s (players inside)"] },
	{ "INSTANCE_RESET_FAILED_OFFLINE", L["%s (someone offline)"] },
	{ "INSTANCE_RESET_FAILED_ZONING", L["%s (someone zoning in)"] } }
local made = {}   -- [global name] = { fmt, pattern }: made again only when the string changes

-- The pattern for one of the game's lines now (P.Pattern once per string seen).
local function PatternOf(global)
	local fmt = _G[global]
	local m = made[global]
	if not m or m[1] ~= fmt then
		m = { fmt, P.Pattern(fmt) }
		made[global] = m
	end
	return m[2]
end

local function Say(text)
	local chat = _G.DEFAULT_CHAT_FRAME
	if chat and chat.AddMessage then
		chat:AddMessage(L["%s: %s"]:format("|cff73a0ff" .. L["Instance Reset Note"] .. "|r", text))
	end
end

local function Locked()
	local C = C_ChatInfo
	if not (C and type(C.InChatMessagingLockdown) == "function") then return false end
	local ok, on = pcall(C.InChatMessagingLockdown)
	return not ok or not Safe(on) or on == true
end

-- Where the group's line goes: "INSTANCE_CHAT", "RAID", "PARTY", or nil when not in a group.
function P.Channel()
	local home = LE_PARTY_CATEGORY_HOME
	local inst = LE_PARTY_CATEGORY_INSTANCE
	if inst and IsInGroup(inst) and not IsInGroup(home) then return "INSTANCE_CHAT" end
	if IsInRaid() then return "RAID" end
	if IsInGroup() then return "PARTY" end
	return nil
end

local function Leader()
	if type(UnitIsGroupLeader) ~= "function" then return false end
	local ok, yes = pcall(UnitIsGroupLeader, "player")
	return ok and Safe(yes) and yes == true
end

-- The line for what was reset and what wasn't, or nil.
function P.Line(names, notReset)
	local parts = {}
	if names and #names > 0 then parts[#parts + 1] = L["Instances reset: %s."]:format(table.concat(names, L[", "])) end
	if notReset and #notReset > 0 then parts[#parts + 1] = L["Not reset: %s."]:format(table.concat(notReset, L[", "])) end
	if #parts == 0 then return nil end
	return table.concat(parts, " ")
end

function P.Flush()
	gathering = false
	local names, notReset = batch, failed
	batch, failed = {}, {}
	if not G("on") then return end
	local line = P.Line(names, notReset)
	if not line then return end
	local where = P.Channel()
	if not where or not Leader() then return end
	if Locked() then
		Say(line)
		return
	end
	local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or _G.SendChatMessage
	if type(send) ~= "function" then
		Say(line)
		return
	end
	lastId = lastId + 1
	local id = lastId
	lastLine = line
	local ok = pcall(send, line, where)
	if not ok then Say(line) end
	-- (A refusal arrives as ADDON_ACTION_BLOCKED / FORBIDDEN: OnEvent shows the line then. Forgotten
	-- a second later, unless a newer line was sent since: that one stays.)
	C_Timer.After(1, function() if lastId == id then lastLine = nil end end)
end

local function OnEvent(_, event, a, b)
	if event == "CHAT_MSG_SYSTEM" then
		if not Safe(a) or type(a) ~= "string" then return end
		local name, why
		for _, line in ipairs(LINES) do
			local pattern = PatternOf(line[1])
			name = pattern and a:match(pattern)
			if name then
				why = line[2]
				break
			end
		end
		if not name then return end
		if why then failed[#failed + 1] = why:format(name) else batch[#batch + 1] = name end
		if not gathering then
			gathering = true
			C_Timer.After(1, P.Flush)
		end
	elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
		if a == ADDON and lastLine and type(b) == "string" and b:find("SendChatMessage", 1, true) then
			Say(lastLine)
			lastLine = nil
		end
	end
end

local EVENTS = { "CHAT_MSG_SYSTEM", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }
local listening = false
local function Listen()
	local on = G("on") and true or false
	if on == listening then return end
	listening = on
	if not frame then
		frame = CreateFrame("Frame")
		frame:SetScript("OnEvent", OnEvent)
	end
	for _, e in ipairs(EVENTS) do
		if on then pcall(frame.RegisterEvent, frame, e) else pcall(frame.UnregisterEvent, frame, e) end
	end
	if not on then batch, failed = {}, {} end
end

function P.Login() Listen() end
function P.Setting() Listen() end
