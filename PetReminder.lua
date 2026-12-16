-- Pet Reminder: for hunters and warlocks, a warning line while your pet is missing ("No pet") or
-- set to passive ("Pet is passive"), in a gentle pulse. Quiet while you're mounted, on a flight,
-- dead, in a vehicle, resting in a town or inn (a choice), and for a warlock who sacrificed the
-- demon on purpose (Demonic Sacrifice's buff). Only once you can call a pet (a hunter's Call Pet,
-- a warlock's first demon). Move it with /dui unlock.
-- What it costs: nothing for other classes; for these, a look when the pet, its bar, your mount
-- or your resting changes (gathered to one look a moment later). No timers while it's quiet.
--
-- Pet Taunt Autocast (off to start): the pet's taunt (Growl, the Voidwalker's Torment and
-- Suffering, the Felguard's Anguish: every "Taunts ..." spell on the client's pet skill lines,
-- SkillLineAbility + SpellEffect 63/114, build 1.60.1.71346) read from the pet bar
-- (GetPetActionInfo: autoCastAllowed, autoCastEnabled, spellID; Blizzard's PetActionBar.lua:110). In a
-- dungeon or raid (IsInInstance "party"/"raid") it warns while autocast is on; solo outside one,
-- while it's off; in a group outside, never. The fix is one press of a secure button whose macro is
-- the game's own /petautocastoff or /petautocaston <spell> (GlobalStrings SLASH_PET_AUTOCASTOFF1 /
-- SLASH_PET_AUTOCASTON1; SlashCommandsOverrides.lua:7-19 runs C_Spell.SetSpellAutoCastEnabled).
-- The macro sets a state, never toggles, so a stale press does nothing wrong. The button is armed,
-- shown and placed out of a fight only (a state driver hides it in one, as Buff Manners' prompt);
-- the key binding "Pet Reminder: Fix Taunt Autocast" presses it (a controller button bound there).
-- PET_BAR_UPDATE says when autocast changes (PetActionBar.lua:72), so no timer.

local _, ns = ...
if ns.off then return end

local L = ns.L

local API = ns.API
local KEY = "petReminder"
local G = ns.Reader(KEY)
local Safe = ns.Safe

local P = ns.Part({ key = KEY, label = L["Pet Reminder"] })

P.defaults = {
	enabled = true,
	missing = true,
	passive = true,
	notResting = true,
	glow = true,
	scale = 1,
	taunt = false,
}

-- The fix's key, set on the page as Marker Keys' are (its row and key box: MarkerKeys.lua,
-- ns.KeyBinds) or in Key Bindings, AddOns: the same binding. The row shows while Pet Taunt Autocast
-- is on, for a class with a pet.
local FIX = "DaylightEssentialsPetTauntFix"
local PET_CLASS = { HUNTER = true, WARLOCK = true }
local function TauntRelevant(get)
	local _, token = UnitClass("player")
	return PET_CLASS[token] == true and get(KEY .. ".taunt") == true
end
local keysAdded = false
local function Keys()
	local K = ns.KeyBinds
	if K and not keysAdded then
		keysAdded = true
		K.Add({ id = FIX, label = L["Fix Taunt Autocast"], part = L["Pet Reminder"], key = KEY,
			live = function() return TauntRelevant(ns.Get) end })
	end
	return K
end

P.page = { id = KEY, label = L["Pet Reminder"],
	desc = L["Hunters and warlocks: warns while the pet is missing or passive."],
	groups = {
		{ label = L["Pet Reminder"], items = {
			{ type = "toggle", key = KEY .. ".enabled", label = L["On"] },
			{ type = "toggle", key = KEY .. ".missing", label = L["Pet Missing"],
			  desc = L["Not under Demonic Sacrifice."] },
			{ type = "toggle", key = KEY .. ".passive", label = L["Pet on Passive"] },
			{ type = "toggle", key = KEY .. ".taunt", label = L["Pet Taunt Autocast"],
			  desc = L["Warns when the pet's taunt autocast is wrong for the place."],
			  tips = { { "row", L["Dungeons and raids: warns while on. Solo outside: warns while off."] },
				{ "row", L["A button under the warning sets it, out of a fight."] } } },
			{ type = "button", label = L["Fix Taunt Autocast"],
			  hidden = function(get) return not TauntRelevant(get) end,
			  disabled = function(get) return get(KEY .. ".enabled") ~= true end,
			  tips = { { "row", L["Escape cancels, Clear removes it. Also in Key Bindings > AddOns > Glowey's Essentials."] } },
			  text = function()
				local K = Keys()
				return K and K.KeyText(FIX) or L["Not Set"]
			  end,
			  func = function()
				local K = Keys()
				if K then K.KeyBox(FIX) end
			  end },
			{ type = "toggle", key = KEY .. ".notResting", label = L["Mute in Towns and Inns"] },
			{ type = "toggle", key = KEY .. ".glow", label = L["Glow"],
			  desc = L["Daylight UI's glow around the warning."] },
			{ type = "slider", key = KEY .. ".scale", label = L["Size"], min = 0.7, max = 2, step = 0.05, unit = "%" },
		} },
	} }

-- The spell that lets a class call a pet, any rank (the warning waits until one is known).
local CALLS = {
	HUNTER = { 883 },                    -- Call Pet
	WARLOCK = { 688, 697, 712, 691 },    -- Summon Imp, Voidwalker, Succubus, Felhunter
}
-- Demonic Sacrifice's buffs (the warlock gave the demon up on purpose): the four its tooltip names
-- (Spell 18788's description reads 18789-18792). The Felguard's, 35701, isn't in this client.
local SACRIFICE = { 18789, 18790, 18791, 18792 }

local frame, body, text, pulse   -- frame: what /dui unlock moves; body: the line, sized by its setting
local W, H = 220, 30
-- Held by its bottom edge (until moved): a bigger Size grows up, away from Repair Reminder's line,
-- which hangs by its top edge 6 px below (RepairReminder.lua). The two never touch at any Size.
local DEFAULT = { "BOTTOM", UIParent, "CENTER", 0, 98 }
local class
local looking = false

local function Known(list)
	for _, id in ipairs(list or {}) do
		if ns.SpellKnown(id) then return true end
	end
	return false
end

-- (The game can keep the sacrifice's buff secret in a fight, and the read then finds nothing: the
-- answer read before the fight stands until the buff can be read again.)
local sacrificed = false
local function Sacrificed()
	if class ~= "WARLOCK" or not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then return false end
	for _, id in ipairs(SACRIFICE) do
		if ns.SpellAuraSecret(id) then return sacrificed end
	end
	for _, id in ipairs(SACRIFICE) do
		local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
		if not ok or not Safe(aura) then return sacrificed end
		if aura ~= nil then
			sacrificed = true
			return true
		end
	end
	sacrificed = false
	return false
end

local function Passive()
	if not GetPetActionInfo then return false end
	for i = 1, NUM_PET_ACTION_SLOTS or 10 do
		local name, _, _, active = GetPetActionInfo(i)
		if name == "PET_MODE_PASSIVE" then return Safe(active) and active == true end
	end
	return false
end

-- Pet taunts by spell ID, every rank (client data, see the top): Growl, Torment, Suffering, Anguish.
local TAUNTS = {}
for _, id in ipairs({ 2649, 14916, 14917, 14918, 14919, 14920, 14921,   -- Growl (Pet - Generic)
	3716, 7809, 7810, 7811, 11774, 11775,                                   -- Torment (Voidwalker)
	17735, 17750, 17751, 17752,                                             -- Suffering (Voidwalker)
	427742 }) do                                                            -- Anguish (Felguard)
	TAUNTS[id] = true
end
ns.PET_TAUNTS = TAUNTS
-- Their names in the client's language (a pet bar may hold another rank's ID than these).
local tauntNames
local function TauntNames()
	if not tauntNames then
		tauntNames = {}
		local get = C_Spell and C_Spell.GetSpellName
		for t in pairs(TAUNTS) do
			local ok, n = pcall(get, t)
			if ok and Safe(n) and type(n) == "string" and n ~= "" then tauntNames[n] = true end
		end
	end
	return tauntNames
end

local function SpellName(id)
	if type(id) ~= "number" or not (C_Spell and C_Spell.GetSpellName) then return nil end
	local ok, n = pcall(C_Spell.GetSpellName, id)
	if ok and Safe(n) and type(n) == "string" and n ~= "" then return n end
	return nil
end

-- The pet's taunt on its bar: its name and whether autocast is on, or nil (none, or unreadable).
local function Taunt()
	if not GetPetActionInfo then return nil end
	for i = 1, NUM_PET_ACTION_SLOTS or 10 do
		local ok, name, _, isToken, _, allowed, enabled, spellID = pcall(GetPetActionInfo, i)
		if ok and Safe(name) and Safe(isToken) and Safe(allowed) and Safe(enabled) and Safe(spellID)
			and type(name) == "string" and not isToken and allowed then
			local spellName = SpellName(spellID)
			if (type(spellID) == "number" and TAUNTS[spellID]) or TauntNames()[name] or (spellName and TauntNames()[spellName]) then
				return spellName or name, enabled == true
			end
		end
	end
	return nil
end

-- Where autocast should be now: false (off: a dungeon or raid), true (on: solo outside one), or nil
-- (no rule: a group outside an instance, a battleground or arena).
local function TauntWanted()
	local ok, inside, kind = pcall(IsInInstance)
	if not ok or not Safe(inside) or not Safe(kind) then return nil end
	if inside then
		if kind == "party" or kind == "raid" then return false end
		return nil
	end
	if (IsInGroup and IsInGroup()) or (IsInRaid and IsInRaid()) then return nil end
	return true
end

local function Quiet()
	if UnitIsDeadOrGhost("player") then return true end
	if IsMounted and IsMounted() then return true end
	if UnitOnTaxi and UnitOnTaxi("player") then return true end
	if UnitInVehicle and UnitInVehicle("player") then return true end
	if G("notResting") and IsResting() then return true end
	return false
end

-- What to warn about now, or nil; for the taunt, the fix too: { name = spell, on = wanted }.
local function Warning()
	if not G("enabled") or not CALLS[class] or not Known(CALLS[class]) or Quiet() then return nil end
	if not UnitExists("pet") then
		if G("missing") and not Sacrificed() then return L["No pet"] end
		return nil
	end
	if G("passive") and Passive() then return L["Pet is passive"] end
	if G("taunt") == true then
		local name, on = Taunt()
		local want = name and TauntWanted()
		if name and want ~= nil and on ~= want then
			return (on and L["%s on autocast"] or L["%s autocast off"]):format(name), { name = name, on = want }
		end
	end
	return nil
end

local ShowFix   -- (below)
local function Show(word, fix)
	if word then
		text:SetText(word)
		local scale = G("scale") or 1
		body:SetScale(scale)
		-- (With the fix button under the line, the frame covers it too.)
		local h = fix and H * 2 or H
		frame:SetSize(W * scale, h * scale)
		body:SetSize(W, h)
		text:ClearAllPoints()
		if fix then text:SetPoint("TOP", body, "TOP", 0, -6) else text:SetPoint("CENTER", body, "CENTER", 0, 0) end
		if not frame:IsShown() then
			frame:SetAlpha(1)
			frame:Show()
			if ns.MotionOn() then pulse:Play() end   -- (no pulse with motion off)
		end
		-- (The glow asked for only when it turns on or off, not on every look; a setting asks again.)
		local glow = G("glow") ~= false
		if glow ~= frame.glowOn then
			frame.glowOn = glow
			ns.Glow(frame, glow)
		end
	elseif frame:IsShown() then
		frame.glowOn = false
		ns.Glow(frame, false)
		pulse:Stop()
		frame:Hide()
	end
	ShowFix(word and fix or nil)
end

-- The fix: a secure button laid over the plain one under the warning (out of a fight only).
local fixHolder, fixButton, fixLook
local fixWanted   -- the fix asked for now (nil: none)
local function FixPlace()
	if not fixButton then return end
	if InCombatLockdown() then
		ns.Host.AfterFight(FixPlace, "petTauntFix")
		return
	end
	local want = fixWanted
	local l, t = fixLook:GetLeft(), fixLook:GetTop()
	if not (want and frame:IsShown() and fixLook:IsShown() and l and t) then
		fixButton:Hide()
		fixButton:SetAttribute("*macrotext1", "")
		return
	end
	local s = fixLook:GetEffectiveScale() / UIParent:GetEffectiveScale()
	fixHolder:ClearAllPoints()
	fixHolder:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * s, t * s)
	fixHolder:SetSize(fixLook:GetWidth() * s, fixLook:GetHeight() * s)
	fixHolder:SetFrameStrata(frame:GetFrameStrata())
	fixHolder:SetFrameLevel(frame:GetFrameLevel() + 20)
	fixButton:SetAttribute("*macrotext1", (want.on and "/petautocaston " or "/petautocastoff ") .. want.name)
	fixButton:Show()
end

local function BuildFix()
	if fixButton then return end
	fixLook = API.Button(body, L["Turn Autocast Off"], 22)
	fixLook:SetPoint("BOTTOM", body, "BOTTOM", 0, 4)
	fixLook:EnableMouse(false)
	fixLook:Hide()
	-- (Hidden in every fight by its state driver: placed, shown and given its macro out of one.)
	fixHolder = CreateFrame("Frame", "DaylightEssentialsPetTauntHolder", UIParent, "SecureHandlerStateTemplate")
	fixHolder:SetSize(1, 1)
	RegisterStateDriver(fixHolder, "visibility", "[combat] hide; show")
	fixButton = CreateFrame("Button", "DaylightEssentialsPetTauntFix", fixHolder, "SecureActionButtonTemplate")
	fixButton:SetAllPoints(fixHolder)
	-- Both: the template acts on the one the game's "cast on key down" choice says.
	fixButton:RegisterForClicks("AnyUp", "AnyDown")
	-- "*": the left click whatever is held with it (or a key like Shift+P).
	fixButton:SetAttribute("*type1", "macro")
	fixButton:SetAttribute("*macrotext1", "")
	local hl = fixButton:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.08)
	fixButton:Hide()
end

-- The plain button's words and width, then the secure one over it. Made out of a fight only.
ShowFix = function(fix)
	fixWanted = fix
	if fix and not fixButton then
		if InCombatLockdown() then
			ns.Host.AfterFight(function() if fixWanted then ShowFix(fixWanted) end end, "petTauntBuild")
			return
		end
		BuildFix()
	end
	if not fixLook then return end
	if fix then
		fixLook.text:SetText(fix.on and L["Turn Autocast On"] or L["Turn Autocast Off"])
		fixLook:SetWidth(math.ceil((ns.TextWidth(fixLook.text) or 120) + 24))
		fixLook:Show()
	else
		fixLook:Hide()
	end
	FixPlace()
end
-- (For the tests: the secure button and the plain one under it.)
ns.PetTauntFix = function() return fixButton, fixLook end

-- The sample (unlock or test mode) takes turns with both warnings, a few seconds each.
local SAMPLES = { L["No pet"], L["Pet is passive"] }
local sampleTicker, sampleAt = nil, 1

local function StopSample()
	if sampleTicker then
		sampleTicker:Cancel()
		sampleTicker = nil
	end
end

local function Look()
	looking = false
	if ns.Previewing(KEY) and G("enabled") then
		Show(SAMPLES[sampleAt])
		if not sampleTicker then
			sampleTicker = C_Timer.NewTicker(2.5, function()
				if not (ns.Previewing(KEY) and G("enabled")) then
					StopSample()
					return
				end
				sampleAt = sampleAt % #SAMPLES + 1
				text:SetText(SAMPLES[sampleAt])
			end)
		end
		return
	end
	StopSample()
	sampleAt = 1
	-- (In a fight the line stays but its button goes: it can't be armed or placed there.)
	local word, fix = Warning()
	if fix and InCombatLockdown() then fix = nil end
	Show(word, fix)
end

local function LookSoon()
	if looking then return end
	looking = true
	C_Timer.After(0.1, Look)
end

local EVENTS = { "UNIT_PET", "PET_BAR_UPDATE", "PLAYER_UPDATE_RESTING", "PLAYER_ENTERING_WORLD",
	"PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "PLAYER_ALIVE",
	"PLAYER_UNGHOST", "PLAYER_DEAD", "SPELLS_CHANGED", "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE",
	-- (Pet Taunt Autocast: entering or leaving an instance, joining or leaving a group.)
	"ZONE_CHANGED_NEW_AREA", "GROUP_ROSTER_UPDATE", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }

-- The game's events: only for a class with a pet, with it on.
local listening = false
local function Listen()
	local on = CALLS[class] and G("enabled") and true or false
	if not frame or on == listening then return end
	listening = on
	for _, e in ipairs(EVENTS) do
		if on then pcall(frame.RegisterEvent, frame, e) else pcall(frame.UnregisterEvent, frame, e) end
	end
	if class == "WARLOCK" then
		if on then frame:RegisterUnitEvent("UNIT_AURA", "player") else frame:UnregisterEvent("UNIT_AURA") end
	end
end

local function OnEvent(_, event, unit)
	-- A warlock's buffs change all through a fight; they only matter while no pet is out.
	if event == "UNIT_AURA" and (unit ~= "player" or UnitExists("pet")) then return end
	LookSoon()
end

-- The line, its mover and its test part. Made at login for a class with a pet; for any other class
-- only when unlock or test mode asks for the sample (so it can be placed from any character), and
-- then it never warns: Warning() has nothing for a class without a pet.
local function Build()
	if frame then return end
	frame = CreateFrame("Frame", "DaylightEssentialsPetReminder", UIParent)
	frame:SetSize(W, H)
	frame:SetFrameStrata("MEDIUM")
	frame:SetClampedToScreen(true)
	frame:Hide()
	body = CreateFrame("Frame", nil, frame)
	body:SetSize(W, H)
	body:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	text = API.Text(body, "head", "CENTER")
	text:SetPoint("CENTER", body, "CENTER", 0, 0)
	ns.Host.Ink(text, "WARN")   -- (the look's warning ink, again on every look change)
	pulse = frame:CreateAnimationGroup()
	pulse:SetLooping("BOUNCE")
	local a = pulse:CreateAnimation("Alpha")
	a:SetFromAlpha(1)
	a:SetToAlpha(0.45)
	a:SetDuration(0.9)
	a:SetSmoothing("IN_OUT")
	-- Placed now: after a /reload in a fight, the mover only places it once the fight ends.
	frame:SetPoint(unpack(DEFAULT))
	ns.me.RegisterMover(frame, KEY, L["Pet Reminder"], DEFAULT)
	-- Comes up with DaylightUI's fade-in on login and /reload (the inner box: the frame's own alpha is its pulse).
	ns.FadeIn(KEY, function() return { body } end)
	frame:SetScript("OnEvent", OnEvent)
	-- (Moved by its mover or a profile: the taunt fix's secure button follows, out of a fight.)
	hooksecurefunc(frame, "SetPoint", function() if fixWanted then C_Timer.After(0, FixPlace) end end)
	-- (The game's events only matter to a class with a pet, with it on.)
	Listen()
end

-- The key binding's words (Key Bindings, AddOns; the header: BuffManners.lua).
_G["BINDING_NAME_CLICK DaylightEssentialsPetTauntFix:LeftButton"] = L["Pet Reminder: Fix Taunt Autocast"]

function P.Login()
	local _, token = UnitClass("player")
	class = token
	Keys()
	-- The test part for every class (test mode lists it, and its sample can be placed from anyone).
	ns.me.RegisterTestPart(KEY, L["Pet Reminder"])
	if not CALLS[class] then
		-- (Unlock mode: the sample too, so it can be moved from any character.)
		if ns.Previewing(KEY) then
			Build()
			Look()
		end
		return
	end
	Build()
	LookSoon()
end

function P.Setting()
	-- (The key row's UPDATE_BINDINGS: heard while it shows.)
	local K = Keys()
	if K then K.Listen() end
	if frame then
		frame.glowOn = nil   -- (its glow asked for again: a new choice or glow style)
		Listen()
		LookSoon()
	end
end

function P.Preview()
	if not frame and ns.Previewing(KEY) then Build() end
	if frame then Look() end
end
