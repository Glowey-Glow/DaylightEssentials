-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Claim 3: docked by the damage meters, Stats follows Daylight UI's threat meter: its clip's re-anchor
-- through me.Hook on InfoPanel's ThreatMeter.Layout (real ThreatMeter.lua), the slide through the
-- window's and clip's own OnSizeChanged, and a mover drop through the FramePlaced event.
Login()
Advance(12)
local D = DaylightUI
local E = "DaylightEssentials"
local IP = NSOF.DaylightUI_InfoPanel
local TM = IP.ThreatMeter
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. detail .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
-- Source: every re-anchor / re-parent of the clip is inside TM.Layout, and DUI calls Layout and
-- PlaceAnchor through their tables (no local copy anywhere in Daylight UI's addons).
do
	local src = {}
	for line in io.lines(DUI_DIR .. "/DaylightUI_InfoPanel/ThreatMeter.lua") do src[#src + 1] = line end
	local a, b
	for i, l in ipairs(src) do
		if l:find("^function TM%.Layout%(") then a = i elseif a and not b and l:find("^end") then b = i end
	end
	local outside = {}
	for i, l in ipairs(src) do
		if l:find("clip:SetPoint") or l:find("clip:SetParent") or l:find("clip:ClearAllPoints") or l:find("clip:SetAllPoints") then
			if not (i > a and i < b) then outside[#outside + 1] = i end
		end
	end
	check("ThreatMeter.lua: clip re-anchored only inside TM.Layout (lines " .. a .. "-" .. b .. ")", #outside == 0, table.concat(outside, ","))
end
check("scan: no local copy of Layout / PlaceAnchor in Daylight UI's files", SCAN_ALIASES() == "", SCAN_ALIASES())

local P
for _, p in ipairs(NSOF.DaylightEssentials.parts) do if p.key == "stats" then P = p end end
local orig = P.MakeWay
local looks = 0
P.MakeWay = function(...) looks = looks + 1 return orig(...) end
local layout0 = TM.Layout
D:Set(E, "stats.enabled", true) D:Set(E, "stats.dock", "minimap") Advance(1)
check("not by the meters: Layout not hooked", TM.Layout == layout0)
D:Set("InfoPanel", "meter.inGroup", false) D:Set("InfoPanel", "meter.inCombat", false) D:Set("InfoPanel", "meter.inInstance", false)
D:Set("InfoPanel", "threat.enabled", true) D:Set("InfoPanel", "meter.enabled", true) D:Set("InfoPanel", "meter.detached", true)
D:Set(E, "stats.dock", "meters") Advance(1.5)
check("by the meters: TM.Layout hooked (field replaced by me.Hook)", TM.Layout ~= layout0)
looks = 0
D:Set("InfoPanel", "threat.rows", (D:Get("InfoPanel", "threat.rows") or 5) + 1) Advance(0.1)
check("an InfoPanel setting -> ns.Refresh -> ThreatMeter.Apply -> TM.Layout: Stats looked", looks >= 1, "looks " .. looks)
-- A Layout that changes no size (so no OnSizeChanged): only the hook on Layout can make Stats look.
Advance(0.5) looks = 0
local delay = D:Get("InfoPanel", "threat.fade.delay") or 4.5
local calls = 0
D.API.For("Probe").Hook(TM, "Layout", function() calls = calls + 1 end)
local win = D.API.GetFrame("threat")
local function sizes() return string.format("%s,%s,%s,%s,%s,%s", win:GetWidth(), win:GetHeight(), TM.clip:GetWidth(), TM.clip:GetHeight(), tostring(win:IsShown()), tostring(TM.clip:IsShown())) end
local s0 = sizes()
D:Set("InfoPanel", "threat.fade.delay", delay + 1) Advance(0.1)
check("a Layout with no size/show change: Stats looked (only the Layout hook can)", calls >= 1 and looks >= 1 and sizes() == s0, "Layout ran " .. calls .. ", looks " .. looks .. ", sizes " .. s0 .. " -> " .. sizes())
looks = 0
TM.manual = true TM.Update(true) Advance(1)
check("threat meter slides out (TM.Update -> slider -> ApplySlide): Stats looked during the slide", looks >= 1, "looks " .. looks .. ", clip w " .. tostring(TM.clip:GetWidth()))
looks = 0
TM.manual = false TM.Update(true) Advance(1)
check("and slides back in: looked", looks >= 1, "looks " .. looks)
-- After a mover drop: FramePlaced (Movers.Apply -> MoverApplied -> API) reaches Stats, which places its box again.
local box = _G.DaylightEssentialsStats
local placed = 0
local sp = box.SetPoint
box.SetPoint = function(...) placed = placed + 1 return sp(...) end
local heard = {}
D.API.On("FramePlaced", function(key) heard[#heard + 1] = key end, "Probe")
D.Movers.Unlock() Advance(0.2)
local key = "infopanel.meter"
local h = D.Movers.Handle(key)
check("unlocked: the detached meter's handle exists", h ~= nil)
placed = 0
if h then
	local stop = h:GetScript("OnDragStop")
	stop(h) Advance(0.2)
end
check("drop -> FramePlaced(" .. key .. ")", heard[#heard] == key, table.concat(heard, ","))
check("drop -> Stats placed its box again", placed >= 1, "SetPoint calls " .. placed)
D.Movers.Lock() Advance(0.2)
-- Not by the meters: the hooks stay (once) but nothing looks.
D:Set(E, "stats.dock", "minimap") Advance(0.5)
looks = 0
D:Set("InfoPanel", "threat.rows", (D:Get("InfoPanel", "threat.rows") or 5) - 1) Advance(0.2)
check("dock moved away: Layout still runs, Stats doesn't look", looks == 0, "looks " .. looks)
local errs = {} for i = 1, #ERRORS do if not ERRORS[i]:find("SecureHandlerExecute", 1, true) then errs[#errs + 1] = ERRORS[i]:sub(1, 400) end end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
