-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- XP Bar under the minimap's panel with Daylight UI's damage meter slid out beside the map: the box
-- keeps the minimap box's width (DUI.MinimapSpan), not the panel's. Since Daylight UI 2.5.6 the
-- named frame DaylightUIDamageMeter is only the meter's detached window and stays hidden while the
-- meter is docked, so the meter frame can't tell us it is out (the bar slid with the meter: a
-- player's report, 2026-12-02). XPBar.lua's own MapBox and WithoutMeter, run on stand-ins.
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end

local f = assert(io.open((rawget(_G, "ADDON_ROOT") or ".") .. "/XPBar.lua", "rb"))
local src = f:read("*a")
f:close()
local a = src:find("local function MapBox()", 1, true)
local b = src:find("local function PanelSpan", 1, true)
check("XPBar.lua has MapBox and WithoutMeter before PanelSpan", a and b and b > a)
local chunk = src:sub(a, b - 1) .. "\nreturn WithoutMeter"

local function frame(l, r, shown)
	return { GetObjectType = function() return "Frame" end, GetLeft = function() return l end,
		GetRight = function() return r end, GetEffectiveScale = function() return 1 end,
		IsVisible = function() return shown end }
end
local function Build(span, meter)
	local env = setmetatable({
		Usable = function(x) return type(x) == "table" and type(x.GetObjectType) == "function" end,
		Read = function(x, m) local fn = x and x[m] if fn then return fn(x) end end,
		UIParent = { GetEffectiveScale = function() return 1 end },
		DaylightUI = span and { MinimapSpan = function() return span[1], span[2] end } or {},
	}, { __index = _G })
	env._G = env
	local fn = assert(loadstring(chunk, "@XPBar.lua(slice)"))
	setfenv(fn, env)
	local WithoutMeter = fn()
	local frames = { meter = meter, minimap = frame(620, 820, true) }
	return function(pl, pr) return WithoutMeter(function(k) return frames[k] end, pl, pr) end
end

-- The panel: meter on the left (20..410), the map's box on the right (610..830).
-- 2.5.6: the named meter is the hidden detached window.
local W = Build({ 610, 830 }, frame(0, 0, false))
local l, r = W(20, 830)
check("meter docked and out, named meter hidden: the minimap box's width", l == 610 and r == 830, l .. ".." .. r)
l, r = W(610, 830)
check("meter folded: unchanged", l == 610 and r == 830, l .. ".." .. r)
-- Meter on the right of the map.
W = Build({ 20, 240 }, frame(0, 0, false))
l, r = W(20, 650)
check("meter out on the right: the minimap box's width", l == 20 and r == 240, l .. ".." .. r)
-- An older Daylight UI without MinimapSpan: the visible meter frame still trims it.
W = Build(nil, frame(30, 600, true))
l, r = W(20, 830)
check("no MinimapSpan, meter frame shown on the left: trimmed to the map's side", l > 600 and r == 830, l .. ".." .. r)

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "",
	#errs, table.concat(errs, "\n--\n"))
