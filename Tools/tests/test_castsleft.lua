-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Claim 5: Casts Left's numbers over a bar button follow every frame the button sits in (SetAlpha
-- hooks, once each). A frame met for the first time in a fight isn't hooked then (CastsLeft.followLater)
-- and is hooked once PLAYER_REGEN_ENABLED comes; the frames already hooked keep the numbers following.
-- Real CastsLeft.lua (and the rest of Essentials) on real Daylight UI 2.5.4; the bar is a stand-in
-- (the ActionBars module isn't loaded): DaylightUIBar1Button1 (action 1 = Mana Shield 1463) in a holder.
UnitClass = function() return "Mage", "MAGE" end
C_ActionBar = { GetSpell = function(slot) if slot == 1 then return 1463 end end }
local holder = CreateFrame("Frame", "ProbeBarHolder", UIParent)
local btn = CreateFrame("Button", "DaylightUIBar1Button1", holder)
btn.action = 1
btn:SetSize(36, 36)
Login()
Advance(3)
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. detail .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local layer
for _, k in ipairs(UIParent.__kids) do
	local p = k.__points[1]
	if p and p[1] == "ALL" and p[2] == btn then layer = k end
end
check("a number layer was made over the button (out of a fight)", layer ~= nil)
local function hooked(f) for _, h in ipairs(HOOKLOG) do if h.target == f and h.method == "SetAlpha" then return h end end end
check("button and holder followed (SetAlpha hooked)", hooked(btn) ~= nil and hooked(holder) ~= nil)
holder:SetAlpha(0.5)
check("holder fades: number follows", math.abs(layer:GetAlpha() - 0.5) < 1e-6, tostring(layer:GetAlpha()))
holder:SetAlpha(1)
-- A fight: the bar is moved under a new frame, and a look at the bars comes (a slot change).
COMBAT = true Fire("PLAYER_REGEN_DISABLED") Advance(0.1)
local newParent = CreateFrame("Frame", "ProbeNewParent", UIParent)
holder:SetParent(newParent)
Fire("ACTIONBAR_SLOT_CHANGED", 1) Advance(0.1)
check("in the fight: the new frame is NOT hooked", hooked(newParent) == nil)
local inFight = 0 for _, h in ipairs(HOOKLOG) do if h.combat then inFight = inFight + 1 end end
check("no hooksecurefunc at all during the fight", inFight == 0, tostring(inFight))
check("followLater set", NSOF.DaylightEssentials.CastsLeft.followLater == true)
holder:SetAlpha(0.6)
check("in the fight: an already-hooked frame still moves the number", math.abs(layer:GetAlpha() - 0.6) < 1e-6, tostring(layer:GetAlpha()))
holder:SetAlpha(1)
COMBAT = false Fire("PLAYER_REGEN_ENABLED") Advance(0.1)
local h = hooked(newParent)
check("after the fight: the new frame is hooked", h ~= nil and h.combat == false)
check("followLater cleared", NSOF.DaylightEssentials.CastsLeft.followLater == nil)
newParent:SetAlpha(0.4)
check("the new frame fades: number follows (0.4 x 1 x 1)", math.abs(layer:GetAlpha() - 0.4) < 1e-6, tostring(layer:GetAlpha()))
holder:SetAlpha(0.5)
check("both: 0.4 x 0.5", math.abs(layer:GetAlpha() - 0.2) < 1e-6, tostring(layer:GetAlpha()))
local n = 0 for _, x in ipairs(HOOKLOG) do if x.target == newParent then n = n + 1 end end
Fire("ACTIONBAR_SLOT_CHANGED", 1) Advance(0.1)
local n2 = 0 for _, x in ipairs(HOOKLOG) do if x.target == newParent then n2 = n2 + 1 end end
check("hooked once only (another look adds none)", n == 1 and n2 == 1, n .. "," .. n2)
local errs = {} for i = 1, #ERRORS do if not ERRORS[i]:find("SecureHandlerExecute", 1, true) then errs[#errs + 1] = ERRORS[i]:sub(1, 400) end end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
