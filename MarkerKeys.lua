-- Marker Keys: three keys for world and target markers, working in a fight too. Each is set on its
-- page (a row per key, below) or in the game's Key Bindings (AddOns, Glowey's Essentials): the same binding.
--   * Next World Marker: drops the next world marker of your order at the mouse pointer.
--   * Clear World Markers: takes every world marker away (the order starts over).
--   * Focus and Mark: focuses the unit under the mouse (else your target) and puts your pick of
--     target marker on it (never toggles it off).
-- World markers and target markers in a raid need the group's leader or an assist (the game's rule).
--
-- Secure, like Halo: each key is bound to its own secure button (SecureActionButtonTemplate), so
-- it works in a fight. The buttons run the game's own commands as button macro text (never an
-- account or character macro): "/wm [@cursor] N" (SLASH_WORLD_MARKER, ChatFrameBase
-- SlashCommands.lua :823: PlaceRaidMarker(N, "cursor")), the secure "worldmarker" action with
-- "clear" (SecureTemplates.lua :605-620: ClearRaidMarker() clears all), and "/focus" plus
-- "/tm [...] !N" (SlashCommands.lua :1451-1463: "!" keeps a marker already there). Stepping the
-- order happens in a pre-click snippet (SecureHandlerWrapScript) in the game's secure sandbox: it
-- picks the next marker and writes the macro text. The order and the focus marker are written
-- out of a fight only (a change in a fight waits for its end).
-- What it costs: nothing until a key is pressed. Events: the one that applies a change, and while
-- on, UPDATE_BINDINGS (the rows redrawn only when one of the three keys changed; off, it isn't
-- heard, and turning it on draws the rows once).

local _, ns = ...
if ns.off then return end

local L = ns.L

local KEY = "markers"
local G = ns.Reader(KEY)

local P = ns.Part({ key = KEY, label = L["Marker Keys"] })

local STEPS = 8
-- 1.19.0: "on" is the switch (new parts start off); "enabled" was the 1.18.0-1.18.1 switch, kept at
-- its old default with no row, only as the record Options.lua NewPartsOff reads.
P.defaults = { on = false, enabled = true, focusMark = "8" }
-- (The game's order: Blue, Green, Purple, Red, Yellow, Orange, Silver, White; WORLD_MARKER1-8.)
for i = 1, STEPS do P.defaults["step" .. i] = tostring(i) end

local NEXT, CLEAR, FOCUS = "DaylightEssentialsMarkerNext", "DaylightEssentialsMarkerClear", "DaylightEssentialsMarkerFocus"

-- The world markers' colors and icons (the game's WORLD_MARKER1-8 lines name them; each shows
-- the target-marker icon of its color).
local WORLD = {
	{ L["Blue"], 6 }, { L["Green"], 4 }, { L["Purple"], 3 }, { L["Red"], 7 },
	{ L["Yellow"], 1 }, { L["Orange"], 2 }, { L["Silver"], 5 }, { L["White"], 8 },
}
local function Icon(i) return "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_" .. i .. ":14:14|t " end

local stepValues, stepOrder = { none = L["None"] }, { "none" }
for i, w in ipairs(WORLD) do
	stepValues[tostring(i)] = Icon(w[2]) .. w[1]
	stepOrder[#stepOrder + 1] = tostring(i)
end
local markValues, markOrder = {}, {}
for i = 1, 8 do
	local name = _G["RAID_TARGET_" .. i]
	markValues[tostring(i)] = Icon(i) .. (type(name) == "string" and name or tostring(i))
	markOrder[#markOrder + 1] = tostring(i)
end

-- The order as set: each step's marker, None and repeats left out.
function P.Order()
	local out, seen = {}, {}
	for i = 1, STEPS do
		local m = tonumber(G("step" .. i))
		if m and m >= 1 and m <= 8 and not seen[m] then
			seen[m] = true
			out[#out + 1] = m
		end
	end
	return out
end

-- On a key going down: the next marker of the order, as the macro text; a key coming up does
-- nothing (the action fires on the press: useOnKeyDown).
local NEXT_SNIPPET = [=[
	if not down then return false end
	local n = self:GetAttribute("count") or 0
	if n == 0 then return false end
	local at = (self:GetAttribute("at") or 0) % n + 1
	self:SetAttribute("at", at)
	self:SetAttribute("macrotext", "/wm [@cursor] " .. (self:GetAttribute("m" .. at) or 1))
]=]
-- Clearing starts the order over.
local CLEAR_SNIPPET = [=[
	if not down then return false end
	local nxt = self:GetFrameRef("next")
	if nxt then nxt:SetAttribute("at", 0) end
]=]

local buttons = {}

local function Make(name, template)
	local b = CreateFrame("Button", name, UIParent, template or "SecureActionButtonTemplate,SecureHandlerBaseTemplate")
	b:RegisterForClicks("AnyDown", "AnyUp")
	b:SetAttribute("useOnKeyDown", true)
	b:Hide()   -- (a click binding still reaches a hidden button)
	return b
end

local function Build()
	if buttons.next then return end
	buttons.next = Make(NEXT)
	buttons.next:SetAttribute("type", "macro")
	buttons.next:SetAttribute("count", 0)
	SecureHandlerWrapScript(buttons.next, "OnClick", buttons.next, NEXT_SNIPPET)
	buttons.clear = Make(CLEAR)
	buttons.clear:SetAttribute("type", "worldmarker")
	buttons.clear:SetAttribute("action", "clear")
	SecureHandlerSetFrameRef(buttons.clear, "next", buttons.next)
	SecureHandlerWrapScript(buttons.clear, "OnClick", buttons.clear, CLEAR_SNIPPET)
	buttons.focus = Make(FOCUS, "SecureActionButtonTemplate")
	buttons.focus:SetAttribute("type", "macro")
end

-- The focus key's macro text for a marker (1-8).
function P.FocusText(mark)
	return "/focus [@mouseover,exists,nodead][]\n/tm [@mouseover,exists,nodead][] !" .. tostring(mark)
end

-- Writes the order and the focus marker onto the buttons (out of a fight; in one, at its end).
-- Off: the buttons hold nothing, so the keys do nothing.
function P.Apply()
	ns.Host.AfterFight(function()
		Build()
		local on = G("on") == true
		local order = on and P.Order() or {}
		local b = buttons.next
		b:SetAttribute("count", #order)
		b:SetAttribute("at", 0)
		for i = 1, STEPS do b:SetAttribute("m" .. i, order[i]) end
		b:SetAttribute("macrotext", nil)
		buttons.clear:SetAttribute("type", on and "worldmarker" or nil)
		local mark = tonumber(G("focusMark")) or 8
		if mark < 1 or mark > 8 then mark = 8 end
		buttons.focus:SetAttribute("macrotext", on and P.FocusText(mark) or nil)
	end, "markers")
end

-- ---------------------------------------------------------------------------------------------
-- Setting the keys on the page. Each key's row is a button row showing the key bound now (as
-- Fishing's Set Fishing Key row, DaylightFishing Core.lua); a click opens a small box that takes
-- the next key pressed (the box of Fishing's and Halo's keys: Escape cancels, Clear removes it, a
-- controller's buttons count, the D-pad works it). The key goes into the game's own bindings, the
-- very ones Key Bindings > AddOns shows, the way the game's Key Bindings window binds
-- (Blizzard_Settings_Shared/Blizzard_Keybindings.lua KeybindListener:ProcessInput :76-146: the
-- chord from Alt/Ctrl/Shift/Meta held, BindingUtil.lua :116; the key taken from any other action;
-- the primary key replaced and a second one kept; then SaveBindings(GetCurrentBindingSet())).
-- Out of a fight only.
-- ---------------------------------------------------------------------------------------------

-- (Another part's key uses the same rows and box: ns.KeyBinds.Add, below. Its entry names its part
-- for the chat lines and its window's look, and says when UPDATE_BINDINGS is worth hearing.)
local ACTIONS = { { id = NEXT, label = L["Next World Marker"] }, { id = CLEAR, label = L["Clear World Markers"] },
	{ id = FOCUS, label = L["Focus and Mark"] } }
local function Command(name) return "CLICK " .. name .. ":LeftButton" end
local function ActionOf(name)
	for _, a in ipairs(ACTIONS) do if a.id == name then return a end end
	return nil
end
local function LabelOf(name)
	local a = ActionOf(name)
	return a and a.label or name
end

-- A chat line, headed by the part the key belongs to (Marker Keys for its own three).
local function Say(text, name)
	local a = name and ActionOf(name)
	local chat = _G.DEFAULT_CHAT_FRAME
	if chat and chat.AddMessage then
		chat:AddMessage(L["%s: %s"]:format("|cff73a0ff" .. (a and a.part or L["Marker Keys"]) .. "|r", text))
	end
end

-- A key as the game names it ("Shift-F", "Mouse Button 4").
local function KeyText(key)
	if type(key) ~= "string" or key == "" then return nil end
	if type(GetBindingText) == "function" then
		local ok, text = pcall(GetBindingText, key)
		if ok and type(text) == "string" and text ~= "" then return text end
	end
	return key
end

-- The keys bound to an action now (the game's order: primary first).
local function KeysOf(name)
	if type(GetBindingKey) ~= "function" then return nil, nil end
	local ok, k1, k2 = pcall(GetBindingKey, Command(name))
	if not ok then return nil, nil end
	if type(k1) ~= "string" or k1 == "" then k1 = nil end
	if type(k2) ~= "string" or k2 == "" then k2 = nil end
	return k1, k2
end

-- The key bound now, for its row ("Not Set" without one).
function P.KeyText(name)
	return KeyText((KeysOf(name))) or L["Not Set"]
end

-- An action's name as Key Bindings shows it (GetBindingName, as the game's own warning does:
-- Blizzard_SettingsPanel.lua :1013-1016).
local function ActionName(action)
	if type(GetBindingName) == "function" then
		local ok, text = pcall(GetBindingName, action)
		if ok and type(text) == "string" and text ~= "" then return text end
	end
	local own = _G["BINDING_NAME_" .. action]
	return type(own) == "string" and own or action
end

-- Shift, Alt, Ctrl and Meta alone aren't a key: the box waits for the key pressed with them
-- (BindingUtil.lua :86-92, IsKeyPressIgnoredForBinding).
local META = { LALT = true, RALT = true, LCTRL = true, RCTRL = true, LSHIFT = true, RSHIFT = true,
	LMETA = true, RMETA = true, ALT = true, CTRL = true, SHIFT = true, META = true, UNKNOWN = true }

-- The key with the modifiers held, in the game's order (BindingUtil.lua :116-139; its own function
-- when the client has it).
local function Chord(key)
	if type(CreateKeyChordStringUsingMetaKeyState) == "function" then
		local ok, chord = pcall(CreateKeyChordStringUsingMetaKeyState, key)
		if ok and type(chord) == "string" and chord ~= "" then return chord end
	end
	local parts = {}
	local function Held(fn) return type(fn) == "function" and fn() and true or false end
	if Held(IsAltKeyDown) then parts[#parts + 1] = "ALT" end
	if Held(IsControlKeyDown) then parts[#parts + 1] = "CTRL" end
	if Held(IsShiftKeyDown) then parts[#parts + 1] = "SHIFT" end
	if Held(IsMetaKeyDown) then parts[#parts + 1] = "META" end
	parts[#parts + 1] = key
	return table.concat(parts, "-")
end

local box, boxFor, lastSig

-- The rows show the keys again (the open options page only: Host.RefreshOptions does nothing while
-- it's closed), and the open box its "Now". Skipped when the three keys didn't change.
local function Refresh(force)
	local sig = {}
	for _, a in ipairs(ACTIONS) do sig[#sig + 1] = tostring((KeysOf(a.id))) end
	sig = table.concat(sig, "|")
	if not force and sig == lastSig then return end
	lastSig = sig
	if box and box:IsShown() and box.Layout then box.Layout() end
	if ns.Host and ns.Host.RefreshOptions then pcall(ns.Host.RefreshOptions) end
end

local function FightSaid(name) Say(L["Keys can't be set in a fight."], name) end

-- Binds key to one of the three (its button's name); key nil clears every key of it. True when done.
function P.Bind(name, key)
	if InCombatLockdown() then
		FightSaid(name)
		return false
	end
	if type(SetBinding) ~= "function" then return false end
	local action = Command(name)
	local k1, k2 = KeysOf(name)
	local function Save()
		if type(SaveBindings) == "function" and type(GetCurrentBindingSet) == "function" then
			SaveBindings(GetCurrentBindingSet())
		end
	end
	if not key then
		if k1 then SetBinding(k1, nil) end
		if k2 then SetBinding(k2, nil) end
		Save()
		Say(L["%s: %s"]:format(ns.Pop(LabelOf(name)), L["Not Set"]), name)
		Refresh(true)
		return true
	end
	-- The action that had the key, named before it's taken.
	local was = type(GetBindingAction) == "function" and GetBindingAction(key) or ""
	if type(was) ~= "string" then was = "" end
	local other = was ~= "" and was ~= action
	if k1 then SetBinding(k1, nil) end
	if k2 then SetBinding(k2, nil) end
	if other then SetBinding(key, nil) end
	if not SetBinding(key, action) then
		-- (Refused: the keys back as they were.)
		if other then SetBinding(key, was) end
		if k1 then SetBinding(k1, action) end
		if k2 then SetBinding(k2, action) end
		Say(L["The key couldn't be set."], name)
		Refresh(true)
		return false
	end
	-- (A second key stays second, as in the game's window; the old primary is let go.)
	if k2 and k2 ~= key then SetBinding(k2, action) end
	Save()
	Say(L["%s: %s"]:format(ns.Pop(LabelOf(name)), ns.Pop(KeyText(key) or key)), name)
	if other then Say(L["Taken from %s."]:format(ns.Pop(ActionName(was))), name) end
	Refresh(true)
	return true
end

local function Take(key)
	if not boxFor or META[key] then return end   -- (a modifier alone: waits for the key)
	local name = boxFor
	P.KeyBox(nil)
	P.Bind(name, Chord(key))
end

-- The mouse buttons the box takes (left and right stay for its own buttons; BindingUtil.lua :28-67).
local function MouseKey(which)
	if which == "MiddleButton" then return "BUTTON3" end
	local n = type(which) == "string" and tonumber(which:match("^Button(%d+)$"))
	if n and n >= 3 then return "BUTTON" .. n end
	return nil
end

local function BuildBox()
	local API = ns.API
	box = CreateFrame("Frame", "DaylightEssentialsMarkerKeyBox", UIParent)
	box:SetFrameStrata("FULLSCREEN_DIALOG")
	box:SetToplevel(true)
	box:SetSize(320, 150)
	box:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
	box:SetClampedToScreen(true)
	box:EnableMouse(true)
	box.head = API.Text(box, "head", "LEFT")
	box.head:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -12)
	ns.Host.Ink(box.head, "TITLE")
	box.now = API.Text(box, "body", "LEFT")
	box.now:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -40)
	ns.Host.Ink(box.now, "VALUE")
	box.help = API.Text(box, "small", "LEFT")
	box.help:SetPoint("TOPLEFT", box.now, "BOTTOMLEFT", 0, -6)
	ns.Host.Ink(box.help, "TEXT")
	for _, fs in ipairs({ box.now, box.help }) do fs:SetWordWrap(true) end
	local close = API.Close(box, function() P.KeyBox(nil) end)
	if close then close:SetPoint("TOPRIGHT", box, "TOPRIGHT", -6, -6) end
	box.clear = API.Button(box, L["Clear"], 24)
	box.clear:SetWidth(90)
	box.clear:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -12, 12)
	box.clear:SetScript("OnClick", function()
		local name = boxFor
		P.KeyBox(nil)
		if name then P.Bind(name, nil) end
	end)
	-- Tall enough for every line at its width (nothing cut short); wide enough for its title.
	function box.Layout()
		if not boxFor then return end
		box.head:SetText(LabelOf(boxFor))
		box:SetWidth(math.max(320, math.ceil(box.head:GetStringWidth() or 0) + 60))
		box.now:SetText(L["Now: %s"]:format(P.KeyText(boxFor)))
		local help = L["Press a key, or click here with a middle or side mouse button. Escape cancels."]
			.. "\n" .. L["Combos with Shift, Alt or Ctrl work."]
		if ns.Pad and ns.Pad.On() then
			help = help .. "\n" .. L["Controller: D-pad, Select and Back work this box; any other button becomes the key."]
		end
		box.help:SetText(help)
		box.clear:SetShown(KeysOf(boxFor) ~= nil)
		local w = box:GetWidth() - 24
		local h = 40
		for _, fs in ipairs({ box.now, box.help }) do
			fs:SetWidth(w)
			local text = fs:GetText()
			if text and text ~= "" then h = h + math.ceil(fs:GetStringHeight() or 14) + 6 end
		end
		box:SetHeight(h + 40)
		local a = ActionOf(boxFor)
		ns.SkinWindow(box, nil, a and a.key or KEY)
	end
	box:SetScript("OnKeyDown", function(_, key)
		if key == "ESCAPE" or InCombatLockdown() then P.KeyBox(nil) else Take(key) end
	end)
	box:SetScript("OnMouseDown", function(_, which)
		local key = MouseKey(which)
		if key then Take(key) end
	end)
	if box.EnableMouseWheel then box:EnableMouseWheel(true) end
	box:SetScript("OnMouseWheel", function(_, delta)
		Take(delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN")
	end)
	-- A controller button is taken as the key; the one that opens the game menu (Start, by default)
	-- closes the box, as Escape does. With the controller interface on, the D-pad, A and B go on to
	-- the game's cursor, which works the box (Clear; B closes it: GloweyLib Guide.lua's Pad), as in
	-- Fishing's box.
	local NAV = {}
	for gname, fallback in pairs({ GAMEPAD_DPAD_TOP = "PADDUP", GAMEPAD_DPAD_BOTTOM = "PADDDOWN",
		GAMEPAD_DPAD_LEFT = "PADDLEFT", GAMEPAD_DPAD_RIGHT = "PADDRIGHT",
		GAMEPAD_FACE_BOTTOM = "PAD1", GAMEPAD_FACE_RIGHT = "PAD2" }) do
		local k = _G[gname]
		NAV[type(k) == "string" and k or fallback] = true
	end
	box:SetScript("OnGamePadButtonDown", function(_, key)
		if InCombatLockdown() then return P.KeyBox(nil) end
		if NAV[key] and ns.Pad and ns.Pad.On() then return true end
		if type(GetBindingAction) == "function" and GetBindingAction(key) == "TOGGLEGAMEMENU" then
			P.KeyBox(nil)
		else
			Take(key)
		end
	end)
	-- A fight starting with the box open: it closes (said once), so the fight's keys reach the game.
	box:RegisterEvent("PLAYER_REGEN_DISABLED")
	box:SetScript("OnEvent", function()
		if not box:IsShown() then return end
		local name = boxFor
		P.KeyBox(nil)
		FightSaid(name)
	end)
	if ns.Pad and type(ns.Pad.Follow) == "function" then
		box.padFirst = function() return box.clear:IsShown() and box.clear or close end
		ns.Pad.Follow(box, function() P.KeyBox(nil) end)
	end
	-- (At Daylight UI's scale, as its own boxes.)
	ns.Host.Scaled(box, { own = 1 })
	box:Hide()
end

-- Opens the box for one of the three keys (its button's name), or closes it (nil).
function P.KeyBox(name)
	if name and InCombatLockdown() then
		FightSaid(name)
		return
	end
	if name then
		if not box then BuildBox() end
		boxFor = name
		box.Layout()
		-- Takes every key while it's open (Escape included), so none of them does anything else.
		box:EnableKeyboard(true)
		box:SetPropagateKeyboardInput(false)
		-- A controller's buttons too (the game's own key picker takes them the same way).
		if box.EnableGamePadButton then box:EnableGamePadButton(true) end
		box:Show()
	else
		boxFor = nil
		if box and box:IsShown() then
			box:Hide()
			if not InCombatLockdown() then
				box:EnableKeyboard(false)
				if box.EnableGamePadButton then box:EnableGamePadButton(false) end
			end
		end
	end
end

-- A key set in the game's Key Bindings window (or anywhere) shows on the rows: UPDATE_BINDINGS, the
-- game's event for any binding change. (Halo's own keys fire it on every open: Refresh skips when
-- the three keys didn't change.)
local bindEvents = CreateFrame("Frame")
bindEvents:SetScript("OnEvent", function() Refresh(false) end)
local hearing = false
local function Listen()
	-- (On while Marker Keys is on, or while another part's key row shows: its live().)
	local on = G("on") == true
	for _, a in ipairs(ACTIONS) do
		if not on and a.live then on = a.live() == true end
	end
	if on == hearing then return end
	hearing = on
	if on then
		bindEvents:RegisterEvent("UPDATE_BINDINGS")
		Refresh(false)   -- (a key set while it was off shows now)
	else
		bindEvents:UnregisterEvent("UPDATE_BINDINGS")
	end
end

function P.Login()
	P.Apply()
	Listen()
end
function P.Setting()
	P.Apply()
	Listen()
end

local function Off(get) return get(KEY .. ".on") ~= true end

-- A key's row: its name, the key bound now on the button; a click sets it (grayed while off).
local KEY_TIPS = { { "row", L["Escape cancels, Clear removes it. Also in Key Bindings > AddOns > Glowey's Essentials."] } }
local function KeyRow(name)
	return { type = "button", label = LabelOf(name), disabled = Off, tips = KEY_TIPS,
		text = function() return P.KeyText(name) end,
		func = function() P.KeyBox(name) end }
end

local orderItems = {}
for i = 1, STEPS do
	orderItems[#orderItems + 1] = { type = "dropdown", key = KEY .. ".step" .. i, label = L["Step %d"]:format(i),
		values = stepValues, order = stepOrder, disabled = Off }
end

P.page = { id = KEY, label = L["Marker Keys"],
	desc = L["Keys for world markers and Focus and Mark."],
	groups = {
		{ label = L["Marker Keys"], items = {
			{ type = "toggle", key = KEY .. ".on", label = L["On"],
			  tips = { { "row", L["In a raid, markers need the leader or an assist."] } } },
			KeyRow(NEXT), KeyRow(CLEAR), KeyRow(FOCUS),
			{ type = "dropdown", key = KEY .. ".focusMark", label = L["Focus Marker"], disabled = Off,
			  values = markValues, order = markOrder,
			  desc = L["Focus and Mark puts this on the unit."] },
		} },
		{ label = L["Marker Order"], desc = L["Next World Marker steps through these; None skips a step."],
		  items = orderItems },
	} }

-- Another part's key on its own page, with these rows' box and binding (Pet Reminder's Fix Taunt
-- Autocast): Add({ id = button name, label = row and box title, part = chat heading, key = its
-- settings key for the box's look, live = when its row shows }). Listen() again when live() may
-- have changed.
ns.KeyBinds = {
	Add = function(action)
		if not ActionOf(action.id) then ACTIONS[#ACTIONS + 1] = action end
		Listen()
	end,
	Listen = Listen,
	KeyText = function(name) return P.KeyText(name) end,
	KeyBox = function(name) P.KeyBox(name) end,
	Bind = function(name, key) return P.Bind(name, key) end,
	TIPS = KEY_TIPS,
}

_G.BINDING_HEADER_DAYLIGHTESSENTIALS = _G.BINDING_HEADER_DAYLIGHTESSENTIALS or "Glowey's Essentials"
_G["BINDING_NAME_CLICK " .. NEXT .. ":LeftButton"] = L["Marker Keys: Next World Marker"]
_G["BINDING_NAME_CLICK " .. CLEAR .. ":LeftButton"] = L["Marker Keys: Clear World Markers"]
_G["BINDING_NAME_CLICK " .. FOCUS .. ":LeftButton"] = L["Marker Keys: Focus and Mark"]

-- Made as the addon loads, so a key bound to them works from the first press. (A /reload in a
-- fight: made with the rest when it ends, P.Apply.)
if not (InCombatLockdown and InCombatLockdown()) then Build() end
