-- mods: InfoPanel,Buffs,Chat
-- class: MAGE
-- luacheck: ignore 113 (the runner's ADDON_ROOT and the game stand-in's globals)
-- The version the player reads is one version everywhere: Casts Left for every class with mana is a
-- big feature, so it ships as 1.19.0 (the minor goes up). CHANGELOG's newest section, CURSEFORGE.md's
-- one "New in" section and the newest What's New entry agree; 1.18.2 (never released) is gone from
-- all three. What's New reaches players from 1.17 and 1.18 (their newsSeen older than 1.19.0) and
-- marks 1.19.0 read. And the text fixes: no "Nothing changes for a new install" (a new install does
-- get the five parts off), no "on on " (turn it on on its page). Casts Left, the reason for the minor version, leads the New in.
Login()
Advance(3)
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
Advance(0.5)
local ns = NSOF.DaylightEssentials
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local function read(name)
	local f = assert(io.open(ADDON_ROOT .. "/" .. name, "rb"))
	local s = f:read("*a")
	f:close()
	return s
end

local VERSION = "1.20.0"   -- the newest What's New entry (1.20.0: the new parts)
local DOCS = "1.20.1"      -- the release (library update only: no What's New entry of its own)
local changelog, curse = read("CHANGELOG.md"), read("CURSEFORGE.md")

local top = changelog:match("\n## ([%d%.]+)")
check("CHANGELOG's newest section is " .. DOCS, top == DOCS, top)
local newIn, count = nil, 0
for v in curse:gmatch("\n## New in ([%d%.]+)") do
	newIn = newIn or v
	count = count + 1
end
check("CURSEFORGE.md has one New in section", count == 1, count)
check("CURSEFORGE.md's New in is " .. DOCS, newIn == DOCS, newIn)
local firstNew = curse:match("\n## New in [%d%.]+\r?\n%- %*%*([^:*]+):%*%*")
check("CURSEFORGE.md's New in leads with Newer Version Alert", firstNew == "Newer Version Alert", firstNew)
check("What's New's newest entry is " .. VERSION, ns.NEWS[1] and ns.NEWS[1].version == VERSION, ns.NEWS[1] and ns.NEWS[1].version)
check("What's New's next entries are 1.19.0, 1.18.0", ns.NEWS[2] and ns.NEWS[2].version == "1.19.0" and ns.NEWS[3] and ns.NEWS[3].version == "1.18.0", ns.NEWS[2] and ns.NEWS[2].version)
for _, pair in ipairs({ { "CHANGELOG.md", changelog }, { "CURSEFORGE.md", curse } }) do
	check(pair[1] .. ": no 1.18.2", pair[2]:find("1.18.2", 1, true) == nil)
end
for _, n in ipairs(ns.NEWS) do
	check("What's New: " .. n.version .. " is not 1.18.2", n.version ~= "1.18.2")
end

-- Text fixes.
check("CHANGELOG: no \"Nothing changes for a new install\"", changelog:find("Nothing changes for a new install", 1, true) == nil)
check("CHANGELOG: a new install and a player from 1.17 start with the five off",
	changelog:find("A new install or a player coming from 1.17 starts with all five off", 1, true) ~= nil)
check("CURSEFORGE.md: no \"on on \"", curse:find("on on ", 1, true) == nil, curse:match("[^\n]*on on [^\n]*"))
-- ("go" read as "keep going" or "disappear": the numbers hide.)
for _, pair in ipairs({ { "CHANGELOG.md", changelog }, { "CURSEFORGE.md", curse } }) do
	check(pair[1] .. ": no \"numbers go\"", pair[2]:find("numbers go", 1, true) == nil, pair[2]:match("[^\n]*numbers go[^\n]*"))
	check(pair[1] .. ": in cat or bear form the numbers hide",
		pair[2]:find("In cat or bear form the numbers hide until a form with mana.", 1, true) ~= nil)
end
-- (The reason for the minor bump has its own section under What's in it, and every part that starts
-- off says so in its own section.)
local castsLeft = curse:match("\n### Casts Left[^\n]*\r?\n([^\n]+)")
check("CURSEFORGE.md: What's in it has a Casts Left section", castsLeft ~= nil)
check("CURSEFORGE.md: the Casts Left section says it starts off",
	castsLeft and castsLeft:find("Off until turned on from its page", 1, true) ~= nil, castsLeft)
for name, body in curse:gmatch("\n### ([^\n]-) %(new in 1%.18%.0%)\r?\n([^\n]+)") do
	check("CURSEFORGE.md: " .. name .. " says it starts off", body:find("Off until turned on from its page.", 1, true) ~= nil, body)
end

-- What's New for players on 1.17 and 1.18 (and the owner's unreleased 1.18.2 build): the card shows
-- the entries newer than what was read, and marks 1.19.0 read.
local G = _G.DaylightEssentialsDB and _G.DaylightEssentialsDB.guide
local function Card()
	for _, c in ipairs({ UIParent:GetChildren() }) do
		if c.body and c.main and c:IsShown() then return c end
	end
end
for _, case in ipairs({ { "1.17.2", { "1.20.0", "1.19.0", "1.18.0" } }, { "1.18.0", { "1.20.0", "1.19.0" } }, { "1.18.1", { "1.20.0", "1.19.0" } },
		{ "1.18.2", { "1.20.0", "1.19.0" } }, { "1.19.0", { "1.20.0" } }, { "1.19.1", { "1.20.0" } } }) do
	local seen, want = case[1], case[2]
	if G then G.newsSeen = seen end
	if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
	ns.Guide.News(false)
	Advance(0.5)
	local card = Card()
	local body = card and tostring(card.body:GetText() or "") or ""
	body = body:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	local listed = {}
	for v in body:gmatch("(%d+%.%d+%.%d+)") do listed[#listed + 1] = v end
	check("from " .. seen .. ": What's New lists " .. table.concat(want, " and "), table.concat(listed, ",") == table.concat(want, ","),
		table.concat(listed, ","))
	check("from " .. seen .. ": " .. VERSION .. " marked read", G and G.newsSeen == VERSION, G and G.newsSeen)
	if card then card:Hide() end
	Advance(0.5)
end

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
