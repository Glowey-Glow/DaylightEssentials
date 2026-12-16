-- class: HUNTER
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Pet Reminder: Pet Taunt Autocast. Off to start (no line with Growl on autocast in a dungeon).
-- Switched on: in a dungeon with Growl on autocast the player sees "Growl on autocast" and a
-- "Turn Autocast Off" button under it; a real Click() on the secure button runs the game's own
-- "/petautocastoff Growl" (its macrotext), the pet bar says autocast is off (PET_BAR_UPDATE) and the
-- line and button go. Solo outside an instance with it off: "Growl autocast off" and "Turn Autocast
-- On" (/petautocaston Growl). In a group outside: nothing. In a fight the line stays, the button
-- goes (it can't be armed there). Another rank's ID (14921, Growl rank 7) counts. Its row shows on
-- Daylight UI's real options window, and Key Bindings names the button.
--[==[before
NAMES = { [883] = "Call Pet", [2649] = "Growl", [14921] = "Growl", [16827] = "Claw" }
C_Spell.GetSpellName = function(id) return NAMES[id] end
KNOWN = { [883] = true }
IsPlayerSpell = function(id) return KNOWN[id] == true end
IsSpellKnown = IsPlayerSpell
PET = true
AUTOCAST = true
GROWL_ID = 2649
INSIDE, KIND = true, "party"
GROUPED = false
local exists = UnitExists
UnitExists = function(u) if u == "pet" then return PET end return exists(u) end
GetPetActionInfo = function(i)
	if i == 1 then return "PET_ACTION_ATTACK", nil, true, false, false, false, nil end
	if i == 4 then return "Growl", 132270, false, false, true, AUTOCAST, GROWL_ID end
	if i == 5 then return "Claw", 132140, false, false, true, true, 16827 end
	return nil
end
IsInInstance = function() return INSIDE, KIND end
IsInGroup = function() return GROUPED end
IsInRaid = function() return false end
UnitIsDeadOrGhost = function() return false end
IsMounted = function() return false end
UnitOnTaxi = function() return false end
UnitInVehicle = function() return false end
IsResting = function() return false end
]==]
Login() Advance(2)
local D = DaylightUI
local ns = NSOF.DaylightEssentials
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local errBefore = #ERRORS
-- The game's secure macro: /petautocastoff and /petautocaston set the pet's autocast (Forever's
-- SlashCommandsOverrides.lua:7-19, C_Spell.SetSpellAutoCastEnabled), then the pet bar updates.
RAN = {}
local secure = SecureAction
SecureAction = function(s, btn)
	local attr = s.__attr or {}
	local text = attr["*macrotext1"] or attr.macrotext1 or attr.macrotext
	if (attr["*type1"] or attr.type1 or attr.type) == "macro" and type(text) == "string" then
		RAN[#RAN + 1] = text
		local cmd, spell = text:match("^(/%S+)%s+(.+)$")
		if spell == "Growl" and cmd == "/petautocastoff" then AUTOCAST = false Fire("PET_BAR_UPDATE") end
		if spell == "Growl" and cmd == "/petautocaston" then AUTOCAST = true Fire("PET_BAR_UPDATE") end
	end
	return secure(s, btn)
end

local f = _G.DaylightEssentialsPetReminder
local function words()
	local body = f and f.__kids[1]
	for _, r in ipairs(body and body.__regions or {}) do if r.GetText and r:GetText() then return r:GetText() end end
end
local function showing() return f ~= nil and f:IsShown() == true end
local function button() return ns.PetTauntFix() end

D:Set("DaylightEssentials", "petReminder.notResting", false)
Fire("PET_BAR_UPDATE") Advance(0.5)
check("Pet Taunt Autocast is off to start (its default)", D:Get("DaylightEssentials", "petReminder.taunt") == false)
check("... so Growl on autocast in a dungeon shows nothing", not showing(), words())

D:Set("DaylightEssentials", "petReminder.taunt", true) Advance(0.5)
check("switched on, in a dungeon with Growl on autocast: the line shows", showing())
check("it reads 'Growl on autocast'", words() == "Growl on autocast", words())
local b, look = button()
check("the plain button under it reads 'Turn Autocast Off'", look and look:IsShown() and look.text:GetText() == "Turn Autocast Off",
	look and look.text:GetText())
check("the secure button is shown over it", b and b:IsShown())
check("its macro is the game's /petautocastoff Growl", b and b:GetAttribute("*macrotext1") == "/petautocastoff Growl",
	b and b:GetAttribute("*macrotext1"))
check("the key binding names it", _G["BINDING_NAME_CLICK DaylightEssentialsPetTauntFix:LeftButton"] == "Pet Reminder: Fix Taunt Autocast")
b:Click("LeftButton") Advance(0.5)
check("a real click ran the macro once", #RAN == 1 and RAN[1] == "/petautocastoff Growl", RAN[1])
check("... autocast off: the line goes", not showing())
check("... and the button with it", not b:IsShown() and not look:IsShown())

-- Solo outside an instance, autocast off: warns, and the button turns it on.
INSIDE, KIND = false, "none"
Fire("ZONE_CHANGED_NEW_AREA") Advance(0.5)
check("solo outside, autocast off: 'Growl autocast off'", showing() and words() == "Growl autocast off", words())
check("... the button reads 'Turn Autocast On'", look:IsShown() and look.text:GetText() == "Turn Autocast On", look.text:GetText())
check("... its macro is /petautocaston Growl", b:IsShown() and b:GetAttribute("*macrotext1") == "/petautocaston Growl",
	b:GetAttribute("*macrotext1"))
b:Click("LeftButton") Advance(0.5)
check("a click turns it on: nothing to warn", AUTOCAST == true and not showing())

-- In a group outside an instance: either is right, no line.
AUTOCAST = false GROUPED = true
Fire("GROUP_ROSTER_UPDATE") Advance(0.5)
check("in a group outside, autocast off: no line", not showing(), words())
GROUPED = false

-- A raid instance, another rank's ID on the bar.
INSIDE, KIND, AUTOCAST, GROWL_ID = true, "raid", true, 14921
Fire("ZONE_CHANGED_NEW_AREA") Advance(0.5)
check("a raid, Growl rank 7 (14921) on autocast: the line shows", showing() and words() == "Growl on autocast", words())

-- In a fight the line stays and the button goes; after it, the button is back.
COMBAT = true Fire("PLAYER_REGEN_DISABLED") Advance(0.5)
check("in a fight: the line stays", showing())
check("... the plain button is hidden", not look:IsShown())
COMBAT = false Fire("PLAYER_REGEN_ENABLED") Advance(0.5)
check("after the fight: the button is back, armed", look:IsShown() and b:IsShown()
	and b:GetAttribute("*macrotext1") == "/petautocastoff Growl", b:GetAttribute("*macrotext1"))

-- Switched off again: nothing.
D:Set("DaylightEssentials", "petReminder.taunt", false) Advance(0.5)
check("switched off: no line, no button", not showing() and not b:IsShown())

-- The row on Daylight UI's real options window.
local function Row(root, want)
	local seen = {}
	local function walk(fr)
		if seen[fr] then return nil end
		seen[fr] = true
		for _, r in ipairs({ fr:GetRegions() }) do
			if r.GetText and r:IsVisible() and r:GetText() == want then return fr end
		end
		for _, c in ipairs({ fr:GetChildren() }) do
			if c:IsVisible() then
				local a = walk(c)
				if a then return a end
			end
		end
	end
	return walk(root)
end
ns.Host.OpenOptions("petReminder") Advance(1.5)
local win = _G.DaylightUIOptions
check("the Pet Reminder page is open", win ~= nil and win:IsVisible())
local row = win and Row(win, "Pet Taunt Autocast")
check("shown row 'Pet Taunt Autocast'", row ~= nil and row:IsVisible())
D.OptionsPanel.Toggle() Advance(1)

local errs = {} for i = errBefore + 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
