-- sessions: WARRIOR,MAGE,WARRIOR,PRIEST,WARRIOR,MAGE
-- luacheck: ignore 111 112 113 (the game stand-in's globals)
-- What's New on one account with characters with and without mana (DaylightEssentialsDB is
-- account-wide). A class without mana's 1.19.0 entry (Casts Left only) is hidden, so its newest shown
-- is 1.18.0 and What's New never marks 1.19.0 read for it; the 1.19.0 read on a mage must survive a
-- warrior's login, or the next mage sees it again. Each
-- session is a fresh game whose saved variables are the ones the session before left at logout
-- (run.py run, "-- sessions:"). Start: a player from 1.18.0 who read its What's New.
-- 1.21.0 and 1.20.0 (shown to every class) are newer than both: the first login of any class shows
-- them once (the hidden 1.19.0 left out for a warrior) and marks 1.21.0 read for the account.
--   1 WARRIOR  the 1.21.0 and 1.20.0 card, once; 1.21.0 read
--   2 MAGE     no card; 1.21.0 stays read
--   3 WARRIOR  no card; 1.21.0 stays read (it moved back to the newest shown before the fix)
--   4 PRIEST   no card
--   5 WARRIOR, 6 MAGE  no card; 1.21.0 stays read
--[==[before
if not DaylightEssentialsDB then
	DaylightEssentialsDB = { oldParts = true, guide = { welcomed = true, newsSeen = "1.18.0", reset = "2026-11-16" } }
end
]==]
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local function Cards()
	local list = {}
	for _, c in ipairs({ UIParent:GetChildren() }) do
		if c.body and c.main and c:IsShown() then
			list[#list + 1] = tostring(c.body:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
		end
	end
	return list
end
local WANT = {
	{ card = "1.21.0,1.20.0", seen = "1.21.0" },
	{ card = nil, seen = "1.21.0" },
	{ card = nil, seen = "1.21.0" },
	{ card = nil, seen = "1.21.0" },
	{ card = nil, seen = "1.21.0" },
	{ card = nil, seen = "1.21.0" },
}
local want = WANT[SESSION]
local ns = NSOF.DaylightEssentials
local tag = SESSION_CLASS .. " (session " .. SESSION .. ")"
check(tag .. ": mana as the class has it", ns.HasMana() == (SESSION_CLASS ~= "WARRIOR"), tostring(ns.HasMana()))

-- (The greeting comes a few seconds after login, once Daylight UI's setup window is out of the way.)
Login()
local shown = {}
for _ = 1, 20 do
	Advance(0.5)
	if _G.DaylightUIInstaller and _G.DaylightUIInstaller:IsShown() then _G.DaylightUIInstaller:Hide() end
	for _, body in ipairs(Cards()) do
		-- (Every version the card names: its first alone wouldn't show a hidden one listed under it.)
		for v in body:gmatch("(%d+%.%d+%.%d+)") do
			if not shown[v] then shown[v] = true shown[#shown + 1] = v end
		end
	end
end
check(tag .. ": What's New " .. (want.card and ("lists " .. want.card) or "no card"),
	table.concat(shown, ",") == (want.card or ""), table.concat(shown, ","))
local G = DaylightEssentialsDB and DaylightEssentialsDB.guide
check(tag .. ": " .. want.seen .. " is the newest read", G and G.newsSeen == want.seen, G and G.newsSeen)

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
