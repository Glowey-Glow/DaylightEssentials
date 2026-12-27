-- Buff Manners: one small prompt in the DaylightUI look offering the buff you can give to the
-- player who needs it most right now: someone who just buffed you, then your target, then your
-- group, then players right beside you. Click it, or press its key (Key Bindings, AddOns, Daylight
-- Essentials), and the buff goes out; your own target comes back to you. Right-click it for "Not
-- now" and "Never offer". Optionally a /thank or a short line for players who buffed you, which
-- is also offered on its own when you have nothing they're missing. Move it with /dui unlock.
-- Only a buff that lasts 30 minutes or more counts as someone buffing you (THANK_MIN), unless the
-- player's buff lists say otherwise: Always Thank (any length) and Never Thank, kept by name for
-- every character in DaylightEssentialsDB.mannersSpells, set on the page, by right-click or with
-- /manners thank|nothank|unlist Buff.
-- (The idea is from Manners by fpsacha, MIT licensed; this is written from scratch.)
--
-- The prompt lists up to "Players Listed" people (rows), each row its own secure button; the key
-- gives the top row's buff. A buff of yours on you that is running out is offered too, on a row
-- of its own that casts it on you, and so is one missing on you altogether: worn off in a dungeon,
-- gone with a death ("Rebuff Me When Missing or Low"). "Disable When Busy" lists
-- nobody else while more players than its number want your buff (a crowded city).
--
-- Nothing is ever cast by itself: the game only lets an addon cast from a click or a key press, so
-- the prompt is a secure button (SecureActionButtonTemplate) whose macro is set out of a fight
-- only. In a fight the prompt is hidden (a state driver hides its secure part), and comes back
-- after it. (Daylight UI 2.4.2's Missing Buffs also shows your own missing buffs above you: the
-- player picks which reminds them, Missing Self Buffs below; asked once after login.)
--
-- Who buffed you: the game names the caster of each new buff on you (its sourceUnit) when that
-- player is one of your units (group, target, mouseover, a nameplate). Friendly nameplates help it
-- see more players. In a fight, or under the game's restrictions, these reads can be secret: then
-- nothing is read (every read is wrapped in pcall and checked with ns.Safe).
--
-- What it costs: nothing while it's off. On, it looks when the game says something changed (a
-- buff, a target, a nameplate, the mouse over a player, the group, a mount...). A look every 1.5
-- seconds runs only while it waits on something the game sends no word of (a prompt on screen whose
-- player may walk off, a player who wants your buff but is out of reach: range has no event), and
-- for 20 looks at most after the game's last word. With nothing to wait for, nothing runs; something
-- due later (your own buff reaching its rebuff time, its row's minutes counting down, a "Not Now"
-- running out) wakes it once, then. The buffs of each
-- player are read once and kept until that player's buffs change (UNIT_AURA). No timers in a fight.

local _, ns = ...
if ns.off then return end

local L = ns.L

local API = ns.API
local KEY = "buffManners"
local G = ns.Reader(KEY)
local Safe = ns.Safe

local P = ns.Part({ key = KEY, label = L["Buff Manners"] })

P.defaults = {
	enabled = true,
	buffedYou = true,
	target = true,
	group = true,
	nearby = "beside",
	skipFlagged = true,
	quietResting = false,
	quietInstances = false,
	priestSpirit = true,
	priestShadow = false,
	thorns = "tanks",
	blessing = "kings",
	-- (Per class: "auto" follows Blessing above; else that blessing, or "none". See BLESS_FOR.)
	bless_WARRIOR = "auto", bless_ROGUE = "auto", bless_HUNTER = "auto", bless_MAGE = "auto",
	bless_PRIEST = "auto", bless_WARLOCK = "auto", bless_DRUID = "auto", bless_PALADIN = "auto",
	bless_SHAMAN = "auto",
	grow = "down",          -- the rows under the top one ("down") or over it ("up")
	emote = false,
	say = "off",
	line = "thanks",
	scale = 1,
	rows = 3,
	busyHide = false,
	busyCount = 10,
	selfTopUp = true,
	selfMinutes = 3,
	-- Your own missing buffs with Daylight UI's Missing Buffs (2.4.2) there too: "both" (not picked
	-- yet), "daylight" (Rebuff Me off), "manners" (Daylight UI's reminders of these buffs off).
	selfBy = "both",
	selfAsked = false,    -- the one-time question was answered (or closed)
	selfTopUpWas = false, -- Rebuff Me was on when "daylight" turned it off (put back on leaving it)
	duiGave = "",         -- (before 1.15.1) Daylight UI's settings we turned off for "manners" and
	                      -- what each was: "path=t" (on), "path=n" (unset), comma separated; moved
	                      -- into Handover.lua's records at login (Migrate below)
}

local MAX_ROWS = 6   -- the most rows (secure buttons) the prompt can list
local THANK_MIN = 30 * 60   -- the shortest buff (seconds) that counts as someone buffing you
local NO_PICK = "none"      -- the Buff dropdown with nothing picked

local function BusyOff() return not (G("enabled") and G("busyHide")) end
local function SelfOff() return not (G("enabled") and G("selfTopUp")) end

-- ---------------------------------------------------------------------------------------------
-- Daylight UI's Missing Buffs (DaylightUI_Buffs, 2.4.2) reminds you of the same buffs on you that
-- Rebuff Me offers: its raid buffs section (Core.lua:124-139, reminder.raid.on.*) and, for a
-- paladin, its class buffs' blessing (ReminderData.lua CLASS_BUFFS, reminder.self.picks.blessing).
-- The player picks which reminds them (asked once, then Missing Self Buffs on this page).
-- Those are Daylight UI profile settings: "manners" turns them off for every character on the
-- profile, and a raid buff's switch also stops Daylight UI's reminders about group members missing
-- it (Reminder.lua raidEntries, raid.others), which Buff Manners offers itself.
-- What "manners" turns off is remembered with the value it had (unset = its default: Handover.lua's
-- records, below; duiGave before them) and put back exactly so when the pick leaves "manners", or
-- Buff Manners or Rebuff Me is turned off; it comes back on with them. Put back only once Daylight
-- UI took the write (DaylightUI:Set says false while its Buffs module is off, and without Daylight
-- UI there's nothing to write to): until then it stays held, and every login tries again (SyncDui,
-- which is safe to run any time).
-- ---------------------------------------------------------------------------------------------
local DUI_OVERLAP = {
	PRIEST = { "raid.on.fortitude", "raid.on.spirit" },
	MAGE = { "raid.on.intellect" },
	DRUID = { "raid.on.wild" },
	PALADIN = { "self.picks.blessing" },
}
local DUI_BASE = "settings.reminder."
local function MyClass() local _, c = UnitClass("player") return c end
local function DuiGet(path)
	local api = ns.API
	if ns.standalone or not (api and api.GetSetting) then return nil end
	local ok, v = pcall(api.GetSetting, "Buffs", DUI_BASE .. path)
	if ok then return v end
	return nil
end
-- Whether this Daylight UI has Missing Buffs, with its Buffs module and the row on.
local function DuiMissing()
	if ns.standalone or not ns.API then return false end
	local ok, on = pcall(ns.API.IsModuleEnabled, "Buffs")
	if not (ok and on) then return false end
	return type(DuiGet("raid")) == "table" and DuiGet("enabled") ~= false
end
-- Where each reminds you: Daylight UI's section by its "where" (a place set to false is left out;
-- raid buffs default to dungeons and raids only), Rebuff Me everywhere but dungeons and raids
-- while Mute in Dungeons and Raids is on.
local PLACES = { "open_world", "dungeon", "raid" }
-- Whether Daylight UI reminds you now of a buff Rebuff Me offers somewhere Rebuff Me does too
-- (unset = its default, on), and whether that's only in dungeons and raids.
local function Overlap()
	if not DuiMissing() then return false end
	local both, outside = false, false
	for _, path in ipairs(DUI_OVERLAP[MyClass()] or {}) do
		if DuiGet(path) ~= false then
			local where = DuiGet(path:match("^(%a+)%.") .. ".where")
			if type(where) ~= "table" then where = {} end
			for _, place in ipairs(PLACES) do
				local mine = place == "open_world" or not G("quietInstances")
				if mine and where[place] ~= false then
					both = true
					if place == "open_world" then outside = true end
				end
			end
		end
	end
	return both, both and not outside
end
local function SetMine(key, v) pcall(ns.DUI.Set, ns.DUI, ns.ADDON, KEY .. "." .. key, v) end

-- The taking and giving back is GloweyLib's Handover.lua: each of Daylight UI's settings a record
-- (the value it had; nil: unset, its default), under keys "dui.<path>" of their own owner, so
-- Put Everything Back and Buff Manners' give-back touch only these. Kept where duiGave was: in
-- Buff Manners' own settings of the Daylight UI profile (its live buffManners table, under
-- "handover": no default, so Daylight UI keeps it as it is), because Daylight UI's reminders are
-- profile settings: what one profile (or talent set's profile) gave is given back to that one.
-- Nowhere without Daylight UI (there's nothing of it to take).
local Handover = ns.Handover
local OWNER = ns.ADDON .. ".buffManners"
local TOOK = "dui."
Handover.Use(OWNER, function()
	local api = ns.API
	if ns.standalone or not (api and api.GetSetting) then return nil end
	local ok, t = pcall(api.GetSetting, ns.ADDON, KEY)
	-- (Never the defaults table itself: only the profile's own copy, Daylight UI's merged one.)
	if not ok or type(t) ~= "table" or t == P.defaults then return nil end
	if type(t.handover) ~= "table" then t.handover = {} end
	return t.handover
end)
-- A path's record key, its get/set made (Handover.Dui: Daylight UI's Buffs module, off = false;
-- its DaylightUI:Set says false while the module is off, and the record then waits).
local function Defined(path)
	local key = TOOK .. path
	Handover.Define(OWNER, key, Handover.Dui("Buffs", DUI_BASE .. path, false))
	return key
end
for _, paths in pairs(DUI_OVERLAP) do
	for _, path in ipairs(paths) do Defined(path) end
end

-- duiGave (before Handover.lua), read and written: { { path, was }, ... } (was: true, or nil for
-- unset), "path=t" / "path=n", comma separated. Moved into the records once, then emptied.
local function ReadGave()
	local list = {}
	for entry in string.gmatch(G("duiGave") or "", "[^,]+") do
		local path, was = entry:match("^([^=]+)=(%a)$")
		-- (An entry with no value, from before the values were kept: back to the default.)
		path = path or entry
		list[#list + 1] = { path = path, was = was == "t" or nil }
	end
	return list
end
local function WriteGave(list)
	local out = {}
	for _, e in ipairs(list) do out[#out + 1] = e.path .. "=" .. (e.was == true and "t" or "n") end
	local text = table.concat(out, ",")
	if text ~= (G("duiGave") or "") then SetMine("duiGave", text) end
end
-- (An entry leaves duiGave only once its record is in: adopted now, or there already.)
local function Migrate()
	if (G("duiGave") or "") == "" then return end
	local left = {}
	for _, e in ipairs(ReadGave()) do
		local key = Defined(e.path)
		if not (Handover.Adopt(OWNER, key, e.was) or Handover.Taken(OWNER, key)) then left[#left + 1] = e end
	end
	WriteGave(left)
end

-- Daylight UI's reminders as the pick wants them now: off for "manners" while Buff Manners and
-- Rebuff Me are on (one turned back on meanwhile is turned off again), else given back. Runs at
-- login and on every change of these; writes nothing when nothing changes.
local function Sync()
	Migrate()
	if G("selfBy") == "manners" and G("enabled") and G("selfTopUp") then
		if DuiMissing() then
			for _, path in ipairs(DUI_OVERLAP[MyClass()] or {}) do Handover.Take(OWNER, Defined(path)) end
		end
	else
		-- (Every record, another class's paths too: each given back with its own get/set.)
		local _, keys = Handover.Pending(OWNER)
		for _, key in ipairs(keys) do
			if type(key) == "string" and key:sub(1, #TOOK) == TOOK then Defined(key:sub(#TOOK + 1)) end
		end
		Handover.GiveAll(OWNER)
	end
end
-- (Its own writes come back as setting changes: not run again inside itself.)
local syncing = false
local function SyncDui()
	if syncing then return end
	syncing = true
	local ok, err = pcall(Sync)
	syncing = false
	if not ok then geterrorhandler()(err) end
end

local function ApplySelfBy(by)
	if by == "daylight" then
		if G("selfTopUp") then
			SetMine("selfTopUpWas", true)
			SetMine("selfTopUp", false)
		end
	elseif G("selfTopUpWas") then
		SetMine("selfTopUpWas", false)
		SetMine("selfTopUp", true)
	end
	SyncDui()
end
-- (Rebuff Me switched back on by hand after "daylight": both remind you again.)
local function SelfTopUpChanged()
	if G("selfTopUp") and G("selfBy") == "daylight" then
		SetMine("selfTopUpWas", false)
		SetMine("selfBy", "both")
	end
	SyncDui()
end
local function SelfByHidden() return not DuiMissing() and G("selfBy") == "both" end

-- Put Everything Back (EssentialsGuide.lua): the pick back to Both. Daylight UI's settings come
-- back from their records exactly (Handover's GiveAll, through SyncDui; still held, and tried
-- again at login, while its Buffs module is off) and Rebuff Me if "daylight" turned it off.
-- selfAsked stays: the question isn't asked again.
function P.Taken()
	return G("selfBy") ~= "both" or (Handover.Pending(OWNER)) > 0 or (G("duiGave") or "") ~= ""
end
function P.Revert()
	if G("selfBy") ~= "both" then SetMine("selfBy", "both") end
	ns.Forget()
	ApplySelfBy("both")
end

-- The question, once, a while after login (out of a fight, not over a welcome or tour card or
-- Daylight UI's own guide): Handover.AskOnce on the guide's note, asked again 20 seconds later
-- while it can't show (six tries), kept in selfAsked. Daylight UI's raid buffs remind you only in
-- dungeons and raids unless its player picked the open world too: then the question says so.
local function AskSelfBy()
	local function Pick(by) SetMine("selfBy", by) end
	Handover.AskOnce({
		owner = OWNER, id = "selfBy", guide = ns.Guide,
		title = L["Buff Manners"],
		body = function()
			local _, instancesOnly = Overlap()
			return instancesOnly and L["In dungeons and raids, Daylight UI's Missing Buffs and Buff Manners' Rebuff Me both remind you of missing self buffs. Which one? Rebuff Me turns Daylight UI's reminders for these buffs off for the whole Daylight UI profile (its other characters too), plus its raid buff reminders for group members: Buff Manners offers those. Change later: Buff Manners, Missing Self Buffs."]
				or L["Daylight UI's Missing Buffs and Buff Manners' Rebuff Me both remind you of missing self buffs. Which one? Rebuff Me turns Daylight UI's reminders for these buffs off for the whole Daylight UI profile (its other characters too), plus its raid buff reminders for group members: Buff Manners offers those. Change later: Buff Manners, Missing Self Buffs."]
		end,
		main = { L["Daylight UI's Missing Buffs"], function() Pick("daylight") end },
		other = { L["Buff Manners' Rebuff Me"], function() Pick("manners") end },
		when = function()
			return G("selfBy") == "both" and G("enabled") and G("selfTopUp") and Overlap() and true or false
		end,
		-- (Answered, either button or the X: selfAsked set first.)
		asked = function() return G("selfAsked") and true or false end,
		setAsked = function() SetMine("selfAsked", true) end,
		tries = 6, gap = 20,
	})
end

local class   -- the player's class token, read at login

-- Paladin blessings: one per paladin on a player, so never one over a blessing of ours. Each can
-- be the one a class gets (Blessing by Class); the Greater one counts as the same buff.
-- Forever has no Blessing of Salvation or Blessing of Light: the client's hotfixes remove them
-- (DBCache.bin push 113139, RecordRemoved for SpellName 1038, 25895, 19977-19979, 25890). A
-- Blessing by Class still saved as "salvation" or "light" goes by Blessing's order (As Above).
local KINGS = { id = 20217, also = { 25898 }, who = "all" }
local WISDOM = { id = 19742, also = { 25894 }, who = "mana" }
local MIGHT = { id = 19740, also = { 25782 }, who = "physical" }
-- (Greater ranks count by name: Prepare reads every id's name, so 25916 "Greater Blessing of Might"
-- and 25918 "Greater Blessing of Wisdom" (SpellName) match like 25782 and 25894.)
local SANCTUARY = { id = 20911, who = "all" }   -- a talent (Talent 1431); no Greater one in Forever
local BLESSINGS = { KINGS, WISDOM, MIGHT, SANCTUARY }
local BLESS_BY_KEY = { kings = KINGS, wisdom = WISDOM, might = MIGHT, sanctuary = SANCTUARY }
local BLESS_ORDER = { "auto", "kings", "wisdom", "might", "sanctuary", "none" }
-- The classes of this game, in the order the game's class lists use.
local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

local function IsPaladin()
	local ok, _, token = pcall(UnitClass, "player")
	return ok and token == "PALADIN"
end

local function GameSpellName(id, english)
	local name
	if C_Spell and C_Spell.GetSpellName then
		local ok, n = pcall(C_Spell.GetSpellName, id)
		if ok and type(n) == "string" then name = n end
	end
	return name or english
end

-- The dropdown for each class: its name in the game's words, the blessings in the game's words.
local function BlessingItems()
	local values = { auto = L["As Above"], none = L["None"],
		kings = GameSpellName(KINGS.id, L["Blessing of Kings"]), wisdom = GameSpellName(WISDOM.id, L["Blessing of Wisdom"]),
		might = GameSpellName(MIGHT.id, L["Blessing of Might"]), sanctuary = GameSpellName(SANCTUARY.id, L["Blessing of Sanctuary"]) }
	local names = _G.LOCALIZED_CLASS_NAMES_MALE or {}
	local items = {}
	for _, c in ipairs(CLASSES) do
		items[#items + 1] = { type = "dropdown", key = KEY .. ".bless_" .. c, label = names[c] or c,
			values = values, order = BLESS_ORDER,
			tips = { { "auto", L["Uses Blessing (Paladins); also when another paladin's is on them or this one isn't learned."] },
				{ "none", L["No blessing for this class."] } } }
	end
	return items
end

-- Buffs to Thank For: the group buffs a player can be given, one switch each (a buff's ranks and
-- its group version count as one). On to start for the ones known to last 30 minutes or more on
-- Forever (`long`); the others start off and, until changed, go by the length the game gives (an
-- unchanged switch is never a Never Thank). Each switch, once changed, is kept in
-- DaylightEssentialsDB.mannersSpells under "id:<first id>"; a buff not listed here goes by its
-- length (THANK_MIN) and the Always / Never lists.
local FAMILIES = {
	{ ids = { 1243, 21562 }, en = "Power Word: Fortitude", long = true },
	{ ids = { 14752, 27681 }, en = "Divine Spirit", long = true },
	{ ids = { 976, 27683 }, en = "Shadow Protection" },
	{ ids = { 6346 }, en = "Fear Ward" },
	{ ids = { 10060 }, en = "Power Infusion" },
	{ ids = { 1459, 23028 }, en = "Arcane Intellect", long = true },
	{ ids = { 1008 }, en = "Amplify Magic" },
	{ ids = { 604 }, en = "Dampen Magic" },
	{ ids = { 1126, 21849 }, en = "Mark of the Wild", long = true },
	{ ids = { 467 }, en = "Thorns" },
	{ ids = { 29166 }, en = "Innervate" },
	-- (On Forever Kings, Wisdom and Might and their greater ones last an hour: Daylight UI's spell
	-- data, DaylightUI_ActionBars CdmSpells.lua. Sanctuary has no length there: it goes by the
	-- length the game gives, as long as its switch isn't changed. Salvation and Light: not in
	-- Forever, see BLESSINGS.)
	{ ids = { 20217, 25898 }, en = "Blessing of Kings", long = true },
	{ ids = { 19742, 25894 }, en = "Blessing of Wisdom", long = true },
	{ ids = { 19740, 25782 }, en = "Blessing of Might", long = true },
	{ ids = { 20911 }, en = "Blessing of Sanctuary" },   -- (Greater, 25899: not in the client)
	{ ids = { 5697 }, en = "Unending Breath" },
	{ ids = { 131 }, en = "Water Breathing" },
	{ ids = { 546 }, en = "Water Walking" },
}

local function FamilyItems()
	local items = {}
	for i, f in ipairs(FAMILIES) do
		items[#items + 1] = { type = "toggle", label = GameSpellName(f.ids[1], f.en),
			default = function() return f.long == true end,
			get = function() return P.FamilyOn(i) end,
			set = function(v)
				P.FamilySet(i, v)
				return true
			end,
			tips = { { "on", L["Always thanked, however short."] }, { "off", L["Never thanked."] } } }
	end
	return items
end

-- The lines of thanks ({name} = their name). "custom" is typed in Custom Line on the page (under
-- What to Say, shown while it's Custom) or with /manners line; both save DaylightEssentialsDB.mannersLine.
local LINES = {
	thanks = L["Thanks for the buff!"],
	name = L["Thank you, {name}!"],
	appreciated = L["Much appreciated!"],
}

-- The custom line as typed: one line, no links or slash commands, at most 200 bytes ("" = none).
function P.CleanLine(text)
	text = tostring(text or ""):gsub("[\r\n|]", ""):gsub("^/+", "")
	text = text:gsub("^%s+", ""):gsub("%s+$", "")
	return (ns.CutBytes(text, 200))
end

function P.CustomLine()
	local db = _G.DaylightEssentialsDB
	local text = type(db) == "table" and db.mannersLine or nil
	return type(text) == "string" and text or ""
end

-- Custom Line's boxes (one per window it's drawn in: Daylight UI's options, Glowey's settings).
local lineRows = setmetatable({}, { __mode = "k" })
local function ShowLine(row)
	if row.box and not row.box:HasFocus() then row.box:SetText(P.CustomLine()) end
end

-- Saves the custom line (the box or /manners line); "" removes it (the plain thanks is said then).
function P.SetCustomLine(text)
	text = P.CleanLine(text)
	if type(_G.DaylightEssentialsDB) ~= "table" then _G.DaylightEssentialsDB = {} end
	_G.DaylightEssentialsDB.mannersLine = text ~= "" and text or nil
	for row in pairs(lineRows) do ShowLine(row) end
	return text
end

-- The Custom Line row, right under What to Say and shown only while it's Custom: a "custom" item
-- (Daylight UI's Options/Widgets.lua W.custom: build once, update at each paint, height; Glowey's
-- settings window: Host I.CustomRow), its label on the left with the {name} hint under it, the box
-- (API.Input: Daylight UI's, or Host's) on the right. Enter or leaving the box saves; Escape puts
-- back what was saved. Dimmed, the box off, while How to Thank is Off (as What to Say).
local LINE_H = 44
local function CustomLineRow()
	local function Get(get, key)
		if type(get) == "function" then return get(KEY .. "." .. key) end
		return G(key)
	end
	return { type = "custom", label = L["Custom Line"], desc = L["{name} = their name."],
		hidden = function(get) return Get(get, "line") ~= "custom" end,
		disabled = function(get) return Get(get, "say") == "off" end,
		build = function(row)
			row.lineLabel = ns.API.Text(row, "body", "LEFT")
			row.lineLabel:SetText(L["Custom Line"])
			row.lineLabel:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -6)
			row.lineHint = ns.API.Text(row, "small", "LEFT")
			row.lineHint:SetText(L["{name} = their name."])
			row.lineHint:SetPoint("TOPLEFT", row.lineLabel, "BOTTOMLEFT", 0, -4)
			ns.Host.Ink(row.lineHint, "TEXT")
			local box = ns.API.Input(row, { hint = L["Thanks for the buff!"] })
			box:SetHeight(22)
			box:SetWidth(220)
			if box.SetMaxLetters then box:SetMaxLetters(200) end
			box:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, -2)
			row.lineLabel:SetPoint("RIGHT", box, "LEFT", -8, 0)
			row.lineHint:SetPoint("RIGHT", box, "LEFT", -8, 0)
			local keep = false   -- (Escape and Enter: the focus leaves without a second save)
			box:SetScript("OnEnterPressed", function(self)
				self:SetText(P.SetCustomLine(self:GetText()))
				keep = true
				self:ClearFocus()
				keep = false
			end)
			box:SetScript("OnEscapePressed", function(self)
				keep = true
				self:ClearFocus()
				keep = false
				self:SetText(P.CustomLine())
			end)
			box:HookScript("OnEditFocusLost", function(self)
				if not keep then self:SetText(P.SetCustomLine(self:GetText())) end
			end)
			row.box = box
			lineRows[row] = true
			ShowLine(row)
		end,
		update = function(row)
			ShowLine(row)
			if row.box and row.box.SetEnabled then row.box:SetEnabled(G("say") ~= "off") end
		end,
		height = function() return LINE_H end }
end

P.page = { id = KEY, label = L["Buff Manners"],
	desc = L["One click to buff players who buffed you, and others nearby."],
	groups = {
		{ label = L["Buff Manners"],
		  desc = L["Click a row: give its buff. Hidden in combat."],
		  items = {
			{ type = "toggle", key = KEY .. ".enabled", label = L["On"] },
			{ type = "toggle", key = KEY .. ".buffedYou", label = L["Who Buffed Me"],
			  desc = L["Listed first for a few minutes after their buff. Friendly nameplates help find them."] },
			{ type = "toggle", key = KEY .. ".target", label = L["Target"] },
			{ type = "toggle", key = KEY .. ".group", label = L["Group"],
			  desc = L["Party or raid members missing the buff. Rechecked on a ready check."] },
			{ type = "dropdown", key = KEY .. ".nearby", label = L["Nearby Players"],
			  values = { off = L["Off"], beside = L["Close By"], range = L["In Spell Range"] },
			  desc = L["Passers-by missing the buff; friends and guildmates first."],
			  tips = { { "off", L["Only who buffed you, the target and the group."] },
				{ "beside", L["Within about 10 yards."] },
				{ "range", L["Anyone in buff range."] },
				{ "row", L["Friendly nameplates on: more players found."] } } },
			{ type = "slider", key = KEY .. ".rows", label = L["Players Listed"], min = 1, max = MAX_ROWS, step = 1,
			  desc = L["Rows at once. Click any row; the key buffs the top row."] },
			{ type = "toggle", key = KEY .. ".busyHide", label = L["Disable When Busy"],
			  desc = L["Lists nobody while more players than the number below want the buff."],
			  tips = { { "on", L["Crowded cities. Rebuff Me still shows."] },
				{ "off", L["Lists everyone, however many."] } } },
			{ type = "slider", key = KEY .. ".busyCount", label = L["Busy Above (Players)"], min = 2, max = 40, step = 1,
			  desc = L["Counts who buffed you, the target, the group and passers-by."],
			  disabled = BusyOff },
			{ type = "toggle", key = KEY .. ".skipFlagged", label = L["Skip Flagged Players"],
			  desc = L["While unflagged: buffing them would flag you."] },
			{ type = "toggle", key = KEY .. ".quietResting", label = L["Mute in Towns and Inns"] },
			{ type = "toggle", key = KEY .. ".quietInstances", label = L["Mute in Dungeons and Raids"] },
			{ type = "slider", key = KEY .. ".scale", label = L["Size"], min = 0.7, max = 2, step = 0.05, unit = "%" },
			{ type = "dropdown", key = KEY .. ".grow", label = L["Rows Grow"],
			  values = { down = L["Down"], up = L["Up"] }, order = { "down", "up" },
			  desc = L["The top row stays put."],
			  tips = { { "down", L["Below the top row."] }, { "up", L["Above the top row."] } } },
		} },
		{ label = L["Class Buffs"],
		  desc = L["Intellect, Wisdom and Divine Spirit go only to mana users."],
		  items = {
			{ type = "toggle", key = KEY .. ".selfTopUp", label = L["Rebuff Me When Missing or Low"],
			  desc = L["Offers a recast of a self buff that's missing or running out."],
			  tips = { { "on", L["Own row; the key casts it while it's on top."] },
				{ "off", L["Only other players are offered."] } } },
			{ type = "slider", key = KEY .. ".selfMinutes", label = L["Minutes Left to Rebuff Me"], min = 1, max = 10, step = 1,
			  desc = L["Never before half the buff has passed."], disabled = SelfOff },
			{ type = "dropdown", key = KEY .. ".selfBy", label = L["Missing Self Buffs"],
			  values = { daylight = "Daylight UI", manners = L["Buff Manners"], both = L["Both"] },
			  order = { "daylight", "manners", "both" },
			  desc = L["Which addon reminds you."],
			  tips = { { "daylight", L["Daylight UI's Missing Buffs reminds you. Rebuff Me is off."] },
				{ "manners", L["Rebuff Me reminds you. Daylight UI's reminders for these buffs go off for the whole profile."] },
				{ "both", L["Each reminds you as set."] },
				{ "row", L["Daylight UI's come back: pick again, or turn off Buff Manners or Rebuff Me."] } },
			  hidden = SelfByHidden },
			-- Other languages: the spell and the class in the game's own words.
			{ type = "toggle", key = KEY .. ".priestSpirit", label = ns.GameTagged("Divine Spirit (Priests)", 14752, "PRIEST") },
			{ type = "toggle", key = KEY .. ".priestShadow", label = ns.GameTagged("Shadow Protection (Priests)", 976, "PRIEST") },
			{ type = "dropdown", key = KEY .. ".thorns", label = ns.GameTagged("Thorns (Druids)", 467, "DRUID"),
			  values = { all = L["All"], tanks = L["Tanks"], off = L["Off"] },
			  order = { "off", "tanks", "all" },
			  desc = L["Tanks: players with the tank role. All: everyone, you too with Rebuff Me."] },
			{ type = "dropdown", key = KEY .. ".blessing", label = ns.GameTagged("Blessing (Paladins)", L["Blessing"], "PALADIN"),
			  values = { kings = L["Kings First"], class = L["Wisdom or Might"] },
			  desc = L["Never over one you already cast on them."],
			  tips = { { "kings", L["Kings if known, else Wisdom or Might."] },
				{ "class", L["Might for warriors and rogues, Wisdom for everyone else."] } } },
		} },
		{ label = L["Thanks"],
		  desc = L["In dungeons and raids: whispers only."],
		  items = {
			{ type = "toggle", key = KEY .. ".emote", label = L["Use /thank"],
			  desc = L["Also when buffing back. A thank-you alone is always a /thank (plus the line)."] },
			{ type = "dropdown", key = KEY .. ".say", label = L["How to Thank"],
			  values = { off = L["Off"], say = L["Say"], whisper = L["Whisper"] } },
			{ type = "dropdown", key = KEY .. ".line", label = L["What to Say"],
			  values = { thanks = L["Thanks!"], name = L["Thank you, Name"], appreciated = L["Appreciated"], custom = L["Custom"] },
			  desc = L["The line said or whispered."],
			  -- (Only said with How to Thank on Say or Whisper: dimmed while it's Off.)
			  disabled = function(get) return get(KEY .. ".say") == "off" end,
			  tips = { { "thanks", L["Says \"Thanks for the buff!\""] },
				{ "name", L["Says \"Thank you, Glowey!\" with their name."] },
				{ "appreciated", L["Says \"Much appreciated!\""] },
				{ "custom", L["Typed in Custom Line below, or /manners line Words."] } } },
			{ type = "text", label = L["Only buffs of %s or more get a thank-you. Pick a buff below to change that."]:format(ns.Pop(L["30 min"])) },
			{ type = "dropdown", label = L["Buff"],
			  desc = L["Buffs received this session, on you now, or listed."],
			  default = function() return NO_PICK end,
			  get = function()
				-- (Host's own page asks this before the list: a pick no longer listed goes first.)
				if ns.standalone then P.SpellChoices() end
				return P.picked or NO_PICK
			  end,
			  set = function(v)
				P.picked = (type(v) == "string" and v ~= NO_PICK) and v or nil
				return true
			  end,
			  shownAs = function(v) return P.SpellShown(v) end,
			  -- (Host's own page asks values and order, Daylight UI choices.)
			  values = ns.standalone and function() return (P.SpellChoices()) end or nil,
			  order = ns.standalone and function() return (select(2, P.SpellChoices())) end or nil,
			  choices = not ns.standalone and function() return P.SpellChoices() end or nil },
			{ type = "button", label = L["Always Thank"],
			  desc = L["Thanks for this buff, however long."],
			  func = function() P.ListPicked("always") end },
			{ type = "button", label = L["Never Thank"],
			  desc = L["No thank-you for this buff, however long."],
			  func = function() P.ListPicked("never") end },
			{ type = "button", label = L["Take Off the Lists"],
			  func = function() P.ListPicked(nil) end },
			{ type = "text", label = function() return P.SpellListText() end },
			{ type = "button", label = L["Clear Block List"],
			  desc = L["Everyone set to Never Offer is offered again."],
			  func = function() P.ClearNever() end },
		} },
		{ label = L["Buffs to Thank For"],
		  desc = L["Always or never thank, per buff, on every character."],
		  items = FamilyItems() },
	} }

-- Custom Line under What to Say: Glowey's settings window draws custom rows (Host MINOR 9), Daylight
-- UI since API 1.22 (older ones: /manners line only, the row left out so the page still validates).
if ns.standalone or (tonumber(ns.API and ns.API.minor) or 0) >= 22 then
	local items = P.page.groups[3].items
	for i, it in ipairs(items) do
		if it.key == KEY .. ".line" then
			table.insert(items, i + 1, CustomLineRow())
			break
		end
	end
end

-- Blessing by Class: on the page for a paladin only (the class is known as the addon loads; a
-- group of the page can't be hidden, only its rows), after My Buffs.
if IsPaladin() then
	table.insert(P.page.groups, 3, { label = L["Blessing by Class"],
		desc = L["The blessing each class gets."],
		items = BlessingItems() })
end

-- ---------------------------------------------------------------------------------------------
-- The buffs
-- ---------------------------------------------------------------------------------------------
-- Each: id = the spell (its first rank: casting it by name takes your highest rank), also = the
-- same buff's group version (Prayer, Gift, Greater), who = "all" | "mana" | "tank" | "physical",
-- setting = the switch it needs, swim = only while you're swimming.

local BUFFS = {
	MAGE = { { id = 1459, also = { 23028 }, who = "mana" } },                          -- Arcane Intellect
	PRIEST = {
		{ id = 1243, also = { 21562 }, who = "all" },                                    -- Fortitude
		{ id = 14752, also = { 27681 }, who = "mana", setting = "priestSpirit" },         -- Divine Spirit
		{ id = 976, also = { 27683 }, who = "all", setting = "priestShadow" },            -- Shadow Protection
	},
	DRUID = {
		{ id = 1126, also = { 21849 }, who = "all" },                                    -- Mark of the Wild
		{ id = 467, who = "tank", setting = "thorns" },                                   -- Thorns
	},
	WARLOCK = { { id = 5697, who = "all", swim = true } },                             -- Unending Breath
}


local MANA = { MAGE = true, PRIEST = true, WARLOCK = true, DRUID = true, PALADIN = true, SHAMAN = true, HUNTER = true }
local PHYSICAL = { WARRIOR = true, ROGUE = true }

local function SpellName(id)
	if C_Spell and C_Spell.GetSpellName then
		local ok, name = pcall(C_Spell.GetSpellName, id)
		if ok and type(name) == "string" then return name end
	end
	if GetSpellInfo then
		local ok, name = pcall(GetSpellInfo, id)
		if ok and type(name) == "string" then return name end
	end
	return nil
end

local function SpellIcon(id)
	if C_Spell and C_Spell.GetSpellTexture then
		local ok, icon = pcall(C_Spell.GetSpellTexture, id)
		if ok and icon then return icon end
	end
	return 134400   -- the question mark
end

local function Known(id)
	return ns.SpellKnown(id)
end

-- Fills in an entry's names (they can be missing until the game has the spell's data).
local function Prepare(b)
	if b.name then return b.name ~= false end
	local name = SpellName(b.id)
	if not name then return false end
	b.name = name
	b.names = { [name] = true }
	for _, id in ipairs(b.also or {}) do
		local n = SpellName(id)
		if n then b.names[n] = true end
	end
	b.icon = SpellIcon(b.id)
	return true
end

local blessingNames
local function BlessingNames()
	if blessingNames then return blessingNames end
	-- (Kept once every blessing you know is named: one you don't know, such as Sanctuary without
	-- the talent, may never be named by the game, and waiting for it read the list again on every
	-- look. Learning one: SPELLS_CHANGED reads it again.)
	local t, all = {}, true
	for _, b in ipairs(BLESSINGS) do
		if Prepare(b) then
			for n in pairs(b.names) do t[n] = true end
		elseif Known(b.id) then
			all = false
		end
	end
	if all then blessingNames = t end
	return t
end

-- ---------------------------------------------------------------------------------------------
-- Reading players (every read wrapped: in a fight or under restrictions they can be secret)
-- ---------------------------------------------------------------------------------------------

local function Read(fn, ...)
	local ok, a, b = pcall(fn, ...)
	if not ok or not Safe(a) or not Safe(b) then return nil end
	return a, b
end

-- A player's buffs: { names = set, mine = set of names cast by you }, or nil if unreadable.
-- Kept per unit until UNIT_AURA says that unit's buffs changed (or the unit is someone else now).
local auraCache = {}

local function Buffs(unit)
	local c = auraCache[unit]
	if c then return c end
	if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return nil end
	local names, mine = {}, {}
	for i = 1, 40 do
		local ok, data = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HELPFUL")
		if not ok or not Safe(data) then return nil end
		if data == nil then break end
		local name, src = data.name, data.sourceUnit
		if not Safe(name) or not Safe(src) then return nil end
		if type(name) == "string" then
			names[name] = true
			if src == "player" then mine[name] = true end
		end
	end
	c = { names = names, mine = mine }
	-- (Not the mouseover: it changes without a word from the game.)
	if unit ~= "mouseover" then auraCache[unit] = c end
	return c
end

local function Forget(unit)
	if unit then auraCache[unit] = nil else wipe(auraCache) end
end

local function Has(buffs, b)
	for n in pairs(b.names) do
		if buffs.names[n] then return true end
	end
	return false
end

local function UnitClassOf(unit)
	local _, token = Read(UnitClass, unit)
	return token
end

local function Wants(b, unit)
	local who = b.who
	if who == "all" then return true end
	-- (Thorns set to All, owner 2026-12-10: everyone. The player only through Rebuff Me: SelfDue
	-- asks this for "player"; Candidate never offers the player.)
	if b.setting == "thorns" and G("thorns") == "all" then return true end
	local c = UnitClassOf(unit)
	if who == "mana" then return c ~= nil and MANA[c] == true end
	if who == "physical" then return c ~= nil and PHYSICAL[c] == true end
	if who == "tank" then
		return UnitGroupRolesAssigned and Read(UnitGroupRolesAssigned, unit) == "TANK" or false
	end
	return false
end

local function Usable(name)
	if C_Spell and C_Spell.IsSpellUsable then
		local usable = Read(C_Spell.IsSpellUsable, name)
		return usable ~= false
	end
	return true
end

-- Whether a buff's own switch lets it be offered now (a warlock's breath only while swimming).
local function Switched(b)
	if b.setting == "thorns" then
		local t = G("thorns")
		if t ~= "tanks" and t ~= "all" then return false end
	elseif b.setting and G(b.setting) ~= true then
		return false
	end
	if b.swim and not (IsSwimming and IsSwimming()) then return false end
	return true
end

-- (Tests: whether a buff is offered now and to whom.)
P.Wants, P.Switched = Wants, Switched
P.ThornsEntry = BUFFS.DRUID[2]

-- The buff of yours this player is missing (an entry of BUFFS), or nil.
local function Pick(unit, buffs)
	if class == "PALADIN" then
		local mine = buffs.mine
		for n in pairs(BlessingNames()) do
			if mine[n] then return nil end   -- one blessing of ours is on them already
		end
		local order
		local c = UnitClassOf(unit)
		local fits = (c and PHYSICAL[c]) and MIGHT or WISDOM
		if G("blessing") == "class" then order = { fits } else order = { KINGS, fits } end
		-- Blessing by Class: that class's own pick first (None: no blessing for it), then
		-- Blessing's order, for one already on them from another paladin; one you don't know
		-- yet leaves Blessing's order to stand.
		local own = c and G("bless_" .. c)
		if own == "none" then return nil end
		local chosen = own and BLESS_BY_KEY[own]
		if chosen and Known(chosen.id) then
			local first = { chosen }
			for _, b in ipairs(order) do
				if b ~= chosen then first[#first + 1] = b end
			end
			order = first
		end
		for _, b in ipairs(order) do
			if Known(b.id) and Prepare(b) and not Has(buffs, b) and Usable(b.name) then return b end
		end
		return nil
	end
	for _, b in ipairs(BUFFS[class] or {}) do
		if Switched(b) and Known(b.id) and Prepare(b) and Wants(b, unit) and not Has(buffs, b) and Usable(b.name) then
			return b
		end
	end
	return nil
end

-- A buff of yours on you that runs out within "Minutes Left to Rebuff Me" (never earlier than
-- halfway through it): the entry to cast again and the seconds left, or nil. Else one missing on
-- you: the entry, 0 and true. Read fresh each look
-- (time passes without a UNIT_AURA). Out of a fight only, and any field the game keeps secret
-- (Safe) passes that aura over: the same reads as the game's own buff frame, expirationTime minus
-- GetTime() and duration 0 for a buff that never runs out (Blizzard_BuffFrame/BuffFrame.lua 733-734).
-- What a look leaves behind: whether it waits on something with no event (a player out of
-- reach), and the soonest time something is due without one (Wake): see Settle.
local reach, wakeAt = false, nil
local function Wake(t)
	if not wakeAt or t < wakeAt then wakeAt = t end
end

local function SelfDue()
	if not G("selfTopUp") or not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return nil end
	local list = class == "PALADIN" and BLESSINGS or BUFFS[class]
	if not list then return nil end
	local lead = (tonumber(G("selfMinutes")) or 3) * 60
	local now = GetTime()
	local best, bestLeft
	for i = 1, 40 do
		local ok, data = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
		if not ok or not Safe(data) or type(data) ~= "table" then break end
		local name, ends, length, src = data.name, data.expirationTime, data.duration, data.sourceUnit
		if Safe(name) and Safe(ends) and Safe(length) and Safe(src) and type(name) == "string"
			and type(ends) == "number" and ends > 0 and type(length) == "number" and length > 0 then
			local left = ends - now
			local due = math.min(lead, length / 2)
			if left > 0 and (not bestLeft or left < bestLeft) then
				for _, b in ipairs(list) do
					-- (A paladin's: only a blessing of ours, as one per paladin is allowed.)
					-- (A paladin's blessing of its own on itself is cast again whichever it is: Blessing by
					-- Class may give a paladin Might.)
					if (class ~= "PALADIN" or src == "player") and Switched(b) and Known(b.id) and Prepare(b)
						and b.names[name] and (class == "PALADIN" or Wants(b, "player")) and Usable(b.name) then
						if left <= due then
							best, bestLeft = b, left
						else
							Wake(ends - due)   -- (not due yet: a look then)
						end
						break
					end
				end
			end
		end
	end
	if best then return best, bestLeft end
	-- Missing on you altogether (worn off, gone with a death): the same choice as for anyone else
	-- (Pick: its switch, known, wanted by your class, none of its names on you, castable now; a
	-- paladin's, only with no blessing of its own on you). Left 0: the row says it's missing.
	local buffs = Buffs("player")
	local b = buffs and Pick("player", buffs)
	if b then return b, 0, true end
	return nil
end

-- Whether a unit is a player we may offer anything to (not range: that's per spell).
local tried, snoozed = {}, {}   -- GUID -> time: just tried (skip a while), "Not Now" (skip longer)
local TRIED, SNOOZE = 20, 600

local neverFolded = false
local function NeverDB()
	local db = _G.DaylightEssentialsDB
	if type(db) ~= "table" then
		db = {}
		_G.DaylightEssentialsDB = db
	end
	if type(db.mannersNever) ~= "table" then db.mannersNever = {} end
	-- (Names kept before 1.2.0 were lowered A to Z only: once a session they move to ns.Fold's key.)
	if not neverFolded then
		neverFolded = true
		ns.FoldKeys(db.mannersNever)
	end
	return db.mannersNever
end

local function FullName(unit)
	local name = Read(GetUnitName, unit, true)
	if type(name) == "string" and name ~= "" and name ~= UNKNOWNOBJECT then return name end
	return nil
end

-- ---------------------------------------------------------------------------------------------
-- The buff lists: Always Thank and Never Thank (DaylightEssentialsDB.mannersSpells, shared by all
-- your characters): ns.Fold(name) -> { name, id, mode = "always" | "never" }. Kept by name, as a
-- buff's ranks share it; the id (when known) also matches one whose name came in another language.
-- ---------------------------------------------------------------------------------------------

local function SpellsDB()
	NeverDB()   -- (makes sure DaylightEssentialsDB is there)
	local db = _G.DaylightEssentialsDB
	if type(db.mannersSpells) ~= "table" then db.mannersSpells = {} end
	return db.mannersSpells
end

-- The Buffs to Thank For entry a buff belongs to (by any rank's id, or its name in the game's
-- language), or nil. The names are read once the game has them all.
local famById, famByName
local function FamilyOf(name, id)
	if not famById then
		famById = {}
		for _, f in ipairs(FAMILIES) do
			f.key = "id:" .. f.ids[1]
			for _, i in ipairs(f.ids) do famById[i] = f end
		end
	end
	if type(id) == "number" and famById[id] then return famById[id] end
	if type(name) ~= "string" then return nil end
	if not famByName then
		-- (Kept once every buff known to be long is named: a spell this game doesn't have, such as a
		-- blessing Forever left out, never gets a name, and waiting for it rebuilt this list on
		-- every buff you were given.)
		local t, all = {}, true
		for _, f in ipairs(FAMILIES) do
			for _, i in ipairs(f.ids) do
				local n = SpellName(i)
				if n then t[ns.Fold(n)] = f elseif f.long then all = false end
			end
		end
		if all then famByName = t end
		return t[ns.Fold(name)]
	end
	return famByName[ns.Fold(name)]
end

function P.FamilyOn(i)
	local f = FAMILIES[i]
	FamilyOf()
	local e = SpellsDB()[f.key]
	if type(e) == "table" then return e.mode == "always" end
	return f.long == true
end

-- The switch (on/off), or from the lists `how`: "always", "never" or "clear" (back to how it
-- starts). A long buff starts on (nothing kept); any other starts by its length (nothing kept), so
-- switching one off that was never changed changes nothing, and off after on is Never Thank.
function P.FamilySet(i, on, how)
	local f = FAMILIES[i]
	FamilyOf()
	local list = SpellsDB()
	local want
	if how == "clear" then
		want = nil
	elseif how then
		want = how
	elseif on then
		want = "always"
	elseif not f.long and type(list[f.key]) ~= "table" then
		return
	else
		want = "never"
	end
	if want == "always" and f.long then want = nil end
	list[f.key] = want and { name = SpellName(f.ids[1]) or f.en, id = f.ids[1], mode = want } or nil
	if want == "never" then P.DropThanks(f.key, f) end
	if P.Wake then P.Wake() end
end

-- "always", "never", or nil for a buff on neither list.
local function SpellRule(name, id)
	local list = SpellsDB()
	local fam = FamilyOf(name, id)
	if fam then
		local e = list[fam.key]
		if type(e) == "table" then return e.mode end
		-- A switch never changed: a buff known to be long is thanked for (even when the game hides
		-- its length); any other goes by its length like a buff not listed, never by a guess that
		-- it's short (Forever's blessings last an hour, not retail's or Classic's few minutes).
		if fam.long then return "always" end
		return nil
	end
	if type(name) == "string" then
		local e = list[ns.Fold(name)]
		if type(e) == "table" then return e.mode end
	end
	if type(id) == "number" then
		for _, e in pairs(list) do
			if type(e) == "table" and e.id == id then return e.mode end
		end
	end
	return nil
end

-- The buffs other players put on you this session (for the page's Buff list): key -> { name, id, at }.
local recent, RECENT_MAX = {}, 40
local function Saw(name, id)
	local key = ns.Fold(name)
	local e = recent[key]
	if e then
		e.at, e.id = GetTime(), e.id or id
		return
	end
	local n, oldest, oldKey = 0, nil, nil
	for k, v in pairs(recent) do
		n = n + 1
		if not oldest or v.at < oldest then oldest, oldKey = v.at, k end
	end
	if n >= RECENT_MAX and oldKey then recent[oldKey] = nil end
	recent[key] = { name = name, id = id, at = GetTime() }
end

local function Candidate(unit)
	if not Read(UnitExists, unit) or not Read(UnitIsPlayer, unit) then return nil end
	if Read(UnitIsUnit, unit, "player") then return nil end
	if not Read(UnitIsConnected, unit) or Read(UnitIsDeadOrGhost, unit) then return nil end
	if not Read(UnitCanAssist, "player", unit) or not Read(UnitIsVisible, unit) then return nil end
	if G("skipFlagged") and Read(UnitIsPVP, unit) and not Read(UnitIsPVP, "player") then return nil end
	local guid, name = Read(UnitGUID, unit), FullName(unit)
	if type(guid) ~= "string" or not name then return nil end
	local now = GetTime()
	if tried[guid] and now - tried[guid] < TRIED then Wake(tried[guid] + TRIED) return nil end
	if snoozed[guid] and now - snoozed[guid] < SNOOZE then Wake(snoozed[guid] + SNOOZE) return nil end
	if NeverDB()[ns.Fold(name)] then return nil end
	return guid, name
end

local function InRange(spell, unit)
	if not (C_Spell and C_Spell.IsSpellInRange) then return true end
	return Read(C_Spell.IsSpellInRange, spell, unit) == true
end

local function Beside(unit)
	if not CheckInteractDistance then return false end
	return Read(CheckInteractDistance, unit, 3) == true
end

-- ---------------------------------------------------------------------------------------------
-- Players who buffed you
-- ---------------------------------------------------------------------------------------------

local buffedBy = {}   -- GUID -> { name, short, class, icon, at }
local BUFFED_FOR = 180

local function NoteBuffs(updateInfo)
	if not G("enabled") or InCombatLockdown() then return end
	-- (The update can come with its fields hidden by the game: then there's nothing to read.)
	if type(updateInfo) ~= "table" or not Safe(updateInfo) then return end
	local full, added = updateInfo.isFullUpdate, updateInfo.addedAuras
	if not Safe(full) or full or not Safe(added) or type(added) ~= "table" then return end
	local before = next(buffedBy)
	for _, data in ipairs(added) do
		if Safe(data) and type(data) == "table" then
			local src, helpful, duration = data.sourceUnit, data.isHelpful, data.duration
			local spell, spellId = data.name, data.spellId
			if not Safe(spell) or type(spell) ~= "string" or spell == "" then spell = nil end
			if not Safe(spellId) or type(spellId) ~= "number" then spellId = nil end
			if Safe(src) and Safe(helpful) and helpful and type(src) == "string"
				and src ~= "player" and src ~= "pet" and src ~= "vehicle" then
				local guid = Read(UnitGUID, src)
				local name = FullName(src)
				if Read(UnitIsPlayer, src) and not Read(UnitIsUnit, src, "player") and type(guid) == "string" and name then
					if spell then Saw(spell, spellId) end
					-- Only a long buff someone cast on you (THANK_MIN or more): not a short one, nor an
					-- aura that's there while they're near (a paladin's auras, Trueshot Aura), which has
					-- no duration. (A duration the game hides is passed over too.) The buff lists come
					-- first: Always Thank whatever its length, Never Thank however long.
					local rule = (spell or spellId) and SpellRule(spell, spellId) or nil
					local long = Safe(duration) and type(duration) == "number" and duration >= THANK_MIN
					if rule == "always" or (rule ~= "never" and long) then
						local icon = data.icon
						buffedBy[guid] = { name = name, short = Read(UnitName, src) or name, class = UnitClassOf(src),
							icon = Safe(icon) and icon or nil, at = GetTime(), spell = spell, spellId = spellId }
					end
				end
			end
		end
	end
	-- (A class with no buffs to give rests until someone buffs it: looking again now.)
	if not before and next(buffedBy) and P.Wake then P.Wake() end
end

-- ---------------------------------------------------------------------------------------------
-- The prompt
-- ---------------------------------------------------------------------------------------------

local frame, body     -- frame: what /dui unlock moves; body: the look
local rows = {}       -- rows[i]: { icon, iconEdge, title, sub } painted in the body, top to bottom
local holder          -- the secure part, laid over the body out of a fight
local chooser         -- choosing a row with a controller (Choose.lua)
local buttons = {}    -- buttons[i]: row i's secure button (1 is the one the key clicks)
local W, H, ICON, PAD, GAP = 200, 40, 28, 6, 8
local DEFAULT = { "CENTER", UIParent, "CENTER", 0, -170 }
-- What the prompt offers now, a row each: { guid, unit, name, short, class, spell, reason, thanks,
-- left }. A row the pointer holds whose player has gone is { blank = true } (see Hold).
local offers = {}
local previewing = false

-- (Whole lines: "%s" is the player's name, in their class color.)
local REASON = { buffed = L["%s  Buffed You"], target = L["%s  Target"], group = L["%s  Group"], nearby = L["%s  Nearby"] }

-- The time left on a buff of yours: whole minutes, or seconds under one.
local function Left(seconds)
	if seconds >= 60 then return L["%d Min Left on You"]:format(math.ceil(seconds / 60)) end
	return L["%d Sec Left on You"]:format(math.max(1, math.floor(seconds)))
end

local function Say(msg) print("|cff73a0ffBuff Manners|r: " .. msg) end

-- The words of thanks for this player, or nil.
local function Line(short)
	local key = G("line")
	NeverDB()   -- (makes sure DaylightEssentialsDB is there)
	local text = key == "custom" and _G.DaylightEssentialsDB.mannersLine or LINES[key]
	if type(text) ~= "string" or text == "" then text = LINES.thanks end
	return (text:gsub("{name}", short or ""))
end

-- How to thank them: emote (true or false) and a line's channel (or nil). onlyThanks: the prompt
-- is a thank-you on its own (nothing of yours they're missing), so it's at least a /thank even with
-- both switched off (never in a dungeon or raid, where a whisper is the only way).
local function ThanksWanted(inInstance, onlyThanks)
	local emote = G("emote") and not inInstance
	local say = G("say")
	if say == "say" and inInstance then say = "off" end
	if say == "off" then say = nil end
	if onlyThanks and not emote and not say and not inInstance then emote = true end
	return emote, say
end

-- A macro holds 255 bytes, and a letter in another language takes two to four of them: the words
-- of thanks get the room the rest leaves, cut at the end of a whole letter.
local MACRO_MAX = 255

local function Macro(o)
	-- Your own buff running out: cast on you, your target left alone.
	if o.reason == "self" then return "/cast [@player] " .. o.spell.name end
	local lines = {}
	local inInstance = IsInInstance and IsInInstance() or false
	local emote, say = nil, nil
	if o.thanks then emote, say = ThanksWanted(inInstance, o.spell == nil) end
	local isTarget = Read(UnitIsUnit, o.unit, "target")
	local swap = not isTarget and (emote or not o.unit:match("^party%d") and not o.unit:match("^raid%d"))
	if swap then lines[#lines + 1] = "/targetexact " .. o.name end
	if o.spell then
		if swap or isTarget then
			-- ([help]: if the name wasn't found, an enemy you had targeted gets nothing)
			lines[#lines + 1] = "/cast [@target,help] " .. o.spell.name
		else
			lines[#lines + 1] = "/cast [@" .. o.unit .. "] " .. o.spell.name
		end
	end
	if emote then lines[#lines + 1] = "/thank" end
	local chat
	if say == "say" then chat = "/s "
	elseif say == "whisper" then chat = "/w " .. o.name .. " " end
	local back = swap and (Read(UnitExists, "target") and "/targetlasttarget" or "/cleartarget") or nil
	if chat then
		local used = #table.concat(lines, "\n") + (#lines > 0 and 1 or 0) + #chat + (back and #back + 1 or 0)
		local words = ns.CutBytes(Line(o.short), MACRO_MAX - used)
		if words ~= "" then lines[#lines + 1] = chat .. words end
	end
	if back then lines[#lines + 1] = back end
	return table.concat(lines, "\n")
end

-- One row's words and icon (a BLANK row shows nothing: the pointer holds its place).
local function PaintRow(r, o)
	local shown = not o.blank
	r.icon:SetShown(shown)
	r.iconEdge:SetShown(shown)
	r.title:SetShown(shown)
	r.sub:SetShown(shown)
	if not shown then return 0 end
	local spell = o.spell
	r.icon:SetTexture(spell and spell.icon or o.icon or 136243)
	r.title:SetText(spell and spell.name or L["Thank %s"]:format(o.short))
	if o.reason == "self" then
		r.sub:SetText(o.missing and L["Missing on You"] or Left(o.left or 0))
	else
		local cr, cg, cb = 1, 1, 1
		if o.class then cr, cg, cb = API.ClassColor(o.class) end
		r.sub:SetText((REASON[o.reason] or "%s  "):format(("|cff%02x%02x%02x%s|r"):format(math.floor(cr * 255),
			math.floor(cg * 255), math.floor(cb * 255), o.short or o.name)))
	end
	ns.Ink(r.title, "TITLE")
	ns.Ink(r.sub, "LABEL")
	return math.max(ns.TextWidth(r.title) or 0, ns.TextWidth(r.sub) or 0)
end

-- Rows Grow: "down" hangs the rows from the frame's top (the top row first, under it the rest),
-- "up" stands them on its bottom (the top row lowest, the rest over it). Either way the frame
-- (what /dui unlock moves) stays one row high and holds the top row, so that row never moves as
-- the list grows or shrinks. The secure buttons follow (PlaceButton).
local function Up() return G("grow") == "up" end
local laidUp    -- how the rows were last laid (nil: not yet)
local function LayRows()
	local up = Up()
	if laidUp == up then return end
	laidUp = up
	body:ClearAllPoints()
	if up then
		body:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
	else
		body:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	end
	for i, r in ipairs(rows) do
		r.iconEdge:ClearAllPoints()
		if up then
			r.iconEdge:SetPoint("LEFT", body, "BOTTOMLEFT", PAD - 1, (i - 0.5) * H)
		else
			r.iconEdge:SetPoint("LEFT", body, "TOPLEFT", PAD - 1, -(i - 0.5) * H)
		end
	end
end

-- The rows on show.
local sizedAs   -- the box's last size and scale (skinned again only when they change)
local function Paint(list)
	local tw = 0
	for i = 1, MAX_ROWS do
		local r, o = rows[i], list[i]
		if o then
			tw = math.max(tw, PaintRow(r, o))
		else
			r.icon:Hide()
			r.iconEdge:Hide()
			r.title:Hide()
			r.sub:Hide()
		end
	end
	-- The box fits its words: nothing is cut short.
	local w = math.max(W, math.ceil(PAD * 2 + ICON + GAP + tw + 2))
	local n = math.max(1, #list)
	local scale = G("scale") or 1
	LayRows()
	local sig = w .. ":" .. n .. ":" .. scale .. ":" .. tostring(laidUp)
	if sig == sizedAs then return end
	sizedAs = sig
	body:SetSize(w, H * n)
	body:SetScale(scale)
	frame:SetSize(w * scale, H * scale)
	ns.SkinWindow(body, nil, KEY)
end

-- The secure part over the body (out of a fight only): one button per row.
local placedAs                -- the secure part's last spot (set again only when changed)
local macroText = {}          -- each button's last macro (set again only when changed)
local function HideButtons(from)
	for i = from, MAX_ROWS do
		local b = buttons[i]
		if b and b:IsShown() then b:Hide() end
	end
end

local function PlaceButton()
	if InCombatLockdown() or not holder then return end
	local l, t = body:GetLeft(), body:GetTop()
	if not l or not t or not body:IsVisible() or previewing or not offers[1] then
		HideButtons(1)
		placedAs = nil
		if chooser then chooser.Sync(0, buttons) end
		return
	end
	local s = body:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local w, h = body:GetWidth() * s, body:GetHeight() * s
	local rowH = H * s
	local up = Up()
	local spot = l * s .. ":" .. t * s .. ":" .. w .. ":" .. h .. (up and ":up" or "")
	if spot ~= placedAs then
		placedAs = spot
		holder:ClearAllPoints()
		holder:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * s, t * s)
		holder:SetSize(w, h)
		holder:SetFrameStrata(frame:GetFrameStrata())
		holder:SetFrameLevel(frame:GetFrameLevel() + 20)
		for i = 1, MAX_ROWS do
			local b = buttons[i]
			b:ClearAllPoints()
			if up then
				b:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 0, (i - 1) * rowH)
			else
				b:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -(i - 1) * rowH)
			end
			b:SetSize(w, rowH)
		end
	end
	for i = 1, MAX_ROWS do
		local o, b = offers[i], buttons[i]
		if o then
			-- (A blank row stays under the pointer, holding its place, and casts nothing.)
			local m = o.blank and "" or Macro(o)
			if m ~= macroText[i] then
				macroText[i] = m
				b:SetAttribute("*macrotext1", m)
			end
			if not b:IsShown() then b:Show() end
		elseif b:IsShown() then
			b:Hide()
		end
	end
	-- Choosing with a controller (Choose.lua): every row on show is a stop.
	if chooser then chooser.Sync(math.min(#offers, MAX_ROWS), buttons) end
end

local shownAs   -- the offers on show (who, which buff, why): painted again only when they change
local function ShowOffers(list)
	offers = list or {}
	if offers[1] then
		local keys = { previewing and "p" or "", tostring(G("scale") or 1) }
		for _, o in ipairs(offers) do
			if o.blank then
				keys[#keys + 1] = "-"
			else
				keys[#keys + 1] = (o.guid or o.name) .. ":" .. (o.spell and o.spell.name or "") .. ":" .. o.reason
					.. (o.thanks and ":t" or "") .. (o.reason == "self" and ":" .. (o.missing and "missing" or Left(o.left or 0)) or "")
			end
		end
		local key = table.concat(keys, "|")
		if key ~= shownAs or not body:IsShown() then
			shownAs = key
			Paint(offers)
		end
		body:Show()
		if not frame:IsShown() then frame:Show() end
	else
		shownAs = nil
		body:Hide()
	end
	PlaceButton()
end

-- ---------------------------------------------------------------------------------------------
-- Looking for someone to buff
-- ---------------------------------------------------------------------------------------------

local function Quiet()
	if not G("enabled") then return true end
	if Read(UnitIsDeadOrGhost, "player") then return true end
	if IsMounted and IsMounted() then return true end
	if UnitOnTaxi and UnitOnTaxi("player") then return true end
	if G("quietResting") and IsResting() then return true end
	if G("quietInstances") then
		local inside, kind = IsInInstance()
		if inside and (kind == "party" or kind == "raid") then return true end
	end
	return false
end

-- The group's unit tokens, made once (read only: never changed by whoever asks).
local RAID_UNITS, PARTY_UNITS, NO_UNITS = {}, {}, {}
for i = 1, 40 do RAID_UNITS[i] = "raid" .. i end
for i = 1, 4 do PARTY_UNITS[i] = "party" .. i end

local function GroupUnits()
	if IsInRaid() then return RAID_UNITS end
	if IsInGroup() then return PARTY_UNITS end
	return NO_UNITS
end

local plates = {}   -- nameplate unit tokens on screen now

local function Try(unit, reason, seen, thanksFor)
	local guid, name = Candidate(unit)
	if not guid or seen[guid] then return nil end
	seen[guid] = true
	-- (A passer-by too far away: not offered. Their buffs are kept per player, so whether they
	-- want yours is a cheap read: if they do, the look waits for them to come close.)
	local far = reason == "nearby" and G("nearby") == "beside" and not Beside(unit)
	local buffs = Buffs(unit)
	if not buffs then return nil end
	local spell = Pick(unit, buffs)
	if far then
		if spell then reach = true end
		return nil
	end
	local thanks = thanksFor and thanksFor[guid] or nil
	if spell then
		if not InRange(spell.name, unit) then
			reach = true
			return nil
		end
	elseif thanks then
		local inInstance = IsInInstance and IsInInstance() or false
		local emote, say = ThanksWanted(inInstance, true)
		if not (emote or say) then return nil end
		-- (An emote or a line in say: only to someone close enough to see it, about 28 yards.)
		if say ~= "whisper" and CheckInteractDistance and Read(CheckInteractDistance, unit, 4) ~= true then
			reach = true
			return nil
		end
	else
		return nil
	end
	return { guid = guid, unit = unit, name = name, short = Read(UnitName, unit) or name, class = UnitClassOf(unit),
		spell = spell, reason = thanks and "buffed" or reason, thanks = thanks and true or nil,
		icon = thanks and thanks.icon or nil, thankSpell = thanks and thanks.spell or nil,
		thankSpellId = thanks and thanks.spellId or nil }
end

-- The units that could be someone who buffed you: group, target, focus, mouseover, nameplates.
-- (One list, filled again on each look: nothing that walks it looks again meanwhile.)
local known = {}
local function KnownUnits()
	wipe(known)
	known[1], known[2], known[3] = "target", "focus", "mouseover"
	for _, u in ipairs(GroupUnits()) do known[#known + 1] = u end
	for u in pairs(plates) do known[#known + 1] = u end
	return known
end

-- Whether your class has a buff to give right now (a warlock's breath only while swimming).
local function CanGive()
	if class == "PALADIN" then return true end
	local list = BUFFS[class]
	if not list then return false end
	if class == "WARLOCK" then return (IsSwimming and IsSwimming()) and true or false end
	return true
end

-- How many rows the prompt lists ("Players Listed").
local function Limit()
	return math.max(1, math.min(MAX_ROWS, math.floor(tonumber(G("rows")) or 1)))
end

-- Your own buff running out, as a row of its own, or nil.
local function SelfOffer()
	local spell, left, missing = SelfDue()
	if not spell then return nil end
	local guid = Read(UnitGUID, "player")
	if type(guid) ~= "string" then return nil end
	local now = GetTime()
	if tried[guid] and now - tried[guid] < TRIED then Wake(tried[guid] + TRIED) return nil end
	if snoozed[guid] and now - snoozed[guid] < SNOOZE then Wake(snoozed[guid] + SNOOZE) return nil end
	-- (Its "n min left" / "n sec left" changes then: a look at that moment, Wake.)
	if not missing and type(left) == "number" and left > 0 then
		if left > 60 then
			Wake(now + left - 60 * (math.ceil(left / 60) - 1) + 0.05)
		else
			Wake(now + math.max(0.2, left - math.floor(left)) + 0.05)
		end
	end
	local short = Read(UnitName, "player") or ""
	return { guid = guid, unit = "player", name = FullName("player") or short, short = short, class = class,
		spell = spell, reason = "self", left = left, missing = missing }
end

-- Everyone to offer, in order, as a list of rows (at most "Players Listed"): who buffed you, your
-- own buff running out, your target, your group, then players nearby. With Disable When Busy on,
-- the others are counted up to its number and, past it, left out (your own row stays).
local function Find()
	local seen = {}
	local now = GetTime()
	for guid, e in pairs(buffedBy) do
		if now - e.at > BUFFED_FOR then buffedBy[guid] = nil end
	end
	local limit = Limit()
	local busy = G("busyHide") and math.max(1, math.floor(tonumber(G("busyCount")) or 10)) or nil
	-- (Busy: counted one past its number, to know it's passed; else no more than the rows.)
	local cap = busy and math.max(limit, busy + 1) or limit
	local others = {}
	local function Add(o)
		if o then others[#others + 1] = o end
		return #others >= cap
	end
	-- 1. Someone who buffed you.
	local full = false
	if G("buffedYou") and next(buffedBy) then
		for _, u in ipairs(KnownUnits()) do
			local guid = Read(UnitGUID, u)
			if type(guid) == "string" and buffedBy[guid] and not seen[guid] then
				full = Add(Try(u, "buffed", seen, buffedBy))
				if full then break end
			end
		end
	end
	local thanked = #others
	-- 2. Your own buff running out (not one of the others: never counted as busy).
	local mine = SelfOffer()
	-- Nothing of yours to give: only the thank-yous above.
	if not full and CanGive() then
		-- 3. Your target.
		if G("target") then full = Add(Try("target", "target", seen)) end
		-- 4. Your group.
		if not full and G("group") then
			for _, u in ipairs(GroupUnits()) do
				full = Add(Try(u, "group", seen))
				if full then break end
			end
		end
		-- 5. Players nearby: friends and guildmates first.
		if not full and G("nearby") ~= "off" then
			local first, rest = {}, {}
			for u in pairs(plates) do
				local guid = Read(UnitGUID, u)
				local close = (UnitIsInMyGuild and Read(UnitIsInMyGuild, u))
					or (type(guid) == "string" and C_FriendList and C_FriendList.IsFriend and Read(C_FriendList.IsFriend, guid))
				if close then first[#first + 1] = u else rest[#rest + 1] = u end
			end
			rest[#rest + 1] = "mouseover"
			for _, list in ipairs({ first, rest }) do
				for _, u in ipairs(list) do
					full = Add(Try(u, "nearby", seen))
					if full then break end
				end
				if full then break end
			end
		end
	end
	if busy and #others > busy then others, thanked = {}, 0 end
	local out = {}
	for i = 1, thanked do out[#out + 1] = others[i] end
	if mine then out[#out + 1] = mine end
	for i = thanked + 1, #others do out[#out + 1] = others[i] end
	for i = limit + 1, #out do out[i] = nil end
	return out
end

-- While the pointer is on a row, that row keeps the player it named (the list is found again
-- every look, and in a crowd its order moves, so a click meant for one name would go to whoever
-- slid into the row). Someone still listed stays in their row; someone gone leaves it blank, and
-- a blank row casts nothing. The others fill the rest in order. The pointer gone, the order comes
-- back at the next look. (Manners does the same; this is our own.)
local hovered = {}   -- row index -> true while the pointer is on its button

local function Id(o) return o.held or o.guid or o.name end

local function Hold(list, limit)
	if not next(hovered) then return list end
	local out, used, last = {}, {}, 0
	for i = 1, limit do
		local was = hovered[i] and offers[i]
		if was then
			local id = Id(was)
			for j, o in ipairs(list) do
				if not used[j] and Id(o) == id then
					out[i], used[j] = o, true
					break
				end
			end
			if not out[i] then out[i] = { blank = true, held = id } end
			last = i
		end
	end
	if last == 0 then return list end
	local j = 1
	for i = 1, limit do
		if not out[i] then
			while used[j] do j = j + 1 end
			if list[j] then
				out[i], used[j] = list[j], true
			elseif i < last then
				out[i] = { blank = true }
			else
				break
			end
		end
	end
	-- (A blank row holds a place only for the rows past it: blanks at the end hold nothing, and a
	-- list of blanks alone is no list. Kept, the box stayed up empty under the pointer after its
	-- one offer was clicked, until the pointer moved off it.)
	while out[#out] and out[#out].blank do out[#out] = nil end
	return out
end

local looking = false
local Settle   -- below
local function Look()
	looking = false
	if not frame or InCombatLockdown() then return end
	reach, wakeAt = false, nil
	previewing = G("enabled") and ns.Previewing(KEY) or false
	if previewing then
		-- A buff of yours to give, or for a class with none, the thank-you on its own; then as many
		-- sample rows as Players Listed shows.
		local sample = (BUFFS[class] and BUFFS[class][1]) or (class == "PALADIN" and KINGS) or nil
		if sample and not Prepare(sample) then sample = nil end
		local list = { { unit = "player", name = "Glowey", short = "Glowey", class = "PRIEST", reason = "buffed",
			spell = sample, icon = 135987, thanks = true } }
		local limit = Limit()
		if sample and G("selfTopUp") and #list < limit then
			list[#list + 1] = { unit = "player", name = "self", short = "", class = class, reason = "self",
				spell = sample, left = 120 }
		end
		local names = { { "Daylight", "MAGE", "group" }, { "Aurora", "DRUID", "nearby" }, { "Ember", "WARRIOR", "nearby" },
			{ "Solstice", "PALADIN", "nearby" }, { "Halo", "ROGUE", "nearby" } }
		for _, e in ipairs(names) do
			if #list >= limit or not sample then break end
			list[#list + 1] = { unit = "player", name = e[1], short = e[1], class = e[2], reason = e[3], spell = sample }
		end
		ShowOffers(list)
		Settle()
		return
	end
	if Quiet() or not class then
		ShowOffers(nil)
		Settle()
		return
	end
	local limit = Limit()
	ShowOffers(Hold(Find(), limit))
	Settle()
end

local function LookSoon(delay)
	if looking then return end
	looking = true
	C_Timer.After(delay or 0.1, Look)
end

-- A look every 1.5 seconds only while it waits on what the game sends no word of: the prompt
-- showing someone (they may walk off), a player who wants your buff out of reach, or a warlock on
-- the move (swimming has no event: looked at while you move), and then REACH_LOOKS looks at most
-- (30 s) after the game's last word (every event sets them again: OnEvent). Then it rests, woken by
-- events, and once at the soonest time something falls due (Wake): a "Not Now" running out, your
-- buff reaching its rebuff time, your rebuff row's "n min left" ticking down.
local ticker
-- (In a city someone always wants a buff from afar; a prompt can stay up all evening.)
local REACH_LOOKS = 20
local reachLeft = REACH_LOOKS
local moving = false   -- a warlock moving (PLAYER_STARTED_MOVING .. PLAYER_STOPPED_MOVING)
local wakeSet, wakeToken = nil, 0
local function Rest()
	if ticker then
		ticker:Cancel()
		ticker = nil
	end
	wakeSet, wakeToken = nil, wakeToken + 1
end
Settle = function()
	local held = offers[1] ~= nil or (class == "WARLOCK" and moving)
	local waiting = not previewing and (held or reach) and reachLeft > 0
	if waiting and G("enabled") and not InCombatLockdown() then
		if not ticker then
			ticker = C_Timer.NewTicker(1.5, function()
				reachLeft = reachLeft - 1
				if not looking then Look() end
			end)
		end
		return
	end
	if ticker then
		ticker:Cancel()
		ticker = nil
	end
	-- (Only an earlier time than the one already set: one wake waiting at most.)
	if wakeAt and G("enabled") and (not wakeSet or wakeAt < wakeSet - 0.05) then
		wakeSet, wakeToken = wakeAt, wakeToken + 1
		local mine = wakeToken
		C_Timer.After(math.max(0.1, wakeAt - GetTime() + 0.05), function()
			if mine ~= wakeToken then return end
			wakeSet = nil
			if not looking then Look() end
		end)
	end
end

function P.Wake()
	if frame and G("enabled") and not InCombatLockdown() then
		LookSoon()
	end
end

-- ---------------------------------------------------------------------------------------------
-- Right-click, never list, slash command
-- ---------------------------------------------------------------------------------------------

function P.ClearNever()
	wipe(NeverDB())
	Say(L["Never Offer list cleared."])
	LookSoon()
end

local function Never(name, on)
	local db = NeverDB()
	if on then db[ns.Fold(name)] = name else db[ns.Fold(name)] = nil end
	LookSoon()
end

local function NotNow(o)
	if not o or o.blank then return end
	if o.guid then snoozed[o.guid] = GetTime() end
	buffedBy[o.guid or ""] = nil
	LookSoon()
end

-- Never Offer for a row's player, with the line in chat that says how to undo it.
local function NeverOffer(o)
	if not o or o.blank or o.reason == "self" then return end
	Never(o.name, true)
	Say(L["%s: never offered. Undo: /manners allow %s."]:format(ns.Pop(o.short or o.name), o.name))
end

-- A row's menu: title, items { { text, fn } ... }. The same for a right-click and for Y while
-- choosing with a controller (Choose.lua draws it).
local function MenuItems(o)
	if not o or o.blank then return nil end
	local items = { { L["Not Now"], function() NotNow(o) end } }
	-- (Never Offer is for other players: your own rebuff has its switch on the page.)
	if o.reason ~= "self" then
		items[#items + 1] = { L["Never Offer %s"]:format(o.short or o.name), function() NeverOffer(o) end }
		-- (A thank-you: its buff can go on Never Thank from here.)
		if o.thanks and o.thankSpell then
			items[#items + 1] = { L["Never Thank for %s"]:format(o.thankSpell), function()
				P.ListSpell(o.thankSpell, o.thankSpellId, "never")
			end }
		end
	end
	return o.reason == "self" and o.spell.name or o.name, items
end

local function Menu(owner, o)
	local title, items = MenuItems(o)
	if title then ns.Choose.Menu(owner, title, items) end
end

-- A buff on the lists (mode "always" or "never"), or off them (mode nil). Who buffed you with a
-- buff now on Never Thank is let go at once.
-- Who buffed you with this buff (a list key, or a Buffs to Thank For entry) is let go.
function P.DropThanks(key, fam)
	for guid, e in pairs(buffedBy) do
		local hit
		if fam then
			hit = FamilyOf(e.spell, e.spellId) == fam
		else
			hit = (e.spell and ns.Fold(e.spell) == key)
		end
		if hit then buffedBy[guid] = nil end
	end
end

function P.ListSpell(name, id, mode)
	if type(name) ~= "string" or name == "" then return end
	-- (A buff under Buffs to Thank For: its switch, not a list entry of its own.)
	local fam = FamilyOf(name, id)
	if fam then
		local i
		for k, f in ipairs(FAMILIES) do if f == fam then i = k end end
		P.FamilySet(i, mode == "always", mode or "clear")
		Say((mode == "always" and L["%s: always thanked."] or mode == "never" and L["%s: never thanked."]
			or L["%s: off the buff lists."]):format(ns.Pop(name)))
		if ns.Host and ns.Host.RefreshOptions then ns.Host.RefreshOptions() end
		LookSoon()
		return
	end
	local list, key = SpellsDB(), ns.Fold(name)
	local had = list[key]
	if mode then
		list[key] = { name = name, id = id or (type(had) == "table" and had.id) or nil, mode = mode }
		Say((mode == "always" and L["%s: always thanked."] or L["%s: never thanked."]):format(ns.Pop(name)))
	elseif had then
		list[key] = nil
		Say(L["%s: off the buff lists."]:format(ns.Pop(type(had) == "table" and had.name or name)))
	else
		Say(L["%s isn't on the buff lists."]:format(ns.Pop(name)))
	end
	if mode == "never" then P.DropThanks(key) end
	if ns.Host and ns.Host.RefreshOptions then ns.Host.RefreshOptions() end
	LookSoon()
end

-- A typed buff: its name, a link to it or its spell ID. Its name and id (either may be unknown).
local function ResolveSpell(text)
	text = type(text) == "string" and text:match("^%s*(.-)%s*$") or ""
	if text == "" then return nil end
	local id = tonumber(text:match("|Hspell:(%d+)") or text:match("^#?(%d+)$") or "")
	if id then return SpellName(id), id end
	local name = text:match("%[(.-)%]") or text
	-- (Named as on the lists or as seen this session: that spelling, whatever letters were typed.)
	local key = ns.Fold(name)
	local e = SpellsDB()[key] or recent[key]
	if type(e) == "table" and type(e.name) == "string" then return e.name, e.id end
	if C_Spell and C_Spell.GetSpellInfo then
		local ok, info = pcall(C_Spell.GetSpellInfo, name)
		if ok and Safe(info) and type(info) == "table" then
			local n, i = info.name, info.spellID
			if Safe(n) and type(n) == "string" and n ~= "" then name = n end
			if Safe(i) and type(i) == "number" then id = i end
		end
	end
	return name, id
end

-- A long name made to fit the dropdown's box (its list shows names in full): every word but the
-- last cut to its first letter, "Blessing of Sanctuary" -> "B. o. Sanctuary", whole letters only.
local function Short(name)
	if type(name) ~= "string" or ns.CharCount(name) <= 16 then return name end
	local words = {}
	for w in string.gmatch(name, "%S+") do words[#words + 1] = w end
	if #words < 2 then return name end
	for i = 1, #words - 1 do words[i] = ns.FirstChar(words[i]) .. "." end
	return table.concat(words, " ")
end

-- The page's Buff list: this session's buffs from others, the buffs on you now (out of a fight,
-- read as the game allows) and the ones on your lists, each with its list in the name.
local choiceOf = {}   -- the last list's key -> { name, id, mode }
function P.SpellChoices()
	wipe(choiceOf)
	-- (A buff under Buffs to Thank For is one choice, whichever rank or name it came by.)
	local function Put(name, id)
		local fam = FamilyOf(name, id)
		local key = fam and fam.key or ns.Fold(name)
		if not choiceOf[key] then choiceOf[key] = { name = name, id = id } end
	end
	for _, e in pairs(recent) do Put(e.name, e.id) end
	if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex and not InCombatLockdown() then
		for i = 1, 40 do
			local ok, data = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
			if not ok or not Safe(data) or type(data) ~= "table" then break end
			local n, id, src = data.name, data.spellId, data.sourceUnit
			if Safe(n) and type(n) == "string" and n ~= "" and Safe(src) and src ~= "player" then
				Put(n, Safe(id) and type(id) == "number" and id or nil)
			end
		end
	end
	for key, e in pairs(SpellsDB()) do
		if type(e) == "table" and type(e.name) == "string" then choiceOf[key] = { name = e.name, id = e.id, mode = e.mode } end
	end
	local values, keys = { [NO_PICK] = L["None"] }, {}
	for key, c in pairs(choiceOf) do
		local mode = c.mode
		values[key] = mode == "always" and L["%s (Always)"]:format(c.name)
			or mode == "never" and L["%s (Never)"]:format(c.name) or c.name
		keys[#keys + 1] = key
	end
	table.sort(keys, function(a, b) return choiceOf[a].name < choiceOf[b].name end)
	table.insert(keys, 1, NO_PICK)
	-- (A pick no longer listed: dropped.)
	if P.picked and not choiceOf[P.picked] then P.picked = nil end
	return values, keys
end

function P.SpellShown(key)
	if key == NO_PICK or not key then return L["None"] end
	local c = choiceOf[key] or SpellsDB()[key] or recent[key]
	return type(c) == "table" and Short(c.name) or key
end

function P.ListPicked(mode)
	local c = P.picked and (choiceOf[P.picked] or SpellsDB()[P.picked] or recent[P.picked])
	if type(c) ~= "table" or type(c.name) ~= "string" then
		Say(L["pick a buff under %s first."]:format(ns.Pop(L["Thanks"])))
		return
	end
	P.ListSpell(c.name, c.id, mode)
end

-- The lists, as one line under the buttons.
function P.SpellListText()
	local always, never = {}, {}
	for _, e in pairs(SpellsDB()) do
		if type(e) == "table" and type(e.name) == "string" then
			if e.mode == "always" then always[#always + 1] = e.name elseif e.mode == "never" then never[#never + 1] = e.name end
		end
	end
	if #always == 0 and #never == 0 then return L["No buffs listed."] end
	table.sort(always)
	table.sort(never)
	local out = {}
	if #always > 0 then out[#out + 1] = L["Always thank for: %s."]:format(table.concat(always, L[", "])) end
	if #never > 0 then out[#out + 1] = L["Never thank for: %s."]:format(table.concat(never, L[", "])) end
	return table.concat(out, " ")
end

local function Command(rest)
	rest = type(rest) == "string" and rest or ""
	local word, arg = rest:match("^%s*(%S*)%s*(.-)%s*$")
	word = string.lower(word or "")
	if word == "never" or word == "allow" then
		local name = arg ~= "" and arg or (UnitExists("target") and FullName("target"))
		if not name then
			Say(word == "never" and L["/manners never Name (or target a player)."] or L["/manners allow Name (or target a player)."])
		else
			Never(name, word == "never")
			Say((word == "never" and L["%s: never offered."] or L["%s: offered again."]):format(ns.Pop(name)))
		end
	elseif word == "list" then
		local names = {}
		for _, n in pairs(NeverDB()) do names[#names + 1] = n end
		table.sort(names)
		Say(#names == 0 and L["Never Offer list: empty."] or L["Never offer: %s"]:format(table.concat(names, L[", "])))
	elseif word == "thank" or word == "nothank" or word == "unlist" then
		local name, id = ResolveSpell(arg)
		if not name then
			Say(ns.Bars(L["/manners thank|nothank|unlist Buff (name, link or spell ID)."]))
		else
			P.ListSpell(name, id, word == "thank" and "always" or word == "nothank" and "never" or nil)
		end
	elseif word == "spells" then
		Say(P.SpellListText())
	elseif word == "line" then
		-- One line, no links or slash commands in it (the same value Custom Line's box saves; the box
		-- shows it at once).
		local text = P.CleanLine(arg)
		if text == "" then
			Say(L["line: %s. Change: /manners line Words ({name} = their name)."]:format(Line(L["Name"])))
		else
			NeverDB()
			P.SetCustomLine(text)
			Say(L["line set: %s. To use it: %s in What to Say."]:format(text, ns.Pop(L["Custom"])))
		end
	else
		Say(ns.Bars(L["/manners never|allow Name, /manners list, /manners line Words, /manners thank|nothank|unlist Buff, /manners spells."]))
	end
end

-- ---------------------------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------------------------

-- (What the old steady look used to catch, now heard: a group member coming in or out of range,
-- online, into your phase; the mouse onto a player; a flight path's start and end; a buff castable
-- again with the mana for it.)
local EVENTS = { "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "GROUP_ROSTER_UPDATE",
	"PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "UNIT_AURA", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED",
	"READY_CHECK", "SPELLS_CHANGED", "PLAYER_UPDATE_RESTING", "PLAYER_MOUNT_DISPLAY_CHANGED", "ZONE_CHANGED_NEW_AREA",
	"PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "UNIT_IN_RANGE_UPDATE", "UNIT_CONNECTION", "UNIT_PHASE",
	"UPDATE_MOUSEOVER_UNIT", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "SPELL_UPDATE_USABLE" }
-- A warlock's breath is offered only while swimming, which has no event: moving is, and the
-- breath timer starting under water (MIRROR_TIMER_START, UnitDocumentation.lua; Blizzard's
-- MirrorTimer.lua listens to it the same way).
local WARLOCK_EVENTS = { "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING", "MIRROR_TIMER_START" }

-- Heard only out of a fight: nothing reads players' buffs or the nameplates in one (Look waits,
-- NoteBuffs too), and the end of the fight forgets every buff read before it. The nameplates up
-- then are read again (SeePlates).
local QUIET_IN_COMBAT = { "UNIT_AURA", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UNIT_IN_RANGE_UPDATE",
	"UNIT_CONNECTION", "UNIT_PHASE", "UPDATE_MOUSEOVER_UNIT", "SPELL_UPDATE_USABLE" }

local function SeePlates()
	wipe(plates)
	if C_NamePlate and C_NamePlate.GetNamePlates then
		for _, p in ipairs(C_NamePlate.GetNamePlates() or {}) do
			-- (unitToken is what Blizzard's own plates set, Blizzard_NamePlateBase.lua:30; the other is the older name.)
			local unit = p.unitToken
			if not Safe(unit) or not unit then unit = p.namePlateUnitToken end
			if Safe(unit) and type(unit) == "string" then plates[unit] = true end
		end
	end
end

local function QuietInCombat(on)
	for _, e in ipairs(QUIET_IN_COMBAT) do
		if on then pcall(frame.UnregisterEvent, frame, e) else pcall(frame.RegisterEvent, frame, e) end
	end
end

local SLOW_WORD = { SPELL_UPDATE_USABLE = true, UPDATE_MOUSEOVER_UNIT = true, UNIT_IN_RANGE_UPDATE = true,
	NAME_PLATE_UNIT_ADDED = true }
-- A prompt still up once the 1.5 s look rests: a change on someone it shows (a buff they got, their
-- nameplate gone) is looked at once. While the look runs it sees that itself.
local function Shown(unit)
	if ticker or previewing then return end
	for _, o in ipairs(offers) do
		if o.unit == unit and o.reason ~= "self" then return LookSoon(0.5) end
	end
end
local function OnEvent(_, event, unit, info)
	if event == "UNIT_AURA" then
		-- Only a buff added or taken away changes what we read (refreshed timers and stacks don't).
		local changed = true
		if type(info) == "table" and Safe(info) and Safe(info.isFullUpdate) and not info.isFullUpdate then
			local added, removed = info.addedAuras, info.removedAuraInstanceIDs
			-- (Hidden lists: counted as a change, to be safe.)
			if Safe(added) and Safe(removed) then
				changed = (type(added) == "table" and #added > 0) or (type(removed) == "table" and #removed > 0)
			end
		end
		if changed then
			Forget(unit)
			Shown(unit)
		end
		if unit == "player" then NoteBuffs(info) end
		return
	elseif event == "NAME_PLATE_UNIT_ADDED" then
		Forget(unit)
		plates[unit] = true
		-- (A new player, never a creature, is a word of the game's like the others below: looked at, and
		-- waited for while out of reach. The 1.5 s look sees them itself while it runs: only its count is
		-- set again.)
		if previewing or not Read(UnitIsPlayer, unit) then return end
		if ticker then
			reachLeft = REACH_LOOKS
			return
		end
	elseif event == "NAME_PLATE_UNIT_REMOVED" then
		Forget(unit)
		plates[unit] = nil
		Shown(unit)
		return
	elseif event == "PLAYER_REGEN_DISABLED" then
		QuietInCombat(true)
		wipe(plates)
		Rest()
		offers = {}
		wipe(hovered)
		body:Hide()   -- (the secure part is hidden by its state driver)
		return
	elseif event == "PLAYER_REGEN_ENABLED" then
		QuietInCombat(false)
		SeePlates()
		Forget()
		LookSoon(0.5)
		return
	elseif event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
		Forget()
		if event == "PLAYER_ENTERING_WORLD" then wipe(plates) end
	elseif event == "PLAYER_TARGET_CHANGED" then
		Forget("target")
	elseif event == "PLAYER_FOCUS_CHANGED" then
		Forget("focus")
	elseif event == "SPELLS_CHANGED" then
		blessingNames = nil
	elseif event == "PLAYER_STARTED_MOVING" then
		moving = true
	elseif event == "PLAYER_STOPPED_MOVING" then
		moving = false
	end
	reachLeft = REACH_LOOKS
	-- (The chatty ones, a mana tick, a mouseover, a range flip, a nameplate: half a second, so a stream
	-- of them is two looks a second at most.)
	LookSoon(SLOW_WORD[event] and 0.5 or nil)
end

local function Build()
	frame = CreateFrame("Frame", "DaylightEssentialsBuffManners", UIParent)
	frame:SetSize(W, H)
	frame:SetFrameStrata("MEDIUM")
	frame:SetClampedToScreen(true)
	body = CreateFrame("Frame", nil, frame)
	body:SetSize(W, H)
	body:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	body:Hide()
	-- The rows, each H high: icon, then the buff over who and why (placed by LayRows).
	for i = 1, MAX_ROWS do
		local r = {}
		r.iconEdge = body:CreateTexture(nil, "ARTWORK", nil, 1)
		r.iconEdge:SetSize(ICON + 2, ICON + 2)
		r.iconEdge:SetColorTexture(0, 0, 0, 1)
		r.icon = body:CreateTexture(nil, "ARTWORK", nil, 2)
		r.icon:SetSize(ICON, ICON)
		r.icon:SetPoint("CENTER", r.iconEdge, "CENTER", 0, 0)
		r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		r.title = API.Text(body, "body", "LEFT")
		r.title:SetPoint("BOTTOMLEFT", r.iconEdge, "RIGHT", GAP - 1, 1)
		r.sub = API.Text(body, "small", "LEFT")
		r.sub:SetPoint("TOPLEFT", r.iconEdge, "RIGHT", GAP - 1, -1)
		rows[i] = r
	end
	LayRows()

	-- The secure part: hidden in every fight by its state driver; shown, placed and given its macros
	-- out of a fight only. One secure button per row, all made here (never in a fight); the first
	-- keeps the name the key binding clicks (Bindings.xml).
	holder = CreateFrame("Frame", "DaylightEssentialsBuffMannersHolder", UIParent, "SecureHandlerStateTemplate")
	holder:SetSize(W, H)
	RegisterStateDriver(holder, "visibility", "[combat] hide; show")
	for i = 1, MAX_ROWS do
		local b = CreateFrame("Button", "DaylightEssentialsBuffMannersButton" .. (i == 1 and "" or i), holder,
			"SecureActionButtonTemplate")
		b.row = i
		b:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -(i - 1) * H)
		b:SetSize(W, H)
		-- Both: the template itself acts on the one the game's "cast on key down" choice says.
		b:RegisterForClicks("AnyUp", "AnyDown")
		-- "*": the left click whatever is held with it (Shift+click, or a key like Shift+B).
		b:SetAttribute("*type1", "macro")
		local hl = b:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints()
		hl:SetColorTexture(1, 1, 1, 0.08)
		b:Hide()
		b:HookScript("OnClick", function(self, which, down)
			local o = offers[self.row]
			if which == "RightButton" then
				if not down then Menu(self, o) end
				return
			end
			-- (The template acts on the press or on the release, as the game's "cast on key down"
			-- says: the other of the two only looks again, later, as before.)
			local acted = (_G.GetCVarBool and _G.GetCVarBool("ActionButtonUseKeyDown")) == (down and true or false)
			if o and o.guid and not o.blank and acted then
				tried[o.guid] = GetTime()
				buffedBy[o.guid] = nil
				-- (Given: the prompt goes at once, on the next frame, not 0.4 s later.)
				C_Timer.After(0, Look)
				return
			end
			LookSoon(0.4)
		end)
		b:SetScript("OnEnter", function(self)
			hovered[self.row] = true
			ns.Host.Tip(self, L["Buff Manners"], self.row == 1 and L["Click or key: give the buff. Right-click: Not Now, Never Offer."]
				or L["Click: give the buff. Right-click: Not Now, Never Offer."], nil, "ANCHOR_TOP")
		end)
		b:SetScript("OnLeave", function(self)
			hovered[self.row] = nil
			GameTooltip:Hide()
			-- (The rows held for the pointer go back to their order.)
			LookSoon(0.3)
		end)
		buttons[i] = b
	end

	-- Buff Manners: Choose a Row (Key Bindings): the D-pad steps every row, A gives that row's
	-- buff, Y opens its menu, B backs out. A child of the secure part, so choosing ends as a fight
	-- hides it.
	chooser = ns.Choose.New({
		name = "DaylightEssentialsBuffMannersChoose",
		parent = holder,
		aWord = L["Give Buff"],
		place = function(ring, i)
			local b = buttons[i]
			if not b or not b:IsVisible() then return false end
			ring:SetPoint("TOPLEFT", b, "TOPLEFT", -2, 2)
			ring:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 2, -2)
		end,
		under = function() return body end,
		rowFrame = function(i) return buttons[i] end,
		menu = function(i) return MenuItems(offers[i]) end,
		who = function(i)
			local o = offers[i]
			return o and not o.blank and ((o.guid or o.name or "") .. ":" .. tostring(o.reason)) or nil
		end,
	})

	frame:SetPoint(unpack(DEFAULT))
	ns.me.RegisterMover(frame, KEY, L["Buff Prompt"], DEFAULT)
	-- Comes up with DaylightUI's fade-in on login and /reload (the inner box: the frame's own alpha is left alone).
	ns.FadeIn(KEY, function() return { body } end)
	ns.me.RegisterTestPart(KEY, L["Buff Prompt"])
	-- When the prompt is moved (a profile, the mover), the secure part follows it.
	hooksecurefunc(frame, "SetPoint", function() LookSoon() end)
	ns.me.RegisterCommand("manners", Command, ns.Bars(L["manners never|allow|list Name, manners line Words: Buff Manners"]))
	-- Its own command too, with no "/dui" in front (the /dui one stays for macros made before).
	_G.SLASH_GLOWEYMANNERS1 = "/manners"
	_G.SlashCmdList.GLOWEYMANNERS = function(msg) Command(msg or "") end

	frame:SetScript("OnEvent", OnEvent)
end

local function Listen(on)
	for _, e in ipairs(EVENTS) do
		if on then pcall(frame.RegisterEvent, frame, e) else pcall(frame.UnregisterEvent, frame, e) end
	end
	if class == "WARLOCK" then
		for _, e in ipairs(WARLOCK_EVENTS) do
			if on then pcall(frame.RegisterEvent, frame, e) else pcall(frame.UnregisterEvent, frame, e) end
		end
		moving = on and _G.IsPlayerMoving and _G.IsPlayerMoving() and true or false
	end
	if not on then
		wipe(plates)
		Forget()
	else
		-- Nameplates already up (a /reload, the part switched on).
		SeePlates()
		-- (Switched on in a fight: the buffs and nameplates wait for its end.)
		if InCombatLockdown() then QuietInCombat(true) end
	end
	-- (On: the next look decides whether anything waits. Off: nothing runs.)
	if not on then Rest() end
end

-- "Not Now" on a key too (Key Bindings, AddOns), so the offer can be turned down without a
-- right-click: a controller's button. The prompt sits on the screen like the rest of the HUD, so a
-- controller's cursor never goes to it (that would hold the D-pad and face buttons while it shows):
-- both answers are keys instead. Not a secure button: it only puts the offer off.
local notNowKey = CreateFrame("Button", "DaylightEssentialsBuffMannersNotNow", UIParent)
notNowKey:Hide()
notNowKey:SetScript("OnClick", function() NotNow(offers[1]) end)
-- Never Offer for the top row's player, the same way (your own rebuff has none: nothing happens).
local neverKey = CreateFrame("Button", "DaylightEssentialsBuffMannersNever", UIParent)
neverKey:Hide()
neverKey:SetScript("OnClick", function() NeverOffer(offers[1]) end)

-- The key bindings' words (Key Bindings, AddOns).
_G.BINDING_HEADER_DAYLIGHTESSENTIALS = "Glowey's Essentials"
_G["BINDING_NAME_CLICK DaylightEssentialsBuffMannersButton:LeftButton"] = L["Buff Manners: Give the Offered Buff"]
_G["BINDING_NAME_CLICK DaylightEssentialsBuffMannersNotNow:LeftButton"] = L["Buff Manners: Not Now"]
_G["BINDING_NAME_CLICK DaylightEssentialsBuffMannersNever:LeftButton"] = L["Buff Manners: Never Offer"]
_G["BINDING_NAME_CLICK DaylightEssentialsBuffMannersChoose:LeftButton"] = L["Buff Manners: Choose a Row"]

function P.Login()
	local _, token = UnitClass("player")
	class = token
	Build()
	Listen(G("enabled"))
	LookSoon(1)
	-- (The pick as it stands: what's still to give back, or to turn off on this character's class.)
	SyncDui()
	C_Timer.After(12, AskSelfBy)
end

function P.Setting(path)
	if path == KEY .. ".selfBy" then ApplySelfBy(G("selfBy"))
	elseif path == KEY .. ".selfTopUp" then SelfTopUpChanged()
	elseif path == KEY .. ".enabled" or path == "" then SyncDui() end
	if not frame then return end
	-- (Rows Grow: laid again, and the box and its buttons with them.)
	if laidUp ~= nil and laidUp ~= Up() then
		LayRows()
		sizedAs, shownAs, placedAs = nil, nil, nil
	end
	Listen(G("enabled"))
	Forget()
	LookSoon()
end

function P.Style()
	-- The look changed: everything painted and skinned again.
	shownAs, sizedAs = nil, nil
	if frame and offers[1] then LookSoon() end
end

function P.Preview()
	if frame then LookSoon() end
end
