-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Instance Reset Note: ON to start (the owner's call: its default and the saved value are on, and
-- with nothing set it sends). As the party leader, two of the game's
-- "%s has been reset." lines a moment apart send ONE party line naming both. In a raid it goes to
-- raid chat. Not the leader: nothing. When addons can't chat (InChatMessagingLockdown) or the game
-- blocks the send (ADDON_ACTION_BLOCKED naming us), the line shows in the player's own chat. A
-- German-style "%1$s" string still matches. Its page passes Daylight UI's validation.
-- Refusals (players inside / offline / zoning in) go in the same line with their reason. Each
-- string's pattern is built once, not per system line, and again when the string changes. A line
-- sent less than a second after another is still the one shown to the player if the game blocks it.
INSTANCE_RESET_SUCCESS = "%s has been reset."
INSTANCE_RESET_FAILED = "Cannot reset %s.  There are players still inside the instance."
INSTANCE_RESET_FAILED_OFFLINE = "Cannot reset %s.  There are players offline in your party."
INSTANCE_RESET_FAILED_ZONING = "Cannot reset %s.  There are players in your party attempting to zone into an instance."
SENT = {}
C_ChatInfo.SendChatMessage = function(msg, chatType) SENT[#SENT + 1] = { msg, chatType } end
LOCKED = false
C_ChatInfo.InChatMessagingLockdown = function() return LOCKED end
IN_GROUP, IN_RAID, LEADER = true, false, true
IsInGroup = function(cat) if cat == LE_PARTY_CATEGORY_INSTANCE then return false end return IN_GROUP end
IsInRaid = function() return IN_RAID end
UnitIsGroupLeader = function() return LEADER end
LE_PARTY_CATEGORY_HOME, LE_PARTY_CATEGORY_INSTANCE = 1, 2
Login() Advance(2)
-- (1.18.2: the parts new in 1.18.0 start off. The test turns its part on, as a player would.)
OFF_AT_START = {}
for _, k in ipairs({ "instanceReset" }) do
	OFF_AT_START[k] = DaylightUI:Get("DaylightEssentials", k .. ".enabled")
	DaylightUI:Set("DaylightEssentials", k .. ".enabled", true)
end
Advance(0.5)
local D, O = DaylightUI, DaylightUI.Options
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local function resets()
	Fire("CHAT_MSG_SYSTEM", "The Deadmines has been reset.")
	Advance(0.3)
	Fire("CHAT_MSG_SYSTEM", "The Stockade has been reset.")
	Fire("CHAT_MSG_SYSTEM", "You have joined the queue.")
	Advance(1.5)
end
local function chatHas(text)
	for _, m in ipairs(CHAT) do if tostring(m):find(text, 1, true) then return true end end
	return false
end
check("off to start (its default, 1.18.2); turned on here", NSOF.DaylightEssentials.defaults.instanceReset.enabled == false
	and OFF_AT_START.instanceReset == false and D:Get("DaylightEssentials", "instanceReset.enabled") == true)
resets()
check("on, leader of a party: one line for the batch", #SENT == 1, #SENT)
check("it names both, to party chat", SENT[1] and SENT[1][1] == "Instances reset: The Deadmines, The Stockade." and SENT[1][2] == "PARTY",
	SENT[1] and (SENT[1][1] .. " / " .. SENT[1][2]))
SENT = {} IN_RAID = true resets()
check("in a raid: raid chat", SENT[1] and SENT[1][2] == "RAID", SENT[1] and SENT[1][2])
SENT = {} IN_RAID = false LEADER = false resets()
check("not the leader: nothing sent", #SENT == 0, #SENT)
SENT = {} LEADER = true LOCKED = true for i = #CHAT, 1, -1 do CHAT[i] = nil end resets()
check("chat locked for addons: nothing sent", #SENT == 0, #SENT)
check("... and the line shows in the player's own chat", chatHas("Instances reset: The Deadmines, The Stockade."))
LOCKED = false for i = #CHAT, 1, -1 do CHAT[i] = nil end
Fire("CHAT_MSG_SYSTEM", "The Deadmines has been reset.") Advance(1.2)
Fire("ADDON_ACTION_BLOCKED", "DaylightEssentials", "C_ChatInfo.SendChatMessage()") Advance(0.1)
check("the game blocks the send: the line shows to the player", chatHas("Instances reset: The Deadmines."))
local P
for _, part in ipairs(NSOF.DaylightEssentials.parts) do if part.key == "instanceReset" then P = part end end
local pat = P.Pattern("%1$s wurde zurückgesetzt.")
check("a %1$s string matches and captures the name", pat and ("Die Todesminen wurde zurückgesetzt."):match(pat) == "Die Todesminen", pat)
check("a line with magic characters is escaped", P.Pattern("%s (x) reset.") and ("A-B (x) reset."):match(P.Pattern("%s (x) reset.")) == "A-B")

-- Refusals, with their reasons, in the same line.
SENT = {}
Fire("CHAT_MSG_SYSTEM", "The Deadmines has been reset.")
Fire("CHAT_MSG_SYSTEM", "Cannot reset Scarlet Monastery.  There are players still inside the instance.")
Fire("CHAT_MSG_SYSTEM", "Cannot reset Zul'Farrak.  There are players offline in your party.")
Fire("CHAT_MSG_SYSTEM", "Cannot reset Maraudon.  There are players in your party attempting to zone into an instance.")
Advance(1.5)
check("refused resets: one line with what was reset and what wasn't, and why", #SENT == 1 and SENT[1][1] ==
	"Instances reset: The Deadmines. Not reset: Scarlet Monastery (players inside), Zul'Farrak (someone offline), Maraudon (someone zoning in).",
	SENT[1] and SENT[1][1])
SENT = {}
Fire("CHAT_MSG_SYSTEM", "Cannot reset Maraudon.  There are players still inside the instance.") Advance(1.5)
check("only a refusal: its own line", SENT[1] and SENT[1][1] == "Not reset: Maraudon (players inside).", SENT[1] and SENT[1][1])

-- Patterns built once per string, not per line (the "%s" swap Pattern makes, counted).
local built = 0
local gsub = string.gsub
string.gsub = function(s, find, repl, n)
	if find == "%%s" and repl == "\001" then built = built + 1 end
	return gsub(s, find, repl, n)
end
SENT = {} resets()
check("three system lines: no pattern built again", built == 0, built)
INSTANCE_RESET_SUCCESS = "%1$s wurde zurückgesetzt."
SENT = {}
Fire("CHAT_MSG_SYSTEM", "Die Todesminen wurde zurückgesetzt.")
Fire("CHAT_MSG_SYSTEM", "Das Verlies wurde zurückgesetzt.") Advance(1.5)
string.gsub = gsub
check("the string changed: built once more, and the new one matches", built == 1 and SENT[1]
	and SENT[1][1] == "Instances reset: Die Todesminen, Das Verlies.", tostring(built) .. " " .. tostring(SENT[1] and SENT[1][1]))
INSTANCE_RESET_SUCCESS = "%s has been reset."

-- A newer line sent within the second: the older line's timer doesn't forget it.
for i = #CHAT, 1, -1 do CHAT[i] = nil end
Fire("CHAT_MSG_SYSTEM", "The Deadmines has been reset.") P.Flush()
Advance(0.5)
Fire("CHAT_MSG_SYSTEM", "The Stockade has been reset.") P.Flush()
Advance(0.7)
Fire("ADDON_ACTION_BLOCKED", "DaylightEssentials", "C_ChatInfo.SendChatMessage()") Advance(0.1)
check("blocked after the first line's second ran out: the newer line shows to the player", chatHas("Instances reset: The Stockade."))
Advance(2)

D:Set("DaylightEssentials", "instanceReset.enabled", false) Advance(0.2)
SENT = {} resets()
check("switched off again: nothing sent", #SENT == 0, #SENT)

local page
for _, p in O.Pages() do if p.label == "Instance Reset Note" then page = p end end
local bad = {}
if page then O.ValidatePage(page, bad) end
check("the Instance Reset Note page is on Daylight UI's options and validates", page ~= nil and #bad == 0, table.concat(bad, "; "))
local on = page and page.groups[1].items[1]
check("its On row is there, off by default", on and on.label == "On" and on.key == "instanceReset.enabled"
	and NSOF.DaylightEssentials.defaults.instanceReset.enabled == false)
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
