-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Choosing a row with a controller (Choose.lua): the secure snippet run on a stand-in for the
-- game's restricted frame handle (attributes, bindings, frame refs, CallMethod), with the keys the
-- real Enemy Nearby choose button was given at login; then the plain part (Sync, the ring, the
-- hint, the menu) on the harness's frames.
Login()
Advance(3)
local ns = NSOF.DaylightEssentials
local C = ns.Choose
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end

-- The real buttons and their key lists (WriteKeys at login).
local real = _G.DaylightEssentialsEnemyNearbyChoose
check("Enemy Nearby's choose button exists", real ~= nil)
check("Buff Manners' choose button exists", _G.DaylightEssentialsBuffMannersChoose ~= nil)
local nk, na = real and real:GetAttribute("nk") or 0, real and real:GetAttribute("na") or 0
check("keys written: Up, Down, Y, B in every modifier set", nk == 32, nk)
check("A keys written in every modifier set", na == 8, na)
check("the A key is the controller's A", real and real:GetAttribute("a1") == "PAD1", real and real:GetAttribute("a1"))

-- A stand-in handle.
local function Handle(name)
	local h = { name = name, attrs = {}, binds = {}, refs = {}, calls = {} }
	function h:GetAttribute(k) return self.attrs[k] end
	function h:SetAttribute(k, v) self.attrs[k] = v end
	function h:ClearBindings() self.binds = {} end
	function h:SetBindingClick(_, key, target, button) self.binds[key] = { target, button } end
	function h:GetFrameRef(k) return self.refs[k] end
	function h:CallMethod(m, ...) self.calls[#self.calls + 1] = { m, ... } end
	return h
end
local run = loadstring("local self, button, down = ...\n" .. C.SNIPPET)
local hide = loadstring("local self = ...\n" .. C.ON_HIDE)
local h = Handle("choose")
for i = 1, nk do h.attrs["k" .. i], h.attrs["v" .. i] = real:GetAttribute("k" .. i), real:GetAttribute("v" .. i) end
for i = 1, na do h.attrs["a" .. i] = real:GetAttribute("a" .. i) end
h.attrs.nk, h.attrs.na = nk, na
local rows = { Handle("b1"), Handle("b2"), Handle("b3") }
for i, b in ipairs(rows) do h.refs["b" .. i] = b end
local function last() local c = h.calls[#h.calls] return c and c[1], c and c[2], c and c[3] end
local function A() local b = h.binds.PAD1 return b and b[1], b and b[2] end

h.attrs.n = 0
run(h, "LeftButton", true)
check("empty list: the Choose key does nothing", h.attrs.on ~= 1 and next(h.binds) == nil)

h.attrs.n = 3
run(h, "LeftButton", true)
check("Choose key: choosing, first row", h.attrs.on == 1 and h.attrs.pick == 1)
check("D-pad Up bound to the choose button", h.binds.PADDUP and h.binds.PADDUP[1] == h and h.binds.PADDUP[2] == "UP")
check("Y and B bound", h.binds.PAD4 and h.binds.PAD4[2] == "Y" and h.binds.PAD2 and h.binds.PAD2[2] == "B")
check("with a modifier held too", h.binds["SHIFT-PADDDOWN"] and h.binds["SHIFT-PADDDOWN"][2] == "DOWN")
check("A clicks row 1's own secure button", A() == rows[1] and select(2, A()) == "LeftButton")
local m, a1, a2 = last()
check("the ring is drawn on row 1", m == "ChooseDraw" and a1 == 1 and a2 == 0)

run(h, "DOWN", true)
check("Down: row 2, A follows", h.attrs.pick == 2 and A() == rows[2])
run(h, "UP", true) run(h, "UP", true)
check("Up past the top wraps to the last row", h.attrs.pick == 3 and A() == rows[3])

run(h, "Y", true)
m, a1 = last()
check("Y: the row's menu opens", h.attrs.menu == 1 and m == "ChooseMenu" and a1 == 3)
check("in the menu, A picks (bound to the choose button)", A() == h and select(2, A()) == "A")
run(h, "DOWN", true)
m, a1 = last()
check("Down in the menu steps the menu, not the rows", m == "ChooseMenuStep" and a1 == "DOWN" and h.attrs.pick == 3)
run(h, "B", true)
check("B in the menu: back to the rows, still choosing", h.attrs.on == 1 and h.attrs.menu == 0 and A() == rows[3])
run(h, "Y", true)
local before = #h.calls
run(h, "A", true)
local picked = false
for i = before + 1, #h.calls do if h.calls[i][1] == "ChooseMenuPick" then picked = true end end
check("A in the menu picks, then back to the rows", picked and h.attrs.menu == 0 and A() == rows[3])

run(h, "B", true)
m, a1 = last()
check("B on the rows: choosing ends, every key given back", h.attrs.on == 0 and next(h.binds) == nil and m == "ChooseDraw" and a1 == 0)

run(h, "LeftButton", true)
run(h, "LeftButton", true)
check("the Choose key again ends it too", h.attrs.on == 0 and next(h.binds) == nil)

run(h, "LeftButton", true)
h.attrs.n = 0
run(h, "DOWN", true)
check("the list emptied: the next key ends choosing", h.attrs.on == 0 and next(h.binds) == nil)

h.attrs.n = 3
run(h, "LeftButton", true)
check("choosing again before the hide", h.attrs.on == 1 and next(h.binds) ~= nil)
hide(h)
check("the secure part hiding (a fight, Buff Manners) ends choosing", h.attrs.on == 0 and next(h.binds) == nil)

-- The plain part, on a list of the test's own.
local holder = CreateFrame("Frame", nil, UIParent)
holder:SetSize(200, 60)
holder:SetPoint("CENTER")
local frames, buttons, who = {}, {}, { "Anna", "Bert" }
for i = 1, 2 do
	frames[i] = CreateFrame("Frame", nil, holder)
	frames[i]:SetSize(200, 20)
	frames[i]:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -(i - 1) * 20)
	buttons[i] = CreateFrame("Button", "TestChooseRow" .. i, UIParent)
end
local menuPicked
local c = C.New({
	name = "TestChoose", aWord = "Target",
	place = function(ring, i) ring:SetPoint("TOPLEFT", frames[i], "TOPLEFT", -2, 2) end,
	under = function() return holder end,
	rowFrame = function(i) return frames[i] end,
	menu = function(i) return who[i], { { "Add to Kill on Sight", function() menuPicked = who[i] end } } end,
	who = function(i) return who[i] end,
})
c.Sync(2, buttons)
check("Sync: the stops written out of a fight", c.btn:GetAttribute("n") == 2)
c.btn:SetAttribute("on", 1)
c.btn.ChooseDraw(c.btn, 1, 0)
local hintText
for _, k in ipairs(UIParent.__kids) do
	if k.text and k.text.GetText and type(k.text:GetText()) == "string" and k.text:GetText():find("Target", 1, true) then hintText = k.text:GetText() end
end
check("the hint line under the list: Move, Target, Menu, Back", hintText and hintText:find("Move", 1, true) and hintText:find("Menu", 1, true) and hintText:find("Back", 1, true), hintText)
who = { "Bert", "Anna" }
c.Sync(2, buttons)
check("the list re-sorts: the ring follows the same player", c.btn:GetAttribute("pick") == 2 and c.pick == 2, c.btn:GetAttribute("pick"))
c.btn.ChooseMenu(c.btn, 2)
local menu = _G.DaylightEssentialsChooseMenu
check("Y: Essentials' menu opens for that row", menu and menu:IsShown())
c.btn.ChooseMenuPick(c.btn)
check("A in the menu runs the item and closes it", menuPicked == "Anna" and not menu:IsShown(), menuPicked)
c.Sync(0, buttons)
check("the list empties: choosing ends", c.btn:GetAttribute("on") == 0 and c.pick == 0)
COMBAT = true
c.Sync(2, buttons)
check("in a fight the stops are left as they were", c.btn:GetAttribute("n") == 0)
COMBAT = false

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
