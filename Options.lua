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

-- 1.18.2: the parts new in 1.18.0 start off (their defaults say enabled = false). A player who had
-- one on and used it keeps it on, once. The saved data can't tell "left at the old default (on)"
-- from "turned on by hand": Daylight UI saves only what differs from the defaults (its DB.lua
-- OnLogout / StripDefaults), and so does Host without it (Host.lua PLAYER_LOGOUT Strip). So:
--   * What the part read last session comes from DaylightEssentialsSettings, read here as the file
--     loads (the .toc's LoadSavedVariablesFirst), before this session fills it. With Daylight UI
--     (from = "dui") it is Host's full copy of the values (Host.lua Mirror); without it (from =
--     "standalone") only what differed from the defaults, so no "enabled" there meant on.
--   * Off last session (switched off by hand): stays off, nothing written.
--   * On and used: any of its other settings changed from its defaults, a key bound (Marker Keys),
--     a preset applied and not put back (Graphics Presets): written on, kept on.
--   * On and never used: left to the new default, off; one chat line names those.
-- Runs once (DaylightEssentialsDB.newPartsOff), on the profile in use at that login.
local NEW_OFF = { "range", "repairReminder", "graphics", "markers", "instanceReset" }
ns.NEW_OFF = NEW_OFF
local MARKER_KEYS = { "CLICK DaylightEssentialsMarkerNext:LeftButton", "CLICK DaylightEssentialsMarkerClear:LeftButton",
	"CLICK DaylightEssentialsMarkerFocus:LeftButton" }

local function Same(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end

local function Copy(v)
	if type(v) ~= "table" then return v end
	local t = {}
	for k, x in pairs(v) do t[k] = Copy(x) end
	return t
end

-- Last session's values of the new parts, before anything this session writes them.
local lastSession
do
	local db, sv = rawget(_G, "DaylightEssentialsDB"), rawget(_G, ADDON .. "Settings")
	local done = type(db) == "table" and db.newPartsOff
	local from = type(sv) == "table" and sv.from
	if not done and type(sv) == "table" and type(sv.values) == "table" and (from == "dui" or from == "standalone") then
		lastSession = { from = from, parts = {} }
		for _, key in ipairs(NEW_OFF) do
			if type(sv.values[key]) == "table" then lastSession.parts[key] = Copy(sv.values[key]) end
		end
	end
end

local function PartDefaults(key)
	for _, part in ipairs(ns.parts) do
		if part.key == key then return part.defaults or {} end
	end
	return {}
end

-- Whether the player used a part: a setting of its own changed, or its own trace (keys, a preset).
local function Used(key, saved)
	local defaults = PartDefaults(key)
	for k, v in pairs(saved) do
		if k ~= "enabled" and defaults[k] ~= nil and not Same(v, defaults[k]) then return true end
	end
	if key == "markers" and type(GetBindingKey) == "function" then
		for _, command in ipairs(MARKER_KEYS) do
			local ok, k = pcall(GetBindingKey, command)
			if ok and k ~= nil then return true end
		end
	end
	if key == "graphics" then
		local db = rawget(_G, "DaylightEssentialsDB")
		local was = type(db) == "table" and db.graphicsWas
		if type(was) == "table" and next(was) ~= nil then return true end
	end
	return false
end

-- (Also run by the tests: returns the keys kept on and the keys left off.)
function ns.NewPartsOff()
	local db = _G.DaylightEssentialsDB
	if type(db) ~= "table" then
		db = {}
		_G.DaylightEssentialsDB = db
	end
	if db.newPartsOff then return {}, {} end
	db.newPartsOff = true
	local kept, off = {}, {}
	local last = lastSession
	lastSession = nil
	if not last then return kept, off end
	for _, key in ipairs(NEW_OFF) do
		local saved = last.parts[key]
		local wasOn
		if last.from == "dui" then
			wasOn = saved ~= nil and saved.enabled == true
		else
			wasOn = saved ~= nil and saved.enabled ~= false
		end
		if wasOn and Used(key, saved) then
			kept[#kept + 1] = key
			if ns.Get(key .. ".enabled") ~= true then pcall(ns.settings.Set, key .. ".enabled", true) end
		elseif wasOn then
			off[#off + 1] = key
		end
	end
	if #off > 0 then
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
	return kept, off
end
ns.me.On("Login", function() ns.NewPartsOff() end)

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
		local after = type(how) == "table" and how.after or part.key .. ".enabled"
		local at = #g.items + 1
		for i, item in ipairs(g.items) do
			if item.key == after then at = i + 1 break end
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
	if part.page and not (part.daylightOnly and ns.standalone) then pages[#pages + 1] = part.page end
end
-- (The page the welcome's Open Options shows: EssentialsGuide.lua.)
ns.firstPage = pages[1] and pages[1].id

-- The "Tell Me When a Newer Version Is Out" switch (Update.lua), on the first page.
if ns.UpdateGroup and pages[1] then table.insert(pages[1].groups, ns.UpdateGroup()) end
-- "Overlaps With Other Addons" (GloweyLib Clash.lua: the window of other addons doing the same jobs), there too.
if ns.ClashGroup and pages[1] then table.insert(pages[1].groups, ns.ClashGroup()) end
-- Help: Put Everything Back (Guide.lua's Revert row, EssentialsGuide.lua), on the first page too.
-- Essentials has no main tour, so Retake Tour is left out; What's New stays (it offers the What's
-- New tour, EssentialsGuide.lua).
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
