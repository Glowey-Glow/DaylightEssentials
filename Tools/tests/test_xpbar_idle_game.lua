-- mods: InfoPanel
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
--[==[before
REAL_GEOMETRY = true
]==]
-- XP Bar docked under the game's quest tracker (Daylight UI's InfoPanel real files, no Quests
-- module: its own tracker isn't there). The game's tracker frame is as tall as the room it may take
-- (ObjectiveTrackerContainerMixin:UpdateHeight) and hides itself with nothing in it (its Update:
-- no module with contents, self:Hide()); another tracker addon can hide it too. Hidden, or nothing
-- of it showing, the bar sits at its top; a section showing, under that section. The frame below is
-- a stand-in shaped as the game's (Header, modules), hung under Daylight UI's panel as Edit Mode
-- places it.
UnitLevel = function() return 20 end
UnitXP = function() return 4000 end
UnitXPMax = function() return 10000 end
IsPlayerAtEffectiveMaxLevel = function() return false end
GetXPExhaustion = function() return 0 end
Login()
Advance(3)
local D = DaylightUI
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local function near(a, b, d) return type(a) == "number" and type(b) == "number" and math.abs(a - b) <= (d or 1) end
local function fmt(...) local t = {} for i = 1, select("#", ...) do t[#t + 1] = string.format("%.1f", (select(i, ...)) or -1) end return table.concat(t, " ") end

local panel = D.API.GetFrame("infopanel")
check("no Daylight UI tracker (Quests not loaded)", D.API.GetFrame("questtracker") == nil)
-- The game's tracker: 600 tall under the panel, its header at the top, one quest section.
local otf = CreateFrame("Frame", "ObjectiveTrackerFrame", UIParent)
otf:SetSize(248, 600)
otf:SetPoint("TOPRIGHT", panel, "BOTTOMRIGHT", 0, -4)
otf.Header = CreateFrame("Frame", nil, otf)
otf.Header:SetSize(248, 26)
otf.Header:SetPoint("TOPLEFT", otf, "TOPLEFT", 0, 0)
local quests = CreateFrame("Frame", nil, otf)
quests:SetSize(248, 120)
quests:SetPoint("TOPLEFT", otf.Header, "BOTTOMLEFT", 0, 0)
otf.modules = { quests }
function otf.IsCollapsed() return false end
function otf.Update() end
D:Set("DaylightEssentials", "xpBar.enabled", true)
Advance(2)
local bar = _G.DaylightEssentialsXPBar
check("the bar shows", bar and bar:IsShown())
check("a section shows: under it", near(bar:GetTop(), quests:GetBottom() - 4, 1), fmt(bar:GetTop(), quests:GetBottom()))
-- Nothing left in it: the game hides its tracker (its section and header keep their shown flags).
otf:Hide()
Advance(1)
check("the game's tracker hidden: at its top", near(bar:GetTop(), otf:GetTop(), 0.5), fmt(bar:GetTop(), otf:GetTop()))
check("the game's tracker hidden: not at its frame's far bottom", bar:GetTop() > otf:GetBottom() + 300, fmt(bar:GetTop(), otf:GetBottom()))
otf:Show()
Advance(1)
check("shown again: under the section", near(bar:GetTop(), quests:GetBottom() - 4, 1), fmt(bar:GetTop(), quests:GetBottom()))
-- Shown with no section and no header showing: its top, not its frame's bottom.
quests:Hide()
otf.Header:Hide()
Advance(1)
check("nothing of it showing: at its top", near(bar:GetTop(), otf:GetTop(), 0.5), fmt(bar:GetTop(), otf:GetTop()))
otf.Header:Show()
otf:Update()   -- (the game lays itself out again as it folds: SetCollapsed, Update)
Advance(1)
check("folded (only its header): under the header", near(bar:GetTop(), otf.Header:GetBottom() - 4, 1),
	fmt(bar:GetTop(), otf.Header:GetBottom()))

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "",
	#errs, table.concat(errs, "\n--\n"))
