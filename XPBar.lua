-- XP Bar: an experience bar with the numbers a leveling player asks about, under the quest tracker
-- (or free, anywhere you move it), with its window or without (Windowless).
--   * The bar: this level's XP, the XP your finished quests will give you (green, right after the
--     fill) and your rested XP (purple, after that), as the game's and Daylight UI's bars show them.
--   * Under it, each on its own switch: the time to level at your rate, XP per hour, XP per kill
--     over the last hour, kills to level, the quests ready to turn in and where they take the bar,
--     the XP of your whole quest log, your rested XP and this session's totals.
-- Docked, it hangs under the quest tracker at its width and follows it as the list grows, shrinks
-- or moves: Daylight UI's tracker, else the game's. When RestedXP's guide is docked under or in
-- place of the tracker (Addon Skins), it hangs under the guide instead. No room under it (a tall
-- list near the bottom of the screen): just above the tracker. Free, it's moved with /dui unlock
-- (/glowey unlock without Daylight UI) or the page's Move Window.
-- "Replace Other XP Bars": while this shows, Daylight UI's XP bar is switched off through its plugin
-- API (me.Override, never saved: turning this off, logging out or changing it yourself gives it
-- back), or without Daylight UI the game's own bar is kept hidden. At the level cap this hides and
-- they come back (Daylight UI's bar shows your reputation there).
--
-- Where the numbers come from:
--   * XP gained: the change in UnitXP at each PLAYER_XP_UPDATE (across a level-up too).
--   * Which kind: a quest turned in says how much XP it gave (QUEST_TURNED_IN's xpReward); that part
--     of a gain is the quest's. Each kill's XP line in chat (CHAT_MSG_COMBAT_XP_GAIN) marks a kill:
--     its text is read when the game lets it be ("Kobold dies, you gain 120 experience"), else any
--     such line in a fight or just after one counts as a kill. What's left is "other" (exploring,
--     gathering). The three are put together a moment after the gain, since the game sends them in
--     no set order.
--   * Rate: the XP of the last hour (or of this session, when it's younger), per hour. Time to
--     level: what's left of the level at that rate.
--   * Quests: the reward XP of each quest in the log (GetQuestLogRewardXP), finished ones apart.
-- Nothing runs on a clock: the numbers are worked out again at each gain, quest log change, fight's
-- end, and when the box is shown or hovered (a time-to-level read then is the rate of that moment).
-- The last hour's gains and the session are kept per character (DaylightEssentialsDB.xpBar, by
-- GUID), so a /reload keeps them; a new login starts a new session.

-- luacheck: read globals UnitXP UnitXPMax UnitLevel UnitGUID GetXPExhaustion GameRulesUtil
-- luacheck: read globals GetMaxPlayerLevel GetQuestLogRewardXP C_QuestLog C_Timer BreakUpLargeNumbers
-- luacheck: read globals InCombatLockdown GetTime time wipe COMBATLOG_XPGAIN_FIRSTPERSON ObjectiveTrackerFrame
-- luacheck: read globals GameTooltip LibStub UIParent C_AddOns GetAddOnMetadata

local _, ns = ...
if ns.off then return end

local L = ns.L
local API = ns.API
local KEY = "xpBar"
local G = ns.Reader(KEY)
local Safe = ns.Safe
local Read, FrameNum = ns.FrameRead, ns.FrameNum

-- One edge or scale of a frame: the value when plain, and whether it was secret (other addons'
-- frames, and ours hung from them, can answer with secrets in a fight; positions then stay put).
local function Geo(f, method)
	local fn = type(f) == "table" and f[method]
	if type(fn) ~= "function" then return nil, false end
	local ok, v = pcall(fn, f)
	if not ok then return nil, false end
	if not Safe(v) then return nil, true end
	return v, false
end
-- Whether a frame is placed (a left edge and the other side given): a secret answer still is.
local function Placed(f, side)
	local l, sl = Geo(f, "GetLeft")
	local o, so = Geo(f, side)
	if sl or so then return true end
	return l ~= nil and o ~= nil
end

local P = ns.Part({ key = KEY, label = L["XP Bar"] })

local HOUR = 3600
local RESOLVE = 0.4        -- s after a gain before its kind is decided (the quest and kill lines arrive)
local AFTER_FIGHT = 3      -- s after a fight in which a kill line still counts as a kill
local MIN_RATE_TIME = 120  -- s of data before a rate (and time to level) is shown

local RESTED = { 0.58, 0.32, 0.88 }   -- the purple Daylight UI's bar uses for rested XP

-- ---------------------------------------------------------------------------------------------
-- Settings and page
-- ---------------------------------------------------------------------------------------------

P.defaults = {
	enabled = false,
	replace = true,
	shows = "always",
	dock = "tracker",
	width = 240,
	windowless = false,
	minimal = false,
	barText = "percent",
	barHeight = 14,
	scale = 1,
	timeToLevel = true,
	perHour = true,
	perKill = true,
	killsToLevel = true,
	questsReady = true,
	questLog = true,
	rested = true,
	session = false,
	partyXP = false,
}

local function Off(get) return get(KEY .. ".enabled") == false end
local function Docked(get) return Off(get) or get(KEY .. ".dock") ~= "free" end

local function DB()
	local db = _G.DaylightEssentialsDB
	if type(db) ~= "table" then
		db = {}
		_G.DaylightEssentialsDB = db
	end
	return db
end

local NewSession   -- (below)

P.page = { id = KEY, label = L["XP Bar"],
	desc = L["XP with time to level, XP per kill and quest XP."],
	groups = {
		{ label = L["XP Bar"],
		  desc = L["XP bar with rate, kills and quests. Hidden at the level cap."],
		  items = {
			{ type = "toggle", key = KEY .. ".enabled", label = L["On"] },
			{ type = "toggle", key = KEY .. ".replace", label = L["Replace Other XP Bars"], disabled = Off,
			  desc = ns.standalone and L["Hides the game's XP bar while shown."]
				or L["Hides Daylight UI's XP bar while shown."],
			  tips = { { "off", L["The other bar returns (also at the level cap)."] } } },
			{ type = "dropdown", key = KEY .. ".shows", label = L["Shows"], disabled = Off,
			  values = { always = L["Always"], calm = L["Out of a Fight"] }, order = { "always", "calm" } },
			{ type = "button", label = L["New Session"], disabled = Off,
			  desc = L["Clears session totals and the last hour; the rate restarts now."],
			  func = function() if NewSession then NewSession() end end },
		} },
		{ label = L["Where"], items = {
			{ type = "dropdown", key = KEY .. ".dock", label = L["Dock To"], disabled = Off,
			  values = { tracker = L["Quest Tracker"], free = L["Free"] }, order = { "tracker", "free" },
			  desc = L["Where the bar attaches."],
			  tips = { { "tracker", L["Under the quest list (or RestedXP's guide), at its width."] },
				{ "free", L["Place it anywhere with Move Window."] } } },
			{ type = "slider", key = KEY .. ".width", label = L["Width"], min = 160, max = 420, step = 5, unit = "px",
			  disabled = Docked, desc = L["Docked: the tracker's width. Free: at least its text's width."] },
			{ type = "toggle", key = KEY .. ".windowless", label = L["Windowless"], disabled = Off,
			  desc = L["Bar and text only, no window."] },
		} },
		{ label = L["Details"], desc = L["Lines under the bar. Rates use the last hour, or the session if shorter."],
		  items = {
			{ type = "toggle", key = KEY .. ".timeToLevel", label = L["Time to Level"], disabled = Off,
			  desc = L["At the current XP per hour."] },
			{ type = "toggle", key = KEY .. ".perHour", label = L["XP per Hour"], disabled = Off },
			{ type = "toggle", key = KEY .. ".perKill", label = L["XP per Kill"], disabled = Off,
			  desc = L["Average kill XP, last hour."] },
			{ type = "toggle", key = KEY .. ".killsToLevel", label = L["Kills to Level"], disabled = Off,
			  desc = L["At the average XP per kill."] },
			{ type = "toggle", key = KEY .. ".questsReady", label = L["Quests Ready"], disabled = Off,
			  desc = L["Quests ready to turn in, their XP, and the bar after."] },
			{ type = "toggle", key = KEY .. ".questLog", label = L["Quest Log XP"], disabled = Off,
			  desc = L["XP of every logged quest, done or not."] },
			{ type = "toggle", key = KEY .. ".rested", label = L["Rested XP"], disabled = Off },
			{ type = "toggle", key = KEY .. ".session", label = L["This Session"], disabled = Off,
			  desc = L["XP, kills and quests since login (kept through /reload)."] },
			{ type = "toggle", key = KEY .. ".partyXP", label = L["Party XP"], disabled = Off,
			  desc = L["Party members' level and XP, from their Essentials."],
			  tips = { { "row", L["A mark on the bar for each at the same level; all in the hover."] },
				{ "on", L["Shares this character's level and XP with the party."] } } },
		} },
		{ label = L["Look"], items = {
			{ type = "toggle", key = KEY .. ".minimal", label = L["Minimal Mode"], disabled = Off,
			  desc = L["Bar only; hover for details."] },
			{ type = "dropdown", key = KEY .. ".barText", label = L["Bar Text"], disabled = Off,
			  values = { percent = L["Percent"], numbers = L["Numbers"], both = L["Both"], off = L["Off"] },
			  order = { "percent", "numbers", "both", "off" },
			  desc = L["Shown on the bar after the level."] },
			{ type = "slider", key = KEY .. ".barHeight", label = L["Bar Height"], min = 8, max = 26, step = 1, unit = "px",
			  disabled = Off },
			{ type = "slider", key = KEY .. ".scale", label = L["Size"], min = 0.7, max = 1.6, step = 0.05, unit = "%", disabled = Off },
		} },
	} }

-- ---------------------------------------------------------------------------------------------
-- Reading the game
-- ---------------------------------------------------------------------------------------------

local function Call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c = pcall(fn, ...)
	if ok then return a, b, c end
end

-- A plain number, or nil (missing or secret).
local function Num(v)
	if type(v) == "number" and Safe(v) then return v end
	return nil
end

-- (The client's own XP bar asks GameRulesUtil.IsPlayerAtEffectiveMaxLevel,
-- Blizzard_StatusTrackingBar/Shared/ExpBar.lua:135; there is no global of that name.)
local function AtCap()
	local capped = Call(GameRulesUtil and GameRulesUtil.IsPlayerAtEffectiveMaxLevel)
	if capped ~= nil and Safe(capped) then return capped == true end
	local max, level = Num(Call(GetMaxPlayerLevel)), Num(UnitLevel("player"))
	return max ~= nil and level ~= nil and level >= max
end

local function ReadXP()
	return Num(Call(UnitXP, "player")), Num(Call(UnitXPMax, "player")), Num(UnitLevel("player"))
end

-- The quest log's reward XP: { ready, readyCount, all, allCount }. Recounted on quest log events
-- (once per burst), including entries under collapsed headers.
local quests = { ready = 0, readyCount = 0, all = 0, allCount = 0 }
local function CountQuests()
	local QL = C_QuestLog
	local ready, readyCount, all, allCount = 0, 0, 0, 0
	if type(QL) == "table" and type(QL.GetInfo) == "function" and type(GetQuestLogRewardXP) == "function" then
		local shown, total = Call(QL.GetNumQuestLogEntries)
		local n = (Num(shown) or 0) + (Num(total) or 0)
		for i = 1, n do
			local info = Call(QL.GetInfo, i)
			local id = type(info) == "table" and not info.isHeader and info.questID
			if type(id) == "number" and not Call(QL.IsFailed, id) then
				local r = Num(Call(GetQuestLogRewardXP, id))
				if r and r > 0 then
					all, allCount = all + r, allCount + 1
					if Call(QL.IsComplete, id) or Call(QL.ReadyForTurnIn, id) then
						ready, readyCount = ready + r, readyCount + 1
					end
				end
			end
		end
	end
	quests.ready, quests.readyCount, quests.all, quests.allCount = ready, readyCount, all, allCount
end

-- ---------------------------------------------------------------------------------------------
-- Gains: what they were, kept per character
-- ---------------------------------------------------------------------------------------------

local store   -- DaylightEssentialsDB.xpBar[guid]: { gains = { { t, xp, kind } }, session = { ... } }

local function Store()
	if store then return store end
	local guid = UnitGUID("player")
	if type(guid) ~= "string" or not Safe(guid) then return nil end
	local db = DB()
	db.xpBar = type(db.xpBar) == "table" and db.xpBar or {}
	local s = db.xpBar[guid]
	if type(s) ~= "table" then
		s = {}
		db.xpBar[guid] = s
	end
	s.gains = type(s.gains) == "table" and s.gains or {}
	if type(s.session) ~= "table" then s.session = { start = time(), xp = 0, kills = 0, quests = 0 } end
	store = s
	return s
end

-- Gains older than an hour go.
local function Prune(now)
	local s = Store()
	if not s then return end
	local gains, keep = s.gains, 0
	for i = 1, #gains do
		local g = gains[i]
		if type(g) == "table" and type(g[1]) == "number" and now - g[1] <= HOUR then
			keep = keep + 1
			gains[keep] = g
		end
	end
	for i = #gains, keep + 1, -1 do gains[i] = nil end
end

local Paint, PaintSoon, LayParts, WatchTracker, Recolor

local function Record(xp, kind, count)
	local s = Store()
	if not s or xp <= 0 then return end
	local now = time()
	Prune(now)
	count = math.max(1, count or 1)
	local each = xp / count
	for _ = 1, count do s.gains[#s.gains + 1] = { now, each, kind } end
	local ses = s.session
	ses.xp = (ses.xp or 0) + xp
	if kind == "kill" then ses.kills = (ses.kills or 0) + count end
	if kind == "quest" then ses.quests = (ses.quests or 0) + count end
end

-- (The last hour's gains go too: the rate counts play time, and the time logged out isn't.)
NewSession = function()
	local s = Store()
	if not s then return end
	s.session = { start = time(), xp = 0, kills = 0, quests = 0 }
	wipe(s.gains)
	if PaintSoon then PaintSoon() end
end

-- The numbers: { rate (XP/h or nil), perKill, kills (last hour), perQuest }.
local function Rates()
	local s = Store()
	local out = {}
	if not s then return out end
	local now = time()
	Prune(now)
	local xp, killXP, kills, questXP, questsDone = 0, 0, 0, 0, 0
	for _, g in ipairs(s.gains) do
		xp = xp + g[2]
		if g[3] == "kill" then killXP, kills = killXP + g[2], kills + 1 end
		if g[3] == "quest" then questXP, questsDone = questXP + g[2], questsDone + 1 end
	end
	-- Over the last hour, or the session while it's younger (its gains from before a /reload count).
	local span = math.min(HOUR, now - (s.session.start or now))
	if span >= MIN_RATE_TIME and xp > 0 then out.rate = xp / span * HOUR end
	if kills > 0 then out.perKill = killXP / kills end
	out.kills = kills
	if questsDone > 0 then out.perQuest = questXP / questsDone end
	return out
end

-- ---------------------------------------------------------------------------------------------
-- Telling gains apart
-- ---------------------------------------------------------------------------------------------

-- The start of a kill's XP line ("%s dies, you gain %d experience."), as a Lua pattern, made from
-- the game's own string so it reads in every language: what comes before the number, the name a
-- wildcard. Group and rested variants start the same way.
local KILL_PATTERN
do
	local fmt = type(COMBATLOG_XPGAIN_FIRSTPERSON) == "string" and COMBATLOG_XPGAIN_FIRSTPERSON
		or "%s dies, you gain %d experience."
	local head = fmt:match("^(.-)%%%d*%$?d")
	if head and head:find("%%%d*%$?s") then
		head = head:gsub("%%%d*%$?s", "\001")
		head = head:gsub("[%(%)%.%%%+%-%*%?%[%]%^%$]", "%%%0")
		KILL_PATTERN = "^" .. head:gsub("\001", ".+")
	end
end

local lastXP, lastMax, lastLevel
local pending = { xp = 0, questXP = 0, quests = 0, kills = 0 }
local resolveQueued = false
local fightEnded = 0

local function Resolve()
	resolveQueued = false
	local p = pending
	local delta = p.xp
	if delta > 0 then
		local q = math.min(delta, p.questXP)
		if q > 0 then Record(q, "quest", math.max(1, p.quests)) end
		local rest = delta - q
		if rest > 0 then
			if p.kills > 0 then Record(rest, "kill", p.kills) else Record(rest, "other") end
		end
	end
	p.xp, p.questXP, p.quests, p.kills = 0, 0, 0, 0
	PaintSoon()
end

local function ResolveSoon()
	if resolveQueued then return end
	resolveQueued = true
	C_Timer.After(RESOLVE, Resolve)
end

local function OnXP()
	local cur, max, level = ReadXP()
	if not (cur and max and level) then return end
	if lastXP and lastMax and lastLevel then
		local delta
		if level == lastLevel then delta = cur - lastXP
		elseif level == lastLevel + 1 then delta = (lastMax - lastXP) + cur
		end
		if delta and delta > 0 then
			pending.xp = pending.xp + delta
			ResolveSoon()
		end
	end
	lastXP, lastMax, lastLevel = cur, max, level
end

local function OnKillLine(text)
	if type(text) == "string" and Safe(text) then
		if KILL_PATTERN and text:find(KILL_PATTERN) then pending.kills = pending.kills + 1 end
	elseif InCombatLockdown() or GetTime() - fightEnded < AFTER_FIGHT then
		pending.kills = pending.kills + 1
	end
	ResolveSoon()
end

local function OnQuestTurnedIn(xp)
	xp = Num(xp)
	if xp and xp > 0 then
		pending.questXP = pending.questXP + xp
		pending.quests = pending.quests + 1
		ResolveSoon()
	end
end

-- ---------------------------------------------------------------------------------------------
-- Text
-- ---------------------------------------------------------------------------------------------

local function Big(n)
	n = math.floor(n + 0.5)
	if type(BreakUpLargeNumbers) == "function" then return BreakUpLargeNumbers(n) end
	return tostring(n)
end

local function Clock(seconds)
	seconds = math.max(0, math.floor(seconds + 0.5))
	if seconds < 60 then return L["< 1m"] end
	local h, m = math.floor(seconds / 3600), math.floor(seconds % 3600 / 60)
	if h >= 100 then return L["%dh"]:format(h) end
	if h > 0 then return L["%dh %dm"]:format(h, m) end
	return L["%dm"]:format(m)
end

local function Pct(v, max) return math.floor(v / max * 1000 + 0.5) / 10 end

-- ---------------------------------------------------------------------------------------------
-- The box
-- ---------------------------------------------------------------------------------------------

local ROW_H, PAD, GAP, SLACK, BAR_GAP = 17, 6, 14, 6, 5

local frame, body, shell, content
local bareDock = false   -- docked to a tracker drawn with no window: the box goes windowless to match
local barHolder, xpBar, overlay, bankTex, restTex, barText
local barParts = { cur = 0, max = 1, ahead = 0, rested = 0, level = 0 }
local partyMarks = {}   -- Party XP: a thin mark per party member at this level (PartyXP.lua's list)
local rows = {}
local previewing = false
local inFight = false
-- Minimal Mode: the box is just its bar until the mouse is on it (expanded), and goes back to the
-- bar a moment after the mouse leaves (COLLAPSE_DELAY, a one-off timer a new hover cancels).
local hovered, expanded = false, false
local COLLAPSE_DELAY = 0.35
local leaveGen = 0
-- (Minimal Mode shows no tooltip: the open box is the details. Only when the open box has no room
-- (docked, it turns into the strip) does the tooltip show them instead; tipUp: it's ours, up now.)
local ShowTip
local tipUp = false

local function Row(i)
	local row = rows[i]
	if row then return row end
	row = CreateFrame("Frame", nil, content)
	row:SetHeight(ROW_H)
	row.value = API.Text(row, "body", "RIGHT")
	row.value:SetPoint("RIGHT", row, "RIGHT", 0, 0)
	row.value:SetWordWrap(false)
	row.label = API.Text(row, "body", "LEFT")
	row.label:SetPoint("LEFT", row, "LEFT", 0, 0)
	row.label:SetWordWrap(false)
	ns.Ink(row.label, "LABEL")
	rows[i] = row
	return row
end

-- The lines to show now: { label, value, role, labelRole } (reused); a label of false is a blank
-- line (Minimal Mode's groups, as the hover tooltip spaces them).
local lines, nLines = {}, 0
local function Add(label, value, role, labelRole)
	nLines = nLines + 1
	local l = lines[nLines]
	if not l then l = {} lines[nLines] = l end
	l[1], l[2], l[3], l[4] = label, value, role or "VALUE", labelRole or "LABEL"
end

-- The sample shown while unlocked or in test mode.
local SAMPLE = { cur = 41250, max = 68000, level = 27, rested = 9800, ready = 6400, readyCount = 3, all = 15900,
	allCount = 11, rate = 31200, perKill = 284, kills = 88 }

local function Collect(d)
	nLines = 0
	local left = d.max - d.cur
	if G("timeToLevel") then
		Add(L["Time to Level"], d.rate and Clock(left / d.rate * HOUR) or L["Gathering Data"], d.rate and "VALUE" or "OFF")
	end
	if G("perHour") then
		Add(L["XP per Hour"], d.rate and Big(d.rate) or L["Gathering Data"], d.rate and "VALUE" or "OFF")
	end
	if G("perKill") then
		Add(L["XP per Kill"], d.perKill and Big(d.perKill) or L["No Kills Yet"], d.perKill and "VALUE" or "OFF")
	end
	if G("killsToLevel") and d.perKill and d.perKill > 0 then
		Add(L["Kills to Level"], Big(math.ceil(left / d.perKill)))
	end
	if G("questsReady") then
		if d.readyCount > 0 then
			local where
			if d.ready >= left then where = L["Levels Up"]
			else where = L["%s%%"]:format(Pct(d.cur + d.ready, d.max)) end
			Add(ns.Plural(d.readyCount, L["%d Quest Ready"], L["%d Quests Ready"], L["%d Quests Ready#few"]):format(d.readyCount),
				L["%s XP, to %s"]:format(Big(d.ready), where), "GOOD")
		else
			Add(L["Quests Ready"], L["None"], "OFF")
		end
	end
	if G("questLog") and d.allCount > 0 then
		Add(L["Quest Log XP"], L["%s (%d)"]:format(Big(d.all), d.allCount))
	end
	if G("rested") and d.rested > 0 then
		Add(L["Rested XP"], L["%s (%s%%)"]:format(Big(d.rested), Pct(d.rested, d.max)))
	end
	if G("session") then
		Add(L["This Session"], L["%s XP, %d Kills, %d Quests"]:format(Big(d.sesXP), d.sesKills, d.sesQuests))
	end
end

-- Everything the box shows now, or nil (nothing to show: at the cap, or no XP to read).
local function Data()
	if previewing then
		local s = SAMPLE
		return { cur = s.cur, max = s.max, level = s.level, rested = s.rested, ready = s.ready, readyCount = s.readyCount,
			all = s.all, allCount = s.allCount, rate = s.rate, perKill = s.perKill,
			sesXP = 48200, sesKills = s.kills, sesQuests = 7 }
	end
	if AtCap() then return nil end
	local cur, max, level = ReadXP()
	if not (cur and max and level and max > 0) then return nil end
	local r = Rates()
	local ses = Store() and Store().session or {}
	return { cur = cur, max = max, level = level, rested = Num(Call(GetXPExhaustion)) or 0,
		ready = quests.ready, readyCount = quests.readyCount, all = quests.all, allCount = quests.allCount,
		rate = r.rate, perKill = r.perKill, sesXP = ses.xp or 0, sesKills = ses.kills or 0, sesQuests = ses.quests or 0 }
end

local function BarString(d)
	local mode = G("barText") or "percent"
	if mode == "off" then return nil end
	local lvl = L["Level %d"]:format(d.level)
	if mode == "numbers" then return L["%s  ·  %s / %s"]:format(lvl, Big(d.cur), Big(d.max)) end
	if mode == "both" then
		return L["%s  ·  %s / %s (%s%%)"]:format(lvl, Big(d.cur), Big(d.max), Pct(d.cur, d.max))
	end
	return L["%s  ·  %s%%"]:format(lvl, Pct(d.cur, d.max))
end

-- The hover's details, as rows: the tooltip draws them, and Minimal Mode's open box draws the same
-- ones (all but the heading: the bar is that), so the two never differ. Each row is
-- { left, right, leftRole, rightRole }; the heading has title = true and no right; TIP_BLANK is the
-- gap between groups.
local TIP_BLANK = { blank = true }
local function TipRows(d)
	local out = {}
	local function Double(left, right, lrole, rrole) out[#out + 1] = { left, right, lrole or "LABEL", rrole or "VALUE" } end
	local function Blank() out[#out + 1] = TIP_BLANK end
	out[1] = { L["Level %d"]:format(d.level), nil, "TITLE", title = true }
	Double(L["This Level"], L["%s / %s (%s%%)"]:format(Big(d.cur), Big(d.max), Pct(d.cur, d.max)))
	Double(L["To Level"], Big(d.max - d.cur))
	if d.rested > 0 then Double(L["Rested XP"], Big(d.rested)) end
	Blank()
	Double(L["XP per Hour"], d.rate and Big(d.rate) or L["Gathering Data"])
	if d.rate then
		Double(L["Time to Level"], Clock((d.max - d.cur) / d.rate * HOUR))
		if d.ready > 0 and d.ready < d.max - d.cur then
			Double(L["After Turning In"], Clock((d.max - d.cur - d.ready) / d.rate * HOUR))
		end
	end
	Double(L["XP per Kill"], d.perKill and Big(d.perKill) or L["No Kills Yet"])
	if d.perKill and d.perKill > 0 then Double(L["Kills to Level"], Big(math.ceil((d.max - d.cur) / d.perKill))) end
	Blank()
	Double(L["Quests Ready"], L["%s XP (%d)"]:format(Big(d.ready), d.readyCount), "LABEL", "GOOD")
	Double(L["Quest Log XP"], L["%s XP (%d)"]:format(Big(d.all), d.allCount))
	Blank()
	Double(L["This Session"], L["%s XP"]:format(Big(d.sesXP)))
	Double(L["Kills"], tostring(d.sesKills))
	Double(L["Quests"], tostring(d.sesQuests))
	-- Party XP: each member who shares it (their Essentials), level and how far through it.
	local party = G("partyXP") == true and ns.PartyXP and ns.PartyXP.List() or {}
	if #party > 0 then
		Blank()
		out[#out + 1] = { L["Party"], nil, "TITLE", title = true }
		for _, m in ipairs(party) do
			local value = m.max > 0 and L["Level %d, %s%%"]:format(m.level, Pct(math.min(m.cur, m.max), m.max))
				or L["Level %d"]:format(m.level)
			Double(m.name, value)
		end
	end
	return out
end

-- ---------------------------------------------------------------------------------------------
-- Docking under the quest tracker
-- ---------------------------------------------------------------------------------------------

local DOCK_GAP = 4

local function Usable(f) return type(f) == "table" and type(f.GetObjectType) == "function" end

-- Daylight UI's tracker (through its API's GetFrame, as Addon Skins' RestedXP dock reads it) as
-- { holder, list, boxed }: the list's frame (or its box round it: boxed, its border drawn inside
-- the box's own edges, DaylightUI_Quests/Tracker.lua FitBox), growing down or up; else the game's
-- tracker, its lowest section showing. (Never the holder for Daylight UI's: it's a fixed 226-wide
-- handle at the list's right, so a list grown up from it, as wide as the minimap, showed a box a
-- fraction of the list's width and never resized with it.)
-- Nothing of it shows (idle): the box then takes the tracker's top instead (DockTarget), never
-- the bottom of a list that isn't there.
local function Tracker()
	local get = API.GetFrame
	if type(get) == "function" then
		local ok, holder = pcall(get, "questtracker")
		if ok and Usable(holder) then
			local view, boxFrame
			local kids = { holder:GetChildren() }
			for _, kid in ipairs(kids) do
				if kid:IsObjectType("ScrollFrame") then
					view = kid
					-- (The box is hung round the list by two corners, TOPLEFT first; the filter buttons
					-- hang from the list's corner too, by one, and are no box. Found shown or not: it
					-- keeps its corners while hidden, so its top is where it would draw.)
					for _, box in ipairs(kids) do
						if box ~= kid and box:GetNumPoints() >= 2 then
							-- (Its top-left on the list's top-left: Daylight UI's thin scroll bar hangs by two
							-- corners too, but its top-left on the list's top-right, 4 px wide, unseen.)
							local p, rel, rp = box:GetPoint(1)
							if p == "TOPLEFT" and rel == kid and rp == "TOPLEFT" then
								boxFrame = box
								break
							end
						end
					end
					break
				end
			end
			-- Idle: put away (switched off, Questie's tracker picked, hidden in a dungeon: Tracker.Follow
			-- hides the holder and leaves the list at its last height, DaylightUI_Quests/Tracker.lua
			-- 1385), or nothing listed (Tracker.SetHeight keeps the list 1 px tall, its box hidden:
			-- FitBox, Tracker.lua 479 and 498).
			local h = view and Read(view, "GetHeight")
			local idle = not holder:IsShown() or (type(h) == "number" and h <= 1.5)
			if idle then
				-- (Its top: the box's when the tracker draws one (Quests > box), as the box reaches above
				-- the list, else the list's.)
				local okB, boxOn = pcall(API.GetSetting, "Quests", "box")
				local useBox = boxFrame ~= nil and okB and boxOn == true
				return { holder = holder, list = view or holder, top = useBox and boxFrame or view or holder,
					boxed = useBox, idle = true, own = true }
			end
			-- No list in it: put away by a guide docked in its place (Addon Skins' Replace Tracker moves
			-- the holder's parts into a hidden frame of its own and leaves the holder shown,
			-- DaylightAddonSkins Packs/RXPGuides.lua Stash). Idle too when that guide doesn't show: the
			-- holder's top, raised by what its box reaches above the list (DUI.QuestTrackerTop,
			-- DaylightUI_Quests/Tracker.lua:164, UIParent units; 0 without the box), the box's look kept.
			if not view then
				local lift = 0
				local D = rawget(_G, "DaylightUI")
				local fn = type(D) == "table" and rawget(D, "QuestTrackerTop")
				if type(fn) == "function" then
					local okT, v = pcall(fn)
					local us = UIParent:GetEffectiveScale()
					if okT and Safe(v) and type(v) == "number" and v > 0 and Safe(us) then lift = v * us end
				end
				local okB, boxOn = pcall(API.GetSetting, "Quests", "box")
				return { holder = holder, list = holder, top = holder, lift = lift, windowed = okB and boxOn == true,
					idle = true, own = true }
			end
			-- (Growing up, the bare list's bottom is the holder's, but only the list is its width.)
			if boxFrame and boxFrame:IsShown() then return { holder = holder, list = boxFrame, boxed = true, own = true } end
			return { holder = holder, list = view or holder, own = true }
		end
	end
	local f = _G.ObjectiveTrackerFrame
	if not Usable(f) then return nil end
	-- (Its frame is as tall as the room it may take: the bottom of what shows is its lowest section,
	-- or its header while it's folded up.)
	local low, lowB = nil, nil
	if type(f.modules) == "table" and not (f.IsCollapsed and f:IsCollapsed()) then
		for _, m in ipairs(f.modules) do
			if Usable(m) and m:IsShown() then
				local b = Read(m, "GetBottom")
				if type(b) == "number" and (not lowB or b < lowB) then low, lowB = m, b end
			end
		end
	end
	-- (Put away, as it does itself with nothing in it, ObjectiveTrackerContainerMixin:Update, or by
	-- another tracker; or nothing of it showing: its frame's bottom is the room it may take, far
	-- below. Idle: its top.)
	local header = Usable(f.Header) and f.Header:IsShown()
	if not f:IsShown() or (type(f.modules) == "table" and not low and not header) then
		return { holder = f, list = f, top = f, idle = true, game = true }
	end
	if not low and header then low = f.Header end
	return { holder = f, list = low or f, game = true }
end

-- RestedXP's guide window (from its public AceAddon), or nil.
local function RXPGuide()
	local ace = _G.LibStub and _G.LibStub("AceAddon-3.0", true)
	local okA, rxp = pcall(function() return ace and ace:GetAddon("RXPGuides", true) end)
	if not (okA and type(rxp) == "table") then return nil end
	local v2 = rxp.v2
	if type(v2) == "table" and type(v2.IsEnabled) == "function" and v2:IsEnabled()
		and type(v2.GetGuideWindowAnchorFrame) == "function" then
		local ok, w = pcall(v2.GetGuideWindowAnchorFrame, v2)
		return ok and w or nil
	end
	return rxp.RXPFrame or _G.RXPFrame
end

-- Whether a guide window hangs off the tracker (its first point on the holder, the list, or a
-- frame inside the holder: the list's view).
-- Seen, not only shown: Polestar hides everything it shows by hiding its layer (PolestarUIParent,
-- Polestar Core/Init.lua applyLayer), its guide window keeping its own shown flag; a guide that
-- isn't seen counts as gone, so the box never hangs under one that isn't there. (Not its alpha:
-- Polestar's guide fades while the cursor is away, guideWindow.idleAlpha, and comes back on hover.)
local function OnTracker(f, t)
	if not (Usable(f) and f:IsVisible() and f:GetNumPoints() > 0) then return false end
	local rel = select(2, f:GetPoint(1))
	if rel == t.holder or rel == t.list then return true end
	return Usable(rel) and rel.GetParent and rel:GetParent() == t.holder or false
end

-- RestedXP's guide, OpenXP's guide card (its global OpenXPCard) or Polestar's guide window
-- (PolestarGuideFrame), when it hangs off the tracker (Addon Skins docks one of them under it or
-- in its place, one at a time): the box goes under it instead.
-- (GloweysDockerRXP: Addon Skins' own window for RestedXP's guide, RestedXP's parked meanwhile.)
local GUIDES = { "OpenXPCard", "PolestarGuideFrame", "GloweysDockerRXP" }
local function DockedGuide(t)
	local rxp = RXPGuide()
	if OnTracker(rxp, t) then return rxp end
	for _, name in ipairs(GUIDES) do
		local f = _G[name]
		if OnTracker(f, t) then return f end
	end
	return nil
end

-- What the box hangs from now: { frame, at = "under" or "top", tracker, guide }, or nil (free).
local function DockTarget()
	if G("dock") == "free" then return nil end
	local t = Tracker()
	if not t then return nil end
	local guide = DockedGuide(t)
	-- (Nothing of the tracker shows: where its top is, the gap under the minimap's panel the same as
	-- the tracker's. A guide docked on it still counts.)
	if t.idle and not guide then
		if not Placed(t.top, "GetTop") then return nil end
		return { frame = t.top, at = "top", tracker = t, lift = t.lift }
	end
	local anchor = guide or t.list
	if not Placed(anchor, "GetBottom") then
		-- (The tracker put away with nothing in it: in its place.)
		anchor = t.holder
		if not Placed(anchor, "GetTop") then return nil end
		return { frame = anchor, at = "top", tracker = t, guide = guide }
	end
	return { frame = anchor, at = "under", tracker = t, guide = guide }
end

-- ---------------------------------------------------------------------------------------------
-- Painting and placing
-- ---------------------------------------------------------------------------------------------

-- Daylight UI's fade: the box fades out and back with the rest of the UI, by the choices of what it
-- belongs with. Docked, the quest tracker's (Daylight UI's own tracker, Quests > fade; the game's
-- tracker under the minimap, InfoPanel > tracker.fade), so the two fade, wait and come back on
-- mouseover together. Free, those of Daylight UI's XP bar it stands in for: the minimap panel's,
-- or the XP bar's own when it has its own fade. The engine also hushes it with everything else (a
-- flight path, a campfire). Registered again only when that source changes (the same key replaces
-- the old one). Nothing without Daylight UI.
local fadeList = {}
local fadeFrom
local function FadeSource(docked)
	if docked then
		local get = API.GetFrame
		local ok, own = false, nil
		if type(get) == "function" then ok, own = pcall(get, "questtracker") end
		if ok and Usable(own) then return "Quests", "fade" end
		return "InfoPanel", "tracker.fade"
	end
	local okS, ownFade = pcall(API.GetSetting, "InfoPanel", "xp.ownFade")
	if okS and ownFade == true then return "InfoPanel", "xp.fade" end
	return "InfoPanel", "fade"
end
local function FollowFade(docked)
	if ns.standalone or type(ns.me.RegisterFade) ~= "function" or not frame then return end
	local scope, path = FadeSource(docked)
	local from = scope .. ">" .. path
	if from == fadeFrom then return end
	fadeFrom = from
	fadeList[1] = frame
	pcall(ns.me.RegisterFade, { key = KEY, frames = function() return fadeList end, scope = scope, path = path })
end

local suspended = nil
local function Home() return { "RIGHT", UIParent, "RIGHT", -40, -120 } end
local function Suspend(on)
	if suspended == on then return end
	suspended = on
	if not ns.SuspendMover(KEY, on) and not on and frame then
		frame:ClearAllPoints()
		frame:SetPoint(unpack(Home()))
	end
end

local function Anchored(f, want)
	if f:GetNumPoints() ~= #want then return false end
	for i, w in ipairs(want) do
		local p, rel, rp, x, y = f:GetPoint(i)
		if p ~= w[1] or rel ~= w[2] or rp ~= w[3] or math.abs((x or 0) - w[4]) > 0.01 or math.abs((y or 0) - w[5]) > 0.01 then
			return false
		end
	end
	return true
end

-- How wide the text needs the box (body units). The numbers change width as they change (9,812 to
-- 12,386, "Gathering Data" to 12m), and docked the box's inside is scaled to fit the tracker: fitted
-- to each new width, everything would resize at every gain. So the widest it has needed is kept and
-- only grows (measuredW), and is let go only when the layout should change: a setting or the look
-- (ForgetWidth), or the tracker's or the minimap's width (Place).
local measuredW = 0   -- the width the box is laid out for: the widest needed since the last forget
local needNow = 0     -- what the text needs this paint
local lastAcross      -- the docked width the box was last fitted to
local function ForgetWidth() measuredW, lastAcross = 0, nil end
local boxH = 1

-- Docked: hung from the target's right edge at exactly its width, so it widens and narrows with the
-- tracker or the RestedXP guide docked there; under the minimap's panel, flush with the panel's
-- outer edges (PanelSpan). When its
-- text needs more room than that, what's inside is scaled down to fit (to 40% of its Size at the
-- least), never cut and never wider than the tracker. Under it; with no room under it, over the
-- tracker's top instead; in its place when it holds nothing.
local FIT_FLOOR = 0.4

-- The minimap's panel (Daylight UI's, border and data texts included: API.GetFrame "infopanel"),
-- left and right edges in screen pixels, and whether what the box hangs from is under it at all
-- (below its bottom, its middle within the panel: then over the tracker's top is the minimap).
-- Returns under, left, right, inside (the anchor within the panel's width too, as a list lined up
-- with the map picture is). false without the panel (no Daylight UI).
-- Daylight UI's damage meter slides out of the minimap's panel to one side, and the panel's border
-- takes it in: the box under it widened with the meter (a player's report). Only the minimap's part
-- counts: on the meter's side, the panel's edge is put back the minimap's own border width (the
-- panel's edge on the other side to the minimap's) from the minimap. pl, pr: the panel's edges in
-- screen pixels; returned as they are when the meter is off, inside the map's width, or unreadable.
-- Daylight UI's own word for the minimap's box (its padding and border, not the meter): the edges
-- its tracker lines up with (DaylightUI_InfoPanel Tracker.MapSpan, DUI.MinimapSpan), in screen
-- pixels. nil without it (an older Daylight UI): the edges are worked out instead.
local function MapBox()
	local D = rawget(_G, "DaylightUI")
	local f = type(D) == "table" and rawget(D, "MinimapSpan")
	if type(f) ~= "function" then return nil end
	local ok, l, r = pcall(f)
	local us = UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()
	if not (ok and type(l) == "number" and type(r) == "number" and type(us) == "number" and r > l) then return nil end
	if issecretvalue and (issecretvalue(l) or issecretvalue(r) or issecretvalue(us)) then return nil end
	return l * us, r * us
end

local function WithoutMeter(get, pl, pr)
	-- (Daylight UI's own word first: the minimap's box, whatever the meter does. Since Daylight UI
	-- 2.5.6 the named meter frame is only the meter's detached window, hidden while the meter sits
	-- in the panel, so the docked meter sliding out can't be seen from it.)
	local bl, br = MapBox()
	if bl and br > bl then return math.max(pl, bl), math.min(pr, br) end
	local okM, meter = pcall(get, "meter")
	local okN, map = pcall(get, "minimap")
	if not (okM and okN and Usable(meter) and Usable(map)) then return pl, pr end
	local shown = Read(meter, "IsVisible")
	if shown ~= true then return pl, pr end
	local ms, ns2 = Read(meter, "GetEffectiveScale"), Read(map, "GetEffectiveScale")
	local ml, mr = Read(meter, "GetLeft"), Read(meter, "GetRight")
	local nl2, nr = Read(map, "GetLeft"), Read(map, "GetRight")
	if not (ms and ns2 and ml and mr and nl2 and nr) then return pl, pr end
	ml, mr, nl2, nr = ml * ms, mr * ms, nl2 * ns2, nr * ns2
	if mr <= nl2 + 1 and ml < nl2 - 1 then
		-- (The meter out on the left: the minimap box's left edge, else as far from the map as the
		-- right one is.)
		local border = math.max(0, pr - nr)
		return math.max(pl, nl2 - border), pr
	elseif ml >= nr - 1 and mr > nr + 1 then
		local border = math.max(0, nl2 - pl)
		return pl, math.min(pr, nr + border)
	end
	return pl, pr
end

local function PanelSpan(anchor)
	local get = API.GetFrame
	if type(get) ~= "function" then return false end
	local ok, panel = pcall(get, "infopanel")
	if not (ok and Usable(panel) and panel:IsVisible()) then return false end
	-- (nil: something here can't be read now, so the box is left where it is.)
	local ps, as = Read(panel, "GetEffectiveScale"), Read(anchor, "GetEffectiveScale")
	local pl, pr, pb = Read(panel, "GetLeft"), Read(panel, "GetRight"), Read(panel, "GetBottom")
	local al, ar, at = Read(anchor, "GetLeft"), Read(anchor, "GetRight"), Read(anchor, "GetTop")
	if not (ps and as) then return nil end
	if not (pl and pr and pb and al and ar and at and pr > pl) then
		local _, s1 = Geo(panel, "GetLeft")
		local _, s2 = Geo(anchor, "GetLeft")
		if s1 or s2 then return nil end
		return false
	end
	pl, pr, pb, al, ar, at = pl * ps, pr * ps, pb * ps, al * as, ar * as, at * as
	pl, pr = WithoutMeter(get, pl, pr)
	local mid = (al + ar) / 2
	if mid < pl or mid > pr or at > pb + 2 then return false end
	return true, pl, pr, al >= pl - 1 and ar <= pr + 1
end

-- A length in whole screen pixels, in f's units (as Daylight UI's DUI.Pixel.Snap rounds it), so
-- the gap under the box above is the same at any UI scale.
local function SnapPx(f, v)
	local _, h = GetPhysicalScreenSize()
	local es = FrameNum(f, "GetEffectiveScale")
	if not (type(h) == "number" and h > 0 and es and es > 0) then return v end
	local unit = 768 / h / es
	return math.max(1, math.floor(v / unit + 0.5)) * unit
end
-- The strip: docked with too little room under the tracker for the whole box, only the bar shows,
-- its text the XP still to go and the time to level (the hover still has everything). With no room
-- even for that under the minimap's panel, the box waits out of sight until there is: over the
-- tracker's top it would sit on the minimap (a long RestedXP guide under the tracker).
local lastString   -- the bar's text last set (Paint sets it again only when it changes)
local function StripString(d)
	local left = Big(d.max - d.cur)
	if d.rate and d.rate > 0 then
		return L["%s XP to Level  ·  %s"]:format(left, Clock((d.max - d.cur) / d.rate * HOUR))
	end
	return L["%s XP to Level"]:format(left)
end
-- Returns the width (body units) the strip's text needs, measured as Paint measures the bar's.
local function Strip(d)
	for i = 1, #rows do rows[i]:Hide() end
	barText:SetText(StripString(d))
	barText:Show()
	lastString = nil
	boxH = PAD * 2 + (G("barHeight") or 14)
	return math.ceil((ns.TextWidth(barText) or 0) + SLACK) + PAD * 2 + 8
end

-- Hung under a: its top-left and top-right corners on a's bottom ones (both, so its edges are a's
-- to the pixel, however its width is worked out), gap under it.
-- How far a docked guide's own shown parts reach under its bottom edge, in screen pixels: a
-- layout's card joined under it (Polestar_Skins' Atlas: the Journey), or Polestar's class heads-up
-- card placed below it. A part beside it counts for nothing.
local function GuideBelow(a)
	local fs = Read(a, "GetEffectiveScale")
	local bottom, l, r = Read(a, "GetBottom"), Read(a, "GetLeft"), Read(a, "GetRight")
	if not (type(fs) == "number" and type(bottom) == "number" and type(l) == "number" and type(r) == "number") then return 0 end
	bottom, l, r = bottom * fs, l * fs, r * fs
	local lo = bottom
	local function take(c)
		if not (Usable(c) and c:IsVisible()) then return end
		local cs, ct, cb = Read(c, "GetEffectiveScale"), Read(c, "GetTop"), Read(c, "GetBottom")
		local cl, cr = Read(c, "GetLeft"), Read(c, "GetRight")
		if not (type(cs) == "number" and type(ct) == "number" and type(cb) == "number" and type(cl) == "number"
			and type(cr) == "number") or ct - cb < 2 then return end
		local mid = (cl + cr) / 2 * cs
		if mid < l or mid > r then return end
		lo = math.min(lo, cb * cs)
	end
	for i = 1, select("#", a:GetChildren()) do take((select(i, a:GetChildren()))) end
	take(_G.PolestarClassToast)
	return bottom - lo
end

local function Under(a, padL, padR, gap)
	return { { "TOPLEFT", a, "BOTTOMLEFT", padL, -gap }, { "TOPRIGHT", a, "BOTTOMRIGHT", padR, -gap } }
end

-- Daylight UI's damage meter windows standing on their own: the panel's meter detached (GetFrame
-- "meter") and every window of the player's own (API.MeterWindows, API.GetMeterWindow: API.md "The
-- damage meter"; "main" left out, that is the meter inside the minimap's panel). A player's report
-- (2026-12-15): a window at the screen's bottom right, the box's rows drawn over it. One list, refilled.
local meterList = {}
local function MeterFrames()
	for i = #meterList, 1, -1 do meterList[i] = nil end
	local get = API.GetFrame
	if type(get) == "function" then
		local ok, f = pcall(get, "meter")
		if ok and Usable(f) then meterList[#meterList + 1] = f end
	end
	local list, one = API.MeterWindows, API.GetMeterWindow
	if type(list) == "function" and type(one) == "function" then
		local ok, all = pcall(list)
		if ok and type(all) == "table" then
			for _, w in ipairs(all) do
				if type(w) == "table" and type(w.id) == "string" and w.id ~= "main" then
					local okF, f = pcall(one, w.id)
					if okF and Usable(f) then meterList[#meterList + 1] = f end
				end
			end
		end
	end
	return meterList
end

-- Faded out completely: Daylight UI's fade has painted the window at 0 (it fades by SetAlpha on the
-- window itself, DaylightUI Fade.lua:610 paint) and its motion is on, so every way back in eases
-- through Fade.Animate (Fade.lua:654, driven per frame from Fade.lua:675 by name, so me.Hook reaches
-- it) or a hush lifted (Fade.Hush / Fade.Unhush, snapAll: Fade.lua:1143-1167), both heard below
-- (FollowMeterFade). With motion off the fade jumps in Fade.Step, called by its ticker by value
-- (Fade.lua:804), which no hook reaches: then a faded window still counts. A secret alpha counts.
local function Faded(f)
	local motion = API.MotionOn
	if type(motion) ~= "function" then return false end
	local okM, on = pcall(motion)
	if not (okM and on == true) then return false end
	return Read(f, "GetAlpha") == 0
end

-- The windows' fade followed: after each of the fade's eased steps and each hush put on or lifted,
-- whether a window listed at the last placing went fully faded or started back changes the room;
-- only a change places the box again. Hooked once, by me.Hook (Daylight UI's own table, API.md
-- "Daylight UI's internals"), on the fade as read in Daylight UI 3.0; nothing on another version,
-- standalone, or without the functions: a faded window then still counts.
local fadeSeen = setmetatable({}, { __mode = "k" })
local fadeHooked = false
local function MeterFadeMoved()
	for i = 1, #meterList do
		local f = meterList[i]
		local now = f:IsVisible() and Faded(f) or false
		if fadeSeen[f] ~= now then
			fadeSeen[f] = now
			if PaintSoon then PaintSoon() end
			return
		end
	end
end
local function FollowMeterFade()
	if fadeHooked then return end
	fadeHooked = true
	if ns.standalone or type(ns.me.Hook) ~= "function" then return end
	local D = ns.DUI or rawget(_G, "DaylightUI")
	local get = C_AddOns and C_AddOns.GetAddOnMetadata or rawget(_G, "GetAddOnMetadata")
	local okV, v = false, nil
	if type(get) == "function" then okV, v = pcall(get, "DaylightUI", "Version") end
	local major = okV and type(v) == "string" and tonumber(v:match("^(%d+)")) or nil
	if not (type(D) == "table" and major and major >= 3) then return end
	local Fade = rawget(D, "Fade")
	if type(Fade) ~= "table" then return end
	for _, name in ipairs({ "Animate", "Hush", "Unhush" }) do
		if type(rawget(Fade, name)) == "function" then pcall(ns.me.Hook, Fade, name, MeterFadeMoved) end
	end
end

-- The highest top (screen pixels) of a meter window that shows across left..right (screen pixels)
-- and reaches below `bottom` (what the box hangs from): the box's room ends over it. nil: none.
-- Shown counts, faded part way too: Daylight UI's fade sets alpha only and never hides (DaylightUI
-- Fade.lua:5-6). Faded out completely it doesn't (the player's ask, 2026-12-15: the whole box then),
-- and the box goes back to the bar the moment the window starts back in. A window going away is
-- hidden by its own ease (DaylightUI_InfoPanel MeterFrame.lua:27-38), which the box hears (Watch).
local function MeterTop(left, right, bottom)
	local top
	for _, f in ipairs(MeterFrames()) do
		-- (What this placing saw, so the fade's next step tells a change from it.)
		local faded = f:IsVisible() and Faded(f) or false
		fadeSeen[f] = faded
		if f:IsVisible() and not faded then
			local s = Read(f, "GetEffectiveScale")
			local fl, fr, ft, fb = Read(f, "GetLeft"), Read(f, "GetRight"), Read(f, "GetTop"), Read(f, "GetBottom")
			if type(s) == "number" and type(fl) == "number" and type(fr) == "number" and type(ft) == "number"
				and type(fb) == "number" then
				fl, fr, ft, fb = fl * s, fr * s, ft * s, fb * s
				if fl < right - 1 and fr > left + 1 and fb < bottom - 1 and (not top or ft > top) then top = ft end
			end
		end
	end
	return top
end

-- Returns "full", "strip" or "none" (docked, and no room for either: kept out of sight).
local lastMode = "full"   -- (what it hangs from unreadable now: left as last placed)
local function Place(d)
	local target = DockTarget()
	local scale = G("scale") or 1
	FollowFade(target ~= nil)
	if not target then
		bareDock = false
		Suspend(false)
		local w = math.max(G("width") or 240, measuredW)
		body:SetSize(w, boxH)
		frame:SetSize(w * scale, boxH * scale)
		return "full"
	end
	Suspend(true)
	WatchTracker()   -- (a guide or box that came since: its size changes followed too)
	bareDock = not target.guide and not (target.tracker and (target.tracker.boxed or target.tracker.windowed))
	local a = target.frame
	local l, sl = Geo(a, "GetLeft")
	local r, sr = Geo(a, "GetRight")
	local as, sa = Geo(a, "GetEffectiveScale")
	local fs, sf = Geo(frame, "GetEffectiveScale")
	if sl or sr or sa or sf or not (as and fs and fs > 0) then return lastMode end
	local across = (l and r and r > l) and (r - l) * as / fs or 0
	-- Edge to edge with what it hangs from: its outer edges, both of them (a box's border, Daylight
	-- UI's or ours, is drawn inside its frame's edges, so the frames' edges are the borders'). Under
	-- the minimap's panel the game's tracker, or Daylight UI's list without its box lined up inside
	-- the panel (as wide as the map picture), take the panel's edges instead, as their distances from
	-- the anchor's. Daylight UI's box and RestedXP's guide are already where they show (on the
	-- minimap's edges when they're under it), so theirs are kept: a box somewhere below the minimap
	-- is never squeezed to the panel's width.
	local padL, padR = 0, 0
	local t = target.tracker
	local under, spanL, spanR, inside = PanelSpan(a)
	if under == nil then return lastMode end
	local bare = not t.boxed and not target.guide and (t.game or inside)
	if under and bare and l and r then
		across = (spanR - spanL) / fs
		padL, padR = (spanL - l * as) / fs, (spanR - r * as) / fs
	end
	local gap = SnapPx(frame, DOCK_GAP)
	-- (Under a guide: under what it has joined below it too, the Journey card or a heads-up card.)
	if target.guide then gap = gap + GuideBelow(a) / fs end
	-- (Another width to fit: what's needed now, not the widest of the old one.)
	if not lastAcross or math.abs(across - lastAcross) > 0.5 then
		measuredW, lastAcross = needNow, across
	end
	local function Fit()
		local f, width = scale, measuredW
		if across > 0 then
			if measuredW * f > across then f = math.max(scale * FIT_FLOOR, across / measuredW) end
			width = across / f
		end
		return f, width
	end
	local fit, w = Fit()
	local want
	local mode = "full"
	if target.at == "top" then
		-- (Lined up as under it: the minimap panel's edges for a bare list or the game's tracker.)
		local up = (target.lift or 0) / fs
		want = { { "TOPLEFT", a, "TOPLEFT", padL, up }, { "TOPRIGHT", a, "TOPRIGHT", padR, up } }
	else
		-- Room under it? (Screen pixels; positions are plain numbers.) The whole box, else the strip.
		local b = Read(a, "GetBottom")
		if type(b) ~= "number" then return lastMode end
		local bottom = b * as
		local fes = fs
		local ground = FrameNum(UIParent, "GetBottom", 0) * FrameNum(UIParent, "GetEffectiveScale", 1)
		-- (A meter window under it, across the box's width: the room ends the dock gap over the window's
		-- top. That gap alone: `gap` also holds what a guide joins under itself, already above the box.)
		if l and r then
			local mt = MeterTop(l * as + padL * fs, r * as + padR * fs, bottom)
			if mt then ground = math.max(ground, mt + SnapPx(frame, DOCK_GAP) * fes) end
		end
		local stripH = PAD * 2 + (G("barHeight") or 14)
		if bottom - (boxH * fit + gap) * fes >= ground then
			want = Under(a, padL, padR, gap)
		elseif d and bottom - (stripH * fit + gap) * fes >= ground then
			-- (Its text measured too: a longer one than the box's, narrow, is fitted, never cut.)
			local need = Strip(d)
			if need > measuredW then
				measuredW = need
				fit, w = Fit()
			end
			mode = "strip"
			want = Under(a, padL, padR, gap)
		elseif under then
			-- (Under the minimap's panel: over the tracker's top is the minimap. Out of sight.)
			lastMode = "none"
			return "none"
		else
			-- Over the tracker's top: Daylight UI's box or list (the box stands above the list; a list
			-- grown up stands above the holder), else the game's tracker's own top.
			local top = t.game and t.holder or t.list
			want = { { "BOTTOMRIGHT", top, "TOPRIGHT", 0, gap } }
		end
	end
	body:SetScale(fit)
	body:SetSize(w, boxH)
	frame:SetSize(w * fit, boxH * fit)
	if not Anchored(frame, want) then
		frame:ClearAllPoints()
		for _, p in ipairs(want) do frame:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
	end
	lastMode = mode
	return mode
end

-- Whether the box shows now (outside unlock and test mode).
local function Wanted()
	if not G("enabled") then return false end
	if G("shows") == "calm" and inFight then return false end
	return true
end

-- The other XP bars, out of the way while this shows (Replace Other XP Bars).
local override   -- the me.Override handle while Daylight UI's bar is off for us
local gameHidden = false
local GAME_BARS = { "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" }
local hookedBars = setmetatable({}, { __mode = "k" })

local function HideGameBars(on)
	for _, name in ipairs(GAME_BARS) do
		local f = _G[name]
		if Usable(f) then
			-- (Edit Mode frames: kept hidden from their own OnShow, never by hooking Show itself,
			-- as Daylight UI's bar does it.)
			if on and not hookedBars[f] and f.HookScript then
				hookedBars[f] = true
				f:HookScript("OnShow", function(self) if gameHidden then self:Hide() end end)
			end
			if on then f:Hide() elseif gameHidden then f:Show() end
		end
	end
	gameHidden = on
end

-- (A changed option lets Daylight UI's bar go a frame later: inside the option's own action, Daylight
-- UI 3.2 lists it as the player's change, and its Undo then saves its bar as off:
-- Options/Registry.lua:1031, 1207-1211.)
local changing = false    -- an option of ours is changing now (P.Setting)
local releasing = false   -- a let-go waits for the next frame

local function Replace(showing)
	local want = showing and G("enabled") == true and G("replace") == true
	if ns.standalone then
		if want ~= gameHidden then HideGameBars(want) end
		return
	end
	if want and not override and type(ns.me.Override) == "function" then
		local ok, h = pcall(ns.me.Override, "InfoPanel", "xp.enabled", false)
		override = ok and h or nil
	elseif not want and override then
		if changing then
			if releasing then return end
			releasing = true
			C_Timer.After(0, function()
				releasing = false
				changing = false   -- (never inside an option's action here; an error in one left it set)
				Replace(not AtCap())   -- (asked again: switched back on before the frame, it stays held)
			end)
			return
		end
		local h = override
		override = nil
		pcall(API.Off, h)
	end
end

-- Put Everything Back (EssentialsGuide.lua): Replace Other XP Bars off, so the bar put away comes
-- back (Replace, through Paint).
function P.Taken() return override ~= nil or gameHidden end
function P.Revert()
	if G("replace") == true then pcall(ns.DUI.Set, ns.DUI, ns.ADDON, KEY .. ".replace", false) end
end

-- The finished quests' XP (green) right after the fill and the rested XP (purple) after that,
-- laid on the bar's track as two strips (Daylight UI's bar draws its own fill and track, so the
-- strips go over the track, never under the fill). Laid again when the bar changes width.
function LayParts()
	if not overlay then return end
	local w = FrameNum(overlay, "GetWidth")
	if not w then return end   -- (unreadable now: the strips stay as laid)
	local p = barParts
	if w <= 0 or p.max <= 0 then
		bankTex:Hide()
		restTex:Hide()
		return
	end
	local x0, x1, x2 = w * p.cur / p.max, w * p.ahead / p.max, w * p.rested / p.max
	bankTex:ClearAllPoints()
	bankTex:SetPoint("TOPLEFT", overlay, "TOPLEFT", x0, 0)
	bankTex:SetPoint("BOTTOMLEFT", overlay, "BOTTOMLEFT", x0, 0)
	bankTex:SetWidth(math.max(0.01, x1 - x0))
	bankTex:SetShown(x1 - x0 >= 0.5)
	restTex:ClearAllPoints()
	restTex:SetPoint("TOPLEFT", overlay, "TOPLEFT", x1, 0)
	restTex:SetPoint("BOTTOMLEFT", overlay, "BOTTOMLEFT", x1, 0)
	restTex:SetWidth(math.max(0.01, x2 - x1))
	restTex:SetShown(x2 - x1 >= 0.5)
	-- Party XP: each member at this level, where their XP is on the same bar, in their class color.
	local n = 0
	local party = G("partyXP") == true and ns.PartyXP and ns.PartyXP.List() or {}
	for _, m in ipairs(party) do
		if m.level == p.level and m.max > 0 then
			n = n + 1
			local mark = partyMarks[n]
			if not mark then
				mark = overlay:CreateTexture(nil, "OVERLAY")
				mark:SetWidth(2)
				partyMarks[n] = mark
			end
			local r, g, b = 1, 1, 1
			if m.class and API.ClassColor then
				local ok, cr, cg, cb = pcall(API.ClassColor, m.class)
				if ok and type(cr) == "number" then r, g, b = cr, cg, cb end
			end
			mark:SetColorTexture(r, g, b, 1)
			local x = math.max(1, math.min(w - 1, w * math.min(m.cur, m.max) / m.max))
			mark:ClearAllPoints()
			mark:SetPoint("TOP", overlay, "TOPLEFT", x, 2)
			mark:SetPoint("BOTTOM", overlay, "BOTTOMLEFT", x, -2)
			mark:Show()
		end
	end
	for i = n + 1, #partyMarks do partyMarks[i]:Hide() end
end

Paint = function()
	if not frame then return end
	local on = G("enabled") == true
	previewing = on and ns.Previewing(KEY)
	local d = on and (previewing or Wanted()) and Data() or nil
	Replace(on and not AtCap())
	if not d then
		frame:Hide()
		return
	end
	-- The bar: the XP itself, then the finished quests' XP and the rested XP as strips after it.
	local barH = G("barHeight") or 14
	barHolder:SetHeight(barH)
	local ahead = math.min(d.max, d.cur + (G("questsReady") ~= false and d.ready or 0))
	xpBar:SetMinMaxValues(0, d.max)
	xpBar:SetValue(d.cur)
	barParts.cur, barParts.max, barParts.ahead, barParts.level = d.cur, d.max, ahead, previewing and -1 or d.level
	barParts.rested = d.rested > 0 and math.min(d.max, ahead + d.rested) or ahead
	Recolor()
	LayParts()
	local str = BarString(d)
	barText:SetShown(str ~= nil)
	if str and str ~= lastString then barText:SetText(str) end
	lastString = str
	-- The lines: the chosen rows, or in Minimal Mode the hover tooltip's own (TipRows, its heading
	-- left out: the bar is that), with its gaps between the groups.
	local minimal = G("minimal") == true
	if minimal then
		nLines = 0
		for _, r in ipairs(TipRows(d)) do
			if r == TIP_BLANK then Add(false) elseif not r.title then Add(r[1], r[2], r[4], r[3]) end
		end
	else
		Collect(d)
	end
	local labelW, valueW, nRows = 0, 0, 0
	local y = -(PAD + barH + BAR_GAP)
	for i = 1, nLines do
		local l = lines[i]
		if l[1] ~= false then
			nRows = nRows + 1
			local row = Row(nRows)
			row.label:SetText(l[1])
			ns.Ink(row.label, l[4])
			row.value:SetText(l[2])
			ns.Ink(row.value, l[3])
			labelW = math.max(labelW, ns.TextWidth(row.label) or 0)
			valueW = math.max(valueW, ns.TextWidth(row.value) or 0)
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", body, "TOPLEFT", PAD, y)
			row:SetPoint("TOPRIGHT", body, "TOPRIGHT", -PAD, y)
			row:Show()
		end
		y = y - ROW_H
	end
	for i = nRows + 1, #rows do rows[i]:Hide() end
	-- (Minimal Mode, not hovered: the rows are laid and measured as ever, so the box keeps its width
	-- when it opens, but only the bar shows and the box is the bar's height.)
	local collapsed = minimal and not expanded
	if collapsed then for i = 1, nRows do rows[i]:Hide() end end
	needNow = math.ceil(labelW + GAP + valueW + SLACK) + PAD * 2
	if barText:IsShown() then needNow = math.max(needNow, math.ceil((ns.TextWidth(barText) or 0) + SLACK) + PAD * 2 + 8) end
	if needNow > measuredW then measuredW = needNow end
	boxH = PAD * 2 + barH + ((nLines > 0 and not collapsed) and (BAR_GAP + nLines * ROW_H) or 0)
	body:SetScale(G("scale") or 1)
	local mode = Place(d)
	-- (Windowless by choice, or to match: docked to a tracker drawn with no background, Daylight UI's
	-- list with its box off or the game's own, the box drops its window too; under the tracker's
	-- box or RestedXP's guide window it keeps its own.)
	shell:SetShown(G("windowless") ~= true and not bareDock)
	if mode == "none" then
		frame:Hide()
		return
	end
	ns.SkinWindow(shell, nil, KEY)
	frame:Show()
	-- (Minimal Mode, hovered, but no room to open: the details in the tooltip, as with it off.)
	if minimal and hovered then
		if mode == "strip" and not tipUp then
			tipUp = true
			ShowTip(body)
		elseif mode ~= "strip" and tipUp then
			tipUp = false
			GameTooltip:Hide()
		end
	end
end

local paintQueued = false
PaintSoon = function()
	if paintQueued then return end
	paintQueued = true
	C_Timer.After(0, function()
		paintQueued = false
		Paint()
	end)
end
-- (Party XP heard something new: PartyXP.lua.)
ns.XPBarRepaint = function() if frame then PaintSoon() end end

-- ---------------------------------------------------------------------------------------------
-- The hover: everything at once
-- ---------------------------------------------------------------------------------------------

ShowTip = function(self)
	local d = Data()
	if not d then return end
	local right = (Read(self, "GetCenter") or 0) * FrameNum(self, "GetEffectiveScale", 1)
		> (Read(UIParent, "GetCenter") or 0) * FrameNum(UIParent, "GetEffectiveScale", 1)
	local list = TipRows(d)
	ns.Host.TipLines(self, function(t)
		for _, r in ipairs(list) do
			if r == TIP_BLANK then t.Blank()
			elseif r.title then t.Line(r[1], r[3])
			else t.Double(r[1], r[2], r[3], r[4]) end
		end
	end, right and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
end

-- Minimal Mode's hover. Docked under the tracker or a guide, the box hangs by its top corners, so
-- it opens downward and nothing above it moves. Its size snaps (Daylight UI has no size ease to
-- follow). The mouse anywhere on the open box (the whole body takes the mouse) keeps it open; a
-- controller's game cursor on it opens it the same way (the box has no button for Daylight UI's
-- Pad to stop on).
local function Open(on)
	if expanded == on then return end
	expanded = on
	if G("minimal") == true and frame then Paint() end
end
local function OnEnterBox(self)
	hovered = true
	leaveGen = leaveGen + 1
	local was = expanded
	Open(true)
	-- (Minimal Mode: the open box shows the details, so no tooltip; Paint shows it only for the strip.
	-- Back on before it closed: painted again for that.)
	if G("minimal") ~= true then ShowTip(self) elseif was and frame then Paint() end
end
local function OnLeaveBox()
	hovered = false
	if G("minimal") ~= true or tipUp then GameTooltip:Hide() end
	tipUp = false
	leaveGen = leaveGen + 1
	if not expanded then return end
	local gen = leaveGen
	C_Timer.After(COLLAPSE_DELAY, function()
		if gen == leaveGen and not hovered then Open(false) end
	end)
end

-- ---------------------------------------------------------------------------------------------
-- Following the tracker
-- ---------------------------------------------------------------------------------------------

local hooked = setmetatable({}, { __mode = "k" })
local function Watch(f)
	if not Usable(f) or hooked[f] or not f.HookScript then return end
	hooked[f] = true
	f:HookScript("OnShow", PaintSoon)
	f:HookScript("OnHide", PaintSoon)
	f:HookScript("OnSizeChanged", PaintSoon)
end

-- The tracker's frames (and RestedXP's guide when it hangs there), hooked once each: their own
-- show, hide and size say when to place the box again. The game's tracker also redraws itself
-- through its Update, which moves its sections without resizing the frame.
local gameHooked = false
local guideHooked = setmetatable({}, { __mode = "k" })
WatchTracker = function()
	if G("dock") == "free" or not G("enabled") then return end
	local t = Tracker()
	if not t then return end
	Watch(t.holder)
	Watch(t.list)
	if t.own then
		for _, kid in ipairs({ t.holder:GetChildren() }) do Watch(kid) end
	end
	if t.game and not gameHooked and type(t.holder.Update) == "function" then
		gameHooked = true
		hooksecurefunc(t.holder, "Update", PaintSoon)
	end
	Watch(DockedGuide(t))
	-- OpenXP's card and Polestar's window, docked or not: Addon Skins docking one (or letting it
	-- go) moves and scales it, which needn't change its size, so its spot and scale say when to
	-- place the box again. (Polestar's window is made after login: hooked once it's there.)
	for _, name in ipairs(GUIDES) do
		local f = _G[name]
		if Usable(f) and not guideHooked[f] then
			guideHooked[f] = true
			Watch(f)
			hooksecurefunc(f, "SetPoint", PaintSoon)
			hooksecurefunc(f, "SetScale", PaintSoon)
		end
	end
	-- (The minimap's panel resized: the box takes its new width.)
	if type(API.GetFrame) == "function" then
		local ok, panel = pcall(API.GetFrame, "infopanel")
		if ok then Watch(panel) end
		-- (The meter sliding out or back: the panel's part under the map is the box's width.)
		local okM, meter = pcall(API.GetFrame, "meter")
		if okM then Watch(meter) end
	end
	-- (A meter window shown, hidden or resized: the room under the tracker changes. Moved by its
	-- mover: FramePlaced, P.Login.)
	for _, f in ipairs(MeterFrames()) do Watch(f) end
	FollowMeterFade()
end

-- ---------------------------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------------------------

local questQueued = false
local function QuestsSoon()
	if questQueued then return end
	questQueued = true
	C_Timer.After(0.2, function()
		questQueued = false
		CountQuests()
		PaintSoon()
	end)
end

local EVENTS = { "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "UPDATE_EXHAUSTION", "QUEST_TURNED_IN", "QUEST_LOG_UPDATE",
	"CHAT_MSG_COMBAT_XP_GAIN", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "UI_SCALE_CHANGED",
	"DISPLAY_SIZE_CHANGED" }

local function OnEvent(_, event, a, b)
	if event == "PLAYER_XP_UPDATE" then
		if a == nil or a == "player" then OnXP() end
		PaintSoon()
	elseif event == "PLAYER_LEVEL_UP" then
		OnXP()
		QuestsSoon()
	elseif event == "QUEST_TURNED_IN" then
		OnQuestTurnedIn(b)
		QuestsSoon()
	elseif event == "QUEST_LOG_UPDATE" then
		QuestsSoon()
	elseif event == "CHAT_MSG_COMBAT_XP_GAIN" then
		OnKillLine(a)
	elseif event == "PLAYER_REGEN_DISABLED" then
		inFight = true
		PaintSoon()
	elseif event == "PLAYER_REGEN_ENABLED" then
		inFight = false
		fightEnded = GetTime()
		WatchTracker()
		PaintSoon()
	else
		PaintSoon()
	end
end

local listening = false
local function Listen(on)
	if on == listening or not frame then return end
	listening = on
	for _, e in ipairs(EVENTS) do
		if on then frame:RegisterEvent(e) else frame:UnregisterEvent(e) end
	end
	-- (Nothing was heard while it was off: XP gained then is no gain of now, and the quest log may be another. What the
	-- session has recorded stays. A fight may have begun or ended too.)
	if on then
		inFight = InCombatLockdown() == true
		lastXP, lastMax, lastLevel = ReadXP()
		CountQuests()
	end
end

-- ---------------------------------------------------------------------------------------------
-- Building
-- ---------------------------------------------------------------------------------------------

local function Build()
	if frame then return end
	frame = CreateFrame("Frame", "DaylightEssentialsXPBar", UIParent)
	frame:SetFrameStrata("LOW")
	frame:SetClampedToScreen(true)
	frame:SetSize(240, 60)
	frame:Hide()
	frame:SetScript("OnEvent", OnEvent)
	body = CreateFrame("Frame", nil, frame)
	-- (By both top corners: whatever its scale, it's always as wide as the frame, so a frame hung
	-- under a tracker that widened before the box was placed again is never left half empty.)
	body:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	body:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
	body:SetSize(240, 60)
	shell = CreateFrame("Frame", nil, body)
	shell:SetAllPoints()
	shell:SetFrameLevel(body:GetFrameLevel())
	content = CreateFrame("Frame", nil, body)
	content:SetAllPoints()
	content:SetFrameLevel(body:GetFrameLevel() + 5)
	-- The bar: three stacked, the rested one carrying the dark track.
	barHolder = CreateFrame("Frame", nil, content)
	barHolder:SetPoint("TOPLEFT", body, "TOPLEFT", PAD, -PAD)
	barHolder:SetPoint("TOPRIGHT", body, "TOPRIGHT", -PAD, -PAD)
	barHolder:SetHeight(14)
	xpBar = API.Bar(barHolder)
	xpBar:SetAllPoints(barHolder)
	overlay = CreateFrame("Frame", nil, barHolder)
	overlay:SetAllPoints(xpBar)
	overlay:SetFrameLevel(xpBar:GetFrameLevel() + 1)
	bankTex = overlay:CreateTexture(nil, "ARTWORK")
	restTex = overlay:CreateTexture(nil, "ARTWORK")
	overlay:SetScript("OnSizeChanged", function() LayParts() end)
	local textLayer = CreateFrame("Frame", nil, barHolder)
	textLayer:SetAllPoints(barHolder)
	textLayer:SetFrameLevel(overlay:GetFrameLevel() + 1)
	barText = API.Text(textLayer, "small", "CENTER")
	barText:SetPoint("CENTER", textLayer, "CENTER", 0, 0)
	barText:SetWordWrap(false)
	-- The hover: the details, nothing to click. (Clicks off after the scripts: setting OnEnter or
	-- OnLeave turns them on again.)
	body:EnableMouse(true)
	body:SetScript("OnEnter", OnEnterBox)
	body:SetScript("OnLeave", OnLeaveBox)
	body:SetMouseClickEnabled(false)
	frame:HookScript("OnShow", function() WatchTracker() end)
	-- (Put away while open: it comes back as just the bar.)
	frame:HookScript("OnHide", function()
		hovered, expanded = false, false
		leaveGen = leaveGen + 1
		if tipUp then
			tipUp = false
			GameTooltip:Hide()
		end
	end)
	frame:SetPoint(unpack(Home()))
	ns.me.RegisterMover(frame, KEY, L["XP Bar"], Home)
	ns.FadeIn(KEY, function() return { shell, content } end)
	ns.me.RegisterTestPart(KEY, L["XP Bar"])
end

-- The strips' colors: the finished quests' in the look's "good" green, rested in purple. (The fill
-- is Daylight UI's own, in its accent.)
-- The finished quests' and rested strips in Daylight UI's own XP bar colors (Info Panel > XP bar:
-- xp.bankedColor, xp.restedColor), else its defaults. The rested strip must never read as XP: with
-- a fill of nearly its color (a purple accent and the purple rested default) it's lightened and
-- dimmed, so the bar shows XP, then the quests ahead, then a paler rested part.
local function DuiColor(path, fallback)
	local get = API and API.GetSetting
	if type(get) == "function" then
		local ok, c = pcall(get, "InfoPanel", path)
		if ok and type(c) == "table" and type(c[1]) == "number" and type(c[2]) == "number" and type(c[3]) == "number" then
			return c
		end
	end
	return fallback
end
local function FillColor()
	local tex = xpBar and xpBar.GetStatusBarTexture and xpBar:GetStatusBarTexture()
	if not tex or not tex.GetVertexColor then return nil end
	local ok, r, g, b = pcall(tex.GetVertexColor, tex)
	-- (A gradient fill keeps its vertex white: then the bar wears the accent, ask for that.)
	if ok and type(r) == "number" and type(g) == "number" and type(b) == "number" and r + g + b < 2.9 then
		return r, g, b
	end
	local accent = API and API.Accent
	if type(accent) == "function" then
		local okA, ar, ag, ab = pcall(accent)
		if okA and type(ar) == "number" and type(ag) == "number" and type(ab) == "number" then return ar, ag, ab end
	end
	return nil
end
Recolor = function()
	if not bankTex then return end
	local good = DuiColor("xp.bankedColor", ns.Colors().GOOD or { 0.42, 0.86, 0.45 })
	bankTex:SetColorTexture(good[1], good[2], good[3], 0.85)
	local rc = DuiColor("xp.restedColor", RESTED)
	local r, g, b, a = rc[1], rc[2], rc[3], 0.7
	local fr, fg, fb = FillColor()
	if fr and math.abs(fr - r) + math.abs(fg - g) + math.abs(fb - b) < 0.7 then
		r, g, b, a = r + (1 - r) * 0.45, g + (1 - g) * 0.45, b + (1 - b) * 0.45, 0.45
	end
	restTex:SetColorTexture(r, g, b, a)
end

local function Refresh()
	if not frame then return end
	local on = G("enabled") == true
	Listen(on)
	if not on then
		Replace(false)
		frame:Hide()
		return
	end
	WatchTracker()
	Paint()
end

-- /xpbar dock: what the docked box hangs from and the widths it was fitted to, for a bad draw
-- that can't be reproduced offline (one chat block; nothing changes).
local function DockReport()
	local function say(...) print("|cff73a0ffXP Bar|r", ...) end
	local target = DockTarget()
	if not target then say("not docked (free, or no tracker found)") return end
	local function desc(f)
		if not Usable(f) then return tostring(f) end
		local name = f.GetName and f:GetName() or nil
		local l, r, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
		return ("%s %s shown=%s alpha=%.2f l=%s r=%s t=%s b=%s scale=%.3f pts=%d"):format(
			tostring(name or "(unnamed)"), f:GetObjectType(), tostring(f:IsShown()), f:GetEffectiveAlpha() or -1,
			tostring(l and math.floor(l + 0.5)), tostring(r and math.floor(r + 0.5)),
			tostring(t and math.floor(t + 0.5)), tostring(b and math.floor(b + 0.5)),
			f:GetEffectiveScale() or 0, f:GetNumPoints() or 0)
	end
	local t = target.tracker
	say(("at=%s guide=%s boxed=%s game=%s own=%s idle=%s"):format(tostring(target.at), tostring(target.guide ~= nil),
		tostring(t.boxed), tostring(t.game), tostring(t.own), tostring(t.idle == true)))
	say("anchor: " .. desc(target.frame))
	say("list: " .. desc(t.list))
	say("holder: " .. desc(t.holder))
	if target.guide then say("guide: " .. desc(target.guide)) end
	local under, spanL, spanR, inside = PanelSpan(target.frame)
	say(("panel under=%s span=%s..%s inside=%s"):format(tostring(under), tostring(spanL), tostring(spanR), tostring(inside)))
	say(("measuredW=%s needNow=%s lastAcross=%s boxH=%s"):format(tostring(measuredW), tostring(needNow),
		tostring(lastAcross), tostring(boxH)))
	if frame then say("box: " .. desc(frame)) end
	if body then say("body: " .. desc(body) .. (" bodyScale=%.3f"):format(body:GetScale() or 0)) end
end

function P.Login()
	ns.me.RegisterCommand("xpbar", function(arg)
		if type(arg) == "string" and arg:lower():find("dock") then DockReport() end
	end, "xpbar dock: where the docked XP Bar hangs (a diagnostic)")
	-- (And a plain /xpdock, whatever runs the commands.)
	local slash = rawget(_G, "SlashCmdList")
	if type(slash) == "table" and not slash.GLOWEYXPDOCK then
		_G.SLASH_GLOWEYXPDOCK1 = "/xpdock"
		slash.GLOWEYXPDOCK = function() DockReport() end
	end
	Build()
	-- (A meter window put on a new spot by its mover, "infopanel.meter" or "infopanel.meter.<id>":
	-- the room under the tracker changes.)
	if type(ns.me.On) == "function" then
		pcall(ns.me.On, "FramePlaced", function(key)
			if type(key) == "string" and key:find("^infopanel%.meter") then PaintSoon() end
		end)
	end
	inFight = InCombatLockdown() == true
	lastXP, lastMax, lastLevel = ReadXP()
	CountQuests()
	Recolor()
	Refresh()
end

-- A new login starts a new session; a /reload keeps it. The game says which on its first
-- PLAYER_ENTERING_WORLD, listened for from the moment this file loads (Daylight UI's Login can
-- come after it).
do
	local boot = CreateFrame("Frame")
	boot:RegisterEvent("PLAYER_ENTERING_WORLD")
	boot:SetScript("OnEvent", function(self, _, initial, reload)
		self:UnregisterEvent("PLAYER_ENTERING_WORLD")
		self:SetScript("OnEvent", nil)
		if initial and not reload then NewSession() end
		lastXP, lastMax, lastLevel = ReadXP()
		CountQuests()
		if frame then Refresh() end
	end)
end

function P.Setting()
	lastString = nil
	ForgetWidth()
	changing = true
	Refresh()
	changing = false
end

function P.Style()
	if not frame then return end
	lastString = nil
	ForgetWidth()
	Recolor()
	Paint()
end

function P.Preview()
	Refresh()
end
