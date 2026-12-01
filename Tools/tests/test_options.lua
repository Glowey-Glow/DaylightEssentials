-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Claim 7: the "Move Window" row on Essentials' pages, drawn by Daylight UI 2.5.4's real options
-- widget (Options/Widgets.lua W.button, which reads item.text as a function on each Paint): the
-- player sees "Move Window" while locked and "Lock Windows" while unlocked; a real Click unlocks.
Login()
Advance(3)
local D = DaylightUI
local O = D.Options
local W = D.Widgets
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local found = {}
for _, page in O.Pages() do
	for _, g in ipairs(page.groups or {}) do
		for _, item in ipairs(g.items or {}) do
			if item.type == "button" and item.label == "Move Window" then found[#found + 1] = { page = page, item = item } end
		end
	end
end
check("Move Window rows registered on Daylight UI's pages", #found >= 1, #found .. " rows")
local bad = O.Validate({ found[1].item }, {}, {}, "")
check("the row passes Daylight UI's Options.Validate", #bad == 0, table.concat(bad, ";"))
local row = CreateFrame("Frame", nil, UIParent)
row.label = row:CreateFontString()
W.button(row, found[1].page, found[1].item)
local b = row.control
local function seen() return b.text and b.text:GetText() end
check("locked: the button reads 'Move Window'", seen() == "Move Window", seen())
b:Click() Advance(0.1)
check("Click: Daylight UI unlocked", D.Movers.unlocked == true)
b.Refresh()
check("unlocked: the button reads 'Lock Windows'", seen() == "Lock Windows", seen())
b:Click() Advance(0.1)
b.Refresh()
check("Click again: locked, 'Move Window'", D.Movers.unlocked ~= true and seen() == "Move Window", seen())
-- Daylight UI's options panel hides itself on unlock (Options/Panel.lua UnlockChanged) and comes
-- back on lock: the relabel shows when the options are opened while unlocked.
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
