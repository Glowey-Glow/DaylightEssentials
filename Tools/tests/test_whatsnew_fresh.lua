-- sessions: WARRIOR,MAGE,ROGUE,PRIEST
-- luacheck: ignore 111 112 113 (the game stand-in's globals)
-- A new install whose first character has no mana (DaylightEssentialsDB is account-wide): the
-- warrior answers the welcome, and GloweyLib's welcome (Guide.lua Answered) saves NEWS[1]'s version
-- as read. A class without mana keeps 1.19.0 as a hidden entry (EssentialsGuide.lua), so 1.19.0 is
-- saved, and no character after it gets a What's New card: 1.19.0's is written for players updating.
-- Before the fix the warrior saved 1.18.0 and the mage got the 1.19.0 card.
-- (1.20.0, shown to every class, is NEWS[1] now: the welcome saves it.)
--   1 WARRIOR  the welcome (Daylight UI's setup window), answered; no card; 1.20.0 read
--   2 MAGE, 3 ROGUE, 4 PRIEST  no card; 1.20.0 stays read
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Cards()
	local list = {}
	for _, c in ipairs({ UIParent:GetChildren() }) do
		if c.body and c.main and c:IsShown() then list[#list + 1] = c end
	end
	return list
end
local ns = NSOF.DaylightEssentials
local tag = SESSION_CLASS .. " (session " .. SESSION .. ")"
local mana = SESSION_CLASS ~= "WARRIOR" and SESSION_CLASS ~= "ROGUE"
check(tag .. ": mana as the class has it", ns.HasMana() == mana, tostring(ns.HasMana()))

Login()
local news = {}
for _ = 1, 20 do
	Advance(0.5)
	if _G.DaylightUIInstaller and _G.DaylightUIInstaller:IsShown() then _G.DaylightUIInstaller:Hide() end
	for _, c in ipairs(Cards()) do
		for v in plain(c.body:GetText()):gmatch("(%d+%.%d+%.%d+)") do news[#news + 1] = v end
	end
end
local G = DaylightEssentialsDB and DaylightEssentialsDB.guide
if SESSION == 1 then
	-- (The welcome is a page of Daylight UI's setup window, hidden above unanswered: that counts as the
	-- note's X, Decline. Without that window it is the note, answered with its main button.)
	if not (G and G.welcomed) then
		ns.Guide.Welcome()
		Advance(0.5)
		local card = Cards()[1]
		if card then card.main:Click() end
		Advance(1)
		G = DaylightEssentialsDB and DaylightEssentialsDB.guide
	end
	check(tag .. ": welcome answered", G and G.welcomed == true)
	check(tag .. ": no What's New card", #news == 0, table.concat(news, ","))
else
	check(tag .. ": no What's New card", #news == 0, table.concat(news, ","))
end
check(tag .. ": 1.20.0 is the newest read", G and G.newsSeen == "1.20.0", G and G.newsSeen)

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
