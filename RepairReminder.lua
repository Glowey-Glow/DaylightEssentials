-- Repair Reminder: "Repair: 18%" in the reminders' pulse (Pet and Seal Reminder's look) while the
-- most worn item you wear is at or under a set share of its durability. Never in a fight (it waits
-- for the fight's end), never while a merchant is open (that's where you repair), quiet when dead,
-- on a flight or (a choice) resting in a town or inn. A sound, if you like, when it comes up.
-- Move it with /dui unlock.
-- How it knows: GetInventoryItemDurability for each slot you wear (the game's character window
-- reads the same, PaperDollFrame.lua). Looked at on login, on UPDATE_INVENTORY_DURABILITY, on a gear
-- swap (PLAYER_EQUIPMENT_CHANGED, and UPDATE_INVENTORY_ALERTS: the game's own durability figure
-- listens to that one alone, Blizzard_DurabilityFrame/DurabilityFrame.lua :22), at a fight's end
-- and when a merchant closes. No timers but the 0.1 s gather.

-- luacheck: read globals GetInventoryItemDurability C_PlayerInteractionManager Enum
local _, ns = ...
if ns.off then return end

local L = ns.L

local KEY = "repairReminder"
local G = ns.Reader(KEY)
local Safe = ns.Safe

local P = ns.Part({ key = KEY, label = L["Repair Reminder"] })

P.defaults = {
	-- 1.19.0: "on" is the switch (new parts start off); "enabled" was the 1.18.0-1.18.1 switch, kept
	-- at its old default with no row, only as the record Options.lua NewPartsOff reads.
	on = false,
	enabled = true,
	warnAt = 0.25,
	notResting = false,
	sound = false,
	alertSound = ns.Host.DefaultAlert(),
	scale = 1,
}

P.page = { id = KEY, label = L["Repair Reminder"],
	desc = L["Warns when worn gear runs low on durability."],
	groups = {
		{ label = L["Repair Reminder"], items = {
			{ type = "toggle", key = KEY .. ".on", label = L["On"],
			  tips = { { "row", L["Never in a fight or at a merchant."] } } },
			{ type = "slider", key = KEY .. ".warnAt", label = L["Warn At"], min = 0.05, max = 0.75, step = 0.05, unit = "%",
			  desc = L["The most worn item at or under this."] },
			{ type = "toggle", key = KEY .. ".notResting", label = L["Mute in Towns and Inns"] },
			{ type = "toggle", key = KEY .. ".sound", label = L["Sound on Warning"],
			  desc = L["Plays once as the warning shows."] },
			ns.AlertRow({ key = KEY .. ".alertSound", label = L["Alert Sound"],
			  disabled = function(get) return not get(KEY .. ".sound") end }, ns.Host.DefaultAlert(), L["Raid Warning"]),
			{ type = "slider", key = KEY .. ".scale", label = L["Size"], min = 0.7, max = 2, step = 0.05, unit = "%" },
		} },
	} }

-- The slots worn (head 1 to ranged 18; the shirt and tabard have no durability and answer nil).
local FIRST, LAST = 1, 18

local frame, body, text, pulse
-- Held by its top edge (until moved): a bigger Size grows down, away from Pet and Seal Reminder's
-- line, which stands on its bottom edge 6 px above. The two never touch at any Size.
local DEFAULT = { "TOP", UIParent, "CENTER", 0, 92 }
local looking, atMerchant = false, false

-- The lowest share of durability among the worn items (0 to 1), or nil when nothing has any.
function P.Lowest()
	if type(GetInventoryItemDurability) ~= "function" then return nil end
	local low
	for slot = FIRST, LAST do
		local ok, cur, max = pcall(GetInventoryItemDurability, slot)
		if ok and Safe(cur) and Safe(max) and type(cur) == "number" and type(max) == "number" and max > 0 then
			local share = cur / max
			if not low or share < low then low = share end
		end
	end
	return low
end

local function Quiet()
	if UnitAffectingCombat("player") or (InCombatLockdown and InCombatLockdown()) then return true end
	if atMerchant then return true end
	if UnitIsDeadOrGhost("player") then return true end
	if UnitOnTaxi and UnitOnTaxi("player") then return true end
	if G("notResting") and IsResting() then return true end
	return false
end

-- The warning's words now, or nil.
function P.Warning()
	if not G("on") or Quiet() then return nil end
	local low = P.Lowest()
	local at = G("warnAt")
	if type(at) ~= "number" then at = 0.25 end
	if not low or low > at then return nil end
	return L["Repair: %d%%"]:format(math.floor(low * 100 + 0.5))
end

local function Show(word)
	if word then
		local scale = G("scale")
		if type(scale) ~= "number" or scale < 0.5 or scale > 3 then scale = 1 end
		text:SetText(word)
		body:SetScale(scale)
		frame:SetSize(220 * scale, 30 * scale)
		if not frame:IsShown() then
			frame:SetAlpha(1)
			frame:Show()
			if ns.MotionOn() then pulse:Play() end   -- (no pulse with motion off)
			if G("sound") and not ns.Previewing(KEY) then ns.Host.PlayAlert(G("alertSound") or ns.Host.DefaultAlert()) end
		end
	elseif frame:IsShown() then
		pulse:Stop()
		frame:Hide()
	end
end

local function Look()
	looking = false
	if not frame then return end
	if ns.Previewing(KEY) and G("on") then
		Show(L["Repair: %d%%"]:format(18))
		return
	end
	Show(P.Warning())
end

local function LookSoon()
	if looking then return end
	looking = true
	C_Timer.After(0.1, Look)
end

local EVENTS = { "UPDATE_INVENTORY_DURABILITY", "UPDATE_INVENTORY_ALERTS", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED",
	"PLAYER_REGEN_ENABLED", "MERCHANT_SHOW", "MERCHANT_CLOSED", "PLAYER_UPDATE_RESTING", "PLAYER_DEAD",
	"PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED" }

local function OnEvent(_, event)
	if event == "MERCHANT_SHOW" then atMerchant = true
	elseif event == "MERCHANT_CLOSED" then atMerchant = false end
	-- (A fight starting hides it at once: nothing waits.)
	if event == "PLAYER_REGEN_DISABLED" then return Look() end
	LookSoon()
end

-- Whether a merchant is open now, as the game says it (PlayerInteractionManagerDocumentation.lua; Blizzard_GuildRename asks
-- the same way for its own kind).
local function MerchantNow()
	local M, kinds = C_PlayerInteractionManager, Enum and Enum.PlayerInteractionType
	if not (M and M.IsInteractingWithNpcOfType and kinds and kinds.Merchant) then return false end
	local ok, open = pcall(M.IsInteractingWithNpcOfType, kinds.Merchant)
	return ok and Safe(open) and open == true
end

local listening = false
local function Listen()
	local on = G("on") and true or false
	if not frame or on == listening then return end
	listening = on
	-- (Off, no merchant is heard opening or closing: nothing is kept, and coming on it is asked.)
	atMerchant = on and MerchantNow()
	for _, e in ipairs(EVENTS) do
		if on then pcall(frame.RegisterEvent, frame, e) else pcall(frame.UnregisterEvent, frame, e) end
	end
end

local function Build()
	if frame then return end
	frame, body, text, pulse = ns.WarnLine("DaylightEssentialsRepairReminder", KEY, L["Repair Reminder"], DEFAULT)
	ns.FadeIn(KEY, function() return { body } end)
	frame:SetScript("OnEvent", OnEvent)
	Listen()
end

function P.Login()
	ns.me.RegisterTestPart(KEY, L["Repair Reminder"])
	Build()
	LookSoon()
end

function P.Setting()
	if frame then
		Listen()
		LookSoon()
	end
end

function P.Preview()
	if frame then Look() end
end
