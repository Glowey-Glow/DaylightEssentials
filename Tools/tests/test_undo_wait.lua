-- mods: InfoPanel,QoL
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Daylight UI 3.2's Undo and what XP Bar, Loot Sparkles and Nameplate Damage hold of Daylight UI's (XPBar.lua Replace,
-- LootSparkles.lua P.Setting, NameplateText.lua ApplyReplace), through its real options code. An option of ours that gives a hold back does it a frame later: given back inside the option's
-- own action, Daylight UI lists its own setting as the player's change, and its Undo then saves that setting as off for good.
-- For each of the six options that give a hold back:
--   U1 picked: still held in the same moment, given back a frame later
--   U2 Undo: the step doesn't name Daylight UI's setting; it is held again, and picking once more gives it back on, not off
--   U3 picked and picked back in one frame: held all along, Daylight UI's setting never announced
--   U4 an error in between: given back all the same, one wait and no more, and the next pick works as ever (once for each
--      file's wait: not again for Replace Other XP Bars, Who Keeps Quest Sparkles and Turn Off Daylight UI's Combat Text)
--   U5 the control: with the wait taken out U2 goes wrong, so U2 does look at the fault
-- Not here: the game's own timing of a frame, and Nameplate Damage in a group or a fight (the stand-in is alone, in no fight)
-- and the game's number switches it saves (the stand-in's always read "1").
--[==[before
DaylightUIDB = { version = 2, characters = { ["Tester-"] = { profile = "Healer", install = "installed" } },
	profileData = { ["Healer"] = { general = {}, positions = {}, modules = {} } } }
DaylightEssentialsSettings = { from = "dui", values = {}, movers = {} }
DaylightEssentialsDB = { guide = { welcomed = true, newsSeen = "1.18.0" } }
]==]
UnitLevel = function() return 20 end
UnitXP = function() return 4000 end
UnitXPMax = function() return 10000 end
IsPlayerAtEffectiveMaxLevel = function() return false end
GetXPExhaustion = function() return 1500 end

local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local function Report()
	local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
	return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
		#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
end

-- The waits, told from the files' other timers by what their function uses: "releasing" (XPBar.lua, NameplateText.lua),
-- "syncQueued" (LootSparkles.lua). waits: how many were asked for; lastWait: the last one's function; atOnce: run without
-- waiting, as before the fix (U5).
local waits, lastWait, atOnce = 0, nil, false
local WAITS = { ["XPBar.lua"] = "releasing", ["LootSparkles.lua"] = "syncQueued", ["NameplateText.lua"] = "releasing" }
local function IsWait(fn)
	local source = debug.getinfo(fn, "S").source or ""
	local own
	for file, name in pairs(WAITS) do if source:find("DaylightEssentials/" .. file, 1, true) then own = name end end
	if not own then return false end
	for i = 1, 60 do
		local name = debug.getupvalue(fn, i)
		if not name then return false end
		if name == own then return true end
	end
	return false
end
local After = C_Timer.After
C_Timer.After = function(delay, fn)
	if (delay or 0) == 0 and type(fn) == "function" and IsWait(fn) then
		waits, lastWait = waits + 1, fn
		if atOnce then return fn() end
	end
	return After(delay, fn)
end

Login() Advance(3)
local D = DaylightUI
local O = D.Options
local ns = NSOF.DaylightEssentials
local E = "DaylightEssentials"
-- (The player closes Daylight UI's window with Escape, as many times as it shows another page: while it is up nothing is
-- the player's change for Undo.)
local function CloseSetup()
	for _ = 1, 5 do
		if not D.API.IsSetupShown() then return end
		local f = _G.DaylightUIInstaller
		local fn = f and f.GetScript and f:GetScript("OnKeyDown")
		if fn then fn(f, "ESCAPE") end
		Advance(1)
	end
end
CloseSetup() Advance(12)
CloseSetup() Advance(1)
check("(Daylight UI's setup window is closed)", not D.API.IsSetupShown())
local Undo = O.Undo
if type(Undo) ~= "table" or type(Undo.Peek) ~= "function" or type(Undo.Back) ~= "function" or type(Undo.Open) ~= "function" then
	check("Daylight UI has the Undo this test works (3.2's Options.Undo)", false)
	return Report()
end

-- The row of an option of ours: by its key, or by its label (one with its own get and set has no key).
local function RowOf(key, label)
	for _, p in O.Pages() do
		for _, g in ipairs(p.groups or {}) do
			for _, it in ipairs(g.items or {}) do
				if (key and it.key == key and p.scope == E) or (label and it.label == label and it.set) then return p, it end
			end
		end
	end
end

local PLANTED = "planted by test_undo_wait"
local XP = { "InfoPanel", "xp.enabled" }
local QUEST = { "QoL", "lootSparkles" }
local TEXT = { "general", "sct.enabled" }
local function XpBase()
	D:Set(E, "xpBar.dock", "free")
	D:Set(E, "xpBar.replace", true)
	D:Set(E, "xpBar.enabled", true)
end
local function QuestBase()
	D:Set(E, "lootSparkles.quest", true)
	D:Set(E, "lootSparkles.takeQuest", true)
	D:Set(E, "lootSparkles.enabled", true)
end
local function TextBase()
	D:Set(E, "plateText.replace", true)
	D:Set(E, "plateText.enabled", true)
end
-- Whether NameplateText.lua's ListenCombat is running inside the wait's own function: ApplyReplace calls it last, after the let-go.
local function EndOfTextWait()
	local listening, level = false, 2
	while true do
		local info = debug.getinfo(level, "Sf")
		if not info then return false end
		local fn = info.func   -- (nil for a tail call's place)
		if fn and fn == lastWait then return listening end
		if fn and (info.source or ""):find("DaylightEssentials/NameplateText.lua", 1, true) then
			for i = 1, 60 do
				local name = debug.getupvalue(fn, i)
				if not name then break end
				if name == "combatHeard" then listening = true end
			end
		end
		level = level + 1
	end
end
-- open: its page; own: Daylight UI's setting; mine: ours; off, on: the row's values; plant(): makes the action or the wait
-- fail, and returns what takes that away again. (An option without one shares the wait of its part's other option.)
local hits = 0
local SPECS = {
	{ name = "XP Bar, On", open = "xpBar", key = "xpBar.enabled", own = XP, off = false, on = true, base = XpBase,
		free = function() D:Set(E, "xpBar.enabled", false) end,
		-- (After the let-go was asked for and before the action's end: XPBar.lua hides its box there.)
		plant = function()
			local box = _G.DaylightEssentialsXPBar
			local was = rawget(box, "Hide")
			rawset(box, "Hide", function()
				hits = hits + 1
				error(PLANTED)
			end)
			return function() rawset(box, "Hide", was) end
		end, plantFor = "action" },
	{ name = "Replace Other XP Bars", open = "xpBar", key = "xpBar.replace", own = XP, off = false, on = true, base = XpBase,
		free = function() D:Set(E, "xpBar.enabled", false) end },
	{ name = "Loot Sparkles, On", open = "lootSparkles", key = "lootSparkles.enabled", own = QUEST, off = false, on = true, base = QuestBase,
		free = function() D:Set(E, "lootSparkles.enabled", false) end,
		-- (In the wait's own function, after the let-go: LootSparkles.lua asks there whether it may write the game's settings.)
		plant = function()
			local was = InCombatLockdown
			InCombatLockdown = function(...)
				if (debug.getinfo(2, "S").source or ""):find("DaylightEssentials/LootSparkles.lua", 1, true) then
					hits = hits + 1
					error(PLANTED)
				end
				return was(...)
			end
			return function() InCombatLockdown = was end
		end, plantFor = "wait" },
	{ name = "Who Keeps Quest Sparkles", open = "lootSparkles", label = "Who Keeps Quest Sparkles", own = QUEST, off = "daylight", on = "essentials", base = QuestBase,
		free = function() D:Set(E, "lootSparkles.enabled", false) end },
	{ name = "Nameplate Damage, On", open = "plateText", key = "plateText.enabled", own = TEXT, off = false, on = true, base = TextBase,
		free = function() D:Set(E, "plateText.enabled", false) end,
		-- (In the wait's own function, after the let-go: NameplateText.lua reads On there once more, through GloweyLib's
		-- reader, which looks its Get up at each call.)
		plant = function()
			local impl = _G.GloweySettings.impl
			local was = impl.Get
			impl.Get = function(...)
				if EndOfTextWait() then
					hits = hits + 1
					error(PLANTED)
				end
				return was(...)
			end
			return function() impl.Get = was end
		end, plantFor = "wait" },
	{ name = "Turn Off Daylight UI's Combat Text", open = "plateText", key = "plateText.replace", own = TEXT, off = false, on = true, base = TextBase,
		free = function() D:Set(E, "plateText.enabled", false) end },
}

local FRAME = 0.05
local announced = {}
D.On("SettingChanged", function(scope, path) announced[#announced + 1] = tostring(scope) .. " " .. tostring(path) end)

for _, s in ipairs(SPECS) do
	local scope, path = s.own[1], s.own[2]
	local function Own() return D:Get(scope, path) end
	local function Held() return D.APIReport.HeldBy(scope, path) ~= nil end
	local function State() return "own " .. tostring(Own()) .. ", held " .. tostring(Held()) end
	-- Daylight UI's own setting on, and ours holding it off. (Ours first off: its own turned on while held is the player's pick.)
	local function Start()
		s.free() Advance(0.5)
		D:Set(scope, path, true) Advance(0.5)
		s.base() Advance(1)
		return Own() == false and Held()
	end
	local function Said() -- whether Daylight UI's setting was announced since `announced` was emptied
		for _, a in ipairs(announced) do if a == scope .. " " .. path then return true end end
		return false
	end
	local page, item
	local function Pick(value) return O.Set(page, item, value) end
	local function Names(step)
		local mine, theirs = false, false
		for _, c in ipairs(step and step.changes or {}) do
			if c.scope == E then mine = true end
			if c.scope == scope and c.path == path then theirs = true end
		end
		return mine, theirs
	end

	ns.Host.OpenOptions(s.open) Advance(1.5)
	Undo.Open()
	page, item = RowOf(s.key, s.label)
	check(s.name .. ": its row is on Daylight UI's options page", page ~= nil and _G.DaylightUIOptions ~= nil and _G.DaylightUIOptions:IsShown() == true)
	local started = Start()
	check(s.name .. ": (on, Daylight UI's own is held off)", started, State())
	if page and started then
		-- U1. FAULT: let go inside the option's own action.
		waits = 0
		Pick(s.off)
		check(s.name .. " U1: picked: still held in the same moment", Own() == false and Held(), State())
		Advance(FRAME)
		check(s.name .. " U1: a frame later it is given back, on", Own() == true and not Held(), State())
		check(s.name .. " U1: by one wait", waits == 1, waits)

		-- U2. FAULT: the same: the step holds Daylight UI's setting too, and Undo saves it as off.
		Advance(1)
		local mine, theirs = Names(Undo.Peek())
		check(s.name .. " U2: the step to undo is ours", mine)
		check(s.name .. " U2: and doesn't name Daylight UI's setting", not theirs)
		check(s.name .. " U2: Undo takes it back", Undo.Back() ~= nil)
		Advance(1)
		check(s.name .. " U2: held again", Own() == false and Held(), State())
		Pick(s.off) Advance(1)
		check(s.name .. " U2: picked again: Daylight UI's own is on, not left off", Own() == true and not Held(), State())
		Pick(s.on) Advance(1)
		check(s.name .. " U2: and back on: held", Own() == false and Held(), State())

		-- U3. FAULT: the wait lets go without asking again.
		announced = {}
		Pick(s.off)
		Pick(s.on)
		Advance(1)
		check(s.name .. " U3: picked back in the same frame: held all along", Own() == false and Held() and not Said(), State())

		-- U4. FAULT: XPBar.lua's `changing` left set by the error, so each wait asks for the next; LootSparkles.lua's
		-- `syncQueued` cleared after Sync, not before, so no later pick is ever heard; NameplateText.lua's `releasing` cleared
		-- after ApplyReplace, not before, so no later pick ever gives it back.
		if s.plant then
			waits, hits = 0, 0
			local unplant = s.plant()
			local ok, err = pcall(Pick, s.off)
			if s.plantFor == "action" then unplant() end
			Advance(FRAME)
			if s.plantFor == "wait" then unplant() end
			check(s.name .. " U4: (the error was met)", hits > 0 and (ok or tostring(err):find(PLANTED, 1, true) ~= nil), hits)
			check(s.name .. " U4: given back all the same", Own() == true and not Held(), State())
			Advance(2)
			check(s.name .. " U4: one wait, none after it", waits == 1, waits)
			-- (The planted error only: any other stays in the report's count.)
			for i = #ERRORS, 1, -1 do if ERRORS[i]:find(PLANTED, 1, true) then table.remove(ERRORS, i) end end
			Pick(s.on) Advance(1)
			check(s.name .. " U4: picked back: held", Own() == false and Held(), State())
			waits = 0
			Pick(s.off) Advance(1)
			check(s.name .. " U4: the next pick gives it back as ever", Own() == true and not Held() and waits == 1, State() .. ", waits " .. waits)
		end

		-- U5. The same steps as U2 without the wait.
		check(s.name .. " U5: (held, to start with)", Start(), State())
		atOnce, waits = true, 0
		Pick(s.off)
		check(s.name .. " U5: (without the wait it is let go at once)", waits == 1 and Own() == true, State())
		Advance(1)
		local _, named = Names(Undo.Peek())
		Undo.Back() Advance(1)
		Pick(s.off) Advance(1)
		check(s.name .. " U5: without the wait Undo names Daylight UI's setting and leaves it off (else this test shows nothing: Daylight UI's Undo changed)",
			named and Own() == false, State())
		atOnce = false
		s.free() Advance(0.5)
		D:Set(scope, path, true) Advance(0.5)
	end
	s.free() Advance(0.5)
end
return Report()
