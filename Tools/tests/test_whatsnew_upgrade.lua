-- sessions: WARRIOR,PRIEST,WARRIOR
-- luacheck: ignore 111 112 113 (the game stand-in's globals)
-- An update from 1.17 on an account with a warrior and a priest (DaylightEssentialsDB is
-- account-wide). A class without mana keeps 1.19.0 as a hidden entry (EssentialsGuide.lua): never a
-- card or a Help heading of its own, never marked read by What's New, so the priest after the warrior
-- still gets the 1.19.0 card.
-- 1.21.0 and 1.20.0 are shown to every class: the warrior's card lists them and marks 1.21.0 read for
-- the account, so the priest after gets no card (newsSeen is one version per account: 1.19.0's Casts
-- Left line is then only in Help's What's New for the priest).
--   1 WARRIOR  the 1.21.0, 1.20.0 and 1.18.0 card; 1.21.0 read; Help's What's New: no 1.19.0, no empty heading
--   2 PRIEST   no card; 1.21.0 stays read
--   3 WARRIOR  no card; 1.21.0 stays read
--[==[before
if not DaylightEssentialsDB then
	DaylightEssentialsDB = { oldParts = true, guide = { welcomed = true, newsSeen = "1.17.0", reset = "2026-11-16" } }
end
]==]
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
-- (The headings of a card: each version line, and whether every one has a line under it.)
local function Headings(body)
	local heads, empty, cur = {}, false, nil
	for line in (body .. "\n"):gmatch("([^\n]*)\n") do
		local v = line:match("^%s*(%d+%.%d+%.%d+)%s*$")
		if v then
			if cur and cur == 0 then empty = true end
			heads[#heads + 1], cur = v, 0
		elseif cur and line:find("%S") then cur = cur + 1 end
	end
	if cur == 0 then empty = true end
	return heads, empty
end
local WANT = {
	{ card = "1.21.0,1.20.0,1.18.0", seen = "1.21.0" },
	{ card = "", seen = "1.21.0" },
	{ card = "", seen = "1.21.0" },
}
local want = WANT[SESSION]
local ns = NSOF.DaylightEssentials
local tag = SESSION_CLASS .. " (session " .. SESSION .. ")"
check(tag .. ": mana as the class has it", ns.HasMana() == (SESSION_CLASS ~= "WARRIOR"), tostring(ns.HasMana()))

Login()
local shown, empty = {}, false
for _ = 1, 20 do
	Advance(0.5)
	if _G.DaylightUIInstaller and _G.DaylightUIInstaller:IsShown() then _G.DaylightUIInstaller:Hide() end
	for _, c in ipairs(Cards()) do
		local heads, e = Headings(plain(c.body:GetText()))
		empty = empty or e or #heads == 0
		for _, v in ipairs(heads) do
			if not shown[v] then shown[v] = true shown[#shown + 1] = v end
		end
		c:Hide()
	end
end
check(tag .. ": What's New " .. (want.card ~= "" and ("lists " .. want.card .. " only") or "no card"),
	table.concat(shown, ",") == want.card, table.concat(shown, ","))
check(tag .. ": no empty card or heading", not empty)
local G = DaylightEssentialsDB and DaylightEssentialsDB.guide
check(tag .. ": " .. want.seen .. " is the newest read", G and G.newsSeen == want.seen, G and G.newsSeen)

if SESSION == 1 then
	-- Help's What's New (all = the newest three): 1.21.0, 1.20.0, 1.18.0, nothing of 1.19.0.
	ns.Guide.News(true)
	Advance(0.5)
	local c = Cards()[1]
	local body = c and plain(c.body:GetText()) or ""
	local heads, e = Headings(body)
	check(tag .. ": Help's What's New lists 1.21.0, 1.20.0, 1.18.0", table.concat(heads, ",") == "1.21.0,1.20.0,1.18.0",
		table.concat(heads, ","))
	check(tag .. ": Help's What's New: no 1.19.0 heading, none empty", not body:find("1.19.0", 1, true) and not e)
	check(tag .. ": Help's What's New never names Casts Left", not body:find("Casts Left", 1, true))
	check(tag .. ": the list is whole again after", ns.NEWS[1] and ns.NEWS[1].version == "1.21.0"
		and ns.NEWS[2] and ns.NEWS[2].version == "1.20.0"
		and ns.NEWS[3] and ns.NEWS[3].version == "1.19.0" and ns.NEWS[3].hidden == true
		and ns.NEWS[4] and ns.NEWS[4].version == "1.18.0", ns.NEWS[1] and ns.NEWS[1].version)
	G = DaylightEssentialsDB.guide
	check(tag .. ": Help's What's New leaves 1.21.0 the newest read", G.newsSeen == "1.21.0", G.newsSeen)
	if c then c:Hide() end
	Advance(0.5)
end

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
