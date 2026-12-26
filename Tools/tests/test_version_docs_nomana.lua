-- mods: InfoPanel,Buffs,Chat
-- class: WARRIOR
-- luacheck: ignore 113 (the game stand-in's globals)
-- What's New for a class without mana (test_version_docs.lua covers a class with mana): 1.19.0 is
-- only Casts Left for every class with mana, so its entry is a hidden placeholder with no lines and
-- no card shows it: a player from 1.17 sees every other entry since, from 1.16 with no Casts Left
-- anywhere in the card. Each run marks the newest entry (VERSION below, shown to every class) read, so
-- nothing is asked again, and never moves a newer one back (test_whatsnew_alts.lua plays the whole round).
-- 1.20.0 (the new parts, shown to every class) leaves its Casts Left line out without mana.
--[==[before
DaylightEssentialsDB = { oldParts = true, guide = { welcomed = true, newsSeen = "1.18.0", reset = "2026-11-16" } }
]==]
Login()
Advance(6)
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
Advance(0.5)
local ns = NSOF.DaylightEssentials
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end

local VERSION = "1.21.0"   -- the newest What's New entry
check("the class has no mana", ns.HasMana() == false, tostring(ns.HasMana()))
check("What's New's first entry is " .. VERSION .. ", shown", ns.NEWS[1] and ns.NEWS[1].version == VERSION
	and not ns.NEWS[1].hidden and #(ns.NEWS[1].lines or {}) > 0, ns.NEWS[1] and ns.NEWS[1].version)
check(VERSION .. " has no Casts Left line", not table.concat(ns.NEWS[1] and ns.NEWS[1].lines or {}, "\n"):find("Casts Left", 1, true))
check("What's New's second entry is 1.20.0, shown", ns.NEWS[2] and ns.NEWS[2].version == "1.20.0"
	and not ns.NEWS[2].hidden and #(ns.NEWS[2].lines or {}) > 0, ns.NEWS[2] and ns.NEWS[2].version)
check("1.20.0 has no Casts Left line", not table.concat(ns.NEWS[2] and ns.NEWS[2].lines or {}, "\n"):find("Casts Left", 1, true))
check("What's New's third entry is 1.19.0, hidden, no lines", ns.NEWS[3] and ns.NEWS[3].version == "1.19.0"
	and ns.NEWS[3].hidden == true and #(ns.NEWS[3].lines or {}) == 0, ns.NEWS[3] and ns.NEWS[3].version)
check("then 1.18.0", ns.NEWS[4] and ns.NEWS[4].version == "1.18.0", ns.NEWS[4] and ns.NEWS[4].version)
for i, n in ipairs(ns.NEWS) do
	if i > 3 then check("What's New: entry " .. n.version .. " is not 1.19.0", n.version ~= "1.19.0") end
end

local G = _G.DaylightEssentialsDB and _G.DaylightEssentialsDB.guide
local function Card()
	for _, c in ipairs({ UIParent:GetChildren() }) do
		if c.body and c.main and c:IsShown() then return c end
	end
end
-- (The login: a player from 1.18.0 who read it gets the card of what is newer once Daylight UI's setup
-- guide closes (GloweyLib Guide MINOR 7 asks again as it hides; the old 5 s retry hadn't come round by
-- now) and has VERSION read after, never the hidden 1.19.0.)
check("the login: the card, " .. VERSION .. " the newest read", G and G.welcomed == true and G.newsSeen == VERSION
	and Card() ~= nil, G and G.newsSeen)
if Card() then Card():Hide() end
Advance(0.5)
for _, case in ipairs({ { "1.16.0", { VERSION, "1.20.0", "1.18.0", "1.17.0" }, VERSION }, { "1.17.2", { VERSION, "1.20.0", "1.18.0" }, VERSION },
		{ "1.18.0", { VERSION, "1.20.0" }, VERSION }, { "1.18.1", { VERSION, "1.20.0" }, VERSION }, { "1.18.2", { VERSION, "1.20.0" }, VERSION },
		{ "1.19.0", { VERSION, "1.20.0" }, VERSION }, { "1.20.0", { VERSION }, VERSION }, { "1.20.1", { VERSION }, VERSION },
		{ VERSION, {}, VERSION } }) do
	local seen, want, read = case[1], case[2], case[3]
	if G then G.newsSeen = seen end
	if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
	ns.Guide.News(false)
	Advance(0.5)
	local card = Card()
	local body = card and tostring(card.body:GetText() or "") or ""
	body = body:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	local listed = {}
	for v in body:gmatch("(%d+%.%d+%.%d+)") do listed[#listed + 1] = v end
	local label = #want > 0 and ("lists " .. table.concat(want, " and ")) or "no card"
	check("from " .. seen .. ": What's New " .. label, table.concat(listed, ",") == table.concat(want, ",")
		and (#want > 0) == (card ~= nil), table.concat(listed, ","))
	check("from " .. seen .. ": no Casts Left in the card", body:find("Casts Left", 1, true) == nil)
	check("from " .. seen .. ": " .. read .. " the newest read", G and G.newsSeen == read, G and G.newsSeen)
	if card then card:Hide() end
	Advance(0.5)
end

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
