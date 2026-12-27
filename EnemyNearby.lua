-- Enemy Nearby: a small list of the enemy players seen near you lately, in the DaylightUI look:
-- their level and their name in their class color, the newest at the top. A name
-- fades as time passes without seeing them again, and leaves the list after a while (a choice).
-- Click a name to target that player (a choice); right-click it to put them on (or take them off) your Kill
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
-- Click to Target (on to start) off: the secure buttons are still laid and named, but hidden, so the
-- mouse reaches the plain row under them: a left click does nothing, a right-click opens the menu.
-- The key Target the Top Name and choosing with a controller click a button by its name, which
-- reaches a hidden one too (as Choose.lua's and Halo's own hidden buttons), so they still target.
-- Like the rest of the buttons, a change of the switch in a fight waits for the fight's end.
--
-- Targeting Mark (Show When Targeted, on to start): "You" between drawn chevrons at the right of a
-- name whose nameplate, target or focus unit is an enemy (the list's own test) with you as its target
-- (UnitIsUnit). Read on UNIT_TARGET and UNIT_FACTION, and as UNIT_FLAGS / UNIT_HEALTH of a listed unit
-- hint at a change, 0.2 s after the first hint at most once; no event is heard for it while it's off.
-- On maps where the answer is secret, it only goes into the mark's alpha (SetAlphaFromBoolean).
--
-- Range circle (Show Range, on to start), at the left of each name: a green dot while one of your
-- usual attacks (REACH) reaches one of its units, a red ring while none does and the game says no to
-- at least one, a small gray dot when it can't tell (no unit in sight, none you can attack now, a
-- secret or empty answer, only Auto Shot known and it says no, no attack found or your form not readable:
-- both are asked again, FreshReach). C_Spell.IsSpellInRange(spell, unit) answers for any unit, but no
-- event says when that answer changes for others than your target: so this is the one thing here that is asked again and
-- again, every 0.25 s (Reaching), only while the switch is on, the list is seen and a listed name has
-- a unit. It changes two textures' colors, only when the answer changed.
--
-- What it costs: nothing while it's off. On, a look at each nameplate as it appears and at your
-- target, focus and mouseover as they change. No ticker but the range circle's: a name in sight
-- stays bright with no look (the plate, target and focus are known from their events), and one timer
-- is set only for the next moment the list changes by time (a name out of sight dims a step or
-- leaves), or to look again at a plate not readable yet, a few times at most (Schedule).

-- luacheck: read globals UnitIsDead C_VignetteInfo GetShapeshiftFormID C_Spell C_Texture PixelUtil Constants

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
	header = true,
	clickTarget = true,
	targetsYou = true,
	range = true,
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

-- A player's name as the game writes it, "First Surname", or nil while it can't be read. On Forever
-- UnitName's second answer is the surname, joined with the client's own separator, a space
-- (blizzard_framexmlutil/camelot/nameutil.lua); "/targetexact" hands the text on unchanged. (Not NameUtil
-- itself: with an empty surname it would leave the separator at the end.)
local function FullName(unit)
	local name, surname = Read(UnitName, unit)
	if not Safe(name) or not Safe(surname) or type(name) ~= "string" or name == "" then return nil end
	if UNKNOWNOBJECT and name == UNKNOWNOBJECT then return nil end
	if type(surname) ~= "string" or surname == "" then return name end
	local C = type(Constants) == "table" and Constants.CharacterNameSeparatorConsts
	local sep = type(C) == "table" and C.CHARACTERNAME_SURNAME_SEPARATOR
	if not Safe(sep) or type(sep) ~= "string" or sep == "" then sep = " " end
	return name .. sep .. surname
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

-- One player can be stored in two ways: "first surname", and "first-surname" from before the names were
-- joined with a space (or typed so). A stored entry keeps its key; the lookup knows both ways.
-- The key with its first from written as to, or nil without one.
local function Rejoin(key, from, to)
	local at = key:find(from, 1, true)
	return at and key:sub(1, at - 1) .. to .. key:sub(at + 1) or nil
end

-- The stored key for a folded name: its own, else the one joined the other way; nil when there is none.
-- (Asked for every row at every paint: two plain searches at most, and none while the list is empty.)
local function KosKey(key)
	local db = KosDB()
	if db[key] ~= nil then return key end
	if next(db) == nil then return nil end
	local other = Rejoin(key, " ", "-")
	if other and db[other] ~= nil then return other end
	other = Rejoin(key, "-", " ")
	if other and db[other] ~= nil then return other end
	return nil
end

local function IsKos(name)
	return type(name) == "string" and KosKey(Fold(name)) ~= nil
end

-- (A listed player's key is their name already folded: no need to fold it again.)
local function IsKosKey(key)
	return KosKey(key) ~= nil
end

-- The name stored under a key, or the one given when the entry has none.
local function KosName(key, name)
	local e = KosDB()[key]
	return type(e) == "table" and type(e.name) == "string" and e.name or name
end

local PaintSoon -- below

local function KosAdd(name)
	name = Clean(name)
	if not name then return false end
	local k = Fold(name)
	local there = KosKey(k)
	if there then
		Say(L["%s is already on Kill on Sight."]:format(ns.Pop(KosName(there, name))))
		return false
	end
	KosDB()[k] = { name = name, added = time() }
	Say(L["%s added to Kill on Sight."]:format(ns.Pop(name)))
	PaintSoon()
	return true
end

local function KosRemove(name)
	name = Clean(name)
	if not name then return false end
	local db = KosDB()
	local k = Fold(name)
	local there = KosKey(k)
	if not there then
		Say(L["%s isn't on Kill on Sight."]:format(ns.Pop(name)))
		return false
	end
	Say(L["%s removed from Kill on Sight."]:format(ns.Pop(KosName(there, name))))
	-- (Stored both ways: both go, or the player would still be on the list. Three at most.)
	while there do
		db[there] = nil
		there = KosKey(k)
	end
	PaintSoon()
	return true
end

-- The names stored, each player once: of two entries for one, the name with the space.
local function KosNames()
	local names, twice = {}, {}
	local db = KosDB()
	for k, v in pairs(db) do
		local dashed = type(k) == "string" and type(v) == "table" and type(v.name) == "string" and Rejoin(k, " ", "-")
		if dashed then twice[dashed] = true end
	end
	for k, v in pairs(db) do
		if type(v) == "table" and type(v.name) == "string" and not twice[k] then names[#names + 1] = v.name end
	end
	table.sort(names)
	return names
end

-- Your target's name, when it's a player whose name can be read.
local function TargetName()
	if not Yes(Read(UnitIsPlayer, "target")) then return nil end
	return FullName("target")
end

-- ---------------------------------------------------------------------------------------------
-- The options page
-- ---------------------------------------------------------------------------------------------

local function Off(get) return get(KEY .. ".enabled") == false end

P.page = { id = KEY, label = L["Enemy Nearby"],
	desc = L["Enemy players seen nearby lately, and the Kill on Sight list."],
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
			  desc = L["Rares join the list, with an alert."] },
		} },
		{ label = L["List Configuration"], items = {
			{ type = "slider", key = KEY .. ".keep", label = L["Shown After Out of Sight"], min = 15, max = 300, step = 15,
			  desc = L["Seconds. Names fade, then leave; in combat they stay until it ends."],
			  disabled = Off },
			{ type = "slider", key = KEY .. ".maxRows", label = L["Max Names Shown"], min = 3, max = 15, step = 1, disabled = Off },
			{ type = "toggle", key = KEY .. ".alwaysShow", label = L["Show When Empty"], disabled = Off },
			{ type = "toggle", key = KEY .. ".windowless", label = L["Windowless"], disabled = Off,
			  desc = L["No window behind the list. Nothing else changes."] },
			{ type = "toggle", key = KEY .. ".header", label = L["Show Header"], disabled = Off,
			  desc = L["The words %s above the names."]:format(ns.Pop(L["Enemies Nearby"])),
			  tips = { { "row", L["Changed in combat: takes effect when it ends."] } } },
			{ type = "toggle", key = KEY .. ".clickTarget", label = L["Click to Target"], disabled = Off,
			  desc = L["Names first seen in combat become clickable when it ends."],
			  tips = { { "on", L["Left-click a name to target it."] },
				{ "off", L["Left clicks do nothing. Right-click, the Target the Top Name key and a controller still work."] },
				{ "row", L["Changed in combat: takes effect when it ends."] } } },
			{ type = "toggle", key = KEY .. ".targetsYou", label = L["Show When Targeted"], disabled = Off,
			  desc = L["Shows You between chevrons beside an enemy targeting this character."] },
			{ type = "toggle", key = KEY .. ".range", label = L["Show Range"], disabled = Off,
			  desc = L["Green dot: in reach. Red ring: out of reach. Gray: can't attack or tell."] },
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

-- Whether a unit is your enemy (you can attack it, or the game calls it an enemy): true; false when
-- both answers are a plain no; nil when it can't be told (an answer secret or failed).
local function Enemy(unit)
	local can = Read(UnitCanAttack, "player", unit)
	if Yes(can) then return true end
	local foe = Read(UnitIsEnemy, "player", unit)
	if Yes(foe) then return true end
	if Safe(can) and Safe(foe) and can == false and foe == false then return false end
	return nil
end

-- An enemy player's key (full name in small letters, ns.Fold), name, class, level and guild; nil
-- for anyone else, and for anyone the game won't name to addons right now. (Each name is folded
-- once and kept, until the list is cleared: the same plates are looked at every second.)
local folded = {}
local function Look(unit)
	if not Yes(Read(UnitExists, unit)) then return nil end
	if not Yes(Read(UnitIsPlayer, unit)) then return nil end
	if Yes(Read(UnitIsUnit, unit, "player")) then return nil end
	if not Enemy(unit) then return nil end
	local name = FullName(unit)
	if not name then return nil end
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

-- A player came into the list: an alert, if they call for one and haven't had one lately. True for a player's shown.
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
		ShowAlert(L["Kill on Sight: %s"]:format(name), "BAD", 3)
		if G("soundKos") then Sound(G("kosSound") or P.defaults.kosSound) end
	else
		local what = ClassName(class)
		local lvl = level and level > 0 and tostring(level) or "??"
		ShowAlert(what and L["Enemy: %s (%s %s)"]:format(name, lvl, what) or L["Enemy: %s"]:format(name), "WARN", 2.5)
		if G("soundNew") then Sound(G("newSound") or P.defaults.newSound) end
	end
	return true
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
local marking = false             -- awake, with the Targeting Mark on: its events are heard
local ranging = false             -- awake, with the range circle on: its events are heard

-- (reach: the sample's range circle, ShowReach; none: the game can't tell.)
local PREVIEW = {
	{ name = "Shadowstep", class = "ROGUE", level = 60, guild = "Night Watch", kos = true, age = 1, you = true, reach = "in" },
	{ name = "Frostweaver", class = "MAGE", level = 58, age = 6, reach = "out" },
	{ name = "Ironhide", class = "WARRIOR", level = -1, guild = "Red Ridge Riders", age = 25 },
	{ name = "Thornpaw", class = "DRUID", level = 44, age = 48 },
}

-- The range circle: a white disc of the game's, tinted, and a smaller one over it. Blizzard tints the
-- same art (unitpositionframetemplates.lua:17, :111). Its colors: Range Cross's own to start.
local REACH_SIZE, REACH_CORE = 9, 5
local REACH_W = REACH_SIZE + 3   -- (its room on a row, the gap to the level included)
local REACH_ART, REACH_ART_FILE = "WhiteCircle-RaidBlips", "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local function Disc(row, size, level)
	local t = row:CreateTexture(nil, "ARTWORK", nil, level)
	if C_Texture and Read(C_Texture.GetAtlasInfo, REACH_ART) then
		t:SetAtlas(REACH_ART)
	else
		t:SetTexture(REACH_ART_FILE)
	end
	t:SetSize(size, size)
	t:Hide()
	return t
end

-- Draws one answer: "in" a filled green dot, "out" a red ring (the dot with a dark one over it),
-- anything else a small gray dot. Colors only, and only when the answer changed.
local function ShowReach(row, state)
	state = state or "none"
	if row.reachState == state then return end
	row.reachState = state
	if state == "in" then
		row.reach:SetVertexColor(0.3, 0.9, 0.4, 1)
		row.core:SetVertexColor(0, 0, 0, 0)
	elseif state == "out" then
		row.reach:SetVertexColor(1, 0.25, 0.25, 1)
		row.core:SetVertexColor(0.05, 0.05, 0.05, 1)
	else
		row.reach:SetVertexColor(0, 0, 0, 0)
		row.core:SetVertexColor(0.6, 0.6, 0.6, 0.7)
	end
end

-- The Targeting Mark's own drawing: "You" with two chevrons on each side, all pointing at the word,
-- each of two Line regions, about as high as the letters. Everything in one holder frame (row.you),
-- which alone takes the alpha.
local CHEV_THICK, CHEV_GAP, CHEV_EDGE = 1.5, 3, 1
local CHEV_TIP = 0.5   -- (each arm goes this far past the point, so the two meet in a full corner)

-- The holder's width and half a chevron's height, for the font the word has now.
local function YouSize(row)
	local text = row.you.text
	local high = text:GetStringHeight()
	if type(high) ~= "number" or high <= 0 then high = 12 end
	local half = max(3, min(5, floor(high * 0.32 + 0.5)))
	return math.ceil(ns.TextWidth(text) or 0) + 2 * (CHEV_EDGE + 2 * half + 1 + CHEV_GAP), half
end

local function FitYou(row)
	local you = row.you
	local w, half = YouSize(row)
	if you.wide ~= w then
		you.wide = w
		you:SetSize(w, ROW_H)
	end
	if you.half == half then return end
	you.half = half
	for i, line in ipairs(you.lines) do
		-- (Lines 1-4 at the left, 5-8 at the right; in each side two chevrons of an upper and a lower arm.)
		local left = i <= 4
		local n = (i - 1) % 4
		local x = CHEV_EDGE + (n >= 2 and half + 1 or 0)
		local up = n % 2 == 0 and 1 or -1
		local from, dir = left and "LEFT" or "RIGHT", left and 1 or -1
		line:SetStartPoint(from, you, dir * x, up * half)
		line:SetEndPoint(from, you, dir * (x + half + CHEV_TIP), -up * CHEV_TIP)
	end
end

-- A chevron line's thickness at the list's size on screen now: whole screen pixels, never less than
-- one (as Blizzard's Edit Mode grid lines, editmodetemplates.lua:173). CHEV_THICK where that can't be told.
local function LineThick()
	local scale = Read(body.GetEffectiveScale, body)
	if PixelUtil and Safe(scale) and type(scale) == "number" and scale > 0 then
		local thick = Read(PixelUtil.GetNearestPixelSize, CHEV_THICK, scale, 1)
		if Safe(thick) and type(thick) == "number" and thick > 0 then return thick end
	end
	return CHEV_THICK
end

-- The lines of every row again, after the list's size or the screen's scale changed (Size, PlaceNow).
local function FitLines()
	local thick = LineThick()
	for _, row in ipairs(rows) do
		local you = row.you
		if you.thick ~= thick then
			you.thick = thick
			for _, line in ipairs(you.lines) do line:SetThickness(thick) end
		end
	end
end

local function MakeYou(row)
	local you = CreateFrame("Frame", nil, row)
	you:EnableMouse(false)   -- (a right-click on it is the row's)
	you:SetPoint("RIGHT", row, "RIGHT", 0, 0)
	you.text = API.Text(you, "body", "CENTER")
	you.text:SetPoint("CENTER", you, "CENTER", 0, 0)
	you.text:SetWordWrap(false)
	you.text:SetText(L["You"])
	you.lines = {}
	you.thick = LineThick()
	if type(you.CreateLine) == "function" then
		for i = 1, 8 do
			local line = you:CreateLine(nil, "ARTWORK")
			if type(line) ~= "table" then break end
			line:SetColorTexture(1, 1, 1, 1)
			line:SetThickness(you.thick)
			you.lines[i] = line
		end
	end
	you:SetAlpha(0)
	row.you = you
	FitYou(row)
end

-- (The word and the chevrons, in the same ink. Never the holder's alpha.)
local function InkYou(row)
	ns.Ink(row.you.text, "BAD")
	local c = ns.Colors().BAD
	if type(c) ~= "table" then return end
	for _, line in ipairs(row.you.lines) do line:SetVertexColor(c[1], c[2], c[3]) end
end

-- The header (Show Header) as it's drawn now, and the room it takes: none once it's off, so the names
-- (or "No Threats") begin at the window's margin, where it stood.
local headed = true
local function HeadH() return headed and TITLE_H or 0 end
local function SetRow(row, i)
	local y = -(PAD + HeadH() + (i - 1) * ROW_H)
	row:SetPoint("TOPLEFT", body, "TOPLEFT", PAD, y)
	row:SetPoint("TOPRIGHT", body, "TOPRIGHT", -PAD, y)
end
-- Takes up the setting; true when that changed the list (Size and the secure buttons follow: Paint).
-- In a fight it waits for the end, as Click to Target: the rows may not leave the secure buttons laid
-- over them. first: the list being made (after a /reload in a fight too: no row or button yet).
local function Header(first)
	local on = G("header") ~= false
	if not first and (on == headed or InCombatLockdown()) then return false end
	headed = on
	title:SetShown(on)
	empty:SetPoint("TOPLEFT", body, "TOPLEFT", PAD + 1, -(PAD + HeadH() + 3))
	for i, row in ipairs(rows) do SetRow(row, i) end
	return true
end

local function Row(i)
	local row = rows[i]
	if row then return row end
	row = CreateFrame("Frame", nil, body)
	row:SetHeight(ROW_H)
	SetRow(row, i)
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
	row.room = false   -- (whether the name leaves room for the Targeting Mark: FillRow)
	MakeYou(row)
	row.ranged = false   -- (whether the level leaves room for the range circle: FillRow)
	row.reach = Disc(row, REACH_SIZE, 0)
	row.reach:SetPoint("LEFT", row, "LEFT", 4, 0)
	row.core = Disc(row, REACH_CORE, 1)
	row.core:SetPoint("CENTER", row.reach, "CENTER", 0, 0)
	ShowReach(row, nil)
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

-- The Targeting Mark. Its place on a row is kept whatever the answer, so only its alpha ever changes
-- as it comes and goes (in a fight too).
local function MarkOn() return G("targetsYou") ~= false end
local function RangeOn() return G("range") ~= false end

-- Whether a listed name has you as its target: true, false, or a secret (only for ShowYou). Asked of
-- each unit it's known by, the target and focus first. Any readable yes is a yes (two rares can share
-- a name); else the first secret answer. No unit (seen by mouseover or the minimap only): false.
-- A unit plainly no enemy now (a duel over) is passed over, by the list's own test: Enemy for a
-- player (so one you can't attack, but the game still calls an enemy, keeps the mark), UnitCanAttack
-- for a rare (LookRare). An answer that's secret or can't be read passes nobody over.
local function NoEnemy(unit, rare)
	if not rare then return Enemy(unit) == false end
	local can = Read(UnitCanAttack, "player", unit)
	return Safe(can) and can == false
end
local units = {}
local turned = {}   -- a unit friendly when last looked at, an enemy again -> its key (only for the mark and the circle)
-- The units a listed name is known by now, the target and focus first (one table, filled again each
-- time: read it before the next call).
local function UnitsOf(key)
	wipe(units)
	if held.target == key then units[1] = "target" end
	if held.focus == key then units[#units + 1] = "focus" end
	for unit, k in pairs(plates) do
		if k == key then units[#units + 1] = unit end
	end
	for unit, k in pairs(turned) do
		if k == key then units[#units + 1] = unit end
	end
	return units
end
local function TargetsYou(key)
	UnitsOf(key)
	local e = byKey[key]
	local rare = e and e.rare
	local hidden, answer = false, false
	for _, unit in ipairs(units) do
		if not NoEnemy(unit, rare) then
			local v = Read(UnitIsUnit, unit .. "target", "player")
			if not Safe(v) then
				if not hidden then hidden, answer = true, v end
			elseif v == true then
				return true
			end
		end
	end
	return answer
end

-- (Never read back: after a secret answer the alpha is secret too.)
local function ShowYou(row, v)
	if Safe(v) then
		row.you:SetAlpha(v and 1 or 0)
	elseif row.you.SetAlphaFromBoolean then
		row.you:SetAlphaFromBoolean(v, 1, 0)
	else
		row.you:SetAlpha(0)
	end
end

-- One listed name's mark again, on the row it's drawn on (a sample or an empty row has no key).
local function MarkKey(key)
	if not marking or not key then return end
	for _, row in ipairs(rows) do
		if row.key == key then
			ShowYou(row, TargetsYou(key))
			return
		end
	end
end

local function MarkAll()
	if not marking then return end
	for _, row in ipairs(rows) do
		if row.key then ShowYou(row, TargetsYou(row.key)) end
	end
end

-- The range circle. The attacks whose range is asked, per class: each family's ranks, the lowest
-- first; the highest one known counts. last: asked only while no other here is known. yesOnly: its no
-- counts only while another here is known (Auto Shot says no in melee too, where Raptor Strike, which
-- isn't asked, may reach: gray, not red). Not asked: the next-swing attacks (Heroic Strike, Raptor
-- Strike), as no file says what the game answers for them, and Charge, which isn't an attack from
-- where you stand. From the client's own tables, build 1.60.1.71542: SkillLineAbility.csv (each id's
-- class, and what it supersedes), Spell.csv (Holy Strike's order: 679 is Rank 1, 678 Rank 2, 1866
-- Rank 3), SpellMisc.csv RangeIndex with SpellRange.csv (5 yd in melee; Judgement 10; Earth Shock 20;
-- the other spells 30, Fireball 35; Auto Shot 8 to 35).
local REACH = {
	WARRIOR = {
		{ 772, 6546, 6547, 6548, 11572, 11573, 11574 },   -- Rend
		{ 1715, 7372, 7373 },   -- Hamstring
		{ 7386, 7405, 8380, 11596, 11597 },   -- Sunder Armor
	},
	ROGUE = { { 1752, 1757, 1758, 1759, 1760, 8621, 11293, 11294 } },   -- Sinister Strike
	PALADIN = {
		{ 679, 678, 1866, 680, 2495, 5569, 10332, 10333 },   -- Holy Strike
		last = { 20271 },   -- Judgement
	},
	HUNTER = {
		{ 75, yesOnly = true },   -- Auto Shot
		{ 2974, 14267, 14268 },   -- Wing Clip
		{ 1495, 14269, 14270, 14271 },   -- Mongoose Bite
	},
	MAGE = {
		{ 133, 143, 145, 3140, 8400, 8401, 8402, 10148, 10149, 10150, 10151, 25306 },   -- Fireball
		{ 116, 205, 837, 7322, 8406, 8407, 8408, 10179, 10180, 10181, 25304 },   -- Frostbolt
	},
	WARLOCK = {
		{ 686, 695, 705, 1088, 1106, 7641, 11659, 11660, 11661, 25307 },   -- Shadow Bolt
		{ 172, 6222, 6223, 7648, 11671, 11672, 25311 },   -- Corruption
	},
	PRIEST = {
		{ 585, 591, 598, 984, 1004, 6060, 10933, 10934 },   -- Smite
		{ 589, 594, 970, 992, 2767, 10892, 10893, 10894 },   -- Shadow Word: Pain
	},
	SHAMAN = {
		{ 403, 529, 548, 915, 943, 6041, 10391, 10392, 15207, 15208 },   -- Lightning Bolt
		{ 8042, 8044, 8045, 8046, 10412, 10413, 10414 },   -- Earth Shock
	},
	DRUID = {
		{ 5176, 5177, 5178, 5179, 5180, 6780, 8905, 9912 },   -- Wrath
		{ 8921, 8924, 8925, 8926, 8927, 8928, 8929, 9833, 9834, 9835 },   -- Moonfire
	},
}
-- Forms with attacks of their own: in cat and bear forms only that form's attacks count (or a cat 30
-- yards away would be told green). In every other form (a shaman's Ghost Wolf; a druid's Tree, Travel
-- and Aquatic) the class's own attacks are asked, though most can't be cast there: the circle tells the
-- distance they'd reach. If the game answers nothing in such a form, it stays gray. (Ids:
-- SpellShapeshiftForm.csv.)
local CAT = { { 1082, 3029, 5201, 9849, 9850 } }   -- Claw
local BEAR = { { 5211, 6798, 8983 }, last = { 6795 } }   -- Bash; Growl
local FORMS = {
	DRUID = { [1] = CAT, [5] = BEAR, [8] = BEAR },   -- (Cat; Bear and Dire Bear)
}

-- The attacks known now. Read again after SPELLS_CHANGED and UPDATE_SHAPESHIFT_FORM, but never only then,
-- or one event missed or come too early would leave the circle gray for good: a class in FORMS has its
-- form read at each look (another one than reachForm: read again); a class or form that can't be read is
-- asked again at the next look (reachStale stays true); and while no attack is found whose no counts, or
-- only the set's last one, they're looked for again every REACH_WAIT seconds (what was found answers in
-- between). All of it at the looks Reaching has anyway.
local REACH_WAIT = 2
local reachSpells, reachStale = {}, true
local reachForms, reachForm   -- the class's FORMS (nil: none), and the form the attacks were read in
local reachAgain              -- GetTime() to look for a missing attack again, or nil
local noCounts = false   -- (whether a no from them is an answer: one that isn't yesOnly is known)
local function AddBest(ids)
	for i = #ids, 1, -1 do
		if ns.SpellKnown(ids[i]) then
			reachSpells[#reachSpells + 1] = ids[i]
			if not ids.yesOnly then noCounts = true end
			return
		end
	end
end
local function ReadReach()
	reachStale = true   -- (until the class and the form are read)
	reachAgain = nil
	noCounts = false
	wipe(reachSpells)
	local _, class = Read(UnitClass, "player")
	if not Safe(class) or type(class) ~= "string" then return end
	local set, forms, form = REACH[class], FORMS[class], nil
	if forms then
		form = Read(GetShapeshiftFormID)
		if not Safe(form) then return end
		if type(form) == "number" and forms[form] then set = forms[form] end
	end
	reachForms, reachForm = forms, form
	reachStale = false
	if not set then return end
	for _, ids in ipairs(set) do AddBest(ids) end
	local fallback = #reachSpells == 0
	if set.last and fallback then AddBest(set.last) end
	-- (None at all, only Auto Shot, or only the last one: the others may just not be readable yet.)
	if fallback or not noCounts then reachAgain = GetTime() + REACH_WAIT end
end

-- Before each look: the attacks read again if they may not be the right ones now.
local function FreshReach()
	if reachForms and not reachStale then
		local form = Read(GetShapeshiftFormID)
		if not Safe(form) or form ~= reachForm then reachStale = true end
	end
	if reachStale or (reachAgain and GetTime() >= reachAgain) then ReadReach() end
end

-- One listed name's answer ("in", "out", "none") and whether it has a unit at all. Any readable yes is
-- a yes (as the mark: two rares can share a name); a readable no counts only without one.
-- A unit you plainly can't attack now isn't asked about: NoEnemy's rule for a rare, here for players too
-- (the mark keeps its own).
local function InReach(key)
	local known = UnitsOf(key)
	if #known == 0 then return "none", false end
	local ask = C_Spell and C_Spell.IsSpellInRange
	local state = "none"
	for _, unit in ipairs(known) do
		if not NoEnemy(unit, true) then
			for _, id in ipairs(reachSpells) do
				local v = Read(ask, id, unit)
				if Safe(v) then
					if v == true then return "in", true end
					if v == false and noCounts then state = "out" end
				end
			end
		end
	end
	return state, true
end

-- The circles of the names listed, drawn now; and the one ticker, which runs while there is something
-- to ask: it calls this again, and stops itself when there isn't. Called too whenever a name gains or
-- loses a unit, and as the list is drawn, shown or hidden.
local ticker
local function Reaching()
	local live = false
	if ranging and frame:IsVisible() then
		FreshReach()
		for _, row in ipairs(rows) do
			if row.key then
				local state, there = InReach(row.key)
				ShowReach(row, state)
				if there then live = true end
			end
		end
	end
	if live then
		if not ticker then ticker = C_Timer.NewTicker(0.25, Reaching) end
	elseif ticker then
		ticker:Cancel()
		ticker = nil
	end
end

-- UNIT_FACTION of your target, your focus or you (then every unit may have turned): the marks and
-- circles again. A unit taken up while friendly has no key in plates or held, so its name is looked up
-- here, for those two only (the list, its alerts and its fading don't change).
local function Refind(unit)
	turned[unit] = not plates[unit] and not held[unit] and (Look(unit) or LookRare(unit)) or nil
end
local function Turned(unit)
	if unit == "target" or unit == "focus" then
		Refind(unit)
	elseif unit == "player" then
		Refind("target")
		Refind("focus")
		for i = 1, 40 do Refind("nameplate" .. i) end
	else
		return
	end
	MarkAll()
	Reaching()
end

-- UNIT_FLAGS and UNIT_HEALTH come often: while a look is set, more of them cost nothing.
local hinted = false
local function HintNow()
	hinted = false
	MarkAll()
end
local function Hint(unit)
	if hinted or not Safe(unit) or type(unit) ~= "string" then return end
	local key = plates[unit] or held[unit] or turned[unit]
	if not key or not byKey[key] then return end
	hinted = true
	C_Timer.After(0.2, HintNow)
end

local function FillRow(row, name, class, level, _, kos, age, rare)
	row.name:SetText(name)
	local room = MarkOn()
	if row.room ~= room then
		row.room = room
		if room then
			row.name:SetPoint("RIGHT", row.you, "LEFT", -GAP, 0)
		else
			row.name:SetPoint("RIGHT", row, "RIGHT", 0, 0)
		end
	end
	local range = RangeOn()
	if row.ranged ~= range then
		row.ranged = range
		row.level:SetPoint("LEFT", row, "LEFT", 4 + (range and REACH_W or 0), 0)
		row.reach:SetShown(range)
		row.core:SetShown(range)
	end
	-- (Paint shows the mark next, and the range circle's answer.)
	FitYou(row)
	InkYou(row)
	row.you:SetAlpha(0)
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
-- header and the "No Threats" line while they show), so nothing is cut short. Names here are
-- always plain text: a player whose name was secret is never listed.
local function NeedWidth(n)
	local need = max(headed and (ns.TextWidth(title) or 0) or 0, empty:IsShown() and (ns.TextWidth(empty) or 0) or 0) + 2
	-- (The Targeting Mark's room counts whether it shows or not: the list keeps its size.)
	-- (So does the range circle's.)
	local mark = n > 0 and MarkOn() and rows[1] and GAP + YouSize(rows[1]) or 0
	local left = 4 + (RangeOn() and REACH_W or 0) + LVL_W + GAP
	for i = 1, n do
		local row = rows[i]
		if row and row:IsShown() then
			need = max(need, left + (ns.TextWidth(row.name) or 0) + 2 + mark)
		end
	end
	return math.ceil(need) + PAD * 2
end

local sizedAs
local function Size(n, force)
	local h = PAD * 2 + HeadH() + max(n, 1) * ROW_H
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
		FitLines()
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
local placedClick                      -- Click to Target as the buttons were last laid
local function ClickOn() return G("clickTarget") ~= false end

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

-- Laid 0.1 s after a change (PlaceSoon). A row with no place on screen yet cuts the laying short: tried
-- again PLACE_TRIES times at most (PlaceAgain), then not before the list is next drawn (Paint).
local PLACE_TRIES = 5
local placeQueued, placeTries = false, 0
local PlaceNow -- below
local function PlaceQueue()
	if placeQueued then return end
	placeQueued = true
	C_Timer.After(0.1, PlaceNow)
end
local function PlaceSoon()
	placeTries = 0
	PlaceQueue()
end
local function PlaceAgain()
	if placeTries >= PLACE_TRIES then return end
	placeTries = placeTries + 1
	PlaceQueue()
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
	local click = ClickOn()
	placedClick = click
	if frame and not G("enabled") then pcall(frame.UnregisterEvent, frame, "PLAYER_REGEN_ENABLED") end
	local n = (frame and frame:IsShown() and not previewing) and #list or 0
	local ui = UIParent:GetEffectiveScale()
	for i = 1, n do
		local row, e = rows[i], list[i]
		local l, t = row and row:GetLeft(), row and row:GetTop()
		if not l or not t or not e then
			n = i - 1
			placedVersion = -1   -- (Not laid: the next Paint lays them again, whatever PlaceAgain has left.)
			PlaceAgain()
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
		-- (Click to Target off: named but hidden. The mouse gets the row under it; the Target the Top
		-- Name key and a controller's A still reach it.)
		if click then o:Show() else o:Hide() end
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

function PlaceNow()
	placeQueued = false
	FitLines()   -- (the UI scale or the screen may be what changed)
	PlaceOverlays()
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
	-- (Before anything else, with nobody listed too: the first name may come in a fight.)
	local header = Header()
	if not previewing then Fresh() end
	local now = GetTime()
	local n
	if previewing then
		n = #PREVIEW
		for i, p in ipairs(PREVIEW) do
			local row = Row(i)
			row.key = nil
			FillRow(row, p.name, p.class, p.level, p.guild, p.kos, p.age)
			ShowYou(row, p.you and MarkOn())
			ShowReach(row, p.reach)
			row:Show()
		end
	else
		n = #list
		for i, e in ipairs(list) do
			local row = Row(i)
			row.key = e.key
			FillRow(row, e.name, e.class, e.level, e.guild, IsKosKey(e.key), now - e.seen, e.rare)
			if marking then ShowYou(row, TargetsYou(e.key)) end
			row:Show()
		end
	end
	for i = n + 1, #rows do
		rows[i]:Hide()
		rows[i].key = nil
		ShowYou(rows[i], false)
	end
	local moved = force or header or version ~= placedVersion or placedClick ~= ClickOn()
	if n == 0 and not (awake and G("alwaysShow")) then
		if frame:IsShown() then moved = true end
		frame:Hide()
	else
		empty:SetShown(n == 0)
		if Size(n, force) then moved = true end
		if not frame:IsShown() then moved = true end
		frame:Show()
	end
	Reaching()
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

-- No ticker here (the range circle has its own, Reaching): the list changes on the game's events, and
-- on one timer (C_Timer.After) set for the next moment something on it changes by time alone: a name
-- out of sight dims a step (FADE_STEPS steps from 5 s to its Shown After Out of Sight time) or leaves the list. A name in sight never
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
local quiet = {}   -- (the names listed as Sweep began, empty outside it: one pushed off a full list stays off, a Kill on Sight name comes back with no alert)
local told = {}    -- (Kill on Sight names alerted in this fight with no room on the list: key -> true)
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
		-- (Sweep: pushed off a full list by someone new, it stays off until it is next seen, or it would push the new
		-- one off in turn. A Kill on Sight name comes back: it is never dropped with nothing said.)
		if quiet[key] and not IsKosKey(key) then return key end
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
			if not (quiet[key] or told[key]) then Alert(key, name, class, level, rare) end
			PaintSoon()
			Schedule()
		elseif not told[key] and G("alertKos") and IsKosKey(key) then
			-- (No room until the fight ends: a Kill on Sight name is still said, once a fight, and not again as it is
			-- listed right after. Anyone else is not.)
			told[key] = Alert(key, name, class, level)
		end
	end
	-- A Kill on Sight name typed in lower case, or stored with a dash, takes the game's spelling (the name
	-- shown only: the entry keeps its key).
	local there = KosKey(key)
	local kos = there and KosDB()[there]
	if type(kos) == "table" and kos.name ~= name then kos.name = name end
	return key
end

-- Nameplates are followed only for players (their names may be secret for now, readable later).
local function Plate(unit)
	-- (What was in sight was seen until now: a plate that turns friendly starts fading from here.)
	Fresh()
	-- (The name it was known by, for the list or only for the mark: its mark is looked at again below.)
	local was = plates[unit] or turned[unit]
	turned[unit] = nil
	-- (Friendly and not attackable, as the game says plainly: a duel stays, a secret answer is
	-- looked at again later.)
	if Yes(Read(UnitIsFriend, "player", unit)) and not Yes(Read(UnitCanAttack, "player", unit)) then
		plates[unit] = nil
		MarkKey(was)
		Reaching()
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
	-- (The Targeting Mark: the name this plate shows now, and the one it showed before.)
	MarkKey(plates[unit])
	if was ~= plates[unit] then MarkKey(was) end
	Reaching()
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

-- Everyone in sight now (as it wakes, and after a loading screen; Update paints next, the Targeting
-- Marks with it). Only what's in sight is found anew: the list stays, and a name on it doesn't alert again.
local function Sweep()
	Fresh()
	wipe(plates)
	wipe(held)
	wipe(turned)
	wipe(quiet)
	for key in pairs(byKey) do quiet[key] = true end
	for i = 1, 40 do
		local unit = "nameplate" .. i
		if Yes(Read(UnitExists, unit)) then Plate(unit) end
	end
	held.target = Spot("target")
	held.focus = Spot("focus")
	wipe(quiet)
	Schedule()
end

-- The target or focus changed: the one held before was last seen now.
local function Hold(unit)
	local was = held[unit]
	local e = was and byKey[was]
	if e then e.seen = GetTime() end
	local other = turned[unit]
	turned[unit] = nil
	held[unit] = Spot(unit)
	MarkKey(held[unit])
	if was ~= held[unit] then MarkKey(was) end
	if other ~= held[unit] then MarkKey(other) end
	Reaching()
	Schedule()
end

local function Clear()
	wipe(list)
	wipe(byKey)
	wipe(folded)
	wipe(plates)
	wipe(held)
	wipe(turned)
	wipe(told)
	for _, row in ipairs(rows) do ShowYou(row, false) end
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
local TARGETING = { "UNIT_TARGET", "UNIT_FLAGS", "UNIT_HEALTH" }   -- (the Targeting Mark's)
local ATTACKS = { "SPELLS_CHANGED", "UPDATE_SHAPESHIFT_FORM" }   -- (the range circle's)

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

-- entered: from PLAYER_ENTERING_WORLD. Nameplates known before a loading screen may be gone with no event,
-- or be someone else's now, so what's in sight is looked up again.
local function Update(entered)
	if not frame then return end
	if entered then reachStale = true end
	Listen(BASE, G("enabled") == true)
	local on = ShouldWake()
	local mark, range = on and MarkOn(), on and RangeOn()
	if mark ~= marking or range ~= ranging then
		if mark ~= marking then Listen(TARGETING, mark) end
		if range ~= ranging then
			Listen(ATTACKS, range)
			-- (Not heard while it was off.)
			reachStale = true
		end
		marking, ranging = mark, range
		-- (Switched on with the list already awake: the units it doesn't follow are looked up once.)
		wipe(turned)
		if (mark or range) and awake then Turned("player") end
	end
	if on ~= awake then
		awake = on
		Listen(DETECT, on)
		if on then Sweep() else Clear() end
	elseif on and entered then
		Sweep()
	end
	Paint()
end

local function OnEvent(_, event, unit, ...)
	-- (First: these two come most often.)
	if event == "UNIT_HEALTH" or event == "UNIT_FLAGS" then
		Hint(unit)
	elseif event == "UNIT_TARGET" then
		if Safe(unit) and type(unit) == "string" then MarkKey(plates[unit] or held[unit] or turned[unit]) end
	elseif event == "NAME_PLATE_UNIT_ADDED" then
		if type(unit) == "string" then Plate(unit) end
	elseif event == "NAME_PLATE_UNIT_REMOVED" then
		-- (Its player was in sight until now: the fading starts from here.)
		if type(unit) == "string" then
			local was = plates[unit]
			local e = was and byKey[was]
			if e then e.seen = GetTime() end
			plates[unit] = nil
			local other = turned[unit]
			turned[unit] = nil
			MarkKey(was or other)
			Reaching()
			Schedule()
		end
	elseif event == "UNIT_FACTION" or event == "UNIT_NAME_UPDATE" then
		-- A plate turned friendly or hostile (a duel, a flag), or its name came: looked at again.
		if type(unit) == "string" and unit:find("^nameplate%d") then Plate(unit) end
		-- (The Targeting Mark and the range circle: your target, your focus or you turned.)
		if (marking or ranging) and event == "UNIT_FACTION" and Safe(unit) then Turned(unit) end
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
		wipe(told)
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
	elseif event == "SPELLS_CHANGED" or event == "UPDATE_SHAPESHIFT_FORM" then
		-- (Read at the range circle's next look, 0.25 s away at most: SPELLS_CHANGED can come in bursts.)
		reachStale = true
	else
		Update(event == "PLAYER_ENTERING_WORLD")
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
		ShowAlert(L["Kill on Sight: %s"]:format(PREVIEW[1].name), "BAD", nil)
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
	empty:SetText(L["No Threats"])
	ns.Ink(empty, "OFF")
	empty:Hide()
	Header(true)
	frame:SetScript("OnEvent", OnEvent)
	-- (The whole interface hidden or back, too: the range circle rests and wakes with the list.)
	frame:HookScript("OnShow", Reaching)
	frame:HookScript("OnHide", Reaching)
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
	-- (Each row's inks, the Targeting Mark's too, as it's filled again.)
	PaintSoon()
end

function P.Preview()
	if not frame then return end
	ShowSamples()
	Paint(true)
end
