-- class: HUNTER
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Pet Reminder's Fix Taunt Autocast key, set from its page on Daylight UI's REAL options window, the
-- way Marker Keys' keys are (the same row and key box, MarkerKeys.lua ns.KeyBinds). A hunter (a class
-- with a pet): while Pet Taunt Autocast is off the row isn't shown; turned on, "Fix Taunt Autocast"
-- is a shown button row reading "Not Set". A click opens the key box titled with its name; Shift+P
-- binds SHIFT-P to "CLICK DaylightEssentialsPetTauntFix:LeftButton" (the binding Key Bindings,
-- AddOns names "Pet Reminder: Fix Taunt Autocast"), saved with SaveBindings(GetCurrentBindingSet());
-- the row shows Shift-P and chat heads the line with Pet Reminder. A controller button is taken too;
-- Clear unbinds. A key set in Key Bindings (UPDATE_BINDINGS) shows on the row with Marker Keys off.
--[==[before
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
GetBindingName = function(action) return action end
SHIFT = false
IsShiftKeyDown = function() return SHIFT end
]==]
Login() Advance(2)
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
local errBefore = #ERRORS
local FIX = "CLICK DaylightEssentialsPetTauntFix:LeftButton"
local LABEL = "Fix Taunt Autocast"

check("Marker Keys is off (its own rows play no part here)", D:Get("DaylightEssentials", "markers.on") ~= true)
check("Pet Taunt Autocast is off to start", D:Get("DaylightEssentials", "petReminder.taunt") == false)
ns.Host.OpenOptions("petReminder") Advance(1.5)
local win = _G.DaylightUIOptions
check("Daylight UI's options window is open on Pet Reminder", win ~= nil and win:IsVisible())
local function Shown()
	local row = ns.Guide.FindText(win, LABEL)
	local b = row and row.control
	return b and b.text and b.text:GetText(), row
end
check("taunt off: no Fix Taunt Autocast row", select(2, Shown()) == nil)

D:Set("DaylightEssentials", "petReminder.taunt", true) Advance(0.5)
ns.Host.OpenOptions("petReminder") Advance(1.5)
local text, row = Shown()
check("taunt on: a shown Fix Taunt Autocast row", row ~= nil and row:IsVisible())
check("its button reads Not Set", text == "Not Set", text)
check("not grayed while Pet Reminder is on", row and not row.disabled)

local box
local function Open()
	local _, r = Shown()
	if not r then return false end
	r.control:Click() Advance(0.1)
	box = _G.DaylightEssentialsMarkerKeyBox
	return box and box:IsShown()
end
check("clicking the row opens the key box", Open())
check("the box is titled Fix Taunt Autocast", box and box.head:GetText() == LABEL, box and box.head:GetText())
SHIFT = true box:GetScript("OnKeyDown")(box, "P") SHIFT = false Advance(0.3)
local last = SETCALLS[#SETCALLS]
check("Shift+P: SetBinding('SHIFT-P', the fix button's CLICK command)", last and last[1] == "SHIFT-P" and last[2] == FIX,
	last and (tostring(last[1]) .. " " .. tostring(last[2])))
check("saved with SaveBindings(GetCurrentBindingSet())", SAVES == 1 and SAVED_SET == 2, SAVES)
check("the game's binding has it (Key Bindings shows the same)", GetBindingKey(FIX) == "SHIFT-P")
check("Key Bindings names the action", _G["BINDING_NAME_" .. FIX] == "Pet Reminder: Fix Taunt Autocast")
check("the box closed", not box:IsShown())
check("the row shows Shift-P", Shown() == "Shift-P", Shown())
local said = CHAT[#CHAT] or ""
check("chat heads the line with Pet Reminder", said:find("Pet Reminder", 1, true) ~= nil and said:find("Shift-P", 1, true) ~= nil, said)

-- A controller button, then Clear.
Open()
box:GetScript("OnGamePadButtonDown")(box, "PADRSHOULDER") Advance(0.3)
check("a controller button: PADRSHOULDER bound", GetBindingKey(FIX) == "PADRSHOULDER", GetBindingKey(FIX))
Open()
check("Clear shows while a key is set", box.clear:IsShown())
box.clear:Click() Advance(0.3)
check("Clear: unbound", GetBindingKey(FIX) == nil)
check("the row shows Not Set again", Shown() == "Not Set", Shown())

-- A key set in the game's Key Bindings window: the row follows (UPDATE_BINDINGS heard while the row shows).
SetBinding("CTRL-1", FIX)
Fire("UPDATE_BINDINGS") Advance(0.3)
check("UPDATE_BINDINGS: the row shows Ctrl-1", Shown() == "Ctrl-1", Shown())

-- Taunt off again: the row goes.
D:Set("DaylightEssentials", "petReminder.taunt", false) Advance(0.5)
ns.Host.OpenOptions("petReminder") Advance(1.5)
check("taunt off again: no row", select(2, Shown()) == nil)

D.OptionsPanel.Toggle() Advance(1.5)
local errs = {} for i = errBefore + 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
