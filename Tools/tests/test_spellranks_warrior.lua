-- class: WARRIOR
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Spell Ranks for a class without mana (no Casts Left page): its own page shows, it is off to start,
-- and on, a lower rank of Heroic Strike on a game bar button shows "R2" bottom left (client Spell
-- table: 78 Rank 1, 284 Rank 2, 285 Rank 3).
local HS = { [78] = 1, [284] = 2, [285] = 3 }
do
	local getName = C_Spell.GetSpellName
	C_Spell.GetSpellName = function(id) if HS[id] then return "Heroic Strike" end return getName(id) end
end
C_Spell.GetSpellSubtext = function(id) return HS[id] and ("Rank " .. HS[id]) or "" end
BOOK = { { name = "Heroic Strike", spellID = 285, subName = "Rank 3" } }
C_SpellBook = {
	IsSpellKnown = function(id) return id == 285 end,
	GetNumSpellBookSkillLines = function() return 1 end,
	GetSpellBookSkillLineInfo = function() return { name = "Arms", itemIndexOffset = 0, numSpellBookItems = #BOOK } end,
	GetSpellBookItemInfo = function(i) return BOOK[i] end,
}
INFO = { [1] = { "spell", 284 }, [2] = { "spell", 285 } }
GetActionInfo = function(slot) local i = INFO[slot] if i then return i[1], i[2], i[3] end end
C_ActionBar = { GetSpell = function(slot) return INFO[slot] and INFO[slot][2] end,
	IsHighestSpellRank = function(id) return id == 285 end }
local b1 = CreateFrame("Button", "ActionButton1", UIParent)
b1.action = 1 b1:SetSize(36, 36)
local b2 = CreateFrame("Button", "ActionButton2", UIParent)
b2.action = 2 b2:SetSize(36, 36)

Login()
Advance(3)
local D = DaylightUI
local O = D.Options
local E = "DaylightEssentials"
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local function Mark(f)
	for _, k in ipairs(UIParent.__kids or {}) do
		local p = k.__points and k.__points[1]
		if p and p[1] == "ALL" and p[2] == f then
			for _, r in ipairs(k.__regions or {}) do
				local t = r.GetText and r:GetText()
				if type(t) == "string" and t:match("^R%d+$") then return r end
			end
		end
	end
end

check("default Spell Ranks off", D:Get(E, "rankMarks.on") == false, tostring(D:Get(E, "rankMarks.on")))
check("off: no mark", Mark(b1) == nil)
local page, item
for _, p in O.Pages() do
	for _, g in ipairs(p.groups or {}) do
		for _, it in ipairs(g.items or {}) do if it.key == "rankMarks.on" then page, item = p, it end end
	end
end
check("Spell Ranks page shown for a warrior", page and not (page.hidden and page.hidden(function() end)) and O.IsHidden(page, item) == false)
D:Set(E, "rankMarks.on", true) Advance(0.5)
local m = Mark(b1)
check("Heroic Strike Rank 2 (Rank 3 known): R2", m and m:GetText() == "R2", m and m:GetText())
local p = m and m.__points and m.__points[1]
check("bottom left", p and p[1] == "BOTTOMLEFT", p and p[1])
check("Rank 3 (highest): no mark", Mark(b2) == nil)
INFO[1] = { "spell", 285 }
Fire("ACTIONBAR_SLOT_CHANGED", 1) Advance(0.5)
check("slot now Rank 3: no mark", Mark(b1) == nil)

local errs = {} for i = 1, #ERRORS do if not ERRORS[i]:find("SecureHandlerExecute", 1, true) then errs[#errs + 1] = ERRORS[i]:sub(1, 400) end end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
