-- Graphics Presets: three sets of the game's graphics quality settings (Performance, Balanced,
-- Quality), each shown beside what the game has now, applied with one press and put back exactly
-- with another. Our own values; only the game's own quality settings, the ones its Graphics page
-- lists for this client.
--
-- Which settings: the advanced quality list of Forever's Graphics page
-- (Blizzard_Settings_Shared\Mainline\GraphicsOverrides.lua CreateAdvancedSettingsTable and
-- CreateAdvancedRaidSettingsTable, loaded through [Family]\GraphicsOverrides.lua; the choices per
-- setting from Blizzard_SettingsDefinitions_Shared\Graphics.lua :134-265, the 0-9 sliders :70-81).
-- Each one asked for at run time (C_CVar.GetCVar; one the client lacks is left out) and each value
-- checked with the game's own IsGraphicsSettingValueSupported (Graphics.lua :101-106: a nonzero
-- answer means the machine can't, and the next lower value is used). Left out on purpose: the
-- overall Graphics Quality slider (the game's page re-derives every value from it), anti-aliasing,
-- render scale, resampling, the display and the Retail-only effects (ffx*, ResampleAlwaysSharpen),
-- every nameplate, soft-target and camera setting, and anything Daylight UI writes (its
-- SetCVar calls: sound volumes, nameplates, soft target, camera zoom, minimap rotation, combat
-- text, quests, chat; no graphics quality setting).
-- How the game applies them: its own page writes each with SetCVar and nothing more (their commit
-- flag is Apply only, Graphics.lua :64; no GxRestart or ClientRestart, which FinalizeCommit in
-- SettingsPanel.lua would need), so they take effect at once, no restart.
-- Raid: the raidGraphics* set the game uses in raids and battlegrounds while its "Raid and
-- Battleground" graphics switch is on (RAIDsettingsEnabled, left as the player has it).
-- Combat: applied or put back only out of a fight; asked in a fight, it waits for the end
-- (Host.AfterFight: PLAYER_REGEN_ENABLED). Apply and Put Back share one wait: the last one asked
-- replaces the other, and chat says so.
-- Saved: the value each setting had before the first Apply that changed it (a later Apply that
-- reaches more settings, the raid set turned on, adds those), all put back by Put Back or by Help >
-- Put Everything Back (P.Taken).

-- luacheck: read globals C_VideoOptions
local _, ns = ...
if ns.off then return end

local L = ns.L

local KEY = "graphics"
local G = ns.Reader(KEY)
local Safe = ns.Safe

local P = ns.Part({ key = KEY, label = L["Graphics Presets"] })

P.defaults = {
	-- 1.18.2: "on" is the switch (new parts start off); "enabled" was the 1.18.0-1.18.1 switch, kept
	-- at its old default with no row, only as the record Options.lua NewPartsOff reads.
	on = false,
	enabled = true,
	preset = "balanced",
	raid = true,
}

local function Game(name, fallback)
	local v = _G[name]
	return type(v) == "string" and v ~= "" and v or fallback
end

-- The settings: the game's label (a global string, already in the game's language), the cvar
-- name without and with "raid", and how each value reads (the game's own words, or a slider's
-- 1 to 10). gate: a C_VideoOptions ask the game's page makes before listing it.
local LEVELS6 = { "VIDEO_OPTIONS_LOW", "VIDEO_OPTIONS_FAIR", "VIDEO_OPTIONS_MEDIUM", "VIDEO_OPTIONS_HIGH",
	"VIDEO_OPTIONS_ULTRA", "VIDEO_OPTIONS_ULTRA_HIGH" }
local OFF5 = { "VIDEO_OPTIONS_DISABLED", "VIDEO_OPTIONS_LOW", "VIDEO_OPTIONS_MEDIUM", "VIDEO_OPTIONS_HIGH",
	"VIDEO_OPTIONS_ULTRA" }
local SETTINGS = {
	{ id = "ShadowQuality", label = "SHADOW_QUALITY", words = LEVELS6, max = 5 },
	-- (With PBR water the game's page names this one Legacy Liquid Detail, Graphics.lua :454.)
	{ id = "LiquidDetail", label = "LIQUID_DETAIL", pbrLabel = "LEGACY_LIQUID_DETAIL", words = { "VIDEO_OPTIONS_LOW",
		"VIDEO_OPTIONS_FAIR", "VIDEO_OPTIONS_MEDIUM", "VIDEO_OPTIONS_HIGH" }, max = 3 },
	-- (GraphicsOverrides.lua :9-11 / :39-41; choices Graphics.lua :169-177.)
	{ id = "PBRLiquidDetail", label = "PBR_LIQUID_DETAIL", words = { "VIDEO_OPTIONS_LOW", "VIDEO_OPTIONS_HIGH",
		"VIDEO_OPTIONS_ULTRA" }, max = 2, gate = "IsPBRWaterSupported" },
	{ id = "ParticleDensity", label = "PARTICLE_DENSITY", particles = true, max = 5, min = 1 },
	{ id = "SSAO", label = "SSAO_LABEL", words = OFF5, max = 4 },
	{ id = "DepthEffects", label = "DEPTH_EFFECTS", words = { "VIDEO_OPTIONS_DISABLED", "VIDEO_OPTIONS_LOW",
		"VIDEO_OPTIONS_MEDIUM", "VIDEO_OPTIONS_HIGH" }, max = 3 },
	{ id = "ComputeEffects", label = "COMPUTE_EFFECTS", words = { "VIDEO_OPTIONS_LOW", "VIDEO_OPTIONS_FAIR",
		"VIDEO_OPTIONS_MEDIUM", "VIDEO_OPTIONS_HIGH", "VIDEO_OPTIONS_ULTRA" }, max = 4 },
	{ id = "OutlineMode", label = "OUTLINE_MODE", words = { "VIDEO_OPTIONS_DISABLED", "VIDEO_OPTIONS_MEDIUM",
		"VIDEO_OPTIONS_HIGH" }, max = 2, gate = "IsOutlineModeSupported" },
	{ id = "TextureResolution", label = "TEXTURE_DETAIL", words = { "VIDEO_OPTIONS_LOW", "VIDEO_OPTIONS_FAIR",
		"VIDEO_OPTIONS_HIGH" }, max = 2 },
	{ id = "SpellDensity", label = "SPELL_DENSITY", words = { "VIDEO_OPTIONS_SFX_DENSITY_MIN",
		"VIDEO_OPTIONS_SFX_DENSITY_REDUCED", "VIDEO_OPTIONS_SFX_DENSITY_FULL" }, max = 2,
		gate = "IsSpellVisualDensitySystemSupported" },
	{ id = "ProjectedTextures", label = "PROJECTED_TEXTURES", words = { "VIDEO_OPTIONS_DISABLED",
		"VIDEO_OPTIONS_ENABLED" }, max = 1 },
	-- (GraphicsOverrides.lua :24-26 / :54-56; choices Graphics.lua :147-156.)
	{ id = "LightMode", label = "LIGHTING_MODE", words = { "VIDEO_OPTIONS_FAIR", "VIDEO_OPTIONS_MEDIUM",
		"VIDEO_OPTIONS_HIGH", "VIDEO_OPTIONS_ULTRA" }, max = 3, gate = "IsSecondaryLightingSupported" },
	{ id = "ViewDistance", label = "FARCLIP", max = 9 },
	{ id = "EnvironmentDetail", label = "ENVIRONMENT_DETAIL", max = 9 },
	{ id = "GroundClutter", label = "GROUND_CLUTTER", max = 9 },
}
P.SETTINGS = SETTINGS

-- Our presets (values in the game's own scale for each setting, in SETTINGS' order). Particles
-- never go to 0 (on some machines 0 turns combat cues off, Graphics.lua :182-184) and projected
-- textures stay on (spell areas on the ground).
local PRESETS = {
	performance = { ShadowQuality = 1, LiquidDetail = 0, PBRLiquidDetail = 0, ParticleDensity = 1, SSAO = 0,
		DepthEffects = 0, ComputeEffects = 0, OutlineMode = 1, TextureResolution = 1, SpellDensity = 1,
		ProjectedTextures = 1, LightMode = 0, ViewDistance = 2, EnvironmentDetail = 2, GroundClutter = 1 },
	balanced = { ShadowQuality = 2, LiquidDetail = 1, PBRLiquidDetail = 1, ParticleDensity = 3, SSAO = 1,
		DepthEffects = 1, ComputeEffects = 2, OutlineMode = 2, TextureResolution = 2, SpellDensity = 2,
		ProjectedTextures = 1, LightMode = 1, ViewDistance = 5, EnvironmentDetail = 5, GroundClutter = 4 },
	quality = { ShadowQuality = 4, LiquidDetail = 3, PBRLiquidDetail = 2, ParticleDensity = 4, SSAO = 3,
		DepthEffects = 3, ComputeEffects = 3, OutlineMode = 2, TextureResolution = 2, SpellDensity = 2,
		ProjectedTextures = 1, LightMode = 2, ViewDistance = 8, EnvironmentDetail = 8, GroundClutter = 7 },
}
-- Raids and battlegrounds get the next lighter preset (more players, more effects).
local RAID_OF = { performance = "performance", balanced = "performance", quality = "balanced" }
local ORDER = { "performance", "balanced", "quality" }
P.PRESETS, P.RAID_OF = PRESETS, RAID_OF

local function CVarName(s, raid) return (raid and "raidGraphics" or "graphics") .. s.id end

local function GetCVarNow(name)
	local get = (C_CVar and C_CVar.GetCVar) or _G.GetCVar
	if type(get) ~= "function" then return nil end
	local ok, v = pcall(get, name)
	if not ok or not Safe(v) or v == nil then return nil end
	return tostring(v)
end

local function SetCVarNow(name, value)
	local set = (C_CVar and C_CVar.SetCVar) or _G.SetCVar
	if type(set) ~= "function" then return false end
	local ok, done = pcall(set, name, tostring(value))
	return ok and done ~= false
end

-- Whether the game's page would list it (its gate) and the client has it.
local function Listed(s, raid)
	if s.gate then
		local V = C_VideoOptions
		local fn = V and V[s.gate]
		if type(fn) == "function" then
			local ok, yes = pcall(fn)
			if ok and yes == false then return false end
		end
	end
	return GetCVarNow(CVarName(s, raid)) ~= nil
end

-- The value to set: the preset's, or the nearest lower one this machine supports.
local function Supported(s, raid, value)
	local ask = _G.IsGraphicsSettingValueSupported
	if type(ask) ~= "function" then return value end
	local low = s.min or 0
	if raid and s.particles then low = 1 end
	for v = value, low, -1 do
		local ok, err = pcall(ask, CVarName(s, raid), v, raid and true or false)
		if not ok or not (type(err) == "number" and err > 0) then return v end
	end
	return value
end

-- How a value reads on the page.
function P.Word(s, value)
	local n = tonumber(value)
	if not n then return tostring(value or "?") end
	if s.particles then
		local V = C_VideoOptions
		local lit = V and type(V.IsSecondaryLightingSupported) == "function" and V.IsSecondaryLightingSupported()
		local list = lit and { "VIDEO_OPTIONS_LOW", "VIDEO_OPTIONS_FAIR", "VIDEO_OPTIONS_MEDIUM", "VIDEO_OPTIONS_HIGH",
			"VIDEO_OPTIONS_ULTRA" } or { "VIDEO_OPTIONS_DISABLED", "VIDEO_OPTIONS_LOW", "VIDEO_OPTIONS_FAIR",
			"VIDEO_OPTIONS_MEDIUM", "VIDEO_OPTIONS_HIGH", "VIDEO_OPTIONS_ULTRA" }
		return Game(list[n + 1] or "", tostring(n))
	end
	if s.words then return Game(s.words[n + 1] or "", tostring(n)) end
	return tostring(n + 1)   -- (the game's sliders read 1 to 10)
end

-- A setting's name as the game's page shows it.
function P.Label(s)
	if s.pbrLabel then
		local V = C_VideoOptions
		local ok, pbr = pcall(function() return V and V.IsPBRWaterSupported and V.IsPBRWaterSupported() end)
		if ok and pbr == true then return Game(s.pbrLabel, Game(s.label, s.id)) end
	end
	return Game(s.label, s.id)
end

-- What a preset sets: { { setting, cvar, now, want }, ... } for every listed setting.
function P.Plan(preset, withRaid)
	local out = {}
	for _, raid in ipairs(withRaid and { false, true } or { false }) do
		local values = PRESETS[raid and RAID_OF[preset] or preset]
		if values then
			for _, s in ipairs(SETTINGS) do
				local want = values[s.id]
				if want ~= nil and Listed(s, raid) then
					local name = CVarName(s, raid)
					out[#out + 1] = { s = s, raid = raid, cvar = name, now = GetCVarNow(name),
						want = Supported(s, raid, want) }
				end
			end
		end
	end
	return out
end

local function DB()
	local db = _G.DaylightEssentialsDB
	if type(db) ~= "table" then
		db = {}
		_G.DaylightEssentialsDB = db
	end
	return db
end

-- The player's own values: each setting's from before the first Apply that reached it, kept until
-- Put Back. Something kept is something taken (Help > Put Everything Back gives it back: Revert).
function P.Saved() return type(DB().graphicsWas) == "table" and next(DB().graphicsWas) ~= nil end
P.Taken = P.Saved

local function Say(text)
	local chat = _G.DEFAULT_CHAT_FRAME
	if chat and chat.AddMessage then
		chat:AddMessage(L["%s: %s"]:format("|cff73a0ff" .. L["Graphics Presets"] .. "|r", text))
	end
end

local NAMES = { performance = L["Performance"], balanced = L["Balanced"], quality = L["Quality"] }

local function Refresh()
	if ns.Host and ns.Host.RefreshOptions then pcall(ns.Host.RefreshOptions) end
end

-- What waits for the fight's end ("apply" or "revert"): the two share one wait (key "graphics"), so
-- the one asked last replaces the other, said in chat.
local waiting
local WORD = { apply = L["Apply"], revert = L["Put Back"] }
local function Wait(what, fn)
	local done = ns.Host.AfterFight(function()
		waiting = nil
		fn()
	end, "graphics")
	if not done then
		if waiting and waiting ~= what then
			Say(L["%s replaces the waiting %s."]:format(ns.Pop(WORD[what]), ns.Pop(WORD[waiting])))
		end
		waiting = what
	end
	return done
end

function P.Apply()
	if not G("on") then return false end
	local preset = G("preset")
	if not PRESETS[preset] then preset = "balanced" end
	local done = Wait("apply", function()
		local plan = P.Plan(preset, G("raid") ~= false)
		local db = DB()
		if type(db.graphicsWas) ~= "table" then db.graphicsWas = {} end
		local was = db.graphicsWas
		local n = 0
		for _, row in ipairs(plan) do
			-- (Kept once per setting: a later Apply adds the ones it reaches first, never replaces.)
			if row.now ~= nil and was[row.cvar] == nil then was[row.cvar] = row.now end
			if row.now ~= tostring(row.want) and SetCVarNow(row.cvar, row.want) then n = n + 1 end
		end
		Say(L["%s applied (%d changed)."]:format(ns.Pop(NAMES[preset]), n))
		Refresh()
	end)
	if not done then Say(L["applies when the fight ends."]) end
	return done
end

function P.Revert()
	if not P.Saved() then return false end
	local done = Wait("revert", function()
		local was = DB().graphicsWas
		if type(was) ~= "table" then return end
		local n = 0
		for name, value in pairs(was) do
			if GetCVarNow(name) ~= value and SetCVarNow(name, value) then n = n + 1 end
		end
		DB().graphicsWas = nil
		Say(L["graphics put back (%d changed)."]:format(n))
		Refresh()
	end)
	if not done then Say(L["puts back when the fight ends."]) end
	return done
end

-- The table on the page: each setting, its value now and the preset's (the preset's in gold
-- where it would change). Raid rows follow under their own heading.
function P.Table()
	local preset = G("preset")
	if not PRESETS[preset] then preset = "balanced" end
	local lines = { L["%s: now > %s"]:format(L["Setting"], NAMES[preset]) }
	local raidHead = false
	for _, row in ipairs(P.Plan(preset, G("raid") ~= false)) do
		if row.raid and not raidHead then
			raidHead = true
			lines[#lines + 1] = ""
			lines[#lines + 1] = L["Raids and Battlegrounds (%s):"]:format(NAMES[RAID_OF[preset]])
		end
		local want = P.Word(row.s, row.want)
		if row.now ~= tostring(row.want) then want = ns.Pop(want) end
		lines[#lines + 1] = L["%s: %s > %s"]:format(P.Label(row.s), P.Word(row.s, row.now), want)
	end
	return table.concat(lines, "\n")
end

local function Off(get) return get(KEY .. ".on") ~= true end

P.page = { id = KEY, label = L["Graphics Presets"],
	desc = L["The game's graphics settings in three presets, undone with one press."],
	groups = {
		{ label = L["Graphics Presets"], items = {
			{ type = "toggle", key = KEY .. ".on", label = L["On"] },
			{ type = "dropdown", key = KEY .. ".preset", label = L["Preset"], disabled = Off,
			  values = NAMES, order = ORDER,
			  tips = { { "performance", L["Most frames: short view, few effects."] },
				{ "balanced", L["Middle ground for most machines."] },
				{ "quality", L["Best look; needs a strong machine."] } } },
			{ type = "toggle", key = KEY .. ".raid", label = L["Raids and Battlegrounds Too"], disabled = Off,
			  desc = L["Sets the game's raid graphics one preset lighter."] },
			{ type = "button", label = L["Apply Preset"], text = L["Apply"], disabled = Off,
			  desc = L["Saves the current values first; only out of a fight."],
			  func = function() P.Apply() end },
			{ type = "button", label = L["Put Back Graphics"], text = L["Put Back"],
			  desc = L["Restores the values from before the first Apply."],
			  disabled = function() return not P.Saved() end,
			  func = function() P.Revert() end },
			{ type = "text", label = L["Takes effect at once, no restart. Raid values need the game's Raid and Battleground graphics on."] },
		} },
		{ label = L["Now and Preset"], items = {
			{ type = "text", label = function() return P.Table() end },
		} },
	} }

-- (A new preset or the raid switch: the table on the open page is drawn again.)
function P.Setting() Refresh() end
