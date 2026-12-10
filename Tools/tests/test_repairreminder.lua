-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Repair Reminder: the player sees "Repair: 10%" pulse up when the most worn item drops to 10% (Warn
-- At 25%); it goes in a fight and comes back after, goes at a merchant and comes back when it
-- closes, and goes once the gear is repaired. Its page is on Daylight UI's options and passes its
-- validation, with On, Warn At, Mute in Towns and Inns, Sound on Warning, Alert Sound and Size.
-- A gear swap alone (PLAYER_EQUIPMENT_CHANGED, or UPDATE_INVENTORY_ALERTS) brings it up or takes it
-- away. Quiet while dead and on a flight; with Mute in Towns and Inns, quiet while resting. Sound on
-- Warning plays the alert once as it shows (never with the switch off, never again while shown).
DUR = {}
GetInventoryItemDurability = function(slot) local d = DUR[slot] if d then return d[1], d[2] end return nil, nil end
DEAD, TAXI, RESTING = false, false, false
UnitIsDeadOrGhost = function() return DEAD end
UnitOnTaxi = function() return TAXI end
IsResting = function() return RESTING end
Login() Advance(2)
-- (1.18.2: the parts new in 1.18.0 start off. The test turns its part on, as a player would.)
OFF_AT_START = {}
for _, k in ipairs({ "repairReminder" }) do
	OFF_AT_START[k] = DaylightUI:Get("DaylightEssentials", k .. ".enabled")
	DaylightUI:Set("DaylightEssentials", k .. ".enabled", true)
end
Advance(0.5)
local D, O = DaylightUI, DaylightUI.Options
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local f = _G.DaylightEssentialsRepairReminder
check("the warning frame exists", f ~= nil)
local function words()
	local body = f and f.__kids[1]
	for _, r in ipairs(body and body.__regions or {}) do if r.GetText and r:GetText() then return r:GetText() end end
end
local function showing() return f ~= nil and f:IsShown() == true end
DUR = { [1] = { 80, 100 }, [5] = { 90, 100 } }
Fire("UPDATE_INVENTORY_DURABILITY") Advance(0.5)
check("all gear over Warn At (lowest 80%): hidden", not showing())
DUR[5] = { 10, 100 }
Fire("UPDATE_INVENTORY_DURABILITY") Advance(0.5)
check("chest at 10%: the warning shows", showing())
check("it reads 'Repair: 10%'", words() == "Repair: 10%", words())
COMBAT = true Fire("PLAYER_REGEN_DISABLED") Advance(0.5)
check("a fight starts: hidden", not showing())
Fire("UPDATE_INVENTORY_DURABILITY") Advance(0.5)
check("durability drops in the fight: still hidden", not showing())
COMBAT = false Fire("PLAYER_REGEN_ENABLED") Advance(0.5)
check("the fight ends: shown again", showing())
Fire("MERCHANT_SHOW") Advance(0.5)
check("a merchant opens: hidden", not showing())
Fire("MERCHANT_CLOSED") Advance(0.5)
check("the merchant closes: shown again", showing())
-- Quiet while dead, on a flight, and (Mute in Towns and Inns) resting.
DEAD = true Fire("PLAYER_DEAD") Advance(0.5)
check("dead: hidden", not showing())
DEAD = false Fire("PLAYER_ALIVE") Advance(0.5)
check("alive again: shown", showing())
TAXI = true Fire("PLAYER_CONTROL_LOST") Advance(0.5)
check("on a flight: hidden", not showing())
TAXI = false Fire("PLAYER_CONTROL_GAINED") Advance(0.5)
check("off the flight: shown", showing())
RESTING = true Fire("PLAYER_UPDATE_RESTING") Advance(0.5)
check("resting, Mute in Towns and Inns off (its default): still shown", showing())
D:Set("DaylightEssentials", "repairReminder.notResting", true) Advance(0.5)
check("Mute in Towns and Inns on, resting: hidden", not showing())
RESTING = false Fire("PLAYER_UPDATE_RESTING") Advance(0.5)
check("... out of the inn: shown", showing())
D:Set("DaylightEssentials", "repairReminder.notResting", false) Advance(0.5)

-- Sound on Warning: once as it shows, only with the switch on.
local ns = NSOF.DaylightEssentials
local plays = 0
ns.Host.PlayAlert = function() plays = plays + 1 end
DEAD = true Fire("PLAYER_DEAD") Advance(0.5) DEAD = false Fire("PLAYER_ALIVE") Advance(0.5)
check("Sound on Warning off (its default): shown with no sound", showing() and plays == 0, plays)
D:Set("DaylightEssentials", "repairReminder.sound", true) Advance(0.5)
DEAD = true Fire("PLAYER_DEAD") Advance(0.5) DEAD = false Fire("PLAYER_ALIVE") Advance(0.5)
check("Sound on Warning on: one sound as it shows", showing() and plays == 1, plays)
Fire("UPDATE_INVENTORY_DURABILITY") Advance(0.5)
check("... and none again while it stays up", plays == 1, plays)
D:Set("DaylightEssentials", "repairReminder.sound", false) Advance(0.5)

-- A gear swap alone: the worn chest swapped for a whole one, then back, each event on its own.
DUR[5] = { 100, 100 } Fire("PLAYER_EQUIPMENT_CHANGED", 5, false) Advance(0.5)
check("gear swapped for a whole piece (PLAYER_EQUIPMENT_CHANGED alone): hidden", not showing())
DUR[5] = { 10, 100 } Fire("PLAYER_EQUIPMENT_CHANGED", 5, false) Advance(0.5)
check("the worn piece back on (PLAYER_EQUIPMENT_CHANGED alone): shown", showing())
DUR[5] = { 100, 100 } Fire("UPDATE_INVENTORY_ALERTS") Advance(0.5)
check("swapped again (UPDATE_INVENTORY_ALERTS alone, as the game's durability figure hears it): hidden", not showing())
DUR[5] = { 10, 100 } Fire("UPDATE_INVENTORY_ALERTS") Advance(0.5)
check("the worn piece back on (UPDATE_INVENTORY_ALERTS alone): shown", showing())

D:Set("DaylightEssentials", "repairReminder.warnAt", 0.05) Advance(0.5)
check("Warn At 5%: 10% no longer warns", not showing())
D:Set("DaylightEssentials", "repairReminder.warnAt", 0.25)
DUR[5] = { 100, 100 } Fire("UPDATE_INVENTORY_DURABILITY") Advance(0.5)
check("repaired: hidden", not showing())
DUR[5] = { 0, 100 } D:Set("DaylightEssentials", "repairReminder.enabled", false) Fire("UPDATE_INVENTORY_DURABILITY") Advance(0.5)
check("switched off: hidden even at 0%", not showing())

local page
for _, p in O.Pages() do if p.label == "Repair Reminder" then page = p end end
check("the Repair Reminder page is on Daylight UI's options", page ~= nil)
local bad = {}
if page then O.ValidatePage(page, bad) end
check("it passes Daylight UI's ValidatePage", page and #bad == 0, table.concat(bad, "; "))
local labels = {}
for _, g in ipairs(page and page.groups or {}) do for _, it in ipairs(g.items or {}) do labels[it.label] = it end end
for _, want in ipairs({ "On", "Warn At", "Mute in Towns and Inns", "Sound on Warning", "Alert Sound", "Size", "Window Position" }) do
	check("row shown: " .. want, labels[want] ~= nil)
end
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
