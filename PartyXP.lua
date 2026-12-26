-- Party XP (the XP Bar's "Party XP" switch, off to start): party members who run Essentials with
-- it on share their level and XP; the XP Bar shows a mark for each one at the player's level and
-- lists them all in its hover (XPBar.lua LayParts, TipRows).
--
-- How: an addon message of our own prefix (C_ChatInfo.RegisterAddonMessagePrefix /
-- SendAddonMessage, ChatInfoDocumentation.lua; heard as CHAT_MSG_ADDON) to the party (or the
-- dungeon finder's group: INSTANCE_CHAT), never a raid. Each message carries the sender's GUID,
-- so a member is known by GUID and matched to the party's units (the realm part of a name is ""
-- on this client: names are never keys); a message is taken only from the member it names
-- (its sender is that unit: Heard). Sent when the player's XP or level changes and when
-- someone new joins the party, at most once every 10 s (a single trailing timer), never in a
-- fight (held until it ends) or while the game keeps addons from chatting
-- (C_ChatInfo.InChatMessagingLockdown). Members who leave are forgotten. No timer otherwise.
--
-- Message: "1\t<GUID>\t<level>\t<xp>\t<xp to level>" (xp to level 0 at the level cap).

-- luacheck: read globals LE_PARTY_CATEGORY_INSTANCE LE_PARTY_CATEGORY_HOME UnitXP UnitXPMax GetMaxPlayerLevel C_ChatInfo
-- luacheck: read globals Ambiguate Constants

local _, ns = ...
if ns.off then return end

local G = ns.Reader("xpBar")
local Safe = ns.Safe

local PREFIX = "GloweyEssXP"   -- (16 letters at most; not Daylight UI's, not the update check's)
local GAP = 10                 -- s at least between two sends

local members = {}             -- GUID -> { name, class, level, cur, max }
local frame
local lastSent, queued, holding = -math.huge, false, false
local registered = false

local function On() return G("enabled") == true and G("partyXP") == true end

local function Read(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, v, w = pcall(fn, ...)
	if not ok or not Safe(v) or not Safe(w) then return nil end
	return v, w
end

-- The party's channel: the dungeon finder's group, or the party; nil solo or in a raid.
local function Channel()
	if Read(IsInRaid) then return nil end
	local inst, home = LE_PARTY_CATEGORY_INSTANCE, LE_PARTY_CATEGORY_HOME
	if not Read(IsInGroup) then return nil end
	if inst and Read(IsInGroup, inst) and not Read(IsInGroup, home) then return "INSTANCE_CHAT" end
	return "PARTY"
end

-- The party's units by GUID, now.
local function PartyByGuid()
	local out = {}
	if Read(IsInRaid) then return out end
	for i = 1, 4 do
		local unit = "party" .. i
		local guid = Read(UnitGUID, unit)
		if type(guid) == "string" then out[guid] = unit end
	end
	return out
end

local function Message()
	local guid = Read(UnitGUID, "player")
	local level = Read(UnitLevel, "player")
	if type(guid) ~= "string" or type(level) ~= "number" then return nil end
	local cur, max = Read(UnitXP, "player"), Read(UnitXPMax, "player")
	local cap = Read(GetMaxPlayerLevel)
	if type(cap) == "number" and level >= cap then cur, max = 0, 0 end
	if type(cur) ~= "number" or type(max) ~= "number" then return nil end
	return ("1\t%s\t%d\t%d\t%d"):format(guid, level, math.floor(cur), math.floor(max))
end

local function Locked()
	local C = C_ChatInfo
	if not (C and type(C.InChatMessagingLockdown) == "function") then return false end
	local ok, on = pcall(C.InChatMessagingLockdown)
	return not ok or not Safe(on) or on == true
end

local function Send()
	queued = false
	if not On() then return end
	local channel = Channel()
	if not channel then return end
	if InCombatLockdown() or Locked() then
		-- (Sent once the fight ends: PLAYER_REGEN_ENABLED.)
		holding = true
		return
	end
	local text = Message()
	if not text then return end
	lastSent = GetTime()
	pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, channel)
end

local function SendSoon()
	if queued or not On() or not Channel() then return end
	queued = true
	C_Timer.After(math.max(0.5, GAP - (GetTime() - lastSent)), Send)
end

local function Repaint()
	if ns.XPBarRepaint then ns.XPBarRepaint() end
end

-- The sender's character name alone: Ambiguate(sender, "none") (PlayerScriptDocumentation.lua;
-- Blizzard's Forever chat code does the same, TextToSpeechFrame.lua:974), then anything from a "-"
-- on cut (a realm part, or the "-" left by this client's empty realm name). A character name holds
-- no "-". nil when unreadable or secret.
local function SenderName(sender)
	if not Safe(sender) or type(sender) ~= "string" or sender == "" then return nil end
	local who = sender
	if type(Ambiguate) == "function" then
		local ok, short = pcall(Ambiguate, sender, "none")
		if ok and Safe(short) and type(short) == "string" and short ~= "" then who = short end
	end
	who = who:match("^([^%-]+)")
	return who
end

-- A party unit's name as SenderName gives it, "First Surname". UnitName's second answer is the
-- surname on this client, joined with the client's own separator (blizzard_framexmlutil/camelot/
-- nameutil.lua), a space (blizzard_chatframebase/shared/slashcommands.lua:1163), as EnemyNearby.lua's
-- FullName does; the first name alone where there is none.
local function UnitWhole(name, surname)
	if type(surname) == "string" and surname ~= "" then
		local C = type(Constants) == "table" and Constants.CharacterNameSeparatorConsts
		local sep = type(C) == "table" and C.CHARACTERNAME_SURNAME_SEPARATOR
		if not Safe(sep) or type(sep) ~= "string" or sep == "" then sep = " " end
		name = name .. sep .. surname
	end
	return name:match("^([^%-]+)")
end

-- A message counts only from the member it is about: the GUID inside it must be a party unit's
-- and the sender that unit (CHAT_MSG_ADDON's 4th value, ChatInfoDocumentation.lua), so one member
-- can't set another's level or XP. (Read: nil when either half of the name is secret.)
local function Heard(prefix, text, sender)
	if prefix ~= PREFIX or not Safe(text) or type(text) ~= "string" then return end
	local guid, level, cur, max = text:match("^1\t([^\t]+)\t(%d+)\t(%d+)\t(%d+)$")
	if not guid or guid == Read(UnitGUID, "player") then return end
	local unit = PartyByGuid()[guid]
	if not unit then return end
	local name, surname = Read(UnitName, unit)
	if type(name) ~= "string" or name == "" then return end
	local who = SenderName(sender)
	if not who or who ~= UnitWhole(name, surname) then return end
	local _, class = Read(UnitClass, unit)
	members[guid] = { name = name, class = type(class) == "string" and class or nil,
		level = tonumber(level), cur = tonumber(cur), max = tonumber(max) }
	Repaint()
end

-- The roster changed: those gone are forgotten; someone new hears ours.
local function Roster()
	local now = PartyByGuid()
	local changed = false
	for guid in pairs(members) do
		if not now[guid] then
			members[guid] = nil
			changed = true
		end
	end
	frame.known = frame.known or {}
	local fresh = false
	for guid in pairs(now) do
		if not frame.known[guid] then fresh = true end
	end
	frame.known = now
	if fresh then SendSoon() end
	if changed then Repaint() end
end

local EVENTS = { "CHAT_MSG_ADDON", "GROUP_ROSTER_UPDATE", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP",
	"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }

local function OnEvent(_, event, a, b, _, d)
	if event == "CHAT_MSG_ADDON" then
		Heard(a, b, d)
	elseif event == "GROUP_ROSTER_UPDATE" then
		Roster()
	elseif event == "PLAYER_XP_UPDATE" then
		if a == nil or a == "player" then SendSoon() end
	elseif event == "PLAYER_REGEN_ENABLED" then
		if holding then
			holding = false
			SendSoon()
		end
	else
		SendSoon()
	end
end

local listening = false
local function Listen()
	local on = On()
	if on == listening then return end
	listening = on
	if not frame then
		frame = CreateFrame("Frame")
		frame:SetScript("OnEvent", OnEvent)
	end
	for _, e in ipairs(EVENTS) do
		if on then pcall(frame.RegisterEvent, frame, e) else pcall(frame.UnregisterEvent, frame, e) end
	end
	if on then
		if not registered and C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
			registered = pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
		end
		frame.known = PartyByGuid()
		SendSoon()
	else
		wipe(members)
		queued, holding = false, false
	end
	Repaint()
end

ns.PartyXP = {
	PREFIX = PREFIX,
	-- The members heard from, by name: { name, class, level, cur, max } each.
	List = function()
		local out = {}
		if not On() then return out end
		for _, m in pairs(members) do out[#out + 1] = m end
		table.sort(out, function(x, y) return x.name < y.name end)
		return out
	end,
}

ns.me.On("Login", Listen)
ns.me.On("SettingChanged", function(scope, path)
	if scope ~= ns.ADDON then return end
	if path == nil or path == "" or path == "xpBar.enabled" or path == "xpBar.partyXP" then Listen() end
end)
