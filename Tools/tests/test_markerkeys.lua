-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Marker Keys: the three secure buttons exist as the addon loads, with their Key Bindings names
-- (Bindings.xml CLICK entries). Pressing Next World Marker (its pre-click snippet run on the real
-- button) writes "/wm [@cursor] N" for each marker of the order in turn and wraps round; Clear
-- World Markers uses the game's secure "worldmarker" clear action and starts the order over. The
-- order skips None and repeats. Focus and Mark's macro text focuses the mouseover (else the target)
-- and puts the chosen marker on it without toggling. A change in a fight waits for its end. Off:
-- the keys hold nothing. No macro is created. The page validates, with the 8 order rows.
--[==[before
WRAPS = {}
SecureHandlerWrapScript = function(frame, script, header, pre) WRAPS[frame] = pre end
REFS = {}
SecureHandlerSetFrameRef = function(frame, name, ref) REFS[frame] = REFS[frame] or {} REFS[frame][name] = ref end
MACROS = 0
CreateMacro = function() MACROS = MACROS + 1 end
EditMacro = function() MACROS = MACROS + 1 end
-- (The game's target marker names, GlobalStrings RAID_TARGET_1-8.)
for i, n in ipairs({ "Star", "Circle", "Diamond", "Triangle", "Moon", "Square", "Cross", "Skull" }) do _G["RAID_TARGET_" .. i] = n end
]==]
Login() Advance(2)
-- (1.18.2: the parts new in 1.18.0 start off. The test turns its part on, as a player would.)
OFF_AT_START = {}
for _, k in ipairs({ "markers" }) do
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
local N, C, F = _G.DaylightEssentialsMarkerNext, _G.DaylightEssentialsMarkerClear, _G.DaylightEssentialsMarkerFocus
check("the three secure buttons exist", N and C and F)
check("Key Bindings names them", _G["BINDING_NAME_CLICK DaylightEssentialsMarkerNext:LeftButton"] == "Marker Keys: Next World Marker"
	and _G["BINDING_NAME_CLICK DaylightEssentialsMarkerClear:LeftButton"] == "Marker Keys: Clear World Markers"
	and _G["BINDING_NAME_CLICK DaylightEssentialsMarkerFocus:LeftButton"] == "Marker Keys: Focus and Mark")
local root = rawget(_G, "ADDON_ROOT") or "."
local fh = io.open(root .. "/Bindings.xml")
local xml = fh and fh:read("*a") or ""
if fh then fh:close() end
check("Bindings.xml lists the three", xml:find("CLICK DaylightEssentialsMarkerNext:LeftButton", 1, true)
	and xml:find("CLICK DaylightEssentialsMarkerClear:LeftButton", 1, true) and xml:find("CLICK DaylightEssentialsMarkerFocus:LeftButton", 1, true))
check("Next: macro type, fires on the key's press", N:GetAttribute("type") == "macro" and N:GetAttribute("useOnKeyDown") == true)
check("Clear: the game's worldmarker clear action", C:GetAttribute("type") == "worldmarker" and C:GetAttribute("action") == "clear" and C:GetAttribute("marker") == nil)

-- The snippet, run on the real button as the secure sandbox would (self, button, down).
local function Press(b)
	local body = WRAPS[b]
	if not body then return "no snippet" end
	local fn = assert(loadstring("local self, button, down = ...\n" .. body))
	local real = b.GetFrameRef
	b.GetFrameRef = function(s, name) return REFS[s] and REFS[s][name] end
	local r = fn(b, "LeftButton", true)
	fn(b, "LeftButton", false)
	b.GetFrameRef = real
	return r
end
local seen = {}
for i = 1, 9 do Press(N) seen[i] = N:GetAttribute("macrotext") end
check("presses 1-8 drop markers 1 to 8 at the cursor", seen[1] == "/wm [@cursor] 1" and seen[4] == "/wm [@cursor] 4" and seen[8] == "/wm [@cursor] 8", seen[1] .. " / " .. tostring(seen[8]))
check("the 9th starts over at 1", seen[9] == "/wm [@cursor] 1", seen[9])
Press(N)
check("(2 next)", N:GetAttribute("macrotext") == "/wm [@cursor] 2")
Press(C)
Press(N)
check("Clear starts the order over", N:GetAttribute("macrotext") == "/wm [@cursor] 1", N:GetAttribute("macrotext"))

D:Set("DaylightEssentials", "markers.step1", "4")
D:Set("DaylightEssentials", "markers.step2", "none")
D:Set("DaylightEssentials", "markers.step3", "4")
for i = 4, 8 do D:Set("DaylightEssentials", "markers.step" .. i, "none") end
D:Set("DaylightEssentials", "markers.step6", "8")
Advance(0.2)
check("order Red, None, Red again, White: two markers", N:GetAttribute("count") == 2, N:GetAttribute("count"))
Press(N) local a = N:GetAttribute("macrotext") Press(N) local b = N:GetAttribute("macrotext") Press(N)
check("presses: Red (4), White (8), Red", a == "/wm [@cursor] 4" and b == "/wm [@cursor] 8" and N:GetAttribute("macrotext") == a, a .. " " .. tostring(b))

check("Focus and Mark: focus the mouseover else the target, Skull, never toggled off",
	F:GetAttribute("type") == "macro" and F:GetAttribute("macrotext") == "/focus [@mouseover,exists,nodead][]\n/tm [@mouseover,exists,nodead][] !8",
	F:GetAttribute("macrotext"))
COMBAT = true
D:Set("DaylightEssentials", "markers.focusMark", "1") Advance(0.2)
check("in a fight: the button isn't changed", F:GetAttribute("macrotext"):sub(-2) == "!8")
COMBAT = false Fire("PLAYER_REGEN_ENABLED") Advance(0.2)
check("the fight ends: Star (1)", F:GetAttribute("macrotext"):sub(-2) == "!1", F:GetAttribute("macrotext"))
D:Set("DaylightEssentials", "markers.enabled", false) Advance(0.2)
check("off: the keys hold nothing", N:GetAttribute("count") == 0 and F:GetAttribute("macrotext") == nil and C:GetAttribute("type") == nil)
check("Next pressed while off does nothing", Press(N) == false)
check("no macro created or edited", MACROS == 0)

local page
for _, p in O.Pages() do if p.label == "Marker Keys" then page = p end end
local bad = {}
if page then O.ValidatePage(page, bad) end
check("the Marker Keys page is on Daylight UI's options and validates", page ~= nil and #bad == 0, table.concat(bad, "; "))
local steps, focus = 0, nil
for _, g in ipairs(page and page.groups or {}) do for _, it in ipairs(g.items or {}) do
	if type(it.label) == "string" and it.label:find("^Step %d$") then steps = steps + 1 end
	if it.label == "Focus Marker" then focus = it end
end end
check("8 Step rows in Marker Order, and Focus Marker", steps == 8 and focus ~= nil, steps)
check("Focus Marker lists the 8 target markers by the game's names", focus and focus.values["8"]:find("Skull", 1, true) ~= nil, focus and focus.values["8"])
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
