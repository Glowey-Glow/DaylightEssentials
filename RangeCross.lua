-- Range Cross: a small cross (or dot) near the middle of the screen, over your character, in one
-- color while your target is in reach of a chosen spell and another while it's out of reach. It can
-- hide while in range, and show only in a fight. Move it with /dui unlock.
--
-- Which spell: Auto takes the first of your class's usual spells (below) found on an action bar,
-- or pick one. The spell must sit on a shown action bar: the range is the game's own answer for
-- that action slot. Slots on a shown button (the game's or Daylight UI's) come first; a slot only
-- on a hidden bar, another page or another form is asked too, and the first answer counts. With no
-- slot holding it, the mark stays hidden and the page says to put the spell on a bar.
--
-- How it knows, with no polling:
--   * ACTION_RANGE_CHECK_UPDATE (slot, inRange, checksRange) for those slots. The game sends it only
--     for slots on its own SHOWN buttons: a button registers its slot as it shows and lets go as it
--     hides (Forever's Blizzard_ActionBar/Shared/ActionButton.lua :1180-1195 OnShow / OnHide ->
--     RegisterActionBarButtonCheckFrames :965-972 -> ActionBarButtonRangeCheckFrameMixin
--     :395-412, which turns the slot's check on and off).
--   * The slots found again when the bars move under them: a page change, a form or stance change,
--     a bonus bar (ACTIONBAR_PAGE_CHANGED, UPDATE_SHAPESHIFT_FORM, UPDATE_BONUS_ACTIONBAR), a new
--     action in a slot or new spells.
--   * With Daylight UI's action bars (the game's buttons hidden, so no such event), Daylight UI's
--     own repaint of the button holding that slot (me.Paint "actionbutton", API 1.5: it repaints
--     a button when it goes in or out of range, DaylightUI_ActionBars Buttons.lua :488-516). Only
--     a trigger: the answer is read from the game.
--   * A bar shown or hidden later with nothing else changing: an OnShow / OnHide hook on each
--     button holding the spell (added outside a fight only) finds the slots again.
--   * C_ActionBar.IsActionInRange(slot) once on each target change.
--   * A spell only on a hidden bar (no shown button: no event, no repaint): read again when the
--     player starts or stops moving (PLAYER_STARTED_MOVING / PLAYER_STOPPED_MOVING), registered
--     only while that is so, Range Cross is on and there is a target. Two reads per walk, no
--     polling. The limit, named on the page: a target moving while the player stands still isn't
--     followed until the next target change or stop.
-- Never calls C_ActionBar.EnableActionRangeCheck or C_Spell.EnableSpellRangeCheck: turning range
-- checks on from addon code unbalances a count inside the client that survives a /reload and
-- later crashes it (Daylight UI found this: DaylightUI_ActionBars Buttons.lua :435-438).
-- Secret values: Forever's docs mark neither IsActionInRange's return nor the event's payload
-- secret (ActionBarFrameDocumentation.lua). If one ever comes secret, the mark is drawn from it
-- without comparing (SetVertexColorFromBoolean / SetAlphaFromBoolean, SimpleRegionAPI docs).

-- luacheck: read globals GetActionInfo HasAction C_ActionBar
local _, ns = ...
if ns.off then return end

local L = ns.L

local API = ns.API
local KEY = "range"
local G = ns.Reader(KEY)
local Safe = ns.Safe

local P = ns.Part({ key = KEY, label = L["Range Cross"] })

P.defaults = {
	-- 1.18.2: "on" is the switch (new parts start off); "enabled" was the 1.18.0-1.18.1 switch, kept
	-- at its old default with no row, only as the record Options.lua NewPartsOff reads.
	on = false,
	enabled = true,
	spell = "auto",
	shape = "cross",
	size = 22,
	inColor = { 0.3, 0.9, 0.4 },
	outColor = { 1, 0.25, 0.25 },
	hideInRange = false,
	combatOnly = false,
}

-- Each class's usual spells, first rank (matched on the bars by name, so any rank counts). From the
-- client's Spell tables: Heroic Strike 78, Charge 100, Sinister Strike 1752, Throw 2764, Judgement
-- 20271, Auto Shot 75, Arcane Shot 3044, Raptor Strike 2973, Fireball 133, Frostbolt 116, Shadow
-- Bolt 686, Smite 585, Wrath 5176, Claw 1082, Lightning Bolt 403, Earth
-- Shock 8042, Shoot (wands) 5019.
local CLASS_SPELLS = {
	WARRIOR = { 78, 100 },
	ROGUE = { 1752, 2764 },
	PALADIN = { 20271 },
	HUNTER = { 75, 3044, 2973 },
	MAGE = { 133, 116, 5019 },
	WARLOCK = { 686, 5019 },
	PRIEST = { 585, 5019 },
	DRUID = { 5176, 1082 },
	SHAMAN = { 403, 8042 },
}
P.CLASS_SPELLS = CLASS_SPELLS
local LAST_SLOT = 180   -- (every action slot the game has: 15 bars of 12)

local class
local frame, body, mark, bars, dot   -- (body: Daylight UI's fade owns its alpha; mark: the cross's own)
local DEFAULT = { "CENTER", UIParent, "CENTER", 0, -40 }
local slots, slotList, watched = {}, {}, nil   -- the slots holding the spell; the spell's name
local hiddenOnly = false   -- the watched spell is on no shown button (only on a hidden bar)
local painter

local function SpellName(id)
	local get = C_Spell and C_Spell.GetSpellName
	if type(get) ~= "function" then return nil end
	local ok, name = pcall(get, id)
	if ok and Safe(name) and type(name) == "string" and name ~= "" then return name end
	return nil
end

-- The class's spells for the dropdown: "auto" first, then each by its name in the game's language.
local function Choices()
	local values, order = { auto = L["Auto"] }, { "auto" }
	for _, id in ipairs(CLASS_SPELLS[class or select(2, UnitClass("player"))] or {}) do
		local name = SpellName(id)
		if name then
			values[tostring(id)] = name
			order[#order + 1] = tostring(id)
		end
	end
	return values, order
end

-- The game's action buttons, bar by bar (ActionButtonUtil.ActionBarButtonNames, Forever's
-- Blizzard_ActionBar/Shared/ActionButtonUtil.lua :31-40).
local GAME_BARS = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarLeftButton",
	"MultiBarRightButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button" }

local function Visible(f)
	if type(f) ~= "table" or type(f.IsVisible) ~= "function" then return false end
	local ok, on = pcall(f.IsVisible, f)
	return ok and Safe(on) and on == true
end

-- Every action button with its slot: the game's own (each button's .action), and Daylight UI's
-- (API.Frames("actionbutton") with API.ButtonInfo's slot, API 1.5). fn(button, slot).
local function EachButton(fn)
	local names = type(_G.ActionButtonUtil) == "table" and type(_G.ActionButtonUtil.ActionBarButtonNames) == "table"
		and _G.ActionButtonUtil.ActionBarButtonNames or GAME_BARS
	for _, prefix in ipairs(names) do
		for i = 1, 12 do
			local b = _G[prefix .. i]
			local slot = type(b) == "table" and rawget(b, "action")
			if Safe(slot) and type(slot) == "number" then fn(b, slot) end
		end
	end
	if not ns.standalone and type(API.Frames) == "function" and type(API.ButtonInfo) == "function" then
		pcall(function()
			for f in API.Frames("actionbutton") do
				local info = API.ButtonInfo(f)
				local slot = type(info) == "table" and info.slot
				if Safe(slot) and type(slot) == "number" then fn(f, slot) end
			end
		end)
	end
end

-- The slots on a shown button now.
function P.ShownSlots()
	local shown = {}
	EachButton(function(b, slot) if Visible(b) then shown[slot] = true end end)
	return shown
end

-- Every action slot holding a spell of this name ({ [slot] = true }, and in order: slots on a
-- shown button first).
local function SlotsOf(name)
	local found, list = {}, {}
	if not name or type(GetActionInfo) ~= "function" then return found, list end
	local onShown, hidden = {}, {}
	local shown
	for slot = 1, LAST_SLOT do
		local okHas, has = pcall(HasAction, slot)
		if okHas and has then
			local ok, kind, id = pcall(GetActionInfo, slot)
			if ok and kind == "spell" and Safe(id) and type(id) == "number" and SpellName(id) == name then
				shown = shown or P.ShownSlots()
				found[slot] = true
				if shown[slot] then onShown[#onShown + 1] = slot else hidden[#hidden + 1] = slot end
			end
		end
	end
	for _, slot in ipairs(onShown) do list[#list + 1] = slot end
	for _, slot in ipairs(hidden) do list[#list + 1] = slot end
	return found, list, #onShown
end

-- A bar shown or hidden later, with no slot, page or form change, sends none of the events below:
-- each button holding a watched slot gets an OnShow / OnHide hook (the client runs them on a
-- button when its bar shows or hides too: the game's own range check rides on them, Forever's
-- Blizzard_ActionBar/Shared/ActionButton.lua :1180-1195), which finds the slots again. Once per
-- button, never in a fight (action buttons are protected): then it waits for the fight's end.
local hooked = setmetatable({}, { __mode = "k" })
local hookLater = false
local Toggled   -- (below: finds the slots again, soon)
local listening = false
local function HookButtons(found)
	if not listening or next(found) == nil then return end
	EachButton(function(b, slot)
		if not found[slot] or hooked[b] or type(b.HookScript) ~= "function" then return end
		if InCombatLockdown() then hookLater = true return end
		hooked[b] = true
		pcall(b.HookScript, b, "OnShow", function() Toggled() end)
		pcall(b.HookScript, b, "OnHide", function() Toggled() end)
	end)
end

-- Finds the slots again (a bar change, a new spell).
function P.Find()
	slots, slotList, watched, hiddenOnly = {}, {}, nil, false
	local pick = G("spell")
	local ids = {}
	if pick and pick ~= "auto" and tonumber(pick) then
		ids[1] = tonumber(pick)
	else
		for _, id in ipairs(CLASS_SPELLS[class] or {}) do ids[#ids + 1] = id end
	end
	for _, id in ipairs(ids) do
		local name = SpellName(id)
		local found, list, onShown = SlotsOf(name)
		if #list > 0 then
			slots, slotList, watched, hiddenOnly = found, list, name, onShown == 0
			HookButtons(found)
			return
		end
	end
	-- (Nothing on a bar: the page names the spell to put there.)
	watched = nil
end

-- Whether the watched spell is on a shown button (or nothing is watched): the page's two lines on
-- a hidden bar's limit are hidden then.
local function NotHiddenOnly() return not (watched and hiddenOnly) end

-- What the page says about the slot: watched, or what to put on a bar.
function P.Status()
	if watched and hiddenOnly then
		return L["Watching %s on a hidden bar."]:format(ns.Pop(watched))
	elseif watched then
		return L["Watching %s (action slot %d)."]:format(ns.Pop(watched), slotList[1] or 0)
	end
	local pick = G("spell")
	local id = tonumber(pick) or (CLASS_SPELLS[class or select(2, UnitClass("player"))] or {})[1]
	local name = id and SpellName(id)
	if name then return L["Put %s on an action bar to use it."]:format(ns.Pop(name)) end
	return L["Put a spell with a range on an action bar."]
end

local function Color(key)
	local c = G(key)
	if type(c) ~= "table" then c = P.defaults[key] end
	return c[1] or 1, c[2] or 1, c[3] or 1, c[4] or 1
end

local function Textures()
	if G("shape") == "dot" then return { dot } end
	return bars
end

-- Shape and size.
local function Layout()
	if not frame then return end
	local size = G("size")
	if type(size) ~= "number" or size < 6 or size > 96 then size = 22 end
	frame:SetSize(size, size)
	body:SetSize(size, size)
	mark:SetSize(size, size)
	local thick = math.max(2, math.floor(size / 7 + 0.5))
	bars[1]:ClearAllPoints()
	bars[1]:SetPoint("CENTER", mark, "CENTER", 0, 0)
	bars[1]:SetSize(size, thick)
	bars[2]:ClearAllPoints()
	bars[2]:SetPoint("CENTER", mark, "CENTER", 0, 0)
	bars[2]:SetSize(thick, size)
	dot:SetSize(size * 0.6, size * 0.6)
	local isDot = G("shape") == "dot"
	dot:SetShown(isDot)
	bars[1]:SetShown(not isDot)
	bars[2]:SetShown(not isDot)
end

-- Draws one answer: in range, out of range, nil (can't tell: hidden), or a secret boolean (drawn
-- from it without comparing).
function P.Draw(inRange)
	if not frame then return end
	if not G("on") then frame:Hide() return end
	if ns.Previewing(KEY) then
		inRange = false
	elseif not watched or (G("combatOnly") and not UnitAffectingCombat("player")) then
		frame:Hide()
		return
	end
	if not Safe(inRange) then
		local ir, ig, ib, ia = Color("inColor")
		local orr, og, ob, oa = Color("outColor")
		local inC, outC = CreateColor(ir, ig, ib, ia), CreateColor(orr, og, ob, oa)
		for _, t in ipairs(Textures()) do
			if t.SetVertexColorFromBoolean then t:SetVertexColorFromBoolean(inRange, inC, outC) end
		end
		if mark.SetAlphaFromBoolean then mark:SetAlphaFromBoolean(inRange, G("hideInRange") and 0 or 1, 1) end
		frame:Show()
		return
	end
	if inRange == nil or (inRange == true and G("hideInRange")) then
		frame:Hide()
		return
	end
	local r, g, b, a = Color(inRange and "inColor" or "outColor")
	for _, t in ipairs(Textures()) do t:SetVertexColor(r, g, b, a) end
	mark:SetAlpha(1)
	frame:Show()
end

-- The game's answer now: each slot holding the spell asked in order (shown buttons first), the
-- first answer that isn't nil counts (a secret one counts as an answer).
function P.Read()
	if not slotList[1] or not UnitExists("target") then return nil end
	local ask = (C_ActionBar and C_ActionBar.IsActionInRange) or _G.IsActionInRange
	if type(ask) ~= "function" then return nil end
	for _, slot in ipairs(slotList) do
		local ok, v = pcall(ask, slot)
		if ok and (not Safe(v) or v ~= nil) then return v end
	end
	return nil
end

local function Update() P.Draw(P.Read()) end
P.Update = Update

-- Daylight UI repainted a button: when it's the watched slot, the answer is read again.
local function Painted(_, _, info)
	if type(info) == "table" and info.slot and slots[info.slot] then Update() end
end

local function Paint(on)
	on = on and not ns.standalone and watched ~= nil
	if on and not painter and type(ns.me.Paint) == "function" then
		local ok, handle = pcall(ns.me.Paint, "actionbutton", Painted)
		if ok and type(handle) == "table" then painter = handle end
	elseif not on and painter then
		if type(API.Off) == "function" then pcall(API.Off, painter) end
		painter = nil
	end
end

-- The two movement events, only while the watched spell is on a hidden bar alone, Range Cross is on
-- and there is a target: the one case with no other trigger.
local MOVING = { "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING" }
local moving = false
local function Moving()
	local on = listening and hiddenOnly and watched ~= nil and UnitExists("target") and true or false
	if not frame or on == moving then return end
	moving = on
	for _, e in ipairs(MOVING) do
		if on then pcall(frame.RegisterEvent, frame, e) else pcall(frame.UnregisterEvent, frame, e) end
	end
end
P.Moving = function() return moving end

local finding = false
local function FindSoon()
	if finding then return end
	finding = true
	C_Timer.After(0.2, function()
		finding = false
		P.Find()
		Paint(G("on"))
		Moving()
		Update()
	end)
end

-- (A watched button shown or hidden, while Range Cross is on: found again now, so the next target
-- change or stop already reads the new state. Read-only, so safe in a fight.)
Toggled = function()
	if not listening then return end
	P.Find()
	Paint(G("on"))
	Moving()
	Update()
end

local EVENTS = { "ACTION_RANGE_CHECK_UPDATE", "PLAYER_TARGET_CHANGED", "ACTIONBAR_SLOT_CHANGED",
	"SPELLS_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
	"ACTIONBAR_PAGE_CHANGED", "UPDATE_SHAPESHIFT_FORM", "UPDATE_BONUS_ACTIONBAR" }
-- (The events after which the slots are found again.)
local REFIND = { ACTIONBAR_SLOT_CHANGED = true, SPELLS_CHANGED = true, PLAYER_ENTERING_WORLD = true,
	ACTIONBAR_PAGE_CHANGED = true, UPDATE_SHAPESHIFT_FORM = true, UPDATE_BONUS_ACTIONBAR = true }

local function OnEvent(_, event, a, b, c)
	if event == "ACTION_RANGE_CHECK_UPDATE" then
		if not slots[a] then return end
		-- (checksRange false: no answer, as with no target.)
		if Safe(c) and c == false then return P.Draw(nil) end
		return P.Draw(b)
	elseif REFIND[event] then
		return FindSoon()
	elseif event == "PLAYER_TARGET_CHANGED" then
		Moving()
	elseif event == "PLAYER_REGEN_ENABLED" and hookLater then
		hookLater = false
		return FindSoon()
	end
	Update()
end

local function Listen()
	local on = G("on") and true or false
	if not frame or on == listening then return Moving() end
	listening = on
	for _, e in ipairs(EVENTS) do
		if on then pcall(frame.RegisterEvent, frame, e) else pcall(frame.UnregisterEvent, frame, e) end
	end
	Paint(on)
	Moving()
end

local function Build()
	if frame then return end
	frame = CreateFrame("Frame", "DaylightEssentialsRangeCross", UIParent)
	frame:SetFrameStrata("MEDIUM")
	frame:SetClampedToScreen(true)
	frame:Hide()
	body = CreateFrame("Frame", nil, frame)
	body:SetPoint("CENTER", frame, "CENTER", 0, 0)
	-- (The cross's own alpha, Hide While in Range's on a secret answer, on a holder inside the body:
	-- Daylight UI's fade drives the body's.)
	mark = CreateFrame("Frame", nil, body)
	mark:SetPoint("CENTER", body, "CENTER", 0, 0)
	bars = {}
	for i = 1, 2 do
		local t = mark:CreateTexture(nil, "ARTWORK")
		t:SetTexture("Interface\\Buttons\\WHITE8X8")
		bars[i] = t
	end
	dot = mark:CreateTexture(nil, "ARTWORK")
	-- (The game's round mask art, used where it is: a white disc.)
	dot:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
	dot:SetPoint("CENTER", mark, "CENTER", 0, 0)
	Layout()
	frame:SetPoint(unpack(DEFAULT))
	ns.me.RegisterMover(frame, KEY, L["Range Cross"], DEFAULT)
	ns.FadeIn(KEY, function() return { body } end)
	frame:SetScript("OnEvent", OnEvent)
	Listen()
end

function P.Login()
	local _, token = UnitClass("player")
	class = token
	ns.me.RegisterTestPart(KEY, L["Range Cross"])
	Build()
	P.Find()
	Paint(G("on"))
	Moving()
	Update()
end

function P.Setting(path)
	if not frame then return end
	Listen()
	Layout()
	if path == KEY .. ".spell" or path == KEY .. ".on" or path == "" then
		P.Find()
		Paint(G("on"))
		Moving()
	end
	Update()
end

function P.Preview()
	if frame then
		Layout()
		Update()
	end
end

local function Off(get) return get(KEY .. ".on") ~= true end

local spellRow = { key = KEY .. ".spell", label = L["Range Spell"], disabled = Off,
	desc = L["Auto: the first class spell found on a bar."] }
spellRow.type = "dropdown"
if ns.standalone then
	spellRow.values = function() return (Choices()) end
	spellRow.order = function() return select(2, Choices()) end
else
	spellRow.choices = Choices
end

P.page = { id = KEY, label = L["Range Cross"],
	desc = L["A mark at the character: target in or out of a spell's range."],
	groups = {
		{ label = L["Range Cross"], items = {
			{ type = "toggle", key = KEY .. ".on", label = L["On"] },
			spellRow,
			{ type = "text", label = function() return P.Status() end },
			-- (The limit of a spell on a hidden bar alone: only while it is.)
			{ type = "text", label = L["Updates on target change and when starting or stopping moving."], hidden = NotHiddenOnly },
			{ type = "text", label = L["A target moving while the player stands still isn't followed."], hidden = NotHiddenOnly },
			{ type = "toggle", key = KEY .. ".hideInRange", label = L["Hide While in Range"], disabled = Off },
			{ type = "toggle", key = KEY .. ".combatOnly", label = L["Only in a Fight"], disabled = Off },
		} },
		{ label = L["Look"], items = {
			{ type = "dropdown", key = KEY .. ".shape", label = L["Shape"], disabled = Off,
			  values = { cross = L["Cross"], dot = L["Dot"] }, order = { "cross", "dot" } },
			{ type = "slider", key = KEY .. ".size", label = L["Size"], min = 8, max = 64, step = 1, unit = "px",
			  disabled = Off },
			{ type = "color", key = KEY .. ".inColor", label = L["In Range"], disabled = Off },
			{ type = "color", key = KEY .. ".outColor", label = L["Out of Range"], disabled = Off },
		} },
	} }
