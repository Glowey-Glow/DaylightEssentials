-- mods: InfoPanel,Buffs,Chat,UnitFrames
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Stance / Aura / Form on Daylight UI's real Unit Frames (audit REVIEW-B-2). Its page's place
-- (Position, Text Size, Text Left / Right, Text Up / Down) is saved into the player frame's extra
-- text slot through Daylight UI's public me.SetSetting (API 1.26), as a click on that card's row
-- would: Daylight UI's SettingChanged names Essentials as the source ("plugin:DaylightEssentials").
-- Before, Essentials wrote Daylight UI's UnitFrames scope with its internal DUI:Set (source nil).
-- On: the stance text takes the first free slot at the page's place; a change on the page moves
-- it; Off: the slot is given back.
Login() Advance(3)
local D = DaylightUI
local API = D.API
local E = "DaylightEssentials"
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local errBefore = #ERRORS
local sources = {}
API.On("SettingChanged", function(scope, path, _, source)
	if scope == "UnitFrames" and type(path) == "string" and path:find("^player%.texts%.") then
		sources[#sources + 1] = path .. "=" .. tostring(source)
	end
end, "EssentialsStanceTest")
local function UF(path) return API.GetSetting("UnitFrames", path) end
local function Slot()
	for _, s in ipairs({ "t1", "t2", "t3", "t4" }) do
		if UF("player.texts." .. s .. ".show") == true and UF("player.texts." .. s .. ".kind") == E .. ":stance" then return s end
	end
end

D:Set(E, "stance.size", 14) D:Set(E, "stance.x", 5) D:Set(E, "stance.y", -4) D:Set(E, "stance.spot", "center")
Advance(0.5)
check("off to start: no slot shows it", Slot() == nil)
D:Set(E, "stance.player", true) Advance(1)
local s = Slot()
check("On Player Frame: a slot shows the stance text", s ~= nil, s)
if s then
	local b = "player.texts." .. s .. "."
	check("at the page's place: size 14, x 5, y -4, center",
		UF(b .. "size") == 14 and UF(b .. "x") == 5 and UF(b .. "y") == -4 and UF(b .. "spot") == "center",
		tostring(UF(b .. "size")) .. "," .. tostring(UF(b .. "x")) .. "," .. tostring(UF(b .. "y")) .. "," .. tostring(UF(b .. "spot")))
	local ours = 0
	for _, src in ipairs(sources) do if src:find("=plugin:" .. E, 1, true) and src:find("%.size=") then ours = ours + 1 end end
	check("saved through me.SetSetting (source plugin:DaylightEssentials)", ours >= 1, table.concat(sources, " "))
	D:Set(E, "stance.size", 20) Advance(0.5)
	check("Text Size 20 on the page: the slot follows", UF(b .. "size") == 20, UF(b .. "size"))
end
D:Set(E, "stance.player", false) Advance(1)
check("Off: the slot is given back", Slot() == nil)

local errs = {} for i = errBefore + 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
