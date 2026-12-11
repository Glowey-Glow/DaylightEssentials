-- class: PRIEST
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Casts Left's Main Spell dropdown lists every spell of the class (a priest: well over Daylight UI's
-- 12 menu rows, Options/Widgets.lua W.MENU_MAX_ROWS). Drawn by Daylight UI's real dropdown (W.dropdown,
-- a real Click opens W.OpenMenu): every choice, the last one included, comes into view and can be
-- picked by the mouse wheel over a row (Widgets.lua makeRow OnMouseWheel -> menu.bar.Wheel), and by
-- a controller stepping down the rows (the game calls each row's OnSmartNavSelect,
-- Blizzard_GamepadSmartNavigation/SmartNavigation.lua:710; W.PadMenuRow scrolls the next one in).
Login() Advance(3)
local D, O, W = DaylightUI, DaylightUI.Options, DaylightUI.Widgets
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end

local page, item
for _, p in O.Pages() do
	for _, g in ipairs(p.groups or {}) do
		for _, it in ipairs(g.items or {}) do
			if it.key == "castsLeft.main" then page, item = p, it end
		end
	end
end
check("the Main Spell row is on Daylight UI's options", item ~= nil)
local order = item and item.order or {}
local n = #order
check("a priest's list is longer than Daylight UI's menu (12 rows)", n > (W.MENU_MAX_ROWS or 12), n)

local function Open()
	local row = CreateFrame("Frame", nil, UIParent)
	row.label = row:CreateFontString()
	W.dropdown(row, page, item)
	row.control:Click()
	Advance(0.3)
	return row.control
end
-- The visible rows' keys, top first.
local function Visible()
	local keys = {}
	for i = 1, 40 do
		local r = W.MenuRow(i)
		if not r then break end
		keys[#keys + 1] = r.key
	end
	return keys
end
local function Shows(key)
	for _, k in ipairs(Visible()) do if k == key then return true end end
	return false
end
local last = order[n]

if item then
	-- Mouse wheel.
	D:Set("DaylightEssentials", "castsLeft.main", "off") Advance(0.1)
	Open()
	check("opened: 12 rows show", #Visible() == 12, #Visible())
	check("opened: the last spell is out of view", not Shows(last))
	local r1 = W.MenuRow(1)
	local wheel = r1 and r1:GetScript("OnMouseWheel")
	check("a row takes the mouse wheel", wheel ~= nil)
	for _ = 1, n do
		if Shows(last) then break end
		wheel(r1, -1) Advance(0.5)
	end
	check("wheel: the last spell comes into view", Shows(last), table.concat(Visible(), ","))
	local pick
	for i = 1, 12 do local r = W.MenuRow(i) if r and r.key == last then pick = r end end
	if pick then pick:Click() Advance(0.2) end
	check("wheel: the last spell is picked by a click", D:Get("DaylightEssentials", "castsLeft.main") == last,
		tostring(D:Get("DaylightEssentials", "castsLeft.main")))
	W.CloseMenu() Advance(0.2)

	-- Controller: step down from the top; each landing calls the row's OnSmartNavSelect.
	D:Set("DaylightEssentials", "castsLeft.main", "off") Advance(0.1)
	Open()
	local at, steps = W.MenuRow(1), 0
	while at and at.key ~= last and steps < n + 5 do
		steps = steps + 1
		local want = (at.index or 0) + 1
		local nextRow
		for i = 1, 13 do local r = W.MenuRow(i) if r and r.index == want then nextRow = r end end
		if not nextRow then break end
		if nextRow.OnSmartNavSelect then nextRow:OnSmartNavSelect() end
		Advance(0.2)
		at = nextRow
		-- After the scroll, the row it landed on is still in view.
		if not Shows(at.key) then break end
	end
	check("controller: stepping down reaches the last spell", at and at.key == last, at and at.key)
	if at and at.key == last then at:Click() Advance(0.2) end
	check("controller: the last spell is picked with A", D:Get("DaylightEssentials", "castsLeft.main") == last)
	W.CloseMenu() Advance(0.2)
end

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
