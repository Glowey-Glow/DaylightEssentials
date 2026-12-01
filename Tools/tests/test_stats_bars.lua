-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Claim 2: Stats makes room for Daylight UI's buff/debuff bars through me.Hook on the Buffs module's
-- BL.PlaceAnchor (DaylightUI_Buffs\Bar.lua, real), with DUI's own callers (PLAYER_ENTERING_WORLD,
-- Login, the iconSize / attachY setting, a bar's mover scale) reaching the hook through the table.
Login()
Advance(12)
local D = DaylightUI
local E = "DaylightEssentials"
local BL = NSOF.DaylightUI_Buffs
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. detail .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local buffA, debuffA = _G[BL.ANCHOR], _G[BL.DEBUFF_ANCHOR]
local function px(a) local p = a.__points[#a.__points] return p and p[4] or nil end
local function npts(a) return #a.__points end
-- Daylight UI's own spot for an anchor: what its PlaceAnchor sets with nothing hooked (the
-- original function, kept by the hook's record).
local orig = BL.PlaceAnchor
orig()
local duiBuffX, duiDebuffX = px(buffA), px(debuffA)
out[#out + 1] = "DUI's own x: buff " .. tostring(duiBuffX) .. " debuff " .. tostring(duiDebuffX)

-- (The mock lays nothing out, so the corner is picked: the box opens left of the panel, from its bottom.)
D:Set(E, "stats.enabled", true) D:Set(E, "stats.dock", "minimap") D:Set(E, "stats.corner", "BOTTOMLEFT")
Advance(1)
local box = _G.DaylightEssentialsStats
local body = D.API.GetFrame("infopanel")
check("box docked to the minimap panel", select(2, box:GetPoint(1)) == body)
check("PlaceAnchor is now a hooked function (me.Hook replaced the table's field)", BL.PlaceAnchor ~= orig)
local w = box:GetWidth()
local function shifted()
	local bx, dx = px(buffA), px(debuffA)
	-- (goesDown: the box opens from the bottom corner -> the debuff bar's anchor moves; else the buffs'.)
	return bx, dx
end
local bx, dx = shifted()
out[#out + 1] = string.format("after docking: buff x %s debuff x %s (box width %s)", tostring(bx), tostring(dx), tostring(w))
local movedSide = (bx ~= duiBuffX) and "buff" or ((dx ~= duiDebuffX) and "debuff" or nil)
check("one anchor shifted left of Daylight UI's spot", movedSide ~= nil and ((movedSide == "buff" and bx < duiBuffX and dx == duiDebuffX) or (movedSide == "debuff" and dx < duiDebuffX and bx == duiBuffX)))
local A, duiX = movedSide == "buff" and buffA or debuffA, movedSide == "buff" and duiBuffX or duiDebuffX
local push = duiX - px(A)
check("anchor keeps one point (cleared, then set)", npts(A) == 1, tostring(npts(A)))

-- DUI's own callers, through the table: before each, the anchor is put on a mark (x = 999); after it,
-- -20 would mean DUI placed it but our hook didn't run, 999 that DUI didn't place it, and DUI's spot
-- minus the push that both ran (the shift after DUI's placement, once).
local function via(tag, fn)
	A:ClearAllPoints() A:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", 999, 0)
	fn() Advance(0.1)
	check(tag .. ": DUI placed, then our shift, once", math.abs(duiX - px(A) - push) < 1e-6 and npts(A) == 1, tostring(px(A)))
end
via("PLAYER_ENTERING_WORLD (Bar.lua:1381)", function() Fire("PLAYER_ENTERING_WORLD", false, false) end)
via("again (no build-up)", function() Fire("PLAYER_ENTERING_WORLD", false, false) end)
local size = D:Get("Buffs", "settings.debuff.iconSize") or 30
via("debuff iconSize setting (Module.lua:33)", function() D:Set("Buffs", "settings.debuff.iconSize", size + 4) end)
via("debuff iconSize back", function() D:Set("Buffs", "settings.debuff.iconSize", size) end)
local e = D.Movers.Get("buffs.debuff")
check("debuff bar mover has DUI's scale callback", e and type(e.scale) == "function")
via("mover scale callback (Bar.lua:291)", function() e.scale() end)

-- In a fight: nothing moves (the bars' containers are locked); after it, the new shift lands.
local before = px(A)
COMBAT = true Fire("PLAYER_REGEN_DISABLED")
D:Set(E, "stats.nudgeX", -15) Advance(0.5)
check("in a fight: a wanted change doesn't move the anchor", px(A) == before, tostring(px(A)))
Fire("PLAYER_ENTERING_WORLD", false, false)
local inFight = px(A)
out[#out + 1] = "DUI placing in the fight leaves: " .. tostring(inFight) .. " (DUI's own: " .. tostring(duiX) .. ")"
COMBAT = false Fire("PLAYER_REGEN_ENABLED") Advance(0.5)
check("after the fight: new shift (+15 px) on DUI's spot", math.abs((duiX - px(A)) - (push + 15)) < 1e-6, string.format("shift %s", tostring(duiX - px(A))))
D:Set(E, "stats.nudgeX", 0) Advance(0.5)
-- Folded away / free: anchors back on Daylight UI's own spot.
D:Set(E, "stats.dock", "free") Advance(0.5)
check("free: both anchors back on Daylight UI's spots", px(buffA) == duiBuffX and px(debuffA) == duiDebuffX, string.format("%s %s", tostring(px(buffA)), tostring(px(debuffA))))
local errs = {} for i = 1, #ERRORS do if not ERRORS[i]:find("SecureHandlerExecute", 1, true) then errs[#errs + 1] = ERRORS[i]:sub(1, 400) end end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
