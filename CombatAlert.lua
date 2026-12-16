-- Combat Alert: a short line in the middle of the screen as a fight starts ("+ Combat", in a warm
-- red) and, if you like, as it ends ("- Combat", in green). It pops in, holds a moment and fades.
-- Move it with /dui unlock. What it costs: nothing between fights; an alert is two fades.
--
-- Three more lines, each off to start, each on its own switch:
--   * No Target: in a fight with nothing targeted (as the fight starts, or the target is cleared in
--     one): PLAYER_REGEN_DISABLED / PLAYER_TARGET_CHANGED and UnitExists("target"). Not while dead.
--   * Group Member Died: a party (or raid) member's death, said once until they're alive again.
--     Read as Blizzard's party frames read it (UnitIsDead on UNIT_HEALTH, PartyMemberFrame.lua:781),
--     and from UNIT_DIED (UnitDocumentation.lua: its GUID, matched to the group when readable).
--     A hunter's Feign Death is not a death (UnitIsFeignDeath).
--   * Aggro: in a group, with a role other than Tank, the moment a mob turns on you:
--     UNIT_THREAT_SITUATION_UPDATE for "player", then one read of UnitThreatSituation (2 or 3 =
--     it attacks you; UnitFrame.lua:1015 reads it the same way). No timer: the next event says.
--     A read kept secret says nothing.

-- luacheck: read globals UnitIsDead UnitIsFeignDeath UnitThreatSituation

local _, ns = ...
if ns.off then return end

local L = ns.L

local API = ns.API
local KEY = "combatAlert"
local G = ns.Reader(KEY)

local P = ns.Part({ key = KEY, label = L["Combat Alert"] })

P.defaults = {
	enabled = true,
	onLeave = true,
	words = "plus",
	hold = 1,
	sound = false,
	alertSound = ns.Host.DefaultAlert(),   -- (the raid warning, as before it had a choice)
	scale = 1,
	noTarget = false,
	died = false,
	aggro = false,
}

local function Off(get) return get(KEY .. ".enabled") == false end

local WORDS = {
	plus = { L["+ Combat"], L["- Combat"] },
	words = { L["Entering combat"], L["Leaving combat"] },
	short = { L["Combat"], L["Safe"] },
}

P.page = { id = KEY, label = L["Combat Alert"],
	desc = L["A short line mid-screen as a fight starts and ends."],
	groups = {
		{ label = L["Combat Alert"], items = {
			{ type = "toggle", key = KEY .. ".enabled", label = L["On"] },
			{ type = "toggle", key = KEY .. ".onLeave", label = L["When Combat Ends"] },
			{ type = "dropdown", key = KEY .. ".words", label = L["Alert Style"],
			  values = { plus = L["+/- Combat"], words = L["Entering, Leaving"], short = L["Combat, Safe"] },
			  tips = { { "plus", L["\"+ Combat\" and \"- Combat\""] },
				{ "words", L["\"Entering combat\" and \"Leaving combat\""] },
				{ "short", L["\"Combat\" and \"Safe\""] } } },
			{ type = "slider", key = KEY .. ".hold", label = L["Stays for (Seconds)"], min = 0.5, max = 3, step = 0.25 },
			{ type = "toggle", key = KEY .. ".sound", label = L["Sound on Combat Start"] },
			ns.AlertRow({ key = KEY .. ".alertSound", label = L["Alert Sound"],
			  disabled = function(get) return not get(KEY .. ".sound") end }, ns.Host.DefaultAlert(), L["Raid Warning"]),
			{ type = "slider", key = KEY .. ".scale", label = L["Size"], min = 0.7, max = 2, step = 0.05, unit = "%" },
		} },
		{ label = L["More Lines"], items = {
			{ type = "toggle", key = KEY .. ".noTarget", label = L["No Target"], disabled = Off,
			  desc = L["In a fight with nothing targeted."] },
			{ type = "toggle", key = KEY .. ".died", label = L["Group Member Died"], disabled = Off,
			  desc = L["Names a party or raid member who died."] },
			{ type = "toggle", key = KEY .. ".aggro", label = L["Aggro"], disabled = Off,
			  desc = L["A mob attacks you, in a group, without the Tank role."] },
		} },
	} }

-- The look's inks for the two lines (its BAD and GOOD), painted again on every look change.
local ENTER, LEAVE = "BAD", "GOOD"

local frame, body, text   -- frame: what /dui unlock moves; body: the line, sized by its setting
local token = 0
local previewShown = false
local W, H = 260, 40
local DEFAULT = { "CENTER", UIParent, "CENTER", 0, 160 }

-- Its size goes on the body; the moved frame only takes the size it covers on screen
-- (DaylightUI's mover keeps the moved frame's scale its own).
local function Look()
	local scale = G("scale") or 1
	body:SetScale(scale)
	frame:SetSize(W * scale, H * scale)
end

local function Words()
	return WORDS[G("words") or "plus"] or WORDS.plus
end

local function Gone(t)
	if t == token then frame:Hide() end
end

local function FadeAway(t)
	if t ~= token then return end
	API.Fade(frame, 0, "SLOW")
	C_Timer.After(API.Speed and API.Speed.SLOW or 0.4, function() Gone(t) end)
end

local function Say(word, role, hold)
	token = token + 1
	local t = token
	previewShown = hold == nil
	text:SetText(word)
	ns.Host.Ink(text, role)
	frame:SetAlpha(0)
	frame:Show()
	API.Fade(frame, 1, "FAST")
	if hold then C_Timer.After(hold, function() FadeAway(t) end) end
end

-- ---------------------------------------------------------------------------------------------
-- More lines: No Target, Group Member Died, Aggro
-- ---------------------------------------------------------------------------------------------

local function Read(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, v = pcall(fn, ...)
	if not ok or not ns.Safe(v) then return nil end
	return v
end

-- A line of its own: after "+ Combat" when both come at once, so neither hides the other.
local lineAt = 0
local function Line(word, role)
	local hold = G("hold") or 1
	local now = GetTime()
	local wait = math.max(0, lineAt - now)
	lineAt = now + wait + hold + 0.5
	if wait <= 0 then Say(word, role, hold) else C_Timer.After(wait, function() Say(word, role, hold) end) end
end

-- No Target: once per target lost in a fight (and once as one starts with none).
local noTargetSaid = false
local function CheckTarget(fighting)
	if not (G("noTarget") == true and fighting) then return end
	if Read(UnitIsDeadOrGhost, "player") then return end
	if Read(UnitExists, "target") then
		noTargetSaid = false
	elseif not noTargetSaid then
		noTargetSaid = true
		Line(L["No Target"], "WARN")
	end
end

-- Group Member Died: once per death, until they're alive again (by GUID).
local dead = {}
local function GroupUnits()
	local units = {}
	if IsInRaid and IsInRaid() then
		for i = 1, 40 do units[#units + 1] = "raid" .. i end
	elseif IsInGroup and IsInGroup() then
		for i = 1, 4 do units[#units + 1] = "party" .. i end
	end
	return units
end
local function GroupUnit(unit)
	if type(unit) ~= "string" then return false end
	if IsInRaid and IsInRaid() then return unit:match("^raid%d+$") ~= nil end
	return unit:match("^party%d$") ~= nil
end
local function CheckDeath(unit)
	if G("died") ~= true or not GroupUnit(unit) then return end
	if Read(UnitIsUnit, unit, "player") then return end
	local guid = Read(UnitGUID, unit)
	if type(guid) ~= "string" then return end
	local isDead = Read(UnitIsDead, unit)
	if isDead == nil then return end
	if isDead and Read(UnitIsFeignDeath, unit) then isDead = false end
	if not isDead then
		dead[guid] = nil
		return
	end
	if dead[guid] then return end
	dead[guid] = true
	local name = Read(UnitName, unit)
	if type(name) == "string" and name ~= "" then Line(L["%s died"]:format(name), "BAD") end
end
local function OnDied(guid)
	if G("died") ~= true or type(guid) ~= "string" or not ns.Safe(guid) then return end
	for _, unit in ipairs(GroupUnits()) do
		if Read(UnitGUID, unit) == guid then return CheckDeath(unit) end
	end
end

-- Aggro: the moment a mob turns on a player who isn't the group's tank.
local hadAggro = false
local function CheckAggro()
	if G("aggro") ~= true then return end
	local grouped = (IsInGroup and IsInGroup()) or (IsInRaid and IsInRaid())
	local role = Read(UnitGroupRolesAssigned, "player")
	if type(UnitThreatSituation) ~= "function" then return end
	local ok, status = pcall(UnitThreatSituation, "player")
	if not ok or not ns.Safe(status) then return end   -- (kept secret: says nothing, aggro as it was)
	local now = type(status) == "number" and status >= 2
	if now and not hadAggro and grouped and role ~= "TANK" then Line(L["Aggro"], "BAD") end
	hadAggro = now and true or false
end

local function Fighting() return InCombatLockdown() or Read(UnitAffectingCombat, "player") == true end

-- The game's events for the switches on now (none when all three are off).
local EXTRA = {
	noTarget = { "PLAYER_TARGET_CHANGED" },
	died = { "UNIT_HEALTH", "UNIT_DIED", "GROUP_ROSTER_UPDATE" },
	aggro = { "UNIT_THREAT_SITUATION_UPDATE" },
}
local function Listen()
	if not frame then return end
	local on = G("enabled") ~= false
	for key, events in pairs(EXTRA) do
		local want = on and G(key) == true
		for _, e in ipairs(events) do
			if want then pcall(frame.RegisterEvent, frame, e) else pcall(frame.UnregisterEvent, frame, e) end
		end
	end
end

local function OnEvent(_, event, a)
	if not G("enabled") then return end
	if event == "PLAYER_REGEN_DISABLED" then
		Say(Words()[1], ENTER, G("hold") or 1)
		lineAt = GetTime() + (G("hold") or 1) + 0.5
		if G("sound") then ns.Host.PlayAlert(G("alertSound") or ns.Host.DefaultAlert()) end
		noTargetSaid = false
		CheckTarget(true)
	elseif event == "PLAYER_REGEN_ENABLED" then
		hadAggro = false
		noTargetSaid = false
		if G("onLeave") then Say(Words()[2], LEAVE, G("hold") or 1) end
	elseif event == "PLAYER_TARGET_CHANGED" then
		CheckTarget(Fighting())
	elseif event == "UNIT_HEALTH" then
		CheckDeath(a)
	elseif event == "UNIT_DIED" then
		OnDied(a)
	elseif event == "GROUP_ROSTER_UPDATE" then
		wipe(dead)
	elseif event == "UNIT_THREAT_SITUATION_UPDATE" then
		if a == "player" then CheckAggro() end
	end
end

local function ShowPreview()
	if G("enabled") and ns.Previewing(KEY) then
		Say(Words()[1], ENTER, nil)
	elseif previewShown then
		-- Only the sample goes: an alert showing now is left to fade (test mode and unlock end as a
		-- fight starts, just as its alert shows).
		previewShown = false
		token = token + 1
		frame:Hide()
	end
end

function P.Login()
	frame = CreateFrame("Frame", "DaylightEssentialsCombatAlert", UIParent)
	frame:SetSize(W, H)
	frame:SetFrameStrata("HIGH")
	frame:SetClampedToScreen(true)
	frame:Hide()
	body = CreateFrame("Frame", nil, frame)
	body:SetSize(W, H)
	body:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	text = API.Text(body, "title", "CENTER")
	text:SetPoint("CENTER", body, "CENTER", 0, 0)
	Look()
	frame:SetScript("OnEvent", OnEvent)
	frame:RegisterEvent("PLAYER_REGEN_DISABLED")
	frame:RegisterEvent("PLAYER_REGEN_ENABLED")
	Listen()
	-- Placed now: after a /reload in a fight, the mover only places it once the fight ends.
	frame:SetPoint(unpack(DEFAULT))
	ns.me.RegisterMover(frame, KEY, L["Combat Alert"], DEFAULT)
	ns.me.RegisterTestPart(KEY, L["Combat Alert"])
end

function P.Setting()
	if not frame then return end
	Look()
	Listen()
	ShowPreview()
end

function P.Preview()
	if frame then ShowPreview() end
end
