-- Glowey's Essentials: what other addons may do the same as its parts, and what of ours they must
-- not move, for GloweyLib's Clash.lua (the "Overlaps With Other Addons" window and its login note).
-- Only addons read in source or already named by the parts themselves are listed:
--   Quick Loot      QuickLoot.lua's OTHERS (Polestar, Leatrix Plus, Speedy AutoLoot, AutoLootPlus,
--                   Faster Loot; Daylight UI's own is the part's business). Polestar's is a setting
--                   of its own, "qol.fastLoot" (Polestar/QoL/QoL.lua:87, read through QoL.On at
--                   QoL/Toggles.lua:122), on its public table `Polestar` (Core/Init.lua:11) with
--                   Get / Set (Core/Init.lua:1020, :1068): Use Ours turns it off (kept, and put back
--                   with Use Theirs: GloweyLib Handover). The others have no switch read: both stay.
--   Loot Sparkles   Forever Loot Sparkles - Herbs & Ores (ForeverLootSparkles_Coloring): while it is
--                   loaded our glints wait (LootSparkles.lua CompanionLoaded), so it does the job.
-- Nothing here changes what a part does by itself: a pick in the window sets the part's own switch
-- (and Polestar's), as its page would. Buff Manners is named only for its command and keys.
-- luacheck: read globals C_AddOns

local ADDON, ns = ...
if ns.off or type(ns.Clash) ~= "table" then return end

local L = ns.L
local Clash = ns.Clash
local Set = ns.Settings.New(ADDON)

local function Get(path) return ns.Get(path) end

-- Polestar's own table, when it has the Get / Set read above.
local function Polestar()
	local P = rawget(_G, "Polestar")
	if type(P) ~= "table" or type(P.Get) ~= "function" or type(P.Set) ~= "function" then return nil end
	return P
end

local function PolestarOptions()
	local P = rawget(_G, "Polestar")
	-- (Its /polestar options: SlashCmdList.POLESTAR = ns.RunCommand, Core/Init.lua:1587; the
	-- "options" command, Core/Commands.lua:93.)
	if type(P) == "table" and type(P.RunCommand) == "function" then P.RunCommand("options") end
end

-- Polestar's Quick Loot switch, for GloweyLib Handover (off = false; a value it can't give reads
-- as on, its default).
local POLESTAR_LOOT = {
	off = false,
	ready = function() return Polestar() ~= nil end,
	get = function()
		local v = Polestar().Get("qol.fastLoot")
		if v == nil then return true end
		return v
	end,
	set = function(v)
		local P = Polestar()
		if not P then return false end
		return (pcall(P.Set, "qol.fastLoot", v))
	end,
}

Clash.Declare(ADDON, {
	id = "quickLoot", label = L["Quick Loot"], page = "quickLoot",
	rivals = {
		{ addon = "Polestar", name = "Polestar", options = PolestarOptions, handover = POLESTAR_LOOT },
		{ addon = "Leatrix_Plus", name = "Leatrix Plus" },
		{ addon = "SpeedyAutoLoot", name = "Speedy AutoLoot" },
		{ addon = "AutoLootPlus", name = "AutoLootPlus" },
		{ addon = "FasterLoot", name = "Faster Loot" },
	},
	status = function(addon)
		local ours = Get("quickLoot.enabled") == true
		local theirs = true
		if addon == "Polestar" and Polestar() then
			local ok, v = pcall(POLESTAR_LOOT.get)
			theirs = not (ok and v == false)
		end
		if ours and theirs then return "both" end
		if ours then return "ours" end
		return theirs and "theirs" or "none"
	end,
	use = function(side) Set.Set("quickLoot.enabled", side == "ours") end,
})

Clash.Declare(ADDON, {
	id = "lootSparkles", label = L["Loot Sparkles"], page = "lootSparkles",
	rivals = { { addon = "ForeverLootSparkles_Coloring", name = "Forever Loot Sparkles - Herbs & Ores" } },
	status = function() return "theirs" end,
})

-- The parts' own windows other addons must not move, hide or fade (the cursor's followers and the
-- ones holding secure buttons are left out; Clash.lua skips any protected frame by itself).
local FRAMES = {
	{ "combatTimer", L["Combat Timer"], "DaylightEssentialsCombatTimer" },
	{ "combatAlert", L["Combat Alert"], "DaylightEssentialsCombatAlert" },
	{ "healerMana", L["Healer Mana"], "DaylightEssentialsHealerMana" },
	{ "petReminder", L["Pet Reminder"], "DaylightEssentialsPetReminder" },
	{ "sealReminder", L["Seal Reminder"], "DaylightEssentialsSealReminder" },
	{ "castsLeft", L["Casts Left"], "DaylightEssentialsCastsLeft" },
	{ "stats", L["Secondary Stats"], "DaylightEssentialsStats" },
	{ "xpBar", L["XP Bar"], "DaylightEssentialsXPBar", { "GLOWEYXPDOCK" } },
	{ "enemyNearby", L["Enemy Nearby"], "DaylightEssentialsEnemyAlert", { "GLOWEYKOS" } },
}
for _, f in ipairs(FRAMES) do
	-- (No Casts Left for a class without mana: nothing of it to guard.)
	if not (f[1] == "castsLeft" and ns.HasMana() == false) then
		Clash.Declare(ADDON, { id = f[1], label = f[2], page = f[1], frames = { f[3] }, slash = f[4] })
	end
end

Clash.Declare(ADDON, {
	id = "halo", label = L["Halo"], page = "halo",
	slash = { "GLOWEYHALO" },
	bindings = {
		"CLICK DaylightEssentialsHaloButton:LeftButton", "CLICK DaylightEssentialsHaloButton2:LeftButton",
		"CLICK DaylightEssentialsHaloButton3:LeftButton", "CLICK DaylightEssentialsHaloButton4:LeftButton",
	},
})
Clash.Declare(ADDON, {
	id = "buffManners", label = L["Buff Manners"], page = "buffManners",
	slash = { "GLOWEYMANNERS" },
	bindings = { "CLICK DaylightEssentialsBuffMannersButton:LeftButton", "CLICK DaylightEssentialsBuffMannersNotNow:LeftButton" },
})
Clash.Declare(ADDON, {
	id = "statsKey", label = L["Secondary Stats"], page = "stats",
	bindings = { "CLICK DaylightEssentialsStatsFold:LeftButton" },
})
