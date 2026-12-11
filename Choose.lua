-- Choosing a row with a controller, for the lists that sit on the screen like the rest of the HUD
-- (Enemy Nearby's names, Buff Manners' prompt). A "Choose" key (Key Bindings, AddOns) hands them
-- the D-pad: Up / Down step the rows, A uses the row (its own secure button: targets, gives the
-- buff), Y opens the row's menu (the same one a right-click opens), B backs out of the menu, then
-- out of choosing. The key again, or the list emptying, ends it too.
--
-- How, in a fight too: as Halo's held ring does. Each list has a secure "choose" button; its
-- snippet sets override bindings for the D-pad and the face buttons (the restricted
-- SetBindingClick) when choosing starts, moves A onto the picked row's secure button with each
-- step, and clears them all when choosing ends. Not Daylight UI's Pad.Follow: a followed list that
-- is always on the screen would hold the D-pad and face buttons, abilities included, the whole
-- time it shows. What the snippet reads (how many rows have a secure button, which keys to take)
-- is written out of a fight only, so in a fight the rows listed before it are the stops.
--
-- The focus ring, the hint line under the list and the menu are plain frames, drawn by plain code
-- the snippet calls (CallMethod); nothing here is timed: they move on key presses only.

local _, ns = ...
if ns.off then return end

local L = ns.L
local API = ns.API

local Choose = {}
ns.Choose = Choose

-- Every modifier set a key can carry, in the order the game writes them: a controller button
-- standing in for Shift held while stepping still steps.
local CHORDS = { "", "SHIFT-", "CTRL-", "CTRL-SHIFT-", "ALT-", "ALT-SHIFT-", "ALT-CTRL-", "ALT-CTRL-SHIFT-" }

-- The keys choosing takes: { game's key global, its usual name, what it does }. (The globals:
-- Blizzard_SharedXML/Shared/GamepadConstants.lua; the D-pad's up and down are _TOP and _BOTTOM.)
local KEYS = {
	{ "GAMEPAD_DPAD_TOP", "PADDUP", "UP" },
	{ "GAMEPAD_DPAD_BOTTOM", "PADDDOWN", "DOWN" },
	{ "GAMEPAD_FACE_BOTTOM", "PAD1", "A" },
	{ "GAMEPAD_FACE_TOP", "PAD4", "Y" },
	{ "GAMEPAD_FACE_RIGHT", "PAD2", "B" },
}
local EMULATE = { "GamePadEmulateShift", "GamePadEmulateCtrl", "GamePadEmulateAlt" }
local MOD_PREFIX = { "ALT-", "CTRL-", "SHIFT-", "META-" }

local function KeyOf(def)
	local k = _G[def[1]]
	return type(k) == "string" and k ~= "" and k or def[2]
end

-- A controller button's picture for text (the game's own glyph), or its name. (Halo's too.)
function ns.PadGlyph(key)
	local g = _G["KEY_ABBR_" .. key]
	if type(g) == "string" and g ~= "" then return g end
	if GetBindingText then
		local ok, text = pcall(GetBindingText, key)
		if ok and type(text) == "string" and text ~= "" then return text end
	end
	return key
end

-- A key without its modifiers ("SHIFT-PAD1" -> "PAD1").
local function Bare(key)
	if type(key) ~= "string" then return nil end
	local again = true
	while again do
		again = false
		for _, m in ipairs(MOD_PREFIX) do
			if #key > #m and key:sub(1, #m) == m then
				key = key:sub(#m + 1)
				again = true
			end
		end
	end
	return key
end

-- The keys never taken: a Halo's key, a controller button standing in for Shift, Ctrl or Alt,
-- and the Choose keys themselves.
local lists = {}
local function Skipped()
	local skip = {}
	if type(ns.HaloKeys) == "function" then
		local ok, keys = pcall(ns.HaloKeys)
		if ok and type(keys) == "table" then for k in pairs(keys) do skip[k] = true end end
	end
	if _G.GetCVar then
		for _, cvar in ipairs(EMULATE) do
			local ok, v = pcall(_G.GetCVar, cvar)
			if ok and type(v) == "string" and v ~= "" and v ~= "NONE" then skip[v] = true end
		end
	end
	if GetBindingKey then
		for _, c in ipairs(lists) do
			for _, k in ipairs({ GetBindingKey("CLICK " .. c.name .. ":LeftButton") }) do
				local b = Bare(k)
				if b then skip[b] = true end
			end
		end
	end
	return skip
end

-- ---------------------------------------------------------------------------------------------
-- The secure part
-- ---------------------------------------------------------------------------------------------

-- The choose button's snippet. "LeftButton" is the Choose key (its binding); "UP", "DOWN", "Y",
-- "B" and, in the menu, "A" are the virtual buttons its own bindings click. Attributes: n (rows
-- with a secure button, "b1".."bn" their frame refs), on, menu, pick; k<i> / v<i> the keys and
-- what they do, a<i> the A keys (bound to the picked row's button, or to this one in the menu).
local SNIPPET = [=[
	local on = self:GetAttribute("on") == 1
	local pick = self:GetAttribute("pick") or 0
	if button ~= "UP" and button ~= "DOWN" and button ~= "Y" and button ~= "A" and button ~= "B" then
		if on then
			button = "OFF"
		else
			if (self:GetAttribute("n") or 0) < 1 then return end
			on, pick = true, 1
			self:SetAttribute("on", 1)
			self:SetAttribute("menu", 0)
			self:ClearBindings()
			for i = 1, self:GetAttribute("nk") or 0 do
				self:SetBindingClick(true, self:GetAttribute("k" .. i), self, self:GetAttribute("v" .. i))
			end
			button = "AIM"
		end
	end
	local n = self:GetAttribute("n") or 0
	if button == "OFF" or not on or n < 1 or (button == "B" and self:GetAttribute("menu") ~= 1) then
		self:SetAttribute("on", 0)
		self:SetAttribute("menu", 0)
		self:ClearBindings()
		self:CallMethod("ChooseDraw", 0, 0)
		return
	end
	if self:GetAttribute("menu") == 1 then
		if button == "UP" or button == "DOWN" then
			self:CallMethod("ChooseMenuStep", button)
			return
		end
		if button == "Y" then return end
		if button == "A" then self:CallMethod("ChooseMenuPick") end
		self:SetAttribute("menu", 0)
		self:CallMethod("ChooseMenuClose")
		n = self:GetAttribute("n") or 0
		if n < 1 then
			self:SetAttribute("on", 0)
			self:ClearBindings()
			self:CallMethod("ChooseDraw", 0, 0)
			return
		end
	elseif button == "Y" then
		self:SetAttribute("menu", 1)
		for i = 1, self:GetAttribute("na") or 0 do
			self:SetBindingClick(true, self:GetAttribute("a" .. i), self, "A")
		end
		self:CallMethod("ChooseDraw", pick, 1)
		self:CallMethod("ChooseMenu", pick)
		return
	elseif button == "UP" then
		pick = pick - 1
	elseif button == "DOWN" then
		pick = pick + 1
	end
	if pick < 1 then pick = n elseif pick > n then pick = 1 end
	self:SetAttribute("pick", pick)
	local b = self:GetFrameRef("b" .. pick)
	for i = 1, self:GetAttribute("na") or 0 do
		if b then
			self:SetBindingClick(true, self:GetAttribute("a" .. i), b, "LeftButton")
		else
			self:SetBindingClick(true, self:GetAttribute("a" .. i), self, "A")
		end
	end
	self:CallMethod("ChooseDraw", pick, 0)
]=]

-- A list whose secure part hides in every fight (Buff Manners): its hiding ends choosing.
local ON_HIDE = [=[
	self:SetAttribute("on", 0)
	self:SetAttribute("menu", 0)
	self:ClearBindings()
	self:CallMethod("ChooseDraw", 0, 0)
]=]

-- (For the tests, Tools/tests/test_choose.lua: they run the snippets on a stand-in handle.)
Choose.SNIPPET, Choose.ON_HIDE = SNIPPET, ON_HIDE

-- ---------------------------------------------------------------------------------------------
-- The look: the focus ring, the hint line, the menu
-- ---------------------------------------------------------------------------------------------

local ring, hint, menu

local function Accent()
	local ok, r, g, b = pcall(API.Accent)
	if ok and type(r) == "number" then return r, g, b end
	return 1, 0.82, 0.3
end

-- A plain 2 px outline (no glow), in the accent.
local function Ring()
	if ring then return ring end
	ring = CreateFrame("Frame", nil, UIParent)
	ring:SetFrameStrata("HIGH")
	ring:Hide()
	ring.edges = {}
	local spots = {
		{ "TOPLEFT", "TOPRIGHT", nil, 2 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 2 },
		{ "TOPLEFT", "BOTTOMLEFT", 2, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 2, nil },
	}
	for i, s in ipairs(spots) do
		local t = ring:CreateTexture(nil, "OVERLAY")
		t:SetPoint(s[1])
		t:SetPoint(s[2])
		if s[3] then t:SetWidth(s[3]) else t:SetHeight(s[4]) end
		ring.edges[i] = t
	end
	return ring
end

local function Hint()
	if hint then return hint end
	hint = CreateFrame("Frame", nil, UIParent)
	hint:SetFrameStrata("HIGH")
	hint:Hide()
	hint.text = API.Text(hint, "small", "CENTER")
	hint.text:SetPoint("CENTER", hint, "CENTER", 0, 0)
	return hint
end

-- One step of the hint line: the glyph, then its word.
local function Step(keys, word)
	local g = {}
	for _, k in ipairs(keys) do g[#g + 1] = ns.PadGlyph(k) end
	return table.concat(g, "") .. " " .. word
end

local function ShowHint(c, inMenu)
	local h = Hint()
	local up, down = KeyOf(KEYS[1]), KeyOf(KEYS[2])
	local parts = { Step({ up, down }, L["Move"]) }
	if inMenu then
		parts[#parts + 1] = Step({ KeyOf(KEYS[3]) }, L["Choose"])
	else
		parts[#parts + 1] = Step({ KeyOf(KEYS[3]) }, c.aWord)
		parts[#parts + 1] = Step({ KeyOf(KEYS[4]) }, L["Menu"])
	end
	parts[#parts + 1] = Step({ KeyOf(KEYS[5]) }, L["Back"])
	h.text:SetText(table.concat(parts, "   "))
	ns.Ink(h.text, "VALUE")
	-- (As wide as its words: nothing cut.)
	local w = math.ceil(h.text:GetUnboundedStringWidth() or h.text:GetStringWidth() or 0)
	h:SetSize(w + 16, math.ceil(h.text:GetStringHeight() or 12) + 8)
	API.Skin(h, { window = true })
	h:ClearAllPoints()
	local under = c.under and c.under()
	if under then
		h:SetPoint("TOP", under, "BOTTOM", 0, -4)
	else
		h:SetPoint("CENTER", UIParent, "CENTER", 0, -200)
	end
	h:Show()
end

-- The menu: a title, then a row per item; the mouse clicks one, a controller steps with the D-pad
-- and picks with A (through the choose snippet). Escape, a click elsewhere or B closes it.
local MENU_ROW, MENU_PAD = 20, 6
local function MenuFrame()
	if menu then return menu end
	menu = CreateFrame("Frame", "DaylightEssentialsChooseMenu", UIParent)
	menu:SetFrameStrata("FULLSCREEN_DIALOG")
	menu:SetClampedToScreen(true)
	menu:EnableMouse(true)
	menu:Hide()
	menu.title = API.Text(menu, "small", "LEFT")
	menu.title:SetPoint("TOPLEFT", menu, "TOPLEFT", MENU_PAD + 2, -MENU_PAD)
	menu.rows = {}
	-- (A press outside it closes it and still goes on to what was pressed. Heard only while open.)
	menu:SetScript("OnShow", function(self) self:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
	menu:SetScript("OnHide", function(self)
		self:UnregisterEvent("GLOBAL_MOUSE_DOWN")
		local c = self.list
		self.list, self.items = nil, nil
		if c then c.MenuGone() end
	end)
	menu:SetScript("OnEvent", function(self)
		if not self:IsMouseOver() then self:Hide() end
	end)
	if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "DaylightEssentialsChooseMenu") end
	return menu
end

local function MenuRow(i)
	local m = MenuFrame()
	local r = m.rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, m)
	r:SetHeight(MENU_ROW)
	r.hl = r:CreateTexture(nil, "BACKGROUND")
	r.hl:SetAllPoints()
	r.hl:SetColorTexture(1, 1, 1, 0.1)
	r.hl:Hide()
	r.text = API.Text(r, "body", "LEFT")
	r.text:SetPoint("LEFT", r, "LEFT", 6, 0)
	r:SetScript("OnEnter", function(self)
		m.sel = self.i
		for _, x in ipairs(m.rows) do x.hl:SetShown(x == self) end
	end)
	r:SetScript("OnClick", function(self) Choose.MenuPick(self.i) end)
	m.rows[i] = r
	return r
end

local function MenuSelect(sel)
	local m = MenuFrame()
	m.sel = sel
	for i, r in ipairs(m.rows) do r.hl:SetShown(i == sel and r:IsShown()) end
end

-- Opens the menu: owner (the row it's for), title, items { { text, fn } ... }, c (the list, when a
-- controller opened it).
function Choose.Menu(owner, title, items, c)
	local m = MenuFrame()
	if type(items) ~= "table" or #items == 0 then
		m:Hide()
		return false
	end
	m:Hide()
	m.list, m.items = c, items
	m.title:SetText(title or "")
	ns.Ink(m.title, "LABEL")
	local w = math.ceil(m.title:GetUnboundedStringWidth() or 0)
	local y = MENU_PAD + math.ceil(m.title:GetStringHeight() or 12) + 4
	for i, item in ipairs(items) do
		local r = MenuRow(i)
		r.i = i
		r.text:SetText(item[1])
		ns.Ink(r.text, "VALUE")
		w = math.max(w, math.ceil(r.text:GetUnboundedStringWidth() or 0) + 12)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", m, "TOPLEFT", MENU_PAD, -y)
		r:SetPoint("TOPRIGHT", m, "TOPRIGHT", -MENU_PAD, -y)
		r:Show()
		y = y + MENU_ROW
	end
	for i = #items + 1, #m.rows do m.rows[i]:Hide() end
	-- (As wide as its longest line: nothing cut, in any language.)
	m:SetSize(math.max(120, w + MENU_PAD * 2 + 4), y + MENU_PAD)
	API.Skin(m, { bgAlpha = 0.97 })
	m:ClearAllPoints()
	if owner and owner.GetRight and owner:GetRight() then
		m:SetPoint("TOPLEFT", owner, "TOPRIGHT", 4, 0)
	else
		local x, yy = GetCursorPosition()
		local s = UIParent:GetEffectiveScale()
		m:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s, yy / s)
	end
	MenuSelect(c and 1 or 0)
	m:Show()
	return true
end

function Choose.MenuPick(i)
	local m = MenuFrame()
	local item = m.items and m.items[i or m.sel or 0]
	m:Hide()
	if item and type(item[2]) == "function" then
		local ok, err = pcall(item[2])
		if not ok then geterrorhandler()(err) end
	end
end

-- ---------------------------------------------------------------------------------------------
-- A list
-- ---------------------------------------------------------------------------------------------

-- spec: name (the choose button's, for its binding), parent (a secure frame whose hiding ends
-- choosing, or nil), aWord (the hint's word for A), place(ring, i) (puts the ring round row i),
-- under() (the region the hint goes under), menu(i) (title, items for row i), who(i) (what
-- row i is, to follow it when the list re-sorts).
local WriteKeys   -- (below)

function Choose.New(spec)
	local c = { name = spec.name, aWord = spec.aWord, under = spec.under, pick = 0, buttons = {} }
	local btn
	if spec.parent then
		btn = CreateFrame("Button", spec.name, spec.parent, "SecureHandlerClickTemplate,SecureHandlerShowHideTemplate")
		btn:SetAttribute("_onhide", ON_HIDE)
		btn:SetSize(1, 1)
		btn:SetPoint("TOPLEFT", spec.parent, "TOPLEFT", 0, 0)
		btn:EnableMouse(false)
		btn:Show()   -- (shown with its parent, so the parent's hiding reaches it)
	else
		btn = CreateFrame("Button", spec.name, UIParent, "SecureHandlerClickTemplate")
		btn:Hide()   -- (a click binding still reaches a hidden button)
	end
	btn:RegisterForClicks("AnyDown")
	btn:SetAttribute("n", 0)
	btn:SetAttribute("_onclick", SNIPPET)
	c.btn = btn
	lists[#lists + 1] = c

	local function Draw(pick, inMenu)
		c.pick = pick or 0
		c.who = c.pick > 0 and spec.who and spec.who(c.pick) or nil
		local r = Ring()
		if c.pick < 1 then
			if r.owner == c then r:Hide() r.owner = nil end
			if hint and hint.owner == c then hint:Hide() hint.owner = nil end
			if menu and menu:IsShown() and menu.list == c then menu:Hide() end
			return
		end
		local cr, cg, cb = Accent()
		for _, t in ipairs(r.edges) do t:SetColorTexture(cr, cg, cb, 1) end
		r:ClearAllPoints()
		if spec.place(r, c.pick) == false then r:Hide() else r:Show() end
		r.owner = c
		ShowHint(c, inMenu == 1)
		Hint().owner = c
	end
	-- (Called from the snippet: CallMethod hands plain code the work that draws.)
	btn.ChooseDraw = function(_, pick, inMenu) Draw(pick, inMenu) end
	btn.ChooseMenu = function(_, pick)
		local title, items = spec.menu(pick)
		local owner = spec.rowFrame and spec.rowFrame(pick) or nil
		Choose.Menu(owner, title, items, c)
	end
	btn.ChooseMenuStep = function(_, dir)
		local m = MenuFrame()
		if not m:IsShown() or m.list ~= c then return end
		local n = #m.items
		local sel = (m.sel or 0) + (dir == "UP" and -1 or 1)
		if sel < 1 then sel = n elseif sel > n then sel = 1 end
		MenuSelect(sel)
	end
	btn.ChooseMenuPick = function()
		local m = MenuFrame()
		if m:IsShown() and m.list == c then Choose.MenuPick(m.sel) end
	end
	btn.ChooseMenuClose = function()
		if menu and menu:IsShown() and menu.list == c then menu:Hide() end
	end

	-- A's keys onto the picked row's button (plain code, out of a fight only).
	local function AimA()
		local b = c.buttons[c.pick]
		for i = 1, btn:GetAttribute("na") or 0 do
			local key = btn:GetAttribute("a" .. i)
			if b and b:GetName() then
				SetOverrideBindingClick(btn, true, key, b:GetName(), "LeftButton")
			else
				SetOverrideBindingClick(btn, true, key, btn:GetName(), "A")
			end
		end
	end

	function c.Off(entering)
		if InCombatLockdown() and not entering then return end
		btn:SetAttribute("on", 0)
		btn:SetAttribute("menu", 0)
		ClearOverrideBindings(btn)
		Draw(0, 0)
	end

	-- The menu closed by the mouse or Escape while a controller had it: back to the list.
	function c.MenuGone()
		if InCombatLockdown() or btn:GetAttribute("on") ~= 1 or btn:GetAttribute("menu") ~= 1 then return end
		btn:SetAttribute("menu", 0)
		AimA()
		Draw(c.pick, 0)
	end

	-- The rows with a secure button now: n of them, buttons[i] each one's. Out of a fight only
	-- (the list calls it again once the fight is over). The ring follows the same row's player.
	-- entering: from PLAYER_REGEN_DISABLED, the last moment it can change.
	function c.Sync(n, buttons, entering)
		if InCombatLockdown() and not entering then return end
		for i = 1, n do
			local b = buttons[i]
			if b and c.buttons[i] ~= b then
				c.buttons[i] = b
				SecureHandlerSetFrameRef(btn, "b" .. i, b)
			end
		end
		btn:SetAttribute("n", n)
		if btn:GetAttribute("on") ~= 1 then return end
		if n < 1 then return c.Off(entering) end
		local pick = math.min(c.pick, n)
		if c.who and spec.who then
			for i = 1, n do
				if spec.who(i) == c.who then pick = i break end
			end
		end
		if pick < 1 then pick = 1 end
		btn:SetAttribute("pick", pick)
		c.pick = pick
		if btn:GetAttribute("menu") ~= 1 then AimA() end
		Draw(pick, btn:GetAttribute("menu"))
	end

	-- (Its keys now: a list made after login, the game's PLAYER_LOGIN already gone.)
	WriteKeys()
	return c
end

-- The keys each list's snippet takes, written out of a fight (and again once one is over when
-- the bindings or the controller's modifier buttons change in it).
local writeLater = false
function WriteKeys()
	if InCombatLockdown() then
		writeLater = true
		return
	end
	writeLater = false
	local skip = Skipped()
	for _, c in ipairs(lists) do
		local btn = c.btn
		local nk, na = 0, 0
		for _, def in ipairs(KEYS) do
			local k = KeyOf(def)
			if not skip[k] then
				for _, chord in ipairs(CHORDS) do
					if def[3] == "A" then
						na = na + 1
						btn:SetAttribute("a" .. na, chord .. k)
					else
						nk = nk + 1
						btn:SetAttribute("k" .. nk, chord .. k)
						btn:SetAttribute("v" .. nk, def[3])
					end
				end
			end
		end
		btn:SetAttribute("nk", nk)
		btn:SetAttribute("na", na)
	end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("UPDATE_BINDINGS")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("CVAR_UPDATE")
events:SetScript("OnEvent", function(_, event, name)
	if event == "PLAYER_REGEN_ENABLED" then
		if writeLater then WriteKeys() end
	elseif event == "CVAR_UPDATE" then
		if type(name) == "string" and name:find("^GamePadEmulate") then WriteKeys() end
	else
		WriteKeys()
	end
end)
