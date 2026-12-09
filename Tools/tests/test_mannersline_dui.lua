-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Buff Manners' Custom Line on Daylight UI's REAL options window (the Thanks card): with What to
-- Say on Custom, a shown "Custom Line" row right under it, its box holding the saved line and the
-- "{name} = their name." hint shown. Typing and Enter saves it (DaylightEssentialsDB.mannersLine);
-- leaving the box saves too; Escape puts back the saved line. /manners line changes it and the box
-- shows the new line at once. Another What to Say choice hides the row; How to Thank Off dims it.
Login() Advance(2)
local D = DaylightUI
local ns = NSOF.DaylightEssentials
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local errBefore = #ERRORS
local E = "DaylightEssentials"

local function Find(root, words)
	local seen = {}
	local function walk(f)
		if seen[f] then return nil end
		seen[f] = true
		for _, r in ipairs({ f:GetRegions() }) do
			if r.GetText and r:IsVisible() and r:GetText() == words then return f, r end
		end
		for _, c in ipairs({ f:GetChildren() }) do
			if c:IsVisible() then
				local a, b = walk(c)
				if a then return a, b end
			end
		end
	end
	return walk(root)
end

D:Set(E, "buffManners.say", "whisper")
D:Set(E, "buffManners.line", "thanks")
DaylightEssentialsDB.mannersLine = "Cheers, {name}!"
Advance(0.3)
ns.Host.OpenOptions("buffManners") Advance(1.5)
local win = _G.DaylightUIOptions
check("the options window is open on Buff Manners", win ~= nil and win:IsVisible())
check("What to Say on Thanks!: no Custom Line row", Find(win, "Custom Line") == nil)

D:Set(E, "buffManners.line", "custom") Advance(1)
local row = Find(win, "Custom Line")
check("What to Say on Custom: a shown Custom Line row", row ~= nil and row:IsVisible())
local box = row and row.box
check("... with a text box holding the saved line", box ~= nil and box:IsVisible() and box:GetText() == "Cheers, {name}!",
	box and box:GetText())
check("... and the {name} hint shown", Find(win, "{name} = their name.") ~= nil)

-- Typing and Enter: saved.
if box then
	box:SetFocus()
	box:SetText("Ta, {name}!")
	box:GetScript("OnEnterPressed")(box)
	Advance(0.2)
end
check("typed + Enter: saved as the custom line", DaylightEssentialsDB.mannersLine == "Ta, {name}!", DaylightEssentialsDB.mannersLine)
check("... the box shows it, focus gone", box and box:GetText() == "Ta, {name}!" and not box:HasFocus())

-- Escape: back to the saved line, nothing saved.
if box then
	box:SetFocus()
	box:SetText("half typed")
	box:GetScript("OnEscapePressed")(box)
	Advance(0.2)
end
check("Escape: nothing saved", DaylightEssentialsDB.mannersLine == "Ta, {name}!", DaylightEssentialsDB.mannersLine)
check("... the box shows the saved line again", box and box:GetText() == "Ta, {name}!", box and box:GetText())

-- Leaving the box saves.
if box then
	box:SetFocus()
	box:SetText("Much obliged, {name}.")
	box:ClearFocus()
	Advance(0.2)
end
check("focus leaves the box: saved", DaylightEssentialsDB.mannersLine == "Much obliged, {name}.", DaylightEssentialsDB.mannersLine)

-- /manners line: the same value, and the box follows.
D.RunCommand("manners line Thanks a lot, {name}!") Advance(0.2)
check("/manners line still sets it", DaylightEssentialsDB.mannersLine == "Thanks a lot, {name}!", DaylightEssentialsDB.mannersLine)
check("... and the box shows it at once", box and box:GetText() == "Thanks a lot, {name}!", box and box:GetText())

-- How to Thank Off: dimmed (as What to Say); another choice: hidden.
D:Set(E, "buffManners.say", "off") Advance(1)
row = Find(win, "Custom Line")
check("How to Thank Off: the row dims, its box off", row and (row.disabled == true or (row:GetAlpha() or 1) < 1)
	and box and box.IsEnabled and box:IsEnabled() == false, row and tostring(row.disabled) .. " " .. tostring(box:IsEnabled()))
D:Set(E, "buffManners.say", "whisper") Advance(1)
D:Set(E, "buffManners.line", "name") Advance(1)
check("What to Say on Thank you, Name: the row is gone", Find(win, "Custom Line") == nil)

D.OptionsPanel.Toggle()
Advance(1.5)
local errs = {} for i = errBefore + 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
