-- mods: InfoPanel,Buffs,Chat
-- class: MAGE
-- luacheck: ignore 113 (the runner's ADDON_ROOT and the game stand-in's globals)
-- The version the player reads is one version everywhere (VERSION below): CHANGELOG's newest section
-- (until the owner publishes it is Unreleased, right above the release before), CURSEFORGE.md's one
-- "New in" section and the newest What's New entry agree; 1.18.2 (never released)
-- is gone from all three. What's New reaches players from every release since 1.17 (their newsSeen older
-- than VERSION) with each entry they haven't read, and marks VERSION read. The feature the minor goes up
-- for leads the New in: Show When Targeted. And the text fixes: no "Nothing changes for a new install" (a
-- new install does get 1.18.0's five parts off), no "on on " (turn it on on its page).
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

local VERSION = "1.21.0"   -- the newest What's New entry
local DOCS = VERSION       -- the release (its own number when it has no entry of its own, as 1.20.1 had none)
local BEFORE = "1.20.1"    -- the release before it
local changelog, curse = read("CHANGELOG.md"), read("CURSEFORGE.md")

-- (Two states pass, nothing else: "Unreleased" on top with BEFORE right below it, until the owner
-- publishes; then DOCS on top.)
local heads = {}
for h in changelog:gmatch("\n## ([^\r\n]+)") do heads[#heads + 1] = h end
check("CHANGELOG's newest section is " .. DOCS .. ", or Unreleased right above " .. BEFORE,
	heads[1] == DOCS or (heads[1] == "Unreleased" and heads[2] == BEFORE), tostring(heads[1]) .. ", " .. tostring(heads[2]))
local newIn, count = nil, 0
for v in curse:gmatch("\n## New in ([%d%.]+)") do
	newIn = newIn or v
	count = count + 1
end
check("CURSEFORGE.md has one New in section", count == 1, count)
check("CURSEFORGE.md's New in is " .. DOCS, newIn == DOCS, newIn)
local firstNew = curse:match("\n## New in [%d%.]+\r?\n%- %*%*([^:*]+):%*%*")
check("CURSEFORGE.md's New in leads with Show When Targeted", firstNew == "Show When Targeted", firstNew)
check("What's New's newest entry is " .. VERSION, ns.NEWS[1] and ns.NEWS[1].version == VERSION, ns.NEWS[1] and ns.NEWS[1].version)
check("What's New's next entries are 1.20.0, 1.19.0, 1.18.0", ns.NEWS[2] and ns.NEWS[2].version == "1.20.0"
	and ns.NEWS[3] and ns.NEWS[3].version == "1.19.0" and ns.NEWS[4] and ns.NEWS[4].version == "1.18.0", ns.NEWS[2] and ns.NEWS[2].version)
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
-- (By name: the headings no longer say "(new in 1.18.0)", so looking for that found nothing to check.)
for _, name in ipairs({ "Repair Reminder", "Instance Reset Note", "Graphics Presets", "Range Cross", "Marker Keys" }) do
	local body = curse:match("\n### " .. name .. "\r?\n([^\n]+)")
	check("CURSEFORGE.md: " .. name .. " says it starts off",
		body ~= nil and body:find("Off until turned on from its page.", 1, true) ~= nil, body or "no such section")
end

-- What's New for players on 1.17 to 1.20 (and the owner's unreleased 1.18.2 build): the card shows
-- the entries newer than what was read, and marks VERSION read. (1.20.1 had no entry: it reads as 1.20.0.)
local G = _G.DaylightEssentialsDB and _G.DaylightEssentialsDB.guide
local function Card()
	for _, c in ipairs({ UIParent:GetChildren() }) do
		if c.body and c.main and c:IsShown() then return c end
	end
end
for _, case in ipairs({ { "1.17.2", { VERSION, "1.20.0", "1.19.0", "1.18.0" } }, { "1.18.0", { VERSION, "1.20.0", "1.19.0" } },
		{ "1.18.1", { VERSION, "1.20.0", "1.19.0" } }, { "1.18.2", { VERSION, "1.20.0", "1.19.0" } }, { "1.19.0", { VERSION, "1.20.0" } },
		{ "1.19.1", { VERSION, "1.20.0" } }, { "1.20.0", { VERSION } }, { "1.20.1", { VERSION } } }) do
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
