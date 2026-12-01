-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Claim 1: the Stats box ("Fade With Its Dock") looks as faded as the frame it's docked to, run
-- through Daylight UI 2.5.4's real fade engine (Fade.lua), real InfoPanel and Chat modules and their
-- real fade registrations, out of a fight -> in one -> mouse on the dock -> idle; the meter with its
-- own fade; the switch off; and leaving (empty list) really stops it.
Login()
Advance(12)
local D = DaylightUI
local E = "DaylightEssentials"
local box = _G.DaylightEssentialsStats
local out, fails, checks = {}, {}, 0
local function seen(f) return f:GetEffectiveAlpha() end
local function check(tag, dock, want)
	checks = checks + 1
	local b, d = box:GetEffectiveAlpha(), dock and seen(dock)
	local target = want or d
	local ok = math.abs(b - target) <= 0.02
	out[#out + 1] = string.format("%s %-44s dockSeen=%s box=%.2f", ok and "ok  " or "FAIL", tag, d and string.format("%.2f", d) or "-", b)
	if not ok then fails[#fails + 1] = tag end
end
D:Set(E, "stats.enabled", true)

-- 1a: minimap panel (InfoPanel > fade).
D:Set(E, "stats.dock", "minimap") Advance(1)
local body = D.API.GetFrame("infopanel")
local holder = body:GetParent()
D:Set("InfoPanel", "fade.mode", "ooc") D:Set("InfoPanel", "fade.alpha", 0.2) D:Set("InfoPanel", "fade.delay", 1)
Advance(3) check("minimap: out of a fight, faded", body)
COMBAT = true Fire("PLAYER_REGEN_DISABLED") Advance(1.5) check("minimap: in a fight", body)
COMBAT = false Fire("PLAYER_REGEN_ENABLED") Advance(3) check("minimap: fight over, faded again", body)
MOUSE[holder] = true MOUSE[body] = true Advance(1) check("minimap: mouse on the panel", body)
MOUSE[holder] = nil MOUSE[body] = nil Advance(3) check("minimap: mouse gone, faded", body)
HAS_TARGET = true D:Set("InfoPanel", "fade.target", true) Advance(1) check("minimap: a target (panel's 'with a target')", body)
HAS_TARGET = false D:Set("InfoPanel", "fade.target", false) Advance(3)
D:Set("InfoPanel", "fade.mode", "float") Advance(3) Fire("PLAYER_MONEY") Advance(0.5) check("minimap: float, money woke the panel", body)
D:Set("InfoPanel", "fade.mode", "never") Advance(2) check("minimap: panel never fades", body)
-- The whole UI faded (UIParent's alpha: the AFK screen, another addon): box and panel seen alike.
D:Set("InfoPanel", "fade.mode", "ooc") Advance(3)
UIParent:SetAlpha(0.5) Advance(1) check("minimap: UIParent at 0.5, panel faded: seen alike", body)
UIParent:SetAlpha(1) Advance(1)
D:Set("InfoPanel", "fade.mode", "never") Advance(2)

-- 1b: the detached meter, with its own fade (InfoPanel > meter.fade) and without.
D:Set("InfoPanel", "meter.inGroup", false) D:Set("InfoPanel", "meter.inCombat", false) D:Set("InfoPanel", "meter.inInstance", false) D:Set("InfoPanel", "meter.enabled", true)
D:Set("InfoPanel", "meter.detached", true) Advance(1)
D:Set(E, "stats.dock", "meters") Advance(1)
local meter = D.API.GetFrame("meter")
out[#out + 1] = "meter shown=" .. tostring(meter and meter:IsShown()) .. " docked to it=" .. tostring(select(2, box:GetPoint(1)) == meter)
D:Set("InfoPanel", "meter.ownFade", true) D:Set("InfoPanel", "meter.fade.mode", "always") D:Set("InfoPanel", "meter.fade.alpha", 0.3) D:Set("InfoPanel", "meter.fade.delay", 0.5)
Advance(3) check("meter own fade: faded", meter)
MOUSE[meter] = true Advance(1) check("meter own fade: mouse on the meter", meter)
MOUSE[meter] = nil Advance(3)
D:Set("InfoPanel", "meter.ownFade", false) D:Set("InfoPanel", "fade.mode", "always") D:Set("InfoPanel", "fade.alpha", 0.4) D:Set("InfoPanel", "fade.delay", 0.5)
Advance(3) check("meter with the panel's fade: faded", meter)

-- 1c: the chat (its hides: fights, idle).
D:Set("InfoPanel", "fade.mode", "never") D:Set("InfoPanel", "meter.ownFade", false)
D:Set("Chat", "hides", "fightsIdle") Advance(1)
D:Set(E, "stats.dock", "chat") Advance(1)
local chat = D.API.GetFrame("chat")
check("chat: shown", chat)
Advance(15) check("chat: idle 15 s", chat)
COMBAT = true Fire("PLAYER_REGEN_DISABLED") Advance(2) check("chat: in a fight", chat)
COMBAT = false Fire("PLAYER_REGEN_ENABLED") Advance(1)

-- 1d: switched off -> full; then the panel fades and the box stays full (left out of the engine).
D:Set(E, "stats.dock", "minimap") D:Set("InfoPanel", "fade.mode", "always") D:Set("InfoPanel", "fade.delay", 0.5) Advance(3)
check("minimap again, switch on: faded", body)
D:Set(E, "stats.dockFade", false) Advance(0.2) check("switch off: full at once", nil, 1)
Advance(3) check("switch off, panel faded: still full", nil, 1)
MOUSE[holder] = true Advance(1) MOUSE[holder] = nil Advance(3) check("switch off, after the panel came and went", nil, 1)
D:Set(E, "stats.dockFade", true) Advance(3) check("switch back on: follows again", body)
D:Set(E, "stats.dock", "free") Advance(3) check("free (not docked): full", nil, 1)
local now, goal = D.Fade.State("plugin.DaylightEssentials.stats")
out[#out + 1] = "engine entry after leaving: now=" .. tostring(now) .. " goal=" .. tostring(goal)
local errs = {} for i = 1, #ERRORS do if not ERRORS[i]:find("SecureHandlerExecute", 1, true) then errs[#errs + 1] = ERRORS[i]:sub(1, 400) end end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
