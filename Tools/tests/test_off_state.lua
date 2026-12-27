-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Repair Reminder and Secondary Stats, switched off and on across a merchant's visit or a fight
-- (audit 2026-12-26, no. 20). Off, they don't hear the merchant close or the fight end, and kept what
-- they knew: the reminder stayed away for good, the stats of "In a Fight" stayed up out of one, and a
-- box folded for a fight stayed folded. Now switching off forgets that, and switching on at a merchant
-- or in a fight goes by what is so now. The fold the player chose stays.
--[==[before
DUR = {}
GetInventoryItemDurability = function(slot) local d = DUR[slot] if d then return d[1], d[2] end return nil, nil end
-- Who you are talking to, as the game tells it (a merchant: his window is open).
AT_MERCHANT = false
Enum.PlayerInteractionType = setmetatable({ Merchant = 5 }, { __index = function() return 0 end })
C_PlayerInteractionManager = C_PlayerInteractionManager or {}
C_PlayerInteractionManager.IsInteractingWithNpcOfType = function(t) return t == 5 and AT_MERCHANT end
]==]
Login() Advance(12)
local D = DaylightUI
local E = "DaylightEssentials"
-- The game's own merchant window, with Daylight UI's NPC window left aside (its switch to the game's
-- windows, Npc/Window.lua): only whether it is open matters here.
D.npcOwnWindow = false
MerchantFrame = CreateFrame("Frame", "MerchantFrame", UIParent)
MerchantFrame:Hide()
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local errBefore = #ERRORS
local function Merchant(on)
	AT_MERCHANT = on
	MerchantFrame:SetShown(on)
	Fire(on and "MERCHANT_SHOW" or "MERCHANT_CLOSED")
	Advance(0.5)
end
local function Fight(on)
	COMBAT = on
	Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
	Advance(1)
end

-- Repair Reminder.
local rr = _G.DaylightEssentialsRepairReminder
local function Reminder(on) D:Set(E, "repairReminder.on", on) Advance(0.5) end
DUR = { [5] = { 10, 100 } }
Reminder(true)
check("reminder: a chest at 10% shows it", rr:IsShown())
Merchant(true)
check("reminder: a merchant opens, hidden", not rr:IsShown())
Reminder(false)
Merchant(false)
Reminder(true)
check("reminder: off at a merchant, on again after: it shows", rr:IsShown())
Merchant(true) Merchant(false)
check("reminder: the next merchant's visit over: it shows", rr:IsShown())
Reminder(false)
check("reminder: switched off, hidden", not rr:IsShown())
Merchant(true)
Reminder(true)
check("reminder: switched on at a merchant: not shown there", not rr:IsShown())
Merchant(false)
check("reminder: ... and it shows as the merchant closes", rr:IsShown())
Reminder(false)
Fight(true)
Reminder(true)
check("reminder: switched on in a fight: not shown in it", not rr:IsShown())
Fight(false)
check("reminder: ... and it shows as the fight ends", rr:IsShown())
Reminder(false)

-- Secondary Stats, shown In a Fight.
local box = _G.DaylightEssentialsStats
local inner = box.__kids[1]
local function Stats(on) D:Set(E, "stats.enabled", on) Advance(1) end
D:Set(E, "stats.dock", "minimap")
D:Set(E, "stats.shows", "combat")
Stats(true)
check("stats, In a Fight: hidden out of one", not box:IsShown())
Fight(true)
check("stats, In a Fight: shown in one", box:IsShown())
Stats(false)
check("stats: switched off, hidden", not box:IsShown())
Fight(false)
Stats(true)
check("stats, In a Fight: off in a fight, on after it: hidden", not box:IsShown())
Fight(true) Fight(false)
check("stats, In a Fight: hidden once the next fight ends", not box:IsShown())
Stats(false)
Fight(true)
Stats(true)
check("stats, In a Fight: switched on in a fight: shown", box:IsShown())
Fight(false)
check("stats, In a Fight: ... and hidden as it ends", not box:IsShown())

-- Fold Away in Combat.
D:Set(E, "stats.shows", "always")
D:Set(E, "stats.foldInCombat", true)
Advance(1)
check("stats, Fold Away in Combat: out before the fight", box:IsShown() and inner:IsShown())
Fight(true)
check("stats, Fold Away in Combat: folded in it", not inner:IsShown())
Stats(false)
Fight(false)
Stats(true)
check("stats, Fold Away in Combat: off in a fight, on after it: out again", box:IsShown() and inner:IsShown())
Fight(true) Fight(false)
check("stats, Fold Away in Combat: out once the next fight ends", inner:IsShown())

-- Folded by the player: that choice stays.
_G.DaylightEssentialsStatsTab:Click()
Advance(1)
check("stats: the tab folds the box away", not inner:IsShown())
Fight(true)
Stats(false)
Fight(false)
Stats(true)
check("stats: folded by its tab, it stays folded through off and on", not inner:IsShown())
_G.DaylightEssentialsStatsTab:Click()
Advance(1)
check("stats: the tab brings it out", inner:IsShown())

local errs = {} for i = errBefore + 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
