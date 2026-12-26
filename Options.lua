-- Glowey's Essentials' place in DaylightUI's options: one section under Plugins, a page per part,
-- each part's settings under its own key. Loaded last, once every part has said what it has.

local ADDON, ns = ...
if ns.off then return end

local L = ns.L

-- Window opacity, on the page of each part that shows a box (ns.SkinWindow): "Use DaylightUI's
-- opacity" and its own opacity, in the page's Look group (or a Window group of their own).
local WINDOWED = { combatTimer = true, healerMana = true, enemyNearby = true, stats = true,
	buffManners = true, halo = true, xpBar = true }

-- (Without Daylight UI, Host.lua, both are left out: the boxes take the Glowey window opacity.)
local function NoDaylight() return ns.standalone == true end
local function OpacityItems(key)
	return {
		{ type = "toggle", key = key .. ".duiOpacity", label = L["Use Daylight UI's Opacity"], hidden = NoDaylight,
		  desc = L["Its background follows Daylight UI's window opacity."] },
		{ type = "slider", key = key .. ".opacity", label = L["Window Opacity"], min = 0.1, max = 1, step = 0.05, unit = "%",
		  desc = L["Background opacity while Daylight UI's opacity is off."], hidden = NoDaylight,
		  disabled = function(get) return get(key .. ".duiOpacity") ~= false end },
	}
end

for _, part in ipairs(ns.parts) do
	if WINDOWED[part.key] and part.page and part.page.groups then
		part.defaults = part.defaults or {}
		if part.defaults.duiOpacity == nil then part.defaults.duiOpacity = true end
		if part.defaults.opacity == nil then part.defaults.opacity = 0.85 end
		local group
		for _, g in ipairs(part.page.groups) do
			if g.label == L["Look"] and type(g.items) == "table" then group = g end
		end
		if not group then
			group = { label = L["Window"], items = {} }
			part.page.groups[#part.page.groups + 1] = group
		end
		for _, item in ipairs(OpacityItems(part.key)) do group.items[#group.items + 1] = item end
	end
end

-- 1.2.0 had one opacity for every box (a Look page): a player who set their own has it moved to
-- each part, once.
ns.me.On("Login", function()
	local db = _G.DaylightEssentialsDB
	if type(db) ~= "table" then
		db = {}
		_G.DaylightEssentialsDB = db
	end
	if db.opacityMoved then return end
	db.opacityMoved = true
	local ok, old = pcall(ns.API.GetSetting, ADDON, "look.duiOpacity")
	if not ok or old ~= false then return end
	local _, value = pcall(ns.API.GetSetting, ADDON, "look.opacity")
	for key in pairs(WINDOWED) do
		pcall(ns.DUI.Set, ns.DUI, ADDON, key .. ".duiOpacity", false)
		if type(value) == "number" then pcall(ns.DUI.Set, ns.DUI, ADDON, key .. ".opacity", value) end
	end
end)

-- 1.19.0: the parts new in 1.18.0 start off. Their switch is "<part>.on" (default false). The
-- 1.18.0-1.18.1 switch, "<part>.enabled", keeps its old default (true) and has no row: it is only
-- the record of what the player chose then. Daylight UI saves only what differs from the defaults
-- (DaylightUI DB.lua :1177-1190, every profile at each logout) and so does Host without it
-- (GloweyLib Host.lua PLAYER_LOGOUT Strip), so with the old default kept, a part switched off by
-- hand stays saved as enabled = false in every profile until that profile is used again, and a
-- missing value still means "was on". Each profile (or the one standalone store) is judged once,
-- the first time it is used with 1.19.0 (its own "newPartsOff" mark):
--   * enabled = false (switched off by hand): stays off, nothing said.
--   * on and used: a setting of its own changed from its default, a Marker Keys key bound, or a
--     graphics preset applied and not put back (DaylightEssentialsDB.graphicsWas): turned on.
--   * on and never used: stays off (the new default); one chat line names those.
-- Only when 1.18.0 or 1.18.1 ran on this account (DaylightEssentialsDB.oldParts, below): a player
-- coming from 1.17 or a new install never had them, so nothing is judged, written or said.
-- Marker Keys' keys are read only once the game has loaded the key bindings (BINDINGS_LOADED:
-- Forever's Blizzard_RPE_TurnStrafe.lua :106 waits for it too); see the timing further down.
local NEW_OFF = { "range", "repairReminder", "graphics", "markers", "instanceReset" }
ns.NEW_OFF = NEW_OFF
ns.defaults.newPartsOff = false
local MARKER_KEYS = { "CLICK DaylightEssentialsMarkerNext:LeftButton", "CLICK DaylightEssentialsMarkerClear:LeftButton",
	"CLICK DaylightEssentialsMarkerFocus:LeftButton" }

local function Same(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end

local function AtLeast(v, want)
	if type(v) ~= "string" then return false end
	local a, b = {}, {}
	for n in v:gmatch("%d+") do a[#a + 1] = tonumber(n) end
	for n in want:gmatch("%d+") do b[#b + 1] = tonumber(n) end
	if #a == 0 then return false end
	for i = 1, #b do
		local x = a[i] or 0
		if x ~= b[i] then return x > b[i] end
	end
	return true
end

-- Whether 1.18.0 or 1.18.1 ran on this account, decided once as the file first loads with 1.19.0,
-- before anything of this session writes: its What's New was read (the guide marks 1.18.0 read at
-- the first login after the update), its settings were saved (Host's copy holds a new part's
-- table), or a preset was applied.
do
	local db, sv = rawget(_G, "DaylightEssentialsDB"), rawget(_G, ADDON .. "Settings")
	-- (No saved data at all: a new install. Kept, so the next session doesn't take this one's
	-- notes for 1.18.0's. EssentialsGuide.lua's existing() leaves this key out.)
	if type(db) ~= "table" then
		db = { oldParts = false }
		_G.DaylightEssentialsDB = db
	end
	if db.oldParts == nil then
		local seen = type(db.guide) == "table" and db.guide.newsSeen
		local was = AtLeast(seen, "1.18.0") or (type(db.graphicsWas) == "table" and next(db.graphicsWas) ~= nil)
		local values = type(sv) == "table" and type(sv.values) == "table" and sv.values
		if values then
			for _, key in ipairs(NEW_OFF) do
				if type(values[key]) == "table" then was = true end
			end
		end
		db.oldParts = was and true or false
		ns.oldPartsNow = true
	end
	-- (The account-wide mark of an unreleased 1.19.0 build, then numbered 1.18.2: the mark is per profile now.)
	db.newPartsOff = nil
end

local function PartDefaults(key)
	for _, part in ipairs(ns.parts) do
		if part.key == key then return part.defaults or {} end
	end
	return {}
end

-- The key bindings are loaded: a key on the game menu, moving or jumping (no player has none).
local function BindingsLoaded()
	if type(GetBindingKey) ~= "function" then return true end
	for _, command in ipairs({ "TOGGLEGAMEMENU", "MOVEFORWARD", "JUMP" }) do
		local ok, k = pcall(GetBindingKey, command)
		if ok and k ~= nil then return true end
	end
	return false
end

-- A key bound to Marker Keys (its bindings exist since 1.18.0).
local function MarkerBound()
	if type(GetBindingKey) ~= "function" then return false end
	for _, command in ipairs(MARKER_KEYS) do
		local ok, k = pcall(GetBindingKey, command)
		if ok and k ~= nil then return true end
	end
	return false
end

-- Whether the player used a part: a setting of its own changed, or its own trace (keys, a preset).
local function Used(key)
	for k, d in pairs(PartDefaults(key)) do
		if k ~= "enabled" and k ~= "on" and not Same(ns.Get(key .. "." .. k), d) then return true end
	end
	if key == "markers" and MarkerBound() then return true end
	if key == "graphics" then
		local db = rawget(_G, "DaylightEssentialsDB")
		local was = type(db) == "table" and db.graphicsWas
		if type(was) == "table" and next(was) ~= nil then return true end
	end
	return false
end

-- Judge each part still at the default (not on, not switched off by hand): turned on if used,
-- else left off. `skip[key]`: the player set that part's switch since login (their choice
-- stands). Returns the keys turned on and the keys left off.
local function Judge(skip)
	local kept, off = {}, {}
	for _, key in ipairs(NEW_OFF) do
		if not (skip and skip[key]) and ns.Get(key .. ".on") ~= true and ns.Get(key .. ".enabled") ~= false then
			if Used(key) then
				kept[#kept + 1] = key
				pcall(ns.settings.Set, key .. ".on", true)
			else
				off[#off + 1] = key
			end
		end
	end
	return kept, off
end

-- The one chat line naming the parts left off.
local function Tell(off)
	if #off == 0 then return end
	local names = {}
	for _, key in ipairs(off) do
		for _, part in ipairs(ns.parts) do
			if part.key == key then names[#names + 1] = ns.Pop(part.label) end
		end
	end
	local chat = _G.DEFAULT_CHAT_FRAME
	if chat and chat.AddMessage then
		chat:AddMessage(L["%s: %s"]:format("|cff73a0ff" .. L["Essentials"] .. "|r",
			L["Now off until turned on: %s."]:format(table.concat(names, L[", "]))))
	end
end

-- Judges this profile once (returns the keys turned on and the keys left off; also run by the
-- tests). Only when 1.18.0 or 1.18.1 ran on this account: a new install or a player coming from
-- 1.17 never had these parts on, so there is nothing to carry over, and nothing is written (on a
-- new character, a write would make Daylight UI keep its unsaved stand-in profile and drop its
-- setup guide: DaylightUI Core.lua :1040-1043 DUI:Set -> DB.lua :1135-1143 DB.Keep).
function ns.NewPartsOff(skip)
	local db = rawget(_G, "DaylightEssentialsDB")
	if type(db) ~= "table" then return {}, {} end
	-- (A Marker Keys key bound also tells 1.18.x ran, read the session the record is first made:
	-- the bindings aren't loaded when it is.)
	if not db.oldParts and ns.oldPartsNow and MarkerBound() then db.oldParts = true end
	if not db.oldParts or ns.Get("newPartsOff") == true then return {}, {} end
	pcall(ns.settings.Set, "newPartsOff", true)
	local kept, off = Judge(skip)
	Tell(off)
	return kept, off
end

-- Run once after login, when all of these hold: Host has brought in settings saved without
-- Daylight UI (one frame on); Daylight UI's own setup guide has had its turn (it asks 1 s after
-- login, DaylightUI Installer.lua :138-142, InstallerPlugins.lua :236-238) and is closed (else on
-- SetupClosed, so a new character's guide finishes first); the key bindings are loaded (Marker
-- Keys' verdict reads them: at once, else BINDINGS_LOADED / UPDATE_BINDINGS, else 10 s after
-- entering the world, one timer). Whatever the player sets in a part's switch before then, or a
-- settings reset, stands: that part isn't judged.
do
	local DELAY = 1.5
	local waiting, pending = nil, nil
	local function Go(force)
		if not pending or not pending.delayed then return end
		if force then pending.bound = true end
		if not pending.bound and not BindingsLoaded() then return end
		local API = ns.API
		if API and type(API.IsSetupShown) == "function" then
			local ok, shown = pcall(API.IsSetupShown)
			if ok and shown then return end
		end
		local skip = pending.touched
		pending = nil
		if waiting then waiting:UnregisterAllEvents() end
		ns.NewPartsOff(skip)
	end
	waiting = CreateFrame("Frame")
	for _, e in ipairs({ "BINDINGS_LOADED", "UPDATE_BINDINGS", "PLAYER_ENTERING_WORLD" }) do pcall(waiting.RegisterEvent, waiting, e) end
	waiting:SetScript("OnEvent", function(_, event)
		if event == "PLAYER_ENTERING_WORLD" then
			C_Timer.After(10, function() Go(true) end)
			return waiting:UnregisterEvent("PLAYER_ENTERING_WORLD")
		end
		if pending and event == "BINDINGS_LOADED" then pending.bound = true end
		Go(false)
	end)
	-- (The player set a part's switch, or reset the settings, while it waits.)
	ns.me.On("SettingChanged", function(scope, path)
		if not pending or scope ~= ADDON then return end
		if type(path) ~= "string" or path == "" then
			for _, key in ipairs(NEW_OFF) do pending.touched[key] = true end
			return
		end
		local key, leaf = path:match("^([^%.]+)%.?(.*)$")
		if leaf == "" or leaf == "on" or leaf == "enabled" then pending.touched[key] = true end
	end)
	pcall(ns.me.On, "SetupClosed", function() Go(false) end)
	ns.me.On("Login", function()
		if pending then return end
		pending = { touched = {} }
		C_Timer.After(DELAY, function()
			if pending then pending.delayed = true end
			Go(false)
		end)
	end)
end

-- "Move Window" on the page of each part with a frame of its own to place (its mover): frames
-- unlocked to drag, from the page itself (Host.SetUnlocked: Daylight UI's /dui unlock with it, the
-- Glowey unlock without). A second press locks them again. In the page's first group, after its
-- On switch, or in the group a part names (Casts Left: its Main Spell group, under the Main Spell
-- dropdown, dimmed while Main Spell is Off: nothing to see then).
local MOVABLE = { combatTimer = true, healerMana = true, enemyNearby = true, stats = true,
	buffManners = true, combatAlert = true, petReminder = true, sealReminder = true, xpBar = true,
	repairReminder = true, range = true,
	castsLeft = { group = L["Main Spell"], after = "castsLeft.main",
		disabled = function(get) return get("castsLeft.main") == "off" end } }

local function Unlocked()
	local H = ns.Host
	return H and H.Unlocked and H.Unlocked() == true or false
end

local function MoveItem(disabled)
	-- (The row's label names the setting, the button the action: "Move Window" is said once.)
	return { type = "button", label = L["Window Position"],
		-- (A function text: Daylight UI's button row and Host's both call it on each paint.)
		text = function() return Unlocked() and L["Lock Windows"] or L["Move Window"] end,
		desc = L["A handle on each movable window: drag it, right-click to reset. Then press %s."]:format(ns.Pop(L["Lock Windows"])),
		disabled = disabled,
		func = function()
			local H = ns.Host
			if H and H.SetUnlocked then H.SetUnlocked(not Unlocked()) end
		end }
end

for _, part in ipairs(ns.parts) do
	local how = MOVABLE[part.key]
	local groups = how and part.page and part.page.groups
	local g = groups and groups[1]
	if type(how) == "table" and how.group and groups then
		for _, each in ipairs(groups) do
			if each.label == how.group then g = each break end
		end
	end
	if g and type(g.items) == "table" then
		local after = type(how) == "table" and how.after
		local at = #g.items + 1
		for i, item in ipairs(g.items) do
			-- (After the On switch: "<part>.enabled", or "<part>.on" for the parts new in 1.18.0.)
			if item.key == after or (not after and (item.key == part.key .. ".enabled" or item.key == part.key .. ".on")) then
				at = i + 1
				break
			end
		end
		table.insert(g.items, at, MoveItem(type(how) == "table" and how.disabled or nil))
	end
end

-- Choice and switch tips (item.tips: { { choice, text }, ... }, choice a dropdown key (or a list
-- of keys sharing one line), "on" or "off" for a switch, "row" for a line of its own). The row's text stays one sentence; each tip
-- goes on its own short line after it, the choice's name first. With Daylight UI the row's text is
-- its hover tip (Options/Widgets.lua: a fixed text, Registry.lua refuses a function), so the tip
-- lists every choice: a controller steps a dropdown with left / right without opening it. In the
-- open menu, pointing at a choice shows only its own line beside it (the dropdown's hover field).
-- Without Daylight UI, Host prints the same lines under the row.
local function TipWord(item, choice)
	if choice == "row" then return nil end
	-- (Several choices with one line: their names in a list, "Top, Bottom".)
	if type(choice) == "table" then
		local words = {}
		for _, c in ipairs(choice) do words[#words + 1] = TipWord(item, c) end
		return #words > 0 and table.concat(words, L[", "]) or nil
	end
	if item.type == "toggle" then
		if choice == "on" then return L["On"] elseif choice == "off" then return L["Off"] end
	end
	local values = type(item.values) == "table" and item.values or nil
	return values and type(values[choice]) == "string" and values[choice] or nil
end

-- One choice's line beside Daylight UI's open menu, on the hovered menu row (the game's tooltip, as
-- Daylight UI's own row tips use). Leaving that row, or the menu closing, takes it away.
local tipRows = setmetatable({}, { __mode = "k" })
local function TipOff(self)
	if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end
local function ChoiceHover(item, lines)
	return function(choice)
		local tip = GameTooltip
		if not tip then return end
		local foci = GetMouseFoci and GetMouseFoci()
		local row = type(foci) == "table" and foci[1] or (GetMouseFocus and GetMouseFocus())
		-- (Only the menu row under the pointer, the one for this choice: a D-pad stop reads the
		-- row's own tip, which has every line.)
		if type(row) ~= "table" or row.key ~= choice or not row.HookScript then return end
		local text = lines[choice]
		if not text then return TipOff(row) end
		if not tipRows[row] then
			tipRows[row] = true
			row:HookScript("OnLeave", TipOff)
		end
		tip:SetOwner(row, "ANCHOR_RIGHT")
		tip:SetText(TipWord(item, choice) or "", 1, 1, 1)
		tip:AddLine(text, nil, nil, nil, true)
		tip:Show()
	end
end

local function AddTips(item)
	local tips = item.tips
	if type(tips) ~= "table" then return end
	item.tips = nil
	local lines, byChoice = {}, {}
	-- (A dropdown with an order lists only those choices: no line for one it leaves out.)
	local listed
	if type(item.order) == "table" then
		listed = {}
		for _, k in ipairs(item.order) do listed[k] = true end
	end
	for _, t in ipairs(tips) do
		local choice, text = t[1], t[2]
		if listed and type(choice) == "string" and choice ~= "row" and not listed[choice] then text = nil end
		if type(text) == "string" and text ~= "" then
			local word = TipWord(item, choice)
			lines[#lines + 1] = word and L["%s: %s"]:format(ns.Pop(word), text) or text
			if item.type == "dropdown" and type(choice) == "table" then
				for _, c in ipairs(choice) do byChoice[c] = text end
			elseif item.type == "dropdown" and choice ~= "row" then
				byChoice[choice] = text
			end
		end
	end
	if #lines == 0 then return end
	local desc = type(item.desc) == "string" and item.desc or nil
	item.desc = (desc and desc .. "\n" or "") .. table.concat(lines, "\n")
	if item.type == "dropdown" and not ns.standalone and next(byChoice) and item.hover == nil then
		item.hover = ChoiceHover(item, byChoice)
	end
end

for _, part in ipairs(ns.parts) do
	for _, g in ipairs(part.page and part.page.groups or {}) do
		for _, item in ipairs(type(g.items) == "table" and g.items or {}) do AddTips(item) end
	end
end

local pages = {}
for _, part in ipairs(ns.parts) do
	ns.defaults[part.key] = part.defaults or {}
	-- (A part that lives on Daylight UI's own frames has no page without it.)
	-- (Casts Left: no page for a class without mana, warrior or rogue: CastsLeftSpells.lua ns.HasMana.)
	local noPage = part.key == "castsLeft" and ns.HasMana() == false
	if part.page and not noPage and not (part.daylightOnly and ns.standalone) then pages[#pages + 1] = part.page end
end
-- (The page the welcome's Open Options shows: EssentialsGuide.lua.)
ns.firstPage = pages[1] and pages[1].id

-- The "Newer Version Alert" switch (GloweyLib Update.lua), on the first page.
if ns.UpdateGroup and pages[1] then table.insert(pages[1].groups, ns.UpdateGroup()) end
-- "Overlaps With Other Addons" (GloweyLib Clash.lua: the window of other addons doing the same jobs), there too.
if ns.ClashGroup and pages[1] then table.insert(pages[1].groups, ns.ClashGroup()) end
-- Help: Put Everything Back (Guide.lua's Revert row, EssentialsGuide.lua), on the first page too.
-- Essentials has no main tour, so Retake Tour is left out; What's New stays: the newest three versions'
-- notes, with Start Tour only when one of them has a tour (EssentialsGuide.lua).
if ns.Guide and ns.Guide.HelpGroup and pages[1] then
	local help = ns.Guide.HelpGroup()
	local keep = {}
	for _, item in ipairs(help.items or {}) do
		if item.label == L["Put Everything Back"] or item.label == L["What's New"] then keep[#keep + 1] = item end
	end
	help.items = keep
	if #keep > 0 then table.insert(pages[1].groups, help) end
end

local ok, err = pcall(function()
	-- (With Daylight UI and another of Glowey's plugins on, its pages go under one "Glowey's" entry
	-- on the options rail: Hub.lua.)
	local spec = { addon = ADDON, dui = ns.DUI,
		plugin = {
			title = "Glowey's Essentials",
			icon = "Interface\\AddOns\\" .. ADDON .. "\\Media\\icon-glyph.png",
			-- API 1.9: the calls used without a check (API.GetMoverFrame, me.SuspendMover,
			-- me.IsPreviewing, API.GetFrame: 1.7) and API.GlowAround (1.9).
			needs = { 1, 9 },
			short = L["Essentials"],
			color = { 0.45, 0.6, 1 },
			blurb = L["Healer mana, combat timer and alert, pet and repair reminders, cursor cooldowns, enemies nearby, secondary stats, Buff Manners, Halo, nameplate damage, range cross, marker keys, graphics presets, instance reset note."],
		},
		module = { plugin = ADDON, label = L["Essentials"], defaults = ns.defaults, options = { pages = pages } },
		words = { open = L["Open"], pages = L["Its settings, a page each."] },
		hubIcon = "Interface\\AddOns\\" .. ADDON .. "\\Media\\glowey-hub.png",
		hubBlurb = L["Glowey's plugins, in one place."],
		hubDesc = L["Glowey's plugins, in one place."],
	}
	if ns.Hub then ns.Hub.Join(spec) else
		ns.DUI:RegisterPlugin(ADDON, spec.plugin)
		ns.DUI:RegisterModule(ADDON, spec.module)
	end
end)
if not ok then geterrorhandler()(err) end
