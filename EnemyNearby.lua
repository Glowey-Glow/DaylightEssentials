-- Enemy Nearby: a small list of the enemy players seen near you lately, in the DaylightUI look:
-- their level and their name in their class color, the newest at the top. A name
-- fades as time passes without seeing them again, and leaves the list after a while (a choice).
-- Click a name to target that player; right-click it to put them on (or take them off) your Kill
-- on Sight list, which is shared by all your characters. A line in the middle of the screen (and,
-- if you like, a sound) tells you when someone on that list shows up, and, by your choice, when
-- any new enemy does. Move the list and the line with /dui unlock.
--
-- How enemies are seen: the game tells addons nothing of other players through the combat log
-- here, so only the players it names to addons count: the nameplates on screen, your target, your
-- focus and the player under the mouse. Enemy nameplates have to be shown for the list to fill
-- (the switch on its page, or the game's own key, V by default).
--
-- Secret values: in a fight the game may keep what it says about a unit secret from addons. Every
-- read is wrapped (pcall) and checked (ns.Safe) before it's compared or used; a player whose name
-- can't be read is left out quietly.
--
-- Click to target: targeting a player by name is a protected action, so each listed name is
-- covered by a secure button (SecureActionButtonTemplate, "/targetexact Name"). Those buttons can't
-- be made, moved, shown, hidden or given a new name while you're in a fight. So they sit apart from
-- the list (on UIParent, laid over its rows out of a fight), and in a fight the list keeps its
-- order: the players already listed stay in their places (clickable, dimmed once gone) and players
-- seen during the fight are added below them, clickable once it ends. Then it sorts itself again.
--
-- Rare Creatures (off to start): rare and rare elite creatures join the list (UnitClassification
-- "rare" / "rareelite") from the same nameplates, target, focus and mouseover, and from the minimap's
-- rare icons (VIGNETTE_MINIMAP_UPDATED + C_VignetteInfo.GetVignetteInfo, atlas VignetteKill /
-- VignetteKillElite as Blizzard's MapLegendFrameData.lua names them). Their name is the click's
-- "/targetexact Name", the same secure row. The client's own Vignette table holds no rares
-- (Vignette.csv, 1.60.1.71346: two rows), so the nameplates do the work unless the server adds some.
-- A rare gets its own alert line ("Rare: Name"), with the same wait before the same one alerts again.
--
-- What it costs: nothing while it's off. On, a look at each nameplate as it appears and at your
-- target, focus and mouseover as they change. No ticker: a name in sight stays bright with no
-- look (the plate, target and focus are known from their events), and one timer is set only for
-- the next moment the list changes by time (a name out of sight dims a step or leaves), or to look
-- again at a plate not readable yet, a few times at most (Schedule).

-- luacheck: read globals UnitIsDead C_VignetteInfo

local _, ns = ...
if ns.off then return end

local L = ns.L

local API = ns.API
local KEY = "enemyNearby"
local G = ns.Reader(KEY)
local Safe = ns.Safe

local P = ns.Part({ key = KEY, label = L["Enemy Nearby"] })

P.defaults = {
	enabled = true,
	inInstances = false,
	keep = 60,
	maxRows = 8,
	alwaysShow = false,
	windowless = false,
	alertNew = false,
	soundNew = false,
	alertKos = true,
	soundKos = true,
	-- (The sounds each played before they had a choice: the raid warning; the game's alarm clock.)
	kosSound = ns.Host.DefaultAlert(),
	newSound = "kit:" .. (SOUNDKIT and (SOUNDKIT.ALARM_CLOCK_WARNING_2 or SOUNDKIT.RAID_WARNING) or 12867),
	throttle = 120,
	width = 210,
	scale = 1,
	alertScale = 1,
	alertGlow = true,
	rares = false,
}

-- ---------------------------------------------------------------------------------------------
-- Small helpers
-- ---------------------------------------------------------------------------------------------

local floor, min, max = math.floor, math.min, math.max

local function Say(msg)
	if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff73a0ffEssentials|r: " .. msg) end
end

-- One read from the game, never an error (nil when it fails).
local function Read(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if not ok then return nil end
	return a, b
end

-- A yes from the game that can be trusted: readable and true.
local function Yes(v)
	if not Safe(v) then return false end
	return v and true or false
end

-- The enemy nameplates switch (the game's own setting).
local function PlatesShown()
	if C_CVar and C_CVar.GetCVarBool then
		local ok, on = pcall(C_CVar.GetCVarBool, "nameplateShowEnemies")
		return ok and on == true
	end
	return false
end

local function ShowPlates(on)
	if InCombatLockdown() then
		Say(L["enemy nameplates: change them after the fight."])
		return false
	end
	if C_CVar and C_CVar.SetCVar then pcall(C_CVar.SetCVar, "nameplateShowEnemies", on and "1" or "0") end
end

-- ---------------------------------------------------------------------------------------------
-- Kill on Sight: account-wide, in DaylightEssentialsDB.kos (name in small letters, ns.Fold ->
-- { name, added })
-- ---------------------------------------------------------------------------------------------

local Fold = ns.Fold

-- (Lists kept before 1.2.0 lowered A to Z only, so "Élise" was kept as "Élise", not "élise":
-- once a session, such a key moves to its folded one.)
local kosFolded = false
local function KosDB()
	local db = _G.DaylightEssentialsDB
	if type(db) ~= "table" then
		db = {}
		_G.DaylightEssentialsDB = db
	end
	if type(db.kos) ~= "table" then db.kos = {} end
	if not kosFolded then
		kosFolded = true
		ns.FoldKeys(db.kos)
	end
	return db.kos
end

-- A typed name tidied: no spaces around it, its first letter capital.
local function Clean(name)
	if type(name) ~= "string" then return nil end
	name = name:match("^%s*(.-)%s*$")
	if name == "" then return nil end
	return ns.UpperFirst(name)
end

local function IsKos(name)
	return type(name) == "string" and KosDB()[Fold(name)] ~= nil
end

-- (A listed player's key is their name already folded: no need to fold it again.)
local function IsKosKey(key)
	return KosDB()[key] ~= nil
end

local PaintSoon -- below

local function KosAdd(name)
	name = Clean(name)
	if not name then return false end
	local db = KosDB()
	local k = Fold(name)
	if db[k] then
		Say(L["%s is already on Kill on Sight."]:format(ns.Pop(db[k].name)))
		return false
	end
	db[k] = { name = name, added = time() }
	Say(L["%s added to Kill on Sight."]:format(ns.Pop(name)))
	PaintSoon()
	return true
end

local function KosRemove(name)
	name = Clean(name)
	if not name then return false end
	local db = KosDB()
	local k = Fold(name)
	if not db[k] then
		Say(L["%s isn't on Kill on Sight."]:format(ns.Pop(name)))
		return false
	end
	Say(L["%s removed from Kill on Sight."]:format(ns.Pop(db[k].name)))
	db[k] = nil
	PaintSoon()
	return true
end

local function KosNames()
	local names = {}
	for _, v in pairs(KosDB()) do
		if type(v) == "table" and type(v.name) == "string" then names[#names + 1] = v.name end
	end
	table.sort(names)
	return names
end

-- Your target's name, when it's a player whose name can be read.
local function TargetName()
	if not Yes(Read(UnitIsPlayer, "target")) then return nil end
	local name, realm = Read(UnitName, "target")
	if not Safe(name) or not Safe(realm) or type(name) ~= "string" or name == "" then return nil end
	if type(realm) == "string" and realm ~= "" then name = name .. "-" .. realm end
	return name
end

-- ---------------------------------------------------------------------------------------------
-- The options page
-- ---------------------------------------------------------------------------------------------

local function Off(get) return get(KEY .. ".enabled") == false end

P.page = { id = KEY, label = L["Enemy Nearby"],
	desc = L["Enemy players seen nearby lately. Click a name: target."],
	groups = {
		{ label = L["Enemy Nearby"], items = {
			{ type = "toggle", key = KEY .. ".enabled", label = L["On"] },
			{ type = "toggle", label = L["Show Enemy Nameplates"],
			  desc = L["The game's enemy nameplates (V). Needed to see players."],
			  tips = { { "on", L["Found by nameplate, target, focus and mouseover."] },
				{ "off", L["Only target, focus and mouseover."] },
				{ "row", L["Can't change in combat."] } },
			  get = PlatesShown, set = ShowPlates },
			{ type = "toggle", key = KEY .. ".inInstances", label = L["In Battlegrounds and Dungeons"],
			  desc = L["Off: paused inside instances."], disabled = Off },
			{ type = "toggle", key = KEY .. ".rares", label = L["Rare Creatures"], disabled = Off,
			  desc = L["Rares join the list, with an alert. Click: target."] },
		} },
		{ label = L["List Configuration"], items = {
			{ type = "slider", key = KEY .. ".keep", label = L["Shown After Out of Sight"], min = 15, max = 300, step = 15,
			  desc = L["Seconds. Names fade, then leave; in combat they stay until it ends."],
			  disabled = Off },
			{ type = "slider", key = KEY .. ".maxRows", label = L["Max Names Shown"], min = 3, max = 15, step = 1, disabled = Off },
			{ type = "toggle", key = KEY .. ".alwaysShow", label = L["Show When Empty"], disabled = Off },
			{ type = "toggle", key = KEY .. ".windowless", label = L["Windowless"], disabled = Off,
			  desc = L["Names only, no window. Clicks still work."] },
			{ type = "slider", key = KEY .. ".width", label = L["Width"], min = 160, max = 320, step = 5, unit = "px", disabled = Off,
			  desc = L["Minimum; grows to fit long names."] },
			{ type = "slider", key = KEY .. ".scale", label = L["Size"], min = 0.7, max = 1.6, step = 0.05, unit = "%", disabled = Off },
		} },
		{ label = L["Alerts"], items = {
			{ type = "toggle", key = KEY .. ".alertKos", label = L["Alert Kill on Sight Targets"], disabled = Off },
			{ type = "toggle", key = KEY .. ".soundKos", label = L["Kill on Sight Sound"],
			  disabled = function(get) return Off(get) or get(KEY .. ".alertKos") == false end },
			ns.AlertRow({ key = KEY .. ".kosSound", label = L["Kill on Sight Alert Sound"],
			  disabled = function(get) return Off(get) or get(KEY .. ".alertKos") == false or get(KEY .. ".soundKos") == false end },
			  P.defaults.kosSound, L["Raid Warning"]),
			{ type = "toggle", key = KEY .. ".alertNew", label = L["Alert on All Enemies"], disabled = Off },
			{ type = "toggle", key = KEY .. ".soundNew", label = L["New Enemy Contact"],
			  disabled = function(get) return Off(get) or get(KEY .. ".alertNew") == false end },
			ns.AlertRow({ key = KEY .. ".newSound", label = L["New Enemy Alert Sound"],
			  disabled = function(get) return Off(get) or get(KEY .. ".alertNew") == false or get(KEY .. ".soundNew") == false end },
			  P.defaults.newSound, L["Alarm Clock"]),
			{ type = "slider", key = KEY .. ".throttle", label = L["Time Until Same Enemy Alerts"], min = 30, max = 600, step = 30,
			  desc = L["Seconds before the same player alerts again."], disabled = Off },
			{ type = "slider", key = KEY .. ".alertScale", label = L["Alert Size"], min = 0.7, max = 2, step = 0.05, unit = "%", disabled = Off },
			{ type = "toggle", key = KEY .. ".alertGlow", label = L["Glow"], disabled = Off,
			  desc = L["Daylight UI's glow around the alert, in its color."] },
		} },
		{ label = L["Kill on Sight"], items = {
			{ type = "text", label = L["Right-click a name (Y while choosing): add or remove. Shared by every character."] },
			{ type = "text", label = function()
				local names = KosNames()
				if #names == 0 then return L["On the list: nobody."] end
				return L["On the list: %s."]:format(table.concat(names, L[", "]))
			end },
			{ type = "button", label = L["Add Target"], func = function()
				local name = TargetName()
				if name then KosAdd(name) else Say(L["target a player first."]) end
			end },
		} },
	} }

-- ---------------------------------------------------------------------------------------------
-- Looking at a unit
-- ---------------------------------------------------------------------------------------------

-- An enemy player's key (full name in small letters, ns.Fold), name, class, level and guild; nil
-- for anyone else, and for anyone the game won't name to addons right now. (Each name is folded
-- once and kept, until the list is cleared: the same plates are looked at every second.)
local folded = {}
local function Look(unit)
	if not Yes(Read(UnitExists, unit)) then return nil end
	if not Yes(Read(UnitIsPlayer, unit)) then return nil end
	if Yes(Read(UnitIsUnit, unit, "player")) then return nil end
	if not (Yes(Read(UnitCanAttack, "player", unit)) or Yes(Read(UnitIsEnemy, "player", unit))) then return nil end
	local name, realm = Read(UnitName, unit)
	if not Safe(name) or not Safe(realm) or type(name) ~= "string" or name == "" then return nil end
	if UNKNOWNOBJECT and name == UNKNOWNOBJECT then return nil end
	if type(realm) == "string" and realm ~= "" then name = name .. "-" .. realm end
	local _, class = Read(UnitClass, unit)
	if not Safe(class) or type(class) ~= "string" then class = nil end
	local level = Read(UnitLevel, unit)
	if not Safe(level) or type(level) ~= "number" then level = nil end
	local guild = Read(GetGuildInfo, unit)
	if not Safe(guild) or type(guild) ~= "string" or guild == "" then guild = nil end
	local key = folded[name]
	if not key then
		key = Fold(name)
		folded[name] = key
	end
	return key, name, class, level, guild
end

-- A rare creature's key ("rare:" and its name folded), name and level; nil for anything else, and
-- for any read kept secret. Dead ones and friendly ones are left out.
local RARE = { rare = true, rareelite = true }
local function LookRare(unit)
	if G("rares") ~= true then return nil end
	if not Yes(Read(UnitExists, unit)) or Yes(Read(UnitIsPlayer, unit)) then return nil end
	local c = Read(UnitClassification, unit)
	if not Safe(c) or not RARE[c] then return nil end
	if Yes(Read(UnitIsDead, unit)) then return nil end
	if not Yes(Read(UnitCanAttack, "player", unit)) then return nil end
	local name = Read(UnitName, unit)
	if not Safe(name) or type(name) ~= "string" or name == "" then return nil end
	local level = Read(UnitLevel, unit)
	if not Safe(level) or type(level) ~= "number" then level = nil end
	return "rare:" .. Fold(name), name, nil, level, nil, true
end

-- ---------------------------------------------------------------------------------------------
-- The alert line
-- ---------------------------------------------------------------------------------------------

local alertFrame, alertBody, alertText
local alertToken = 0
local alertSample = false
local AW, AH = 340, 40
local ALERT_HOME = { "CENTER", UIParent, "CENTER", 0, 220 }
local lastAlert = {}   -- key -> GetTime() of its last alert

local function AlertLook()
	local scale = G("alertScale") or 1
	alertBody:SetScale(scale)
	alertFrame:SetSize(AW * scale, AH * scale)
end

local function AlertGone(t)
	if t == alertToken then alertFrame:Hide() end
end

local function AlertFade(t)
	if t ~= alertToken then return end
	API.Fade(alertFrame, 0, "SLOW")
	C_Timer.After(API.Speed and API.Speed.SLOW or 0.4, function() AlertGone(t) end)
end

-- hold nil: stays (the sample).
local function ShowAlert(msg, role, hold)
	alertToken = alertToken + 1
	local t = alertToken
	alertSample = hold == nil
	alertText:SetText(msg)
	ns.Ink(alertText, role)
	alertFrame:SetAlpha(0)
	alertFrame:Show()
	API.Fade(alertFrame, 1, "FAST")
	-- (In the alert's own color: red for Kill on Sight, the warning ink for any enemy.)
	local c = ns.Colors()[role or "TEXT"]
	ns.Glow(alertFrame, G("alertGlow") ~= false, type(c) == "table" and { r = c[1], g = c[2], b = c[3] } or nil)
	if hold then C_Timer.After(hold, function() AlertFade(t) end) end
end

local function ClassName(class)
	local names = LOCALIZED_CLASS_NAMES_MALE
	return class and type(names) == "table" and names[class] or nil
end

-- An alert sound by its saved key (Host.PlayAlert: Daylight UI's alert sounds, or the game's).
local function Sound(key)
	ns.Host.PlayAlert(key)
end

-- A player came into the list: an alert, if they call for one and haven't had one lately.
local function Alert(key, name, class, level, rare)
	if rare then
		local now = GetTime()
		local last = lastAlert[key]
		if last and now - last < (G("throttle") or 120) then return end
		lastAlert[key] = now
		ShowAlert(L["Rare: %s"]:format(name), "WARN", 2.5)
		return
	end
	local kos = IsKosKey(key)
	local wantKos = kos and G("alertKos")
	if not wantKos and not G("alertNew") then return end
	local now = GetTime()
	local last = lastAlert[key]
	if last and now - last < (G("throttle") or 120) then return end
	lastAlert[key] = now
	if wantKos then
		ShowAlert(L["Kill on sight: %s"]:format(name), "BAD", 3)
		if G("soundKos") then Sound(G("kosSound") or P.defaults.kosSound) end
	else
		local what = ClassName(class)
		local lvl = level and level > 0 and tostring(level) or "??"
		ShowAlert(what and L["Enemy: %s (%s %s)"]:format(name, lvl, what) or L["Enemy: %s"]:format(name), "WARN", 2.5)
		if G("soundNew") then Sound(G("newSound") or P.defaults.newSound) end
	end
end

-- ---------------------------------------------------------------------------------------------
-- The list
-- ---------------------------------------------------------------------------------------------

local ROW_H, PAD, GAP, LVL_W, TITLE_H = 18, 6, 5, 22, 18

local frame, body, title, empty   -- frame: what /dui unlock moves; body: the list, sized by its setting
local shell, content              -- in body: the window (can be left off), and the title over it
local rows = {}
local list, byKey = {}, {}        -- the players listed, in order; key -> entry
local plates = {}                 -- the nameplate units up now: unit -> the key listed, or false (not read yet)
local held = {}                   -- "target" / "focus" -> the key listed for it now
local previewing = false
local awake = false               -- listening for enemies (on, and not resting in an instance)

local PREVIEW = {
	{ name = "Shadowstep", class = "ROGUE", level = 60, guild = "Night Watch", kos = true, age = 1 },
	{ name = "Frostweaver", class = "MAGE", level = 58, age = 6 },
	{ name = "Ironhide", class = "WARRIOR", level = -1, guild = "Red Ridge Riders", age = 25 },
	{ name = "Thornpaw", class = "DRUID", level = 44, age = 48 },
}

local function Row(i)
	local row = rows[i]
	if row then return row end
	row = CreateFrame("Frame", nil, body)
	row:SetHeight(ROW_H)
	row:SetPoint("TOPLEFT", body, "TOPLEFT", PAD, -(PAD + TITLE_H + (i - 1) * ROW_H))
	row:SetPoint("TOPRIGHT", body, "TOPRIGHT", -PAD, -(PAD + TITLE_H + (i - 1) * ROW_H))
	row.mark = row:CreateTexture(nil, "ARTWORK")
	row.mark:SetWidth(2)
	row.mark:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -3)
	row.mark:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 3)
	row.mark:SetColorTexture(1, 1, 1, 1)
	row.level = API.Text(row, "small", "CENTER")
	row.level:SetPoint("LEFT", row, "LEFT", 4, 0)
	row.level:SetWidth(LVL_W)
	row.name = API.Text(row, "body", "LEFT")
	row.name:SetPoint("LEFT", row.level, "RIGHT", GAP, 0)
	row.name:SetPoint("RIGHT", row, "RIGHT", 0, 0)
	row.name:SetWordWrap(false)
	-- Right-click works on every row (a plain frame); the left click lives on the secure buttons.
	row:EnableMouse(true)
	row:SetScript("OnMouseUp", function(self, button)
		if button == "RightButton" and self.key then P.Menu(self, self.key) end
	end)
	rows[i] = row
	return row
end

local function LevelColor(level)
	if not level or level <= 0 then
		local c = ns.Colors().BAD
		if c then return c[1], c[2], c[3] end
		return 1, 0.3, 0.3
	end
	local fn = GetCreatureDifficultyColor or GetQuestDifficultyColor
	local c = Read(fn, level)
	if type(c) == "table" and type(c.r) == "number" then return c.r, c.g, c.b end
	c = ns.Colors().VALUE
	if c then return c[1], c[2], c[3] end
	return 1, 1, 1
end

local function FillRow(row, name, class, level, _, kos, age, rare)
	row.name:SetText(name)
	local r, g, b = 1, 1, 1
	if class then r, g, b = API.ClassColor(class) end
	-- (A rare creature: its name in the look's warning ink, as its alert.)
	local warn = rare and ns.Colors().WARN
	if type(warn) == "table" then r, g, b = warn[1], warn[2], warn[3] end
	row.name:SetTextColor(r or 1, g or 1, b or 1)
	row.level:SetText(level and level > 0 and tostring(level) or "??")
	row.level:SetTextColor(LevelColor(level))
	if kos then
		local c = ns.Colors().BAD or { 1, 0.3, 0.3 }
		row.mark:SetVertexColor(c[1], c[2], c[3])
		row.mark:Show()
	else
		row.mark:Hide()
	end
	-- Bright while seen, fading over the time a name stays; dim once gone (in a fight it stays).
	local keep = max(15, G("keep") or 60)
	local a = 1
	if age > keep then
		a = 0.35
	elseif age > 5 then
		a = 1 - 0.5 * min(1, (age - 5) / max(1, keep - 5))
	end
	row:SetAlpha(a)
end

-- Where it starts (until it's moved): the right of the screen, above the middle.
local function Home()
	return { "RIGHT", UIParent, "RIGHT", -60, 160 }
end

-- The list's size and its own scale go on the body; the moved frame only takes the size it covers
-- on screen. In a fight only the body grows (downward from the frame's top left), so the rows
-- already listed, and the secure buttons over them, stay where they are.
-- The width: at least the Width setting, wider when a name needs it (and for the
-- title and the "Nobody seen lately" line), so nothing is cut short. Names here are
-- always plain text: a player whose name was secret is never listed.
local function NeedWidth(n)
	local need = max((ns.TextWidth(title) or 0), empty:IsShown() and (ns.TextWidth(empty) or 0) or 0) + 2
	for i = 1, n do
		local row = rows[i]
		if row and row:IsShown() then
			need = max(need, 4 + LVL_W + GAP + (ns.TextWidth(row.name) or 0) + 2)
		end
	end
	return math.ceil(need) + PAD * 2
end

local sizedAs
local function Size(n, force)
	local h = PAD * 2 + TITLE_H + max(n, 1) * ROW_H
	local fight = InCombatLockdown()
	local w = max(floor(G("width") or 210), NeedWidth(n))
	shell:SetShown(G("windowless") ~= true)
	local sig = h .. ":" .. w .. ":" .. (G("scale") or 1) .. (fight and ":f" or "")
	if sig == sizedAs and not force then return false end
	sizedAs = sig
	if fight then
		-- Grows from its top left only, so the rows listed (and the buttons over them) stay put.
		body:SetSize(w, h)
	else
		local scale = G("scale") or 1
		body:SetSize(w, h)
		body:SetScale(scale)
		frame:SetSize(w * scale, h * scale)
	end
	ns.SkinWindow(shell, nil, KEY)
	return true
end

-- ---------------------------------------------------------------------------------------------
-- The secure buttons (click to target)
-- ---------------------------------------------------------------------------------------------

local overlays = {}
local version, placedVersion = 0, -1   -- version: bumped whenever the list's names or order change
local chooser                          -- choosing a name with a controller (Choose.lua)

-- The secure buttons wait for the fight's end (heard even with the part switched off meanwhile).
local function Pending()
	if frame then pcall(frame.RegisterEvent, frame, "PLAYER_REGEN_ENABLED") end
end

local function Overlay(i)
	local o = overlays[i]
	if o then return o end
	o = CreateFrame("Button", "DaylightEssentialsEnemyNearbyButton" .. i, UIParent, "SecureActionButtonTemplate")
	-- Both: the template itself acts on the one the game's "cast on key down" choice says.
	o:RegisterForClicks("AnyUp", "AnyDown")
	-- "*": the left click whatever is held with it ("type1" alone is the one with nothing held, so
	-- Shift+click, or a key like Shift+T on the top name, would do nothing).
	o:SetAttribute("*type1", "macro")
	local hl = o:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.08)
	o:HookScript("OnClick", function(self, button, down)
		if button == "RightButton" and not down and self.key then P.Menu(self, self.key) end
	end)
	o:Hide()
	overlays[i] = o
	return o
end

-- Lays the secure buttons over the rows listed now. Out of a fight only; in one, it waits.
-- entering: called from PLAYER_REGEN_DISABLED, the last moment they can change, even if
-- InCombatLockdown already says yes.
local function PlaceOverlays(entering)
	if InCombatLockdown() and not entering then
		Pending()
		return
	end
	placedVersion = version
	if frame and not G("enabled") then pcall(frame.UnregisterEvent, frame, "PLAYER_REGEN_ENABLED") end
	local n = (frame and frame:IsShown() and not previewing) and #list or 0
	local ui = UIParent:GetEffectiveScale()
	for i = 1, n do
		local row, e = rows[i], list[i]
		local l, t = row and row:GetLeft(), row and row:GetTop()
		if not l or not t or not e then
			n = i - 1
			break
		end
		local s = row:GetEffectiveScale() / ui
		local o = Overlay(i)
		o:SetFrameStrata(frame:GetFrameStrata())
		o:SetFrameLevel(frame:GetFrameLevel() + 20)
		o:ClearAllPoints()
		o:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * s, t * s)
		o:SetSize(row:GetWidth() * s, row:GetHeight() * s)
		o:SetAttribute("*macrotext1", "/targetexact " .. e.name)
		o.key = e.key
		o:Show()
	end
	for i = n + 1, #overlays do
		overlays[i]:Hide()
		overlays[i].key = nil
		-- (Its key, Target the Top Name, reaches a hidden button too: it targets nobody now.)
		overlays[i]:SetAttribute("*macrotext1", "")
	end
	-- Choosing with a controller (Choose.lua): these n rows are its stops.
	if chooser then chooser.Sync(n, overlays, entering) end
end

local placeQueued = false
local function PlaceNow()
	placeQueued = false
	PlaceOverlays()
end
local function PlaceSoon()
	if placeQueued then return end
	placeQueued = true
	C_Timer.After(0.1, PlaceNow)
end

-- ---------------------------------------------------------------------------------------------
-- Drawing the list
-- ---------------------------------------------------------------------------------------------

-- The names in sight now (a nameplate up, the target, the focus): seen this moment. Kept from the
-- events (NAME_PLATE_UNIT_ADDED / _REMOVED, PLAYER_TARGET_CHANGED, PLAYER_FOCUS_CHANGED), so nothing
-- is read again to know it.
local function InSight()
	local keys = {}
	for _, key in pairs(plates) do if key then keys[key] = true end end
	for _, key in pairs(held) do if key then keys[key] = true end end
	return keys
end
local function Fresh()
	local now = GetTime()
	for key in pairs(InSight()) do
		local e = byKey[key]
		if e then e.seen = now end
	end
end

local function Paint(force)
	if not frame then return end
	if not previewing then Fresh() end
	local now = GetTime()
	local n
	if previewing then
		n = #PREVIEW
		for i, p in ipairs(PREVIEW) do
			local row = Row(i)
			row.key = nil
			FillRow(row, p.name, p.class, p.level, p.guild, p.kos, p.age)
			row:Show()
		end
	else
		n = #list
		for i, e in ipairs(list) do
			local row = Row(i)
			row.key = e.key
			FillRow(row, e.name, e.class, e.level, e.guild, IsKosKey(e.key), now - e.seen, e.rare)
			row:Show()
		end
	end
	for i = n + 1, #rows do
		rows[i]:Hide()
		rows[i].key = nil
	end
	local moved = force or version ~= placedVersion
	if n == 0 and not (awake and G("alwaysShow")) then
		if frame:IsShown() then moved = true end
		frame:Hide()
	else
		empty:SetShown(n == 0)
		if Size(n, force) then moved = true end
		if not frame:IsShown() then moved = true end
		frame:Show()
	end
	if moved then
		if InCombatLockdown() then Pending() else PlaceSoon() end
	end
end

local paintQueued = false
local function PaintNow()
	paintQueued = false
	Paint()
end
function PaintSoon()
	if paintQueued then return end
	paintQueued = true
	C_Timer.After(0.1, PaintNow)
end

-- Out of a fight: the gone leave, the newest first, no more than fit. Alerts older than their
-- wait are forgotten (the record of them doesn't grow all session).
local function Newest(a, b) return a.added > b.added end
local sortedAt   -- the list's version when it was last sorted
local function Tidy()
	if InCombatLockdown() then return end
	Fresh()
	local now, keep = GetTime(), max(15, G("keep") or 60)
	local wait = G("throttle") or 120
	for k, t in pairs(lastAlert) do
		if now - t >= wait then lastAlert[k] = nil end
	end
	for i = #list, 1, -1 do
		local e = list[i]
		if now - e.seen > keep then
			table.remove(list, i)
			byKey[e.key] = nil
			version = version + 1
		end
	end
	if version ~= sortedAt then table.sort(list, Newest) end
	local cap = max(1, floor(G("maxRows") or 8))
	for i = #list, cap + 1, -1 do
		byKey[list[i].key] = nil
		list[i] = nil
		version = version + 1
	end
	sortedAt = version
end

-- ---------------------------------------------------------------------------------------------
-- Seeing players
-- ---------------------------------------------------------------------------------------------

-- No ticker: the list changes on the game's events, and on one timer (C_Timer.After) set for the
-- next moment something on it changes by time alone: a name out of sight dims a step (FADE_STEPS
-- steps from 5 s to its Shown After Out of Sight time) or leaves the list. A name in sight never
-- needs one. A nameplate whose player can't be read yet (a secret or unknown name) is looked at
-- again on UNIT_NAME_UPDATE, at a fight's end, and at most RETRY_LOOKS times a second apart after
-- the last event that showed it. With nothing to wait for, no timer is set.
local FADE_STEPS, RETRY_LOOKS = 10, 5
local wakeAt, wakeGen = nil, 0
local retries = 0
local Schedule, Wake -- below

local function WakeAt(t)
	if wakeAt and wakeAt <= t + 0.01 then return end
	wakeAt = t
	wakeGen = wakeGen + 1
	local gen = wakeGen
	-- (A timer set for a later moment that an earlier one replaced runs, and does nothing.)
	C_Timer.After(max(0.05, t - GetTime()), function() if gen == wakeGen then Wake() end end)
end

local function StopWake()
	wakeAt = nil
	wakeGen = wakeGen + 1
end

-- The next moment the list changes by time alone, or nil.
function Schedule()
	if not awake then
		StopWake()
		return
	end
	Fresh()
	local now = GetTime()
	local keep = max(15, G("keep") or 60)
	local step = max(1, (keep - 5) / FADE_STEPS)
	local fight = InCombatLockdown()
	local sight, nextAt = InSight(), nil
	local function at(t) if t > now and (not nextAt or t < nextAt) then nextAt = t end end
	for _, e in ipairs(list) do
		if not sight[e.key] then
			local age = now - e.seen
			if age < 5 then
				at(e.seen + 5)
			elseif age <= keep then
				at(e.seen + math.min(keep, 5 + (floor((age - 5) / step) + 1) * step) + 0.01)
			elseif not fight then
				at(now + 0.05)   -- (out of the fight now: Tidy takes it off)
			end
		end
	end
	for _, key in pairs(plates) do
		if key == false and retries < RETRY_LOOKS then
			at(now + 1)
			break
		end
	end
	if nextAt then WakeAt(nextAt) else StopWake() end
end

-- A player or rare seen: listed (or seen again). Also for a rare named by the minimap's icon (no
-- unit): Spot(nil, { key, name, level }).
local function Spot(unit, known)
	local key, name, class, level, guild, rare
	if known then
		key, name, level, rare = known[1], known[2], known[3], true
	else
		key, name, class, level, guild = Look(unit)
		if not key then key, name, class, level, guild, rare = LookRare(unit) end
	end
	if not key then return end
	local now = GetTime()
	local e = byKey[key]
	if e then
		-- (Back in sight after the row started fading: bright again now, nothing else would paint it.)
		if now - e.seen >= 5 then PaintSoon() end
		e.seen = now
		e.name = name
		if class then e.class = class end
		if level then e.level = level end
		if guild then e.guild = guild end
	else
		local cap = max(1, floor(G("maxRows") or 8))
		e = { key = key, name = name, class = class, level = level, guild = guild, seen = now, added = now, rare = rare }
		local listed = true
		if InCombatLockdown() then
			-- In a fight the order holds (the secure buttons can't follow): below the others, while
			-- there's room (a full list takes them once the fight ends).
			if #list < cap then
				list[#list + 1] = e
				byKey[key] = e
			else
				listed = false
			end
		else
			table.insert(list, 1, e)
			byKey[key] = e
			for i = #list, cap + 1, -1 do
				byKey[list[i].key] = nil
				list[i] = nil
			end
		end
		if listed then
			version = version + 1
			Alert(key, name, class, level, rare)
			PaintSoon()
			Schedule()
		end
	end
	-- A Kill on Sight name typed in lower case takes the game's spelling.
	local kos = KosDB()[key]
	if kos and kos.name ~= name then kos.name = name end
	return key
end

-- Nameplates are followed only for players (their names may be secret for now, readable later).
local function Plate(unit)
	-- (What was in sight was seen until now: a plate that turns friendly starts fading from here.)
	Fresh()
	-- (Friendly and not attackable, as the game says plainly: a duel stays, a secret answer is
	-- looked at again later.)
	if Yes(Read(UnitIsFriend, "player", unit)) and not Yes(Read(UnitCanAttack, "player", unit)) then
		plates[unit] = nil
		return
	end
	if Yes(Read(UnitIsPlayer, unit)) or LookRare(unit) then
		-- (false: not readable yet; looked at again, Schedule.)
		local key = Spot(unit)
		plates[unit] = key or false
		if not key then retries = 0 end
		Schedule()
	else
		plates[unit] = nil
	end
end

-- The minimap's rare icon (a vignette): listed by its name while it's on the minimap.
local VIGNETTE_RARE = { VignetteKill = true, VignetteKillElite = true }
local function Vignette(guid, onMinimap)
	if G("rares") ~= true or not onMinimap or not Safe(guid) or not Safe(onMinimap) then return end
	local V = C_VignetteInfo
	local info = V and Read(V.GetVignetteInfo, guid)
	if type(info) ~= "table" or not Safe(info.atlasName) or not Safe(info.name) or not Safe(info.isDead) then return end
	if not VIGNETTE_RARE[info.atlasName] or info.isDead or type(info.name) ~= "string" or info.name == "" then return end
	Spot(nil, { "rare:" .. Fold(info.name), info.name, nil })
	Schedule()
end

-- The timer's moment (Schedule): unread plates looked at again, then the list tidied and drawn.
function Wake()
	wakeAt = nil
	if not awake then return end
	local unread = false
	for unit, key in pairs(plates) do
		if key == false then
			unread = true
			plates[unit] = Spot(unit) or false
		end
	end
	if unread then retries = retries + 1 end
	Tidy()
	Paint()
	Schedule()
end

-- Everyone in sight now (as it wakes).
local function Sweep()
	Fresh()
	wipe(plates)
	for i = 1, 40 do
		local unit = "nameplate" .. i
		if Yes(Read(UnitExists, unit)) then Plate(unit) end
	end
	held.target = Spot("target")
	held.focus = Spot("focus")
	Schedule()
end

-- The target or focus changed: the one held before was last seen now.
local function Hold(unit)
	local was = held[unit]
	local e = was and byKey[was]
	if e then e.seen = GetTime() end
	held[unit] = Spot(unit)
	Schedule()
end

local function Clear()
	wipe(list)
	wipe(byKey)
	wipe(folded)
	wipe(plates)
	wipe(held)
	version = version + 1
	StopWake()
end

-- ---------------------------------------------------------------------------------------------
-- Waking and resting
-- ---------------------------------------------------------------------------------------------

local BASE = { "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_DISABLED",
	"PLAYER_REGEN_ENABLED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }
local DETECT = { "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED",
	"UPDATE_MOUSEOVER_UNIT", "PLAYER_FOCUS_CHANGED", "UNIT_FACTION", "VIGNETTE_MINIMAP_UPDATED",
	"UNIT_NAME_UPDATE" }

local function Listen(events, on)
	for _, e in ipairs(events) do
		if on then pcall(frame.RegisterEvent, frame, e) else pcall(frame.UnregisterEvent, frame, e) end
	end
end

local function ShouldWake()
	if not G("enabled") then return false end
	if G("inInstances") then return true end
	local inside = Read(IsInInstance)
	return not Yes(inside)
end

local function Update()
	if not frame then return end
	Listen(BASE, G("enabled") == true)
	local on = ShouldWake()
	if on ~= awake then
		awake = on
		Listen(DETECT, on)
		if on then Sweep() else Clear() end
	end
	Paint()
end

local function OnEvent(_, event, unit, ...)
	if event == "NAME_PLATE_UNIT_ADDED" then
		if type(unit) == "string" then Plate(unit) end
	elseif event == "NAME_PLATE_UNIT_REMOVED" then
		-- (Its player was in sight until now: the fading starts from here.)
		if type(unit) == "string" then
			local e = plates[unit] and byKey[plates[unit]]
			if e then e.seen = GetTime() end
			plates[unit] = nil
			Schedule()
		end
	elseif event == "UNIT_FACTION" or event == "UNIT_NAME_UPDATE" then
		-- A plate turned friendly or hostile (a duel, a flag), or its name came: looked at again.
		if type(unit) == "string" and unit:find("^nameplate%d") then Plate(unit) end
	elseif event == "PLAYER_TARGET_CHANGED" then
		Hold("target")
	elseif event == "UPDATE_MOUSEOVER_UNIT" then
		Spot("mouseover")
	elseif event == "PLAYER_FOCUS_CHANGED" then
		Hold("focus")
	elseif event == "VIGNETTE_MINIMAP_UPDATED" then
		Vignette(unit, (...))
	elseif event == "PLAYER_REGEN_ENABLED" then
		-- The fight's names join the order; the list and its buttons are laid out again.
		-- Plates whose player couldn't be read in the fight are looked at again.
		version = version + 1
		-- So are those seen in it with no room left on the list (listed now, as it sorts).
		retries = 0
		for u, key in pairs(plates) do
			if key == false or not byKey[key] then plates[u] = Spot(u) or false end
		end
		for u, key in pairs(held) do
			if key and not byKey[key] then held[u] = Spot(u) end
		end
		Tidy()
		Paint(true)
		Schedule()
	elseif event == "PLAYER_REGEN_DISABLED" then
		-- The list holds its order from here on. A name seen a moment ago may still wait for its
		-- button (PaintSoon, PlaceSoon): laid now, or every row would target the one above or below.
		Paint()
		PlaceOverlays(true)
	elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
		PlaceSoon()
	else
		Update()
	end
end

-- ---------------------------------------------------------------------------------------------
-- Right-click menu
-- ---------------------------------------------------------------------------------------------

-- A name's menu: { title, items { { text, fn } ... } }. The same for a right-click and for Y while
-- choosing with a controller (Choose.lua draws it). What can't run in a fight is left out then.
local function MenuItems(key)
	local e = byKey[key]
	if not e then return nil end
	local name = e.name
	local items = {}
	-- (A rare creature: no Kill on Sight, that list is for players.)
	if e.rare ~= true then
		if IsKos(name) then
			items[#items + 1] = { L["Take Off Kill on Sight"], function() KosRemove(name) end }
		else
			items[#items + 1] = { L["Add to Kill on Sight"], function() KosAdd(name) end }
		end
	end
	if not InCombatLockdown() then
		items[#items + 1] = { L["Take Off This List"], function()
			if InCombatLockdown() or not byKey[key] then return end
			for i, x in ipairs(list) do
				if x.key == key then
					table.remove(list, i)
					break
				end
			end
			byKey[key] = nil
			version = version + 1
			Paint()
		end }
	end
	return name, items
end

function P.Menu(owner, key)
	local head, items = MenuItems(key)
	if head then ns.Choose.Menu(owner, head, items) end
end

-- ---------------------------------------------------------------------------------------------
-- /kos
-- ---------------------------------------------------------------------------------------------

local function Command(rest)
	rest = type(rest) == "string" and rest or ""
	local word, arg = rest:match("^%s*(%S*)%s*(.-)%s*$")
	word = string.lower(word or "")
	if word == "add" then
		local name = (arg ~= "" and arg) or TargetName()
		if name then KosAdd(name) else Say(L["/kos add Name (or target a player)."]) end
	elseif word == "remove" or word == "del" or word == "rm" then
		local name = (arg ~= "" and arg) or TargetName()
		if name then KosRemove(name) else Say(L["/kos remove Name (or target a player)."]) end
	elseif word == "" or word == "list" then
		local names = KosNames()
		if #names == 0 then
			Say(L["Kill on Sight is empty. Add: /kos add Name."])
		else
			Say(L["Kill on Sight (%d): %s"]:format(#names, table.concat(names, L[", "])))
		end
	else
		Say(L["/kos add Name, /kos remove Name, /kos list."])
	end
end

-- ---------------------------------------------------------------------------------------------
-- Building, settings, samples
-- ---------------------------------------------------------------------------------------------

local function ShowSamples()
	previewing = G("enabled") and ns.Previewing(KEY) or false
	if previewing then
		ShowAlert(L["Kill on sight: %s"]:format(PREVIEW[1].name), "BAD", nil)
	elseif alertSample then
		alertSample = false
		alertToken = alertToken + 1
		alertFrame:Hide()
	end
end

local function Build()
	if frame then return end
	frame = CreateFrame("Frame", "DaylightEssentialsEnemyNearby", UIParent)
	frame:SetFrameStrata("MEDIUM")
	frame:SetClampedToScreen(true)
	frame:Hide()
	body = CreateFrame("Frame", nil, frame)
	body:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	-- The window on its own layer so it can be left off (Windowless); the rows (child frames) and
	-- the title (on its own layer) draw over it.
	shell = CreateFrame("Frame", nil, body)
	shell:SetAllPoints()
	shell:SetFrameLevel(body:GetFrameLevel())
	content = CreateFrame("Frame", nil, body)
	content:SetAllPoints()
	content:SetFrameLevel(body:GetFrameLevel() + 5)
	title = API.Text(content, "small", "LEFT")
	title:SetPoint("TOPLEFT", body, "TOPLEFT", PAD + 1, -PAD)
	title:SetText(L["Enemies Nearby"])
	ns.Ink(title, "LABEL")
	empty = API.Text(content, "small", "LEFT")
	empty:SetPoint("TOPLEFT", body, "TOPLEFT", PAD + 1, -(PAD + TITLE_H + 3))
	empty:SetText(L["Nobody seen lately"])
	ns.Ink(empty, "OFF")
	empty:Hide()
	frame:SetScript("OnEvent", OnEvent)
	Size(1)
	-- Placed now: after a /reload in a fight, the mover only places it once the fight ends.
	frame:SetPoint(unpack(Home()))
	ns.me.RegisterMover(frame, KEY, L["Enemies Nearby"], Home)
	-- Comes up with DaylightUI's fade-in on login and /reload (the inner box: the frame's own alpha is left alone).
	ns.FadeIn(KEY, function() return { body } end)
	-- When the list is moved (a profile, the mover), the secure buttons follow it.
	hooksecurefunc(frame, "SetPoint", function() PlaceSoon() end)

	alertFrame = CreateFrame("Frame", "DaylightEssentialsEnemyAlert", UIParent)
	alertFrame:SetSize(AW, AH)
	alertFrame:SetFrameStrata("HIGH")
	alertFrame:SetClampedToScreen(true)
	alertFrame:Hide()
	alertBody = CreateFrame("Frame", nil, alertFrame)
	alertBody:SetSize(AW, AH)
	alertBody:SetPoint("TOPLEFT", alertFrame, "TOPLEFT", 0, 0)
	alertText = API.Text(alertBody, "title", "CENTER")
	alertText:SetPoint("CENTER", alertBody, "CENTER", 0, 0)
	AlertLook()
	alertFrame:SetPoint(unpack(ALERT_HOME))
	alertFrame:HookScript("OnHide", function(self) ns.Glow(self, false) end)
	ns.me.RegisterMover(alertFrame, KEY .. "Alert", L["Enemy Alert"], ALERT_HOME)

	-- Enemy Nearby: Choose a Name (Key Bindings): the D-pad steps the names that have a target
	-- button (in a fight, the ones listed before it), A targets, Y opens the menu, B backs out.
	chooser = ns.Choose.New({
		name = "DaylightEssentialsEnemyNearbyChoose",
		aWord = L["Target"],
		place = function(ring, i)
			local row = rows[i]
			if not row or not row:IsVisible() then return false end
			ring:SetPoint("TOPLEFT", row, "TOPLEFT", -2, 2)
			ring:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 2, -2)
		end,
		under = function() return body end,
		rowFrame = function(i) return rows[i] end,
		menu = function(i) return MenuItems(overlays[i] and overlays[i].key) end,
		who = function(i) return overlays[i] and overlays[i].key end,
	})

	ns.me.RegisterTestPart(KEY, L["Enemies Nearby"])
	ns.me.RegisterCommand("kos", Command, ns.Bars(L["kos add|remove|list Name: Kill on Sight list"]))
	-- Its own command too, with no "/dui" in front (the /dui one stays for macros made before).
	_G.SLASH_GLOWEYKOS1 = "/kos"
	_G.SlashCmdList.GLOWEYKOS = function(msg) Command(msg or "") end
end

-- The key bindings' words (Key Bindings, AddOns; the header: BuffManners.lua).
_G["BINDING_NAME_CLICK DaylightEssentialsEnemyNearbyChoose:LeftButton"] = L["Enemy Nearby: Choose a Name"]
_G["BINDING_NAME_CLICK DaylightEssentialsEnemyNearbyButton1:LeftButton"] = L["Enemy Nearby: Target the Top Name"]

function P.Login()
	Build()
	ShowSamples()
	Update()
end

function P.Setting()
	if not frame then return end
	AlertLook()
	ShowSamples()
	Update()
	Tidy()
	PaintSoon()
	-- (Shown After Out of Sight may have changed: the next moment is set again.)
	Schedule()
end

function P.Style()
	if not frame then return end
	ns.Ink(title, "LABEL")
	ns.Ink(empty, "OFF")
	PaintSoon()
end

function P.Preview()
	if not frame then return end
	ShowSamples()
	Paint(true)
end
