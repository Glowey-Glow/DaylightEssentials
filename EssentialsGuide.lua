-- Glowey's Essentials' welcome on first launch (the engine: Guide.lua). No tour: its parts show up
-- in their own moments (a fight, a group, a missing pet, a key held), and each one's options page
-- has a live preview. The welcome says what it adds and what it can stand in for, and its main
-- button opens Essentials' options.
local _, ns = ...
local Guide = ns.Guide
if not Guide then return end
local L = ns.L

-- What changed, newest first: shown once after an update ("What's New" in the options shows them
-- again).
local NEWS = {
	{ version = "1.11.0", lines = {
		L["Works without Daylight UI: pages in Glowey's settings (/glowey), Glowey or Blizzard Style. With Daylight UI: its language, colors and scale."],
		L["Buff Manners: several players at once (Players Listed, 3 by default), a rebuff before yours run out, and Disable When Busy for crowds."],
		L["Move Window on each window's page: unlock to drag, then lock."],
		L["Quick Loot (off by default): takes everything as the loot window opens."],
	} },
}

Guide.Setup({
	name = "Glowey's Essentials",
	db = function() return _G.DaylightEssentialsDB end,
	-- (A player from before the welcome: anything saved besides the guide's own.)
	existing = function()
		local db = _G.DaylightEssentialsDB
		if type(db) ~= "table" then return false end
		for k in pairs(db) do
			if k ~= "guide" and k ~= "updateCheck" then return true end
		end
		return false
	end,
	intro = ns.standalone and L["Small screen extras. Each has a page in Glowey's settings (/glowey): live preview, settings, on/off switch."]
		or L["Small screen extras. Each has a page in Daylight UI's options (Plugins > Essentials): live preview, settings, on/off switch."],
	heading = L["What It Adds:"],
	takes = function()
		return {
			L["On from the start: Healer Mana, Combat Timer, Combat Alert, Pet Reminder (hunters, warlocks), Cursor Cooldowns, Enemy Nearby, Secondary Stats. Move each with Move Window on its page."],
			L["Buff Manners: one click buffs who buffed you and players nearby, several at once, plus a rebuff before yours run out."],
			L["Halo: hold a key for a ring of actions; point and let go to use one. Set the key on the Halo page first."],
			L["Nameplate Damage (off by default): damage numbers off enemy nameplates. When on, it replaces Daylight UI's combat text and the game's floating numbers."],
		}
	end,
	-- (2026-11-16: everyone gets the welcome once more with this release.)
	reset = "2026-11-16",
	news = NEWS,
	main = { label = L["Open Options"], fn = function() Guide.OpenOptions(ns.firstPage) end },
	decline = { label = L["Okay"], fn = function() end },
	-- Put Everything Back (the options' Help, Options.lua): what each part took over from Daylight UI
	-- or the game (its Taken(), Core.lua) given back by its Revert(), which turns its own hand-over
	-- off so the part's give-back puts back what it recorded. Hidden while nothing is taken.
	revert = {
		label = L["Put Everything Back"],
		-- (One sentence, then a short line each: what goes back, and what this leaves alone.)
		desc = table.concat({
			L["Gives back everything Essentials took over from Daylight UI and the game."],
			L["Missing Self Buffs goes back to Both."],
			L["Replace Other XP Bars, Turn Off Daylight UI's Combat Text and Who Keeps Quest Sparkles go back to Daylight UI and the game."],
			L["Not here: Loot Sparkles restores the game's settings when turned off. Show Enemy Nameplates is the game's own switch."],
		}, "\n"),
		available = function()
			for _, part in ipairs(ns.parts or {}) do
				if type(part.Taken) == "function" then
					local ok, yes = pcall(part.Taken)
					if ok and yes == true then return true end
				end
			end
			return false
		end,
		fn = function()
			for _, part in ipairs(ns.parts or {}) do
				-- (Only what's taken now: a switch of a part that's off is left as the player set it.)
				local taken = type(part.Taken) == "function" and select(2, pcall(part.Taken))
				if taken == true and type(part.Revert) == "function" then
					local ok, err = pcall(part.Revert)
					if not ok then geterrorhandler()(err) end
				end
			end
		end,
	},
})
