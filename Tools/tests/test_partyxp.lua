-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- XP Bar: Party XP. Off to start: nothing is sent, a party member's message changes nothing. On:
-- this character's level and XP go to the party with Essentials' own prefix ("GloweyEssXP", never
-- Daylight UI's), keyed by GUID; at most once per 10 s (a burst of XP gains is one message);
-- never in a fight (held until it ends); on someone joining. A party member's message (their GUID,
-- level 20, 7000 of 10000) puts a mark on the bar in their class color at 70%, and the hover lists
-- "Party", then "Ayla" with "Level 20, 70%". A member at another level: no mark, listed with their
-- level. A message from a GUID not in the party, or the player's own, is ignored, and so is one whose
-- sender isn't the member its GUID names. A member who leaves is forgotten.
-- Names as on this client: Ayla has a surname, UnitName's second answer ("Ayla", "Stone"), and a sender
-- reads "Ayla Stone", bare or with a "-" and maybe a realm after it; Brann has none. Another Ayla isn't
-- her, and a sender or a surname the game keeps secret is no match.
-- The row shows on Daylight UI's real options window.
UnitLevel = function(u) if u == "party2" then return 22 end return 20 end
UnitXP = function() return XP or 4000 end
UnitXPMax = function() return 10000 end
IsPlayerAtEffectiveMaxLevel = function() return false end
GetMaxPlayerLevel = function() return 60 end
GetXPExhaustion = function() return 0 end
GROUPED = false
GUIDS = { party1 = "Player-1-0000000A", party2 = "Player-1-0000000B" }
PNAMES = { party1 = "Ayla", party2 = "Brann" }
PSURNAMES = { party1 = "Stone" }
PCLASS = { party1 = "MAGE", party2 = "PRIEST" }
IsInGroup = function() return GROUPED end
IsInRaid = function() return false end
do
	local guid, name, class = UnitGUID, UnitName, UnitClass
	UnitGUID = function(u) if GROUPED and GUIDS[u] then return GUIDS[u] end return guid(u) end
	UnitName = function(u) if GROUPED and PNAMES[u] then return PNAMES[u], PSURNAMES[u] end return name(u) end
	UnitClass = function(u) if GROUPED and PCLASS[u] then return PCLASS[u], PCLASS[u] end return class(u) end
end
SENT = {}   -- (Essentials' own prefix only: GloweyLib's update check sends its version too)
C_ChatInfo.SendAddonMessage = function(prefix, text, channel)
	if prefix == "GloweyEssXP" then SENT[#SENT + 1] = { prefix, text, channel } end
	return 0
end
-- (The stand-in keeps no color for SetColorTexture: here it does, as __color.)
do
	local function Methods(fn, depth)
		for i = 1, 40 do
			local n, v = debug.getupvalue(fn, i)
			if not n then return nil end
			if n == "METHODS" then return v end
			if type(v) == "function" and depth < 10 then
				local mm = Methods(v, depth + 1)
				if mm then return mm end
			end
		end
	end
	local M = Methods(getmetatable(UIParent).__index, 0)
	M.SetColorTexture = function(s, r, g, b, a) s.__color = { r, g, b, a } end
end
PREFIXES = {}
C_ChatInfo.RegisterAddonMessagePrefix = function(p) PREFIXES[p] = true return 0 end
C_ChatInfo.InChatMessagingLockdown = function() return false end
Login()
Advance(3)
local D = DaylightUI
local ns = NSOF.DaylightEssentials
local E = "DaylightEssentials"
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local errBefore = #ERRORS
local tip = { lines = {} }
GameTooltip.SetOwner = function() tip.lines = {} end
GameTooltip.AddLine = function(_, t) tip.lines[#tip.lines + 1] = { t } end
GameTooltip.AddDoubleLine = function(_, l, r) tip.lines[#tip.lines + 1] = { l, r } end

D:Set(E, "xpBar.enabled", true)
D:Set(E, "xpBar.dock", "free")
Advance(1)
local frame = _G.DaylightEssentialsXPBar
local body = frame and frame:GetChildren()
check("the XP Bar shows", frame and frame:IsShown())
-- The bar's own frames: content > the bar's holder > the strips' overlay (XPBar.lua Build), given the
-- width the game would lay out (the stand-in has no layout).
local content = select(2, body:GetChildren())
local holder = content:GetChildren()
local overlay = select(2, holder:GetChildren())
overlay:SetSize(200, 14)
local w = 200
local function Hover()
	body:GetScript("OnEnter")(body) Advance(0.2)
	local lines = tip.lines
	body:GetScript("OnLeave")(body) Advance(0.5)
	return lines
end
local function TipHas(l, r)
	for _, line in ipairs(Hover()) do if line[1] == l and (r == nil or line[2] == r) then return true end end
	return false
end
-- The thin marks shown on the bar (2 px wide textures), with their x.
local function Marks()
	local found = {}
	local function walk(f)
		for _, r in ipairs({ f:GetRegions() }) do
			if r.GetObjectType and r:GetObjectType() == "Texture" and r:IsShown() and r:GetWidth() == 2 then
				local _, _, _, x = r:GetPoint(1)
				found[#found + 1] = { tex = r, x = x }
			end
		end
		for _, c in ipairs({ f:GetChildren() }) do walk(c) end
	end
	walk(frame)
	return found
end
-- (sender: CHAT_MSG_ADDON's 4th value, first name and surname with a space between; on this client a
-- same-realm name can come with a "-" at its end. The stand-in's Ambiguate leaves it as it is, the
-- worst case: PartyXP.lua cuts the "-" part itself.)
Ambiguate = function(name, ctx) assert(ctx == "none") return name end
local function Msg(guid, level, cur, max, sender) Fire("CHAT_MSG_ADDON", "GloweyEssXP", ("1\t%s\t%d\t%d\t%d"):format(guid, level, cur, max), "PARTY", sender or "Ayla Stone-") end

-- Off to start.
check("Party XP is off to start (its default)", D:Get(E, "xpBar.partyXP") == false)
GROUPED = true Fire("GROUP_ROSTER_UPDATE") Advance(12)
XP = 4100 Fire("PLAYER_XP_UPDATE", "player") Advance(12)
check("off: nothing sent in a party", #SENT == 0, #SENT)
Msg(GUIDS.party1, 20, 7000, 10000) Advance(0.5)
check("off: a member's message adds no mark", #Marks() == 0, #Marks())
check("off: and no Party lines in the hover", not TipHas("Party"))

-- On.
D:Set(E, "xpBar.partyXP", true) Advance(12)
check("on: Essentials' own prefix is registered", PREFIXES.GloweyEssXP == true)
check("on: this character's level and XP go to the party", #SENT == 1 and SENT[1][1] == "GloweyEssXP" and SENT[1][3] == "PARTY"
	and SENT[1][2] == "1\tPlayer-1-00000001\t20\t4100\t10000", SENT[1] and SENT[1][2])
-- Five gains 0.5 s apart: the first goes at once, the other four wait for the 10 s gap and go as one.
local times = {}
local send = C_ChatInfo.SendAddonMessage
C_ChatInfo.SendAddonMessage = function(p, ...) if p == "GloweyEssXP" then times[#times + 1] = GetTime() end return send(p, ...) end
local n0 = #SENT
for i = 1, 5 do XP = 4100 + i * 50 Fire("PLAYER_XP_UPDATE", "player") Advance(0.5) end
Advance(12)
check("five XP gains in a row: two messages, the last with all of it (4350)", #SENT - n0 == 2
	and SENT[#SENT][2]:find("\t4350\t", 1, true) ~= nil, (#SENT - n0) .. " " .. tostring(SENT[#SENT] and SENT[#SENT][2]))
check("... 10 s apart", times[2] and times[2] - times[1] >= 10 - 1e-6, times[2] and (times[2] - times[1]))
n0 = #SENT
COMBAT = true Fire("PLAYER_REGEN_DISABLED")
XP = 4500 Fire("PLAYER_XP_UPDATE", "player") Advance(12)
check("in a fight: held", #SENT == n0, #SENT - n0)
COMBAT = false Fire("PLAYER_REGEN_ENABLED") Advance(12)
check("... sent once it ends", #SENT == n0 + 1 and SENT[#SENT][2]:find("\t4500\t", 1, true) ~= nil, #SENT - n0)

Msg(GUIDS.party1, 20, 7000, 10000) Advance(0.5)
local m = Marks()
check("a member at the same level: one mark on the bar", #m == 1, #m)
check("... at 70% of the bar", m[1] and w and math.abs(m[1].x - w * 0.7) < 1, m[1] and (m[1].x .. " of " .. tostring(w)))
local cr, cg, cb = DaylightUI.API.ClassColor("MAGE")
local sr, sg, sb
if m[1] and m[1].tex.__color then sr, sg, sb = unpack(m[1].tex.__color) end
check("... in the mage's class color", m[1] ~= nil and sr == cr and sg == cg and sb == cb,
	tostring(sr) .. "," .. tostring(sg) .. "," .. tostring(sb) .. " want " .. tostring(cr) .. "," .. tostring(cg) .. "," .. tostring(cb))
check("the hover lists 'Party'", TipHas("Party"))
check("... and 'Ayla' at 'Level 20, 70%'", TipHas("Ayla", "Level 20, 70%"))
-- Her name with nothing after it, and with a realm.
Msg(GUIDS.party1, 20, 7100, 10000, "Ayla Stone") Advance(0.5)
check("sender 'Ayla Stone': taken (71%)", TipHas("Ayla", "Level 20, 71%"))
Msg(GUIDS.party1, 20, 7200, 10000, "Ayla Stone-OtherRealm") Advance(0.5)
check("sender 'Ayla Stone-OtherRealm': taken (72%)", TipHas("Ayla", "Level 20, 72%"))
-- Another one of her first name, and Brann: neither speaks for her.
Msg(GUIDS.party1, 20, 9000, 10000, "Ayla Frost-") Advance(0.5)
check("another surname, 'Ayla Frost-': ignored (still 72%)", TipHas("Ayla", "Level 20, 72%"))
Msg(GUIDS.party1, 20, 9100, 10000, "Brann-") Advance(0.5)
check("another member, 'Brann-': ignored (still 72%)", TipHas("Ayla", "Level 20, 72%"))
-- What the game keeps secret is no match, and no error: the sender, then her surname.
SECRET = setmetatable({}, {})
do
	local was = issecretvalue
	issecretvalue = function(v) return v == SECRET end
	Msg(GUIDS.party1, 20, 9200, 10000, SECRET)
	PSURNAMES.party1 = SECRET
	Msg(GUIDS.party1, 20, 9300, 10000)
	PSURNAMES.party1 = "Stone"
	issecretvalue = was
end
Advance(0.5)
check("a secret sender, then a secret surname: ignored (still 72%)", TipHas("Ayla", "Level 20, 72%"))
Msg(GUIDS.party1, 20, 7000, 10000) Advance(0.5)
check("... and her next message is taken (70%)", TipHas("Ayla", "Level 20, 70%"))
-- A member can't speak for another: Ayla sending Brann's GUID is ignored (COMPLY-B-6).
Msg(GUIDS.party2, 30, 100, 12000, "Ayla Stone-") Advance(0.5)
check("a message about another member, from Ayla: ignored", not TipHas("Brann"))
Msg(GUIDS.party2, 30, 100, 12000, "Kara-OtherRealm") Advance(0.5)
check("... and from someone outside the party: ignored", not TipHas("Brann"))
-- Brann has no surname: UnitName's second answer is nothing, or an empty text.
Msg(GUIDS.party2, 22, 100, 12000, "Brann-") Advance(0.5)
check("a member at another level: still one mark", #Marks() == 1, #Marks())
check("... listed at 'Level 22, 0.8%'", TipHas("Brann", "Level 22, 0.8%"))
PSURNAMES.party2 = ""
Msg(GUIDS.party2, 22, 6000, 12000, "Brann") Advance(0.5)
check("an empty surname: taken by the first name (50%)", TipHas("Brann", "Level 22, 50%"))
Msg("Player-1-0000FFFF", 20, 5000, 10000) Advance(0.5)
Msg("Player-1-00000001", 20, 9000, 10000) Advance(0.5)
check("a stranger's GUID and the player's own: ignored", #Marks() == 1)

-- Someone new joins: ours goes out (once the wait allows).
local before = #SENT
GUIDS.party3, PNAMES.party3, PCLASS.party3 = "Player-1-0000000C", "Kara", "ROGUE"
Fire("GROUP_ROSTER_UPDATE") Advance(12)
check("someone joins: ours is sent", #SENT == before + 1, #SENT - before)
-- Ayla leaves.
GUIDS.party1 = nil
Fire("GROUP_ROSTER_UPDATE") Advance(1)
check("a member who leaves is forgotten (no mark, not listed)", #Marks() == 0 and not TipHas("Ayla"))

-- The row on Daylight UI's real options window.
local function Row(root, want)
	local seen = {}
	local function walk(fr)
		if seen[fr] then return nil end
		seen[fr] = true
		for _, rr in ipairs({ fr:GetRegions() }) do
			if rr.GetText and rr:IsVisible() and rr:GetText() == want then return fr end
		end
		for _, c in ipairs({ fr:GetChildren() }) do
			if c:IsVisible() then
				local a = walk(c)
				if a then return a end
			end
		end
	end
	return walk(root)
end
ns.Host.OpenOptions("xpBar") Advance(1.5)
local win = _G.DaylightUIOptions
local row = win and Row(win, "Party XP")
check("shown row 'Party XP'", row ~= nil and row:IsVisible())
D.OptionsPanel.Toggle() Advance(1)

-- Off again: nothing sent, nothing shown.
D:Set(E, "xpBar.partyXP", false) Advance(1)
before = #SENT
XP = 6000 Fire("PLAYER_XP_UPDATE", "player") Advance(12)
check("switched off: nothing sent, no marks", #SENT == before and #Marks() == 0)

local errs = {} for i = errBefore + 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
