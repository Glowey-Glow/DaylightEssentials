-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Marker Keys' key rows on Daylight UI's REAL options window: Next World Marker, Clear World
-- Markers and Focus and Mark are shown button rows, each showing the key bound now ("Not Set"
-- without one). A click on one opens the key box; the next key pressed (with Shift held: a chord,
-- a modifier alone waits) is bound to that key's CLICK command with SetBinding and saved with
-- SaveBindings(GetCurrentBindingSet()); the row shows it. Escape cancels (nothing bound). Clear
-- unbinds. A key bound to another action is taken from it and the chat names that action. In a
-- fight nothing opens or binds, said once; a fight starting with the box open closes it. A key set
-- elsewhere (UPDATE_BINDINGS) shows on the row. A side mouse button and a controller button are
-- taken too. The rows gray while Marker Keys is off, and UPDATE_BINDINGS isn't heard then (a key
-- changed elsewhere redraws nothing); turned on again, the row shows that key.
--[==[before
-- The game's binding calls, as a list of key -> action in binding order.
BINDLIST, SETCALLS, SAVES, SAVED_SET = {}, {}, 0, nil
local function Find(key) for i, b in ipairs(BINDLIST) do if b[1] == key then return i end end end
SetBinding = function(key, action)
	SETCALLS[#SETCALLS + 1] = { key, action }
	local i = Find(key)
	if i then table.remove(BINDLIST, i) end
	if action then BINDLIST[#BINDLIST + 1] = { key, action } end
	return true
end
GetBindingAction = function(key) local i = Find(key) return i and BINDLIST[i][2] or "" end
GetBindingKey = function(action)
	local out = {}
	for _, b in ipairs(BINDLIST) do if b[2] == action then out[#out + 1] = b[1] end end
	return unpack(out)
end
SaveBindings = function(set) SAVES = SAVES + 1 SAVED_SET = set end
GetCurrentBindingSet = function() return 2 end
GetBindingText = function(key) return (key:gsub("SHIFT%-", "Shift-"):gsub("CTRL%-", "Ctrl-")) end
GetBindingName = function(action) return action == "JUMP" and "Jump" or action end
SHIFT = false
IsShiftKeyDown = function() return SHIFT end
]==]
Login() Advance(2)
-- (1.18.2: the parts new in 1.18.0 start off. The test turns its part on, as a player would.)
OFF_AT_START = {}
for _, k in ipairs({ "markers" }) do
	OFF_AT_START[k] = DaylightUI:Get("DaylightEssentials", k .. ".enabled")
	DaylightUI:Set("DaylightEssentials", k .. ".enabled", true)
end
Advance(0.5)
local D = DaylightUI
local ns = NSOF.DaylightEssentials
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local CHAT = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) CHAT[#CHAT + 1] = m end }
local function Said(word)
	local n = 0
	for _, m in ipairs(CHAT) do if m:find(word, 1, true) then n = n + 1 end end
	return n
end
local errBefore = #ERRORS
local NEXT = "CLICK DaylightEssentialsMarkerNext:LeftButton"
local CLEAR = "CLICK DaylightEssentialsMarkerClear:LeftButton"
local FOCUS = "CLICK DaylightEssentialsMarkerFocus:LeftButton"

ns.Host.OpenOptions("markers")
Advance(1.5)
local win = _G.DaylightUIOptions
check("Daylight UI's options window is open", win ~= nil and win:IsVisible())
local function Row(label) return ns.Guide.FindText(win, label) end
local function Shown(label)
	local row = Row(label)
	local b = row and row.control
	return b and b.text and b.text:GetText(), row
end
for _, label in ipairs({ "Next World Marker", "Clear World Markers", "Focus and Mark" }) do
	local text, row = Shown(label)
	check(label .. ": a shown row on the Marker Keys page", row ~= nil and row:IsVisible())
	check(label .. ": its button shows Not Set", text == "Not Set", text)
end
check("the old text row listing the keys is gone (no 'Next World Marker:' line)", Row("Next World Marker: Not Set") == nil)

local box
local function Open(label)
	local _, row = Shown(label)
	row.control:Click()
	Advance(0.1)
	box = _G.DaylightEssentialsMarkerKeyBox
	return box and box:IsShown()
end
local function Key(k) box:GetScript("OnKeyDown")(box, k) Advance(0.1) end

-- Capture: Shift alone waits; Shift+F binds SHIFT-F to Next World Marker, saved.
check("clicking the Next World Marker row opens the key box", Open("Next World Marker"))
check("the box is titled with the key's name", box.head:GetText() == "Next World Marker", box.head:GetText())
Key("LSHIFT")
check("Shift alone: still waiting, nothing bound", box:IsShown() and #SETCALLS == 0)
SHIFT = true Key("F") SHIFT = false
local last = SETCALLS[#SETCALLS]
check("Shift+F: SetBinding('SHIFT-F', Next's CLICK command)", last and last[1] == "SHIFT-F" and last[2] == NEXT,
	last and (tostring(last[1]) .. " " .. tostring(last[2])))
check("saved with SaveBindings(GetCurrentBindingSet())", SAVES == 1 and SAVED_SET == 2, SAVES)
check("the box closed", not box:IsShown())
check("the game's binding now has it (Key Bindings shows the same)", GetBindingKey(NEXT) == "SHIFT-F")
Advance(0.3)
check("the row shows Shift-F", Shown("Next World Marker") == "Shift-F", Shown("Next World Marker"))
check("chat says the key", Said("Shift-F") >= 1)

-- Escape cancels.
local calls = #SETCALLS
check("clicking Clear World Markers opens the box", Open("Clear World Markers"))
Key("ESCAPE")
check("Escape closes it, nothing bound or saved", not box:IsShown() and #SETCALLS == calls and SAVES == 1)

-- A key bound to another action: taken, and that action named.
SetBinding("G", "JUMP")
Open("Focus and Mark")
Key("G")
check("G bound to Focus and Mark", GetBindingAction("G") == FOCUS, GetBindingAction("G"))
check("chat warns, naming the old action (Jump)", Said("Taken from") == 1 and Said("Jump") == 1, CHAT[#CHAT])
Advance(0.3)
check("the Focus and Mark row shows G", Shown("Focus and Mark") == "G", Shown("Focus and Mark"))

-- Clear unbinds.
Open("Next World Marker")
check("Clear shows while a key is set", box.clear:IsShown())
box.clear:Click() Advance(0.3)
check("Clear: Next World Marker unbound and saved", GetBindingKey(NEXT) == nil and GetBindingAction("SHIFT-F") == "" and SAVES == 3, SAVES)
check("the row shows Not Set again", Shown("Next World Marker") == "Not Set", Shown("Next World Marker"))

-- A side mouse button and a controller button.
Open("Next World Marker")
box:GetScript("OnMouseDown")(box, "Button4") Advance(0.3)
check("a side mouse button: BUTTON4", GetBindingKey(NEXT) == "BUTTON4")
Open("Clear World Markers")
box:GetScript("OnGamePadButtonDown")(box, "PADRSHOULDER") Advance(0.3)
check("a controller button: PADRSHOULDER", GetBindingKey(CLEAR) == "PADRSHOULDER")

-- A fight: nothing opens or binds, said once.
calls = #SETCALLS
local before = Said("in a fight")
COMBAT = true
check("in a fight the box doesn't open", not Open("Focus and Mark"))
check("said once, nothing bound", Said("in a fight") == before + 1 and #SETCALLS == calls)
COMBAT = false
Open("Focus and Mark")
COMBAT = true Fire("PLAYER_REGEN_DISABLED") Advance(0.1)
check("a fight starting closes the box, said once", not box:IsShown() and Said("in a fight") == before + 2)
Key("H")
check("and a key pressed after binds nothing", #SETCALLS == calls)
COMBAT = false Fire("PLAYER_REGEN_ENABLED") Advance(0.2)

-- A key set elsewhere (the game's Key Bindings window): UPDATE_BINDINGS refreshes the row.
SetBinding("CTRL-1", FOCUS)
SetBinding("G", nil)
Fire("UPDATE_BINDINGS") Advance(0.3)
check("UPDATE_BINDINGS: the Focus and Mark row shows Ctrl-1", Shown("Focus and Mark") == "Ctrl-1", Shown("Focus and Mark"))

-- Off: the rows gray.
D:Set("DaylightEssentials", "markers.enabled", false) Advance(0.5)
local _, row = Shown("Next World Marker")
check("off: the key rows are grayed", row and row.disabled == true and row.control.disabled == true)
local redraws = 0
local refresh = ns.Host.RefreshOptions
ns.Host.RefreshOptions = function(...) redraws = redraws + 1 return refresh(...) end
SetBinding("BUTTON4", nil) SetBinding("CTRL-2", NEXT)
Fire("UPDATE_BINDINGS") Advance(0.3)
check("off: a key set elsewhere (UPDATE_BINDINGS) isn't heard, nothing redrawn", redraws == 0, redraws)
D:Set("DaylightEssentials", "markers.enabled", true) Advance(0.5)
ns.Host.RefreshOptions = refresh
_, row = Shown("Next World Marker")
check("on again: not grayed", row and not row.disabled)
check("on again: the row shows the key set while off (Ctrl-2)", Shown("Next World Marker") == "Ctrl-2", Shown("Next World Marker"))

D.OptionsPanel.Toggle()
Advance(1.5)
local errs = {} for i = errBefore + 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
