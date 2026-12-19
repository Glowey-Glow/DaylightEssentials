-- Stance text: your stance, form or paladin aura by name ("Battle Stance"), and a shaman's weapon
-- imbues ("Windfury Weapon"), as one of DaylightUI's
-- unit frame texts (API's AddText). Its page's switch puts it on your player frame (below); on any
-- frame it can also be picked as an extra text's part, and is placed like DaylightUI's own texts.
-- It's white, as DaylightUI's own texts are: they're drawn with a black outline, which a dark ink
-- would turn into a smudge.

local _, ns = ...
if ns.off then return end

local L, API, me = ns.L, ns.API, ns.me
if type(me.AddText) ~= "function" then return end

local GetShapeshiftForm, GetShapeshiftFormInfo = GetShapeshiftForm, GetShapeshiftFormInfo

local function SpellName(id)
	if not id then return nil end
	if C_Spell and C_Spell.GetSpellName then
		local ok, name = pcall(C_Spell.GetSpellName, id)
		if ok and name then return name end
	end
	if GetSpellInfo then
		local ok, name = pcall(GetSpellInfo, id)
		if ok and name then return name end
	end
end

-- Paladin auras (first ranks: every rank has the name). They aren't forms on this client, so
-- they're read from your own buffs. (SpellName: Devotion, Retribution, Concentration, Shadow, Frost
-- and Fire Resistance, Sanctity. Crusader Aura, 32223, isn't in this client.)
local PALADIN_AURAS = { 465, 7294, 19746, 19876, 19888, 19891, 20218 }
-- The game may keep your buffs secret (in a fight, on some maps): the aura read last stands until
-- they can be read again (it's read again as the fight ends), rather than the text going blank.
local auraNames, lastAura
local function PaladinAura()
	if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return nil end
	if ns.AurasSecret() then return lastAura end
	if not auraNames then
		auraNames = {}
		for _, id in ipairs(PALADIN_AURAS) do
			local name = SpellName(id)
			if name then auraNames[name] = true end
		end
	end
	for i = 1, 40 do
		local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
		if not ok then return lastAura end
		if not ns.Safe(a) then return lastAura end
		if not a then break end
		local name, from = a.name, a.sourceUnit
		if not (ns.Safe(name) and ns.Safe(from)) then return lastAura end
		if from == "player" and auraNames[name] then
			lastAura = name
			return name
		end
	end
	lastAura = nil
end

local _, playerClass = UnitClass("player")

local function FormName()
	local form = type(GetShapeshiftForm) == "function" and GetShapeshiftForm() or 0
	if ns.Safe(form) and type(form) == "number" and form > 0 and type(GetShapeshiftFormInfo) == "function" then
		local _, _, _, spellID = GetShapeshiftFormInfo(form)
		local name = ns.Safe(spellID) and SpellName(spellID)
		if name then return name end
	end
	-- (Only a paladin has an aura: the walk through your buffs is skipped for everyone else.)
	if playerClass ~= "PALADIN" then return nil end
	return PaladinAura()
end

-- A shaman's weapon imbues (Rockbiter, Flametongue, Frostbrand, Windfury): on this client a kind of
-- weapon enchant of their own (C_Item.GetWeaponEnchantInfo, enchantType 3 "Imbue"; oils, stones and
-- poisons are 2). The game names one only in the weapon's tooltip, its green line ("Windfury 1"),
-- which is turned into the spell's name ("Windfury Weapon") when one of the imbue spells starts
-- with it. Read once per enchant: names are kept by enchant ID.
local IMBUE_TYPE = 3
local IMBUE_SPELLS = { 8017, 8024, 8033, 8232 }   -- Rockbiter, Flametongue, Frostbrand, Windfury Weapon
local HANDS = { { weapon = 0, slot = 16 }, { weapon = 1, slot = 17 } }
local imbueNames = {}      -- enchant ID -> its name
local spellNames

local function NameFromTooltip(slot)
	if not (C_TooltipInfo and C_TooltipInfo.GetInventoryItem) then return nil end
	local ok, info = pcall(C_TooltipInfo.GetInventoryItem, "player", slot)
	local lines = ok and type(info) == "table" and info.lines
	if type(lines) ~= "table" then return nil end
	if not spellNames then
		spellNames = {}
		for _, id in ipairs(IMBUE_SPELLS) do spellNames[#spellNames + 1] = SpellName(id) end
	end
	-- Green lines are the weapon's own "Equip:" bonuses too, so only one that names an imbue spell
	-- counts; else (a language where the line and the spell are worded apart) the green line with a
	-- time left in brackets, which a temporary enchant has and an equip bonus never does.
	local timed
	for i = 2, #lines do
		local line = lines[i]
		local text, c = line and line.leftText, line and line.leftColor
		if type(text) == "string" and ns.Safe(text) and type(c) == "table" then
			local r, g, bl = c.r, c.g, c.b
			if ns.Safe(g) and type(g) == "number" and g > 0.9 and (r or 0) < 0.2 and (bl or 0) < 0.2 then
				-- "Windfury 1 (5 min)" -> "Windfury"
				local base = text:gsub("%s*%(.-%)%s*$", ""):gsub("%s*%d+$", "")
				if base ~= "" then
					for _, name in ipairs(spellNames) do
						if name:sub(1, #base) == base then return name end
					end
					if not timed and text:find("%(.-%)%s*$") then timed = base end
				end
			end
		end
	end
	return timed
end

local function Imbues()
	if not (C_Item and C_Item.GetWeaponEnchantInfo) then return nil end
	local out
	for _, hand in ipairs(HANDS) do
		local ok, list = pcall(C_Item.GetWeaponEnchantInfo, hand.weapon)
		if ok and type(list) == "table" then
			for _, e in ipairs(list) do
				if type(e) == "table" and e.hasEnchant == true and e.enchantType == IMBUE_TYPE and ns.Safe(e.enchantID) then
					local id = e.enchantID
					local name = imbueNames[id]
					if name == nil then
						name = NameFromTooltip(hand.slot) or false
						if name then imbueNames[id] = name end
					end
					if name then
						out = out or {}
						-- (The same imbue on both hands is said once.)
						if out[1] ~= name then out[#out + 1] = name end
					end
				end
			end
		end
	end
	return out
end

-- Everything it says: the stance, form or aura, then a shaman's imbues, joined by " / ".
local function StanceName()
	local form = FormName()
	if playerClass ~= "SHAMAN" then return form end
	local ok, imbues = pcall(Imbues)
	if not ok then imbues = nil end
	if not imbues then return form end
	if form then table.insert(imbues, 1, form) end
	return table.concat(imbues, " / ")
end

-- ---------------------------------------------------------------------------------------------
-- Its page: one switch that puts it on your player frame (or takes it off)
-- ---------------------------------------------------------------------------------------------
-- DaylightUI's Add piece menu can't add a plugin's text (its menu choice "text:<kind>" is read
-- with a pattern that stops at the second colon of "DaylightEssentials:stance"), so the switch adds
-- it through the Unit Frames module's own Texts.Add, the function that menu calls. Placed in
-- DaylightUI's first free extra text slot; drag it where you like in Frames, Player, Design mode.

local KEY = "stance"
local KIND = ns.ADDON .. ":stance"

local P = ns.Part({ key = KEY, label = L["Stance / Aura / Form"] })
P.daylightOnly = true   -- a text on Daylight UI's player frame: no page without it (Options.lua)
P.defaults = { player = false, spot = "left", size = 11, x = 3, y = 7 }

-- Where it sits: the same choices as DaylightUI's extra text card (its Spots), else these.
local Spots = ns.DUI and ns.DUI.Spots
local SPOT_LABELS = type(Spots) == "table" and type(Spots.LABELS) == "table" and Spots.LABELS
	or { left = "Left", center = "Center", right = "Right" }
local SPOT_ORDER = type(Spots) == "table" and type(Spots.ORDER) == "table" and Spots.ORDER
	or { "left", "center", "right" }
local function off(get) return get(KEY .. ".player") ~= true end
P.page = { id = KEY, label = L["Stance / Aura / Form"],
	desc = L["Stance, form, aura or shaman weapon imbue on the player frame."],
	groups = {
		{ label = L["Stance / Aura / Form"], items = {
			{ type = "toggle", key = KEY .. ".player", label = L["On Player Frame"],
			  desc = L["As white text."],
			  tips = { { "on", L["Move it: Frames > Player, in Design mode."] } } },
			{ type = "dropdown", key = KEY .. ".spot", label = L["Position"], values = SPOT_LABELS, order = SPOT_ORDER,
			  desc = L["On the player frame, or just outside it."], disabled = off },
			{ type = "slider", key = KEY .. ".size", label = L["Text Size"], min = 6, max = 30, step = 1, disabled = off },
			{ type = "slider", key = KEY .. ".x", label = L["Text Left / Right"], min = -50, max = 50, step = 1, unit = "px",
			  disabled = off },
			{ type = "slider", key = KEY .. ".y", label = L["Text Up / Down"], min = -50, max = 50, step = 1, unit = "px",
			  disabled = off },
		} },
	} }

-- Its place, from this page: written into the slot's own settings (what its card in Frames,
-- Player shows) as it's added and each time one of them changes here.
local PLACE = { "spot", "size", "x", "y" }

-- Saved through Daylight UI's public me.SetSetting (API 1.26, API.md "Daylight UI's settings in your
-- own window"), as a click on that card's row would, from this page's controls: the row's checks
-- (range, choices) apply, and Daylight UI tells its module. Its rows show once the slot is shown
-- (Texts.Add), so this runs after it. A Daylight UI older than API 1.26 has no SetSetting: the slot
-- keeps the place Daylight UI gives it.
local function Place(slot)
	if type(me) ~= "table" or type(me.SetSetting) ~= "function" then return end
	local base = "player.texts." .. slot .. "."
	for _, field in ipairs(PLACE) do
		local v = ns.API.GetSetting(ns.ADDON, KEY .. "." .. field)
		if v ~= nil then pcall(me.SetSetting, "UnitFrames", base .. field, v) end
	end
end

local function UFTexts()
	local DUI = ns.DUI or _G.DaylightUI   -- (ns.DUI: Host.lua; the global only in the offline tests)
	local okM, mod = false, nil
	if type(DUI) == "table" and type(DUI.GetModule) == "function" then okM, mod = pcall(DUI.GetModule, DUI, "UnitFrames") end
	if not okM then return nil end
	local T = type(mod) == "table" and type(mod.ns) == "table" and mod.ns.Texts
	if type(T) == "table" and type(T.Add) == "function" and type(T.Remove) == "function" then return T, mod.ns end
end

-- The player frame's extra text slots showing it.
local function SlotsShowing(UFns)
	local out = {}
	for _, slot in ipairs(UFns.TEXT_SLOTS or {}) do
		local base = "player.texts." .. slot .. "."
		local ok, show = pcall(API.GetSetting, "UnitFrames", base .. "show")
		if ok and show == true then
			for _, part in ipairs({ "kind", "kind2", "kind3" }) do
				local got, kind = pcall(API.GetSetting, "UnitFrames", base .. part)
				if got and kind == KIND then out[#out + 1] = slot break end
			end
		end
	end
	return out
end

function P.Setting(path)
	local T, UFns = UFTexts()
	if not T then return end
	if path ~= KEY .. ".player" then
		-- (Its place changed here: the text on your frame follows.)
		for _, field in ipairs(PLACE) do
			if path == KEY .. "." .. field then
				for _, slot in ipairs(SlotsShowing(UFns)) do Place(slot) end
			end
		end
		return
	end
	local want = ns.API.GetSetting(ns.ADDON, KEY .. ".player") == true
	local have = SlotsShowing(UFns)
	if want and #have == 0 then
		-- (Daylight UI's UnitFrames texts are inside it, not its API: called carefully.)
		local ok, slot = pcall(T.Add, "player", KIND)
		if not ok then return end
		if slot then
			Place(slot)
		else
			if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff73a0ffEssentials|r: " .. L["All 4 extra player frame texts are in use: remove one first."]) end
		end
	elseif not want then
		for _, slot in ipairs(have) do pcall(T.Remove, "player", "texts", slot) end
	end
end

-- ---------------------------------------------------------------------------------------------
-- The name, worked out again only when it can have changed
-- ---------------------------------------------------------------------------------------------
-- The text is drawn again many times a second in combat (with your health and the other parts of
-- its slot), while the name changes only with a form, an aura or a weapon. So it's kept, and
-- worked out again after one of the events below. Daylight UI draws the text on those events too,
-- maybe before this frame has heard of them, so a name that turns out new is drawn again here
-- (through Unit Frames' Texts.Update, as Texts.Add above: called carefully). Without that call
-- the name is worked out on every draw, as before.

local name, dirty = nil, true
local drawn = setmetatable({}, { __mode = "k" })   -- frames it was drawn on
local redraw                                        -- Texts.Update, false without it, nil until asked

local watch = CreateFrame("Frame")
watch:Hide()
-- (One look per frame, however many events came in it.)
watch:SetScript("OnUpdate", function(self)
	self:Hide()
	if not dirty then return end
	-- (A failure is left for the next draw, where Daylight UI reports it.)
	local ok, now = pcall(StanceName)
	if not ok then return end
	local before = name
	name, dirty = now, false
	if name ~= before and redraw then
		for f in pairs(drawn) do pcall(redraw, f, KIND) end
	end
end)
watch:SetScript("OnEvent", function(self, event, _, info)
	-- (A buff's timer or stacks refreshed change no stance, aura or form: only one added or taken
	-- away does. Hidden lists count as a change.)
	if event == "UNIT_AURA" and type(info) == "table" and ns.Safe(info) and ns.Safe(info.isFullUpdate)
		and not info.isFullUpdate then
		local added, removed = info.addedAuras, info.removedAuraInstanceIDs
		if ns.Safe(added) and ns.Safe(removed) and not (type(added) == "table" and #added > 0)
			and not (type(removed) == "table" and #removed > 0) then
			return
		end
	end
	dirty = true
	if redraw then self:Show() end
end)

local added = me.AddText("stance", {
	label = L["Stance/Aura/Form"],
	-- (Stances and forms are auras on you: UNIT_AURA; a form's new power type too. A stance's rage
	-- cut needs no "power": the stance's own aura and form events come with it.)
	on = { "identity", "flags" },
	-- (A weapon imbue put on or run out: the weapon changes, UNIT_INVENTORY_CHANGED.)
	events = { "UNIT_AURA", "UNIT_DISPLAYPOWER", "UNIT_INVENTORY_CHANGED" },
	sample = SpellName(2457) or "Battle Stance",
	text = function(unit, frame)
		if unit ~= "player" then return nil end
		if redraw == nil then
			local T = UFTexts()
			redraw = T and type(T.Update) == "function" and T.Update or false
		end
		if frame then drawn[frame] = true end
		if dirty or not redraw then name, dirty = StanceName(), false end
		return name   -- (no color: DaylightUI's own white)
	end,
})

if added then
	watch:RegisterUnitEvent("UNIT_AURA", "player")
	watch:RegisterUnitEvent("UNIT_DISPLAYPOWER", "player")
	watch:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player")
	watch:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
	watch:RegisterEvent("UPDATE_SHAPESHIFT_FORMS")
	watch:RegisterEvent("PLAYER_ENTERING_WORLD")
	-- (Buffs kept secret in the fight can be read again once it ends.)
	watch:RegisterEvent("PLAYER_REGEN_ENABLED")
	-- (A weapon imbue run out, where the client has the event.)
	pcall(watch.RegisterEvent, watch, "WEAPON_ENCHANT_CHANGED")
end
