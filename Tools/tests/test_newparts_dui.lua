-- class: MAGE
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- The Repair Reminder, Instance Reset Note, Graphics Presets and Range Cross pages on Daylight UI's
-- REAL options window: every row is a shown row (labels, and the text rows by their words), the
-- grayed ones only where a switch says so (Alert Sound until Sound on Warning, Put Back Graphics
-- until something is applied). The Graphics Presets "Now and Preset" table shows whole: its row as
-- tall as every line it holds, and it grows and shrinks when Raids and Battlegrounds Too changes.
-- (The stand-in's GetStringHeight answers 14 for any text; here it counts the lines a font string
-- holds at its width, as the game's does, so the row's own measure can be checked.)
--[==[before
NAMES = { [133] = "Fireball", [116] = "Frostbolt", [5019] = "Shoot" }
C_Spell.GetSpellName = function(id) return NAMES[id] end
ACTIONS = { [7] = 133 }
HasAction = function(slot) return ACTIONS[slot] ~= nil end
GetActionInfo = function(slot) if ACTIONS[slot] then return "spell", ACTIONS[slot] end end
CV = { graphicsShadowQuality = "5", raidGraphicsShadowQuality = "3", graphicsViewDistance = "9", raidGraphicsViewDistance = "7",
	graphicsLiquidDetail = "3", raidGraphicsLiquidDetail = "1", graphicsSSAO = "4", raidGraphicsSSAO = "0" }
C_CVar.GetCVar = function(n) return CV[n] end
C_CVar.SetCVar = function(n, v) CV[n] = tostring(v) return true end
GetCVar = C_CVar.GetCVar SetCVar = C_CVar.SetCVar
]==]
-- Lines a font string holds at its width (7 px a letter, the stand-in's GetStringWidth), 14 px each.
do
	-- (The stand-in's method table, an upvalue of its __index, which stand_in.lua wraps a few times over.)
	local function Methods(fn, depth)
		for i = 1, 40 do
			local n, v = debug.getupvalue(fn, i)
			if not n then return nil end
			if n == "METHODS" then return v end
			if type(v) == "function" and depth < 10 then
				local m = Methods(v, depth + 1)
				if m then return m end
			end
		end
	end
	local v = Methods(getmetatable(UIParent:CreateFontString()).__index, 0)
	MEASURING = v ~= nil
	do
		if v then
			v.GetStringHeight = function(s)
				local t = tostring(s.__text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
				local w = s.__w or 0
				local lines = 0
				for line in (t .. "\n"):gmatch("(.-)\n") do
					local px = 7 * #line
					lines = lines + ((w > 0 and px > w) and math.ceil(px / w) or 1)
				end
				return 14 * lines
			end
		end
	end
end
Login() Advance(2)
-- (1.19.0: the parts new in 1.18.0 start off. The test turns its part on, as a player would.)
OFF_AT_START = {}
for _, k in ipairs({ "range", "repairReminder", "graphics", "markers", "instanceReset" }) do
	OFF_AT_START[k] = DaylightUI:Get("DaylightEssentials", k .. ".on")
	DaylightUI:Set("DaylightEssentials", k .. ".on", true)
end
Advance(0.5)
local D = DaylightUI
local ns = NSOF.DaylightEssentials
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local errBefore = #ERRORS
check("(the line-counting measure is in place)", MEASURING == true)

-- A shown row holding a shown text that starts with (or is) these words.
local function Row(root, words)
	local seen = {}
	local function walk(f)
		if seen[f] then return nil end
		seen[f] = true
		for _, r in ipairs({ f:GetRegions() }) do
			if r.GetText and r:IsVisible() then
				local t = r:GetText()
				if type(t) == "string" and t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):sub(1, #words) == words then return f, r end
			end
		end
		for _, c in ipairs({ f:GetChildren() }) do
			if c:IsVisible() then
				local a, b = walk(c)
				if a then return a, b end
			end
		end
	end
	return walk(root)
end

local PAGES = {
	{ "repairReminder", { "On", "Warn At", "Mute in Towns and Inns", "Sound on Warning", "Alert Sound", "Size", "Window Position" },
	  grayed = { ["Alert Sound"] = true } },
	{ "instanceReset", { "On" } },
	{ "graphics", { "On", "Preset", "Raids and Battlegrounds Too", "Apply Preset", "Put Back Graphics",
		"Takes effect at once, no restart.", "Setting: now > Balanced" }, grayed = { ["Put Back Graphics"] = true } },
	{ "range", { "On", "Range Spell", "Watching Fireball on a hidden bar.",
		"Updates on target change and when starting or stopping moving.", "A target moving while the player stands still isn't followed.", "Hide While in Range", "Only in a Fight",
		"Shape", "Size", "In Range", "Out of Range", "Window Position" } },
}
local win
for _, spec in ipairs(PAGES) do
	ns.Host.OpenOptions(spec[1]) Advance(1.5)
	win = _G.DaylightUIOptions
	check(spec[1] .. ": the options window is open on it", win ~= nil and win:IsVisible())
	for _, words in ipairs(spec[2]) do
		local row = win and Row(win, words)
		check(spec[1] .. ": shown row '" .. words .. "'", row ~= nil and row:IsVisible())
		if row and row.disabled ~= nil then
			local want = spec.grayed and spec.grayed[words] or false
			check(spec[1] .. ": '" .. words .. "' " .. (want and "grayed" or "not grayed"), (row.disabled == true) == want)
		end
	end
end

-- The Graphics Presets table: shown whole, and sized again when the raid switch changes.
-- (Opened once: the switch is flipped with the page open, as a player does, never opened again.)
ns.Host.OpenOptions("graphics") Advance(1.5)
local function Table()
	local row, fs = Row(_G.DaylightUIOptions, "Setting: now >")
	local text = fs and fs:GetText() or ""
	local lines = select(2, text:gsub("\n", "")) + 1
	return row, fs, text, lines
end
local GP
for _, part in ipairs(ns.parts) do if part.key == "graphics" then GP = part end end
local row, fs, text, lines = Table()
check("the table row shows the whole table", fs ~= nil and text == GP.Table(), text:sub(1, 80))
check("... with the raid part", text:find("Raids and Battlegrounds (Performance):", 1, true) ~= nil)
check("its row is as tall as all " .. lines .. " lines", row and row:GetHeight() >= 14 * lines + 16, row and row:GetHeight())
local tall = row and row:GetHeight() or 0
D:Set("DaylightEssentials", "graphics.raid", false) Advance(1)
row, fs, text, lines = Table()
check("raid switch off: the table drops its raid part", fs ~= nil and not text:find("Raids and Battlegrounds", 1, true) and text == GP.Table(), text)
check("... and its row shrinks to " .. lines .. " lines", row and row:GetHeight() < tall and row:GetHeight() >= 14 * lines + 16,
	row and row:GetHeight())
D:Set("DaylightEssentials", "graphics.raid", true) Advance(1)
row, _, text, lines = Table()
check("raid switch on again: the raid part and the full height are back", row and text:find("Raids and Battlegrounds", 1, true)
	and row:GetHeight() >= 14 * lines + 16 and row:GetHeight() == tall, row and row:GetHeight())

D.OptionsPanel.Toggle()
Advance(1.5)
local errs = {} for i = errBefore + 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
