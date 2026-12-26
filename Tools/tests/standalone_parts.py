"""The five parts added after 1.17.2 (Repair Reminder, Instance Reset Note, Graphics Presets, Range
Cross, Marker Keys) WITHOUT Daylight UI: GloweyLib Host's own settings window, on the standalone
harness's stand-in for the game (E:/daylight/standalone-harness, or GLOWEY_HARNESS).

    python -I Tools/tests/standalone_parts.py

Loads this addon's .toc as the client would with no Daylight UI, logs in, opens Host's settings
window (/glowey) on each new page and reads the rows Host drew (what the player sees): every row's
label on each page. Then works each part as a player would: Repair Reminder's warning at 10%,
Graphics Presets' Apply button clicked in Host's window (and Put Back), Range Cross' mark on an
out-of-range target, Instance Reset Note's party line, Marker Keys' secure buttons. Prints PASS/FAIL
lines and exits 1 on any failure. Needs `pip install lupa`.
"""
import io
import os
import sys

import lupa.lua51 as l51

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
ADDON = "DaylightEssentials"
HARNESS = os.environ.get("GLOWEY_HARNESS", r"E:/daylight/standalone-harness")
# The harness reads HARNESS_CLASS (its own runs as a mana class): cleared here, so a test runs as the
# stand-in's WARRIOR unless it says "-- class: X", whatever the shell has set.
os.environ.pop("HARNESS_CLASS", None)

CHECK = r"""
local ADDON = "DaylightEssentials"
local out, fails = {}, 0
local function check(tag, ok, detail)
	out[#out + 1] = (ok and "PASS " or "FAIL ") .. tag .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails = fails + 1 end
end
local lib = GloweyHost
local I, S = lib.impl, lib.state
local rec = S.addons[ADDON]
check("runs standalone (no Daylight UI)", rec and rec.standalone == true)
local pages = {}
for _, p in ipairs(rec.module.options.pages) do pages[p.id] = p end
I.OpenOptions(ADDON)
RunTimers(1)
-- Every row Host drew on a page: label (or a text row's words), its kind, the frame.
local function Rows(id)
	S.page = ADDON .. "." .. id
	if not S.win:IsShown() then S.win:Show() end
	I.Repaint()
	RunTimers(1)
	local rows = {}
	for kind, pool in pairs(S.win.pools) do
		for i = 1, pool.n do
			local f = pool[i]
			if f:IsShown() then
				local words = (f.label and f.label:GetText()) or (f.desc and f.desc:GetText()) or ""
				rows[#rows + 1] = { kind = kind, words = words, f = f }
			end
		end
	end
	return rows
end
local function Has(rows, kind, words)
	for _, r in ipairs(rows) do
		if r.kind == kind and tostring(r.words):find(words, 1, true) then return r end
	end
end
local WANT = {
	repairReminder = { { "toggle", "On" }, { "slider", "Warn At" }, { "toggle", "Mute in Towns and Inns" },
		{ "toggle", "Sound on Warning" }, { "dropdown", "Alert Sound" }, { "slider", "Size" }, { "button", "Window Position" } },
	instanceReset = { { "toggle", "On" } },
	graphics = { { "toggle", "On" }, { "dropdown", "Preset" }, { "toggle", "Raids and Battlegrounds Too" },
		{ "button", "Apply Preset" }, { "button", "Put Back Graphics" }, { "text", "Takes effect at once" },
		{ "text", "Setting: Now >" } },
	range = { { "toggle", "On" }, { "dropdown", "Range Spell" }, { "text", "Watching" },
		{ "toggle", "Hide While in Range" }, { "toggle", "Only in a Fight" }, { "dropdown", "Shape" },
		{ "slider", "Size" }, { "color", "In Range" }, { "color", "Out of Range" }, { "button", "Window Position" } },
	markers = { { "toggle", "On" }, { "button", "Next World Marker" }, { "button", "Clear World Markers" },
		{ "button", "Focus and Mark" }, { "dropdown", "Focus Marker" },
		{ "dropdown", "Step 1" }, { "dropdown", "Step 8" } },
}
for _, id in ipairs({ "repairReminder", "instanceReset", "graphics", "range", "markers" }) do
	check("page " .. id .. " registered", pages[id] ~= nil)
	local rows = Rows(id)
	for _, w in ipairs(WANT[id]) do
		check(id .. ": " .. w[1] .. " row shows '" .. w[2] .. "'", Has(rows, w[1], w[2]) ~= nil)
	end
end

local NS = ESS_NS
local function Set(path, v) lib.impl.Set(ADDON, path, v) RunTimers(1) end
local function Part(key) for _, p in ipairs(NS.parts) do if p.key == key then return p end end end

-- 1.19.0: the five new parts start off without Daylight UI too.
for _, key in ipairs({ "repairReminder", "instanceReset", "graphics", "range", "markers" }) do
	check(key .. ": off to start", lib.impl.Get(ADDON, key .. ".on") == false, tostring(lib.impl.Get(ADDON, key .. ".on")))
end

-- Repair Reminder.
Set("repairReminder.on", true)
DUR = { [5] = { 10, 100 } }
Fire("UPDATE_INVENTORY_DURABILITY") RunTimers(1)
local f = _G.DaylightEssentialsRepairReminder
local words
for _, r in ipairs(f and f.__kids[1] and f.__kids[1].__regions or {}) do if r.GetText and r:GetText() then words = r:GetText() end end
check("Repair Reminder: 'Repair: 10%' shows without Daylight UI", f and f:IsShown() and words == "Repair: 10%", words)

-- Graphics Presets: Apply pressed in Host's window, then Put Back.
Set("graphics.on", true)
Set("graphics.preset", "performance")
local rows = Rows("graphics")
local apply = Has(rows, "button", "Apply Preset")
if apply then apply.f.button:Click() RunTimers(1) end
check("Graphics Presets: Apply in Host's window writes Performance", CV.graphicsShadowQuality == "1" and CV.graphicsViewDistance == "2", CV.graphicsShadowQuality)
rows = Rows("graphics")
local back = Has(rows, "button", "Put Back Graphics")
if back then back.f.button:Click() RunTimers(1) end
check("Graphics Presets: Put Back restores the player's values", CV.graphicsShadowQuality == "5" and CV.graphicsViewDistance == "9", CV.graphicsShadowQuality)

-- Range Cross.
Set("range.on", true)
Fire("ACTIONBAR_SLOT_CHANGED", 7) RunTimers(1)
HAS_TARGET, RANGE = true, false
Fire("PLAYER_TARGET_CHANGED") RunTimers(1)
local cross = _G.DaylightEssentialsRangeCross
check("Range Cross: shows on an out-of-range target", cross and cross:IsShown() == true)
check("Range Cross: the page names the watched spell", tostring(Part("range").Status()):find("Heroic Strike", 1, true) ~= nil, Part("range").Status())

-- Instance Reset Note.
Set("instanceReset.on", true)
Fire("CHAT_MSG_SYSTEM", "The Deadmines has been reset.") RunTimers(2)
check("Instance Reset Note: one party line", SENT[1] == "Instances reset: The Deadmines.|PARTY", SENT[1])

-- Marker Keys.
Set("markers.on", true)
local N = _G.DaylightEssentialsMarkerNext
check("Marker Keys: the secure buttons are made and filled", N and N:GetAttribute("count") == 8 and _G.DaylightEssentialsMarkerFocus:GetAttribute("macrotext") ~= nil)
-- The key rows in Host's window: each shows the key bound now; a click opens the key box, a key
-- pressed binds it (the game's SetBinding + SaveBindings), and the row shows it.
BINDS, SAVES = {}, 0
SetBinding = function(key, action) BINDS[key] = action return true end
GetBindingAction = function(key) return BINDS[key] or "" end
GetBindingKey = function(action) for k, a in pairs(BINDS) do if a == action then return k end end end
SaveBindings = function() SAVES = SAVES + 1 end
GetBindingText = function(k) return k end
rows = Rows("markers")
local nextRow = Has(rows, "button", "Next World Marker")
check("Marker Keys: Next World Marker's button reads Not Set", nextRow and nextRow.f.button:GetText() == "Not Set",
	nextRow and nextRow.f.button:GetText())
if nextRow then nextRow.f.button:Click() RunTimers(1) end
local kb = _G.DaylightEssentialsMarkerKeyBox
check("Marker Keys: clicking the row opens the key box", kb and kb:IsShown())
if kb then kb:GetScript("OnKeyDown")(kb, "J") RunTimers(1) end
check("Marker Keys: a key pressed is bound and saved", BINDS.J == "CLICK DaylightEssentialsMarkerNext:LeftButton" and SAVES == 1)
rows = Rows("markers")
nextRow = Has(rows, "button", "Next World Marker")
check("Marker Keys: the row shows J", nextRow and nextRow.f.button:GetText() == "J", nextRow and nextRow.f.button:GetText())

-- Buff Manners' Custom Line (a custom row in Host's window): shown with What to Say on Custom,
-- typed + Enter saves it, /manners line shows in it, gone with another choice.
local function LineRow()
	Rows("buffManners")
	for item, cf in pairs(S.win.customs or {}) do
		if item.label == "Custom Line" and cf:IsShown() then return cf end
	end
end
Set("buffManners.say", "whisper")
Set("buffManners.line", "thanks")
check("Buff Manners: no Custom Line row while What to Say isn't Custom", LineRow() == nil)
Set("buffManners.line", "custom")
local lr = LineRow()
check("Buff Manners: Custom Line row shown with What to Say on Custom", lr ~= nil and lr.box ~= nil)
if lr and lr.box then
	lr.box:SetFocus()
	lr.box:SetText("Ta, {name}!")
	lr.box:GetScript("OnEnterPressed")(lr.box)
	RunTimers(1)
end
check("Buff Manners: typed + Enter saves the line", DaylightEssentialsDB.mannersLine == "Ta, {name}!", DaylightEssentialsDB.mannersLine)
SlashCmdList.GLOWEYMANNERS("line Cheers, {name}!") RunTimers(1)
check("Buff Manners: /manners line shows in the box", lr and lr.box:GetText() == "Cheers, {name}!", lr and lr.box:GetText())
Set("buffManners.line", "name")
check("Buff Manners: another What to Say choice hides it", LineRow() == nil)

local errs = {}
for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 300) end
check("no Lua errors", #errs == 0, table.concat(errs, " || "))
return table.concat(out, "\n"), fails
"""

SETUP = r"""
DUR = {}
GetInventoryItemDurability = function(slot) local d = DUR[slot] if d then return d[1], d[2] end end
CV = { graphicsShadowQuality = "5", graphicsViewDistance = "9", graphicsLiquidDetail = "3" }
C_CVar.GetCVar = function(n) return CV[n] end
C_CVar.SetCVar = function(n, v) CV[n] = tostring(v) return true end
NAMES = { [78] = "Heroic Strike", [100] = "Charge" }
C_Spell.GetSpellName = function(id) return NAMES[id] end
HasAction = function(s) return s == 7 end
GetActionInfo = function(s) if s == 7 then return "spell", 78 end end
HAS_TARGET, RANGE = false, nil
UnitExists = function(u) if u == "target" then return HAS_TARGET end return u == "player" end
C_ActionBar = C_ActionBar or {}
C_ActionBar.IsActionInRange = function() if HAS_TARGET then return RANGE end end
INSTANCE_RESET_SUCCESS = "%s has been reset."
SENT = {}
C_ChatInfo.SendChatMessage = function(m, t) SENT[#SENT + 1] = m .. "|" .. t end
IsInGroup = function() return true end
UnitIsGroupLeader = function() return true end
"""


def text(p):
    with io.open(p, encoding="utf-8-sig") as fh:
        return fh.read()


# 1.18.1 -> 1.19.0 with no Daylight UI, each run a SavedVariables shape a real 1.18.1 session leaves.
# The switch the player sees is "<part>.on"; "<part>.enabled" is the 1.18.0-1.18.1 record.
MIGRATE_HEAD = r"""
local ADDON = "DaylightEssentials"
local out, fails = {}, 0
local function check(tag, ok, detail)
	out[#out + 1] = (ok and "PASS " or "FAIL ") .. tag .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails = fails + 1 end
end
local I = GloweyHost.impl
-- (The switch the player sees: the page's On row, whichever key it saves.)
local function Switch(key)
	for _, part in ipairs(ESS_NS.parts) do
		if part.key == key then
			for _, g in ipairs(part.page.groups) do
				for _, item in ipairs(g.items) do
					if item.type == "toggle" and item.label == "On" then return item.key end
				end
			end
		end
	end
end
local function on(k) return I.Get(ADDON, Switch(k)) == true end
local function Lines()
	local lines = {}
	for _, m in ipairs(CHAT) do
		if tostring(m):find("Now off until turned on", 1, true) then
			lines[#lines + 1] = (tostring(m):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
		end
	end
	return lines
end
"""

# (a) Last session standalone: Host's logout strip left only the differences, and dropped every
# emptied table (NPO-1, T1-A). Range Cross (size 30) and Marker Keys (no table, a key bound) and
# Graphics Presets (no table, a preset applied) on; Repair Reminder off by hand stays off; Instance
# Reset Note (no table, no trace) off and named.
MIGRATE_SV = r"""
DaylightEssentialsSettings = { from = "standalone", values = {
	range = { size = 30 }, repairReminder = { enabled = false },
}, movers = {} }
DaylightEssentialsDB = { graphicsWas = { graphicsShadowQuality = "5" }, guide = { welcomed = true, newsSeen = "1.18.0" } }
GetBindingKey = function(action)
	if action == "TOGGLEGAMEMENU" then return "ESCAPE" end
	if action == "CLICK DaylightEssentialsMarkerNext:LeftButton" then return "J" end
end
"""

MIGRATE_CHECK = MIGRATE_HEAD + r"""
check("standalone: Range Cross, used, on", on("range"))
check("standalone: Marker Keys, a key bound (no saved table), on", on("markers"))
check("standalone: Graphics Presets, a preset applied (no saved table), on", on("graphics"))
check("standalone: Repair Reminder, off by hand, off", not on("repairReminder"))
check("standalone: Instance Reset Note, never used, off", not on("instanceReset"))
local lines = Lines()
check("standalone: one chat line naming Instance Reset Note", #lines == 1
	and lines[1] == "Essentials: Now off until turned on: Instance Reset Note.", lines[1])
Fire("PLAYER_LOGOUT")
local v = DaylightEssentialsSettings.values
check("standalone: after logout, the kept-on saved", v.range and v.range.on == true and v.markers and v.markers.on == true)
check("standalone: after logout, the off by hand still saved", v.repairReminder and v.repairReminder.enabled == false)
check("standalone: after logout, judged once (mark saved)", v.newPartsOff == true)
return table.concat(out, "\n"), fails
"""

# (b) Daylight UI in 1.18.1, gone at 1.19.0 (T1-B): Host's store is Daylight UI's full copy
# (from = "dui", enabled = true written out). What the chat line says off must be off.
MIGRATE_SV_B = r"""
DaylightEssentialsSettings = { from = "dui", values = {
	range = { enabled = true, spell = "auto", shape = "cross", size = 22, hideInRange = false, combatOnly = false },
	repairReminder = { enabled = true, warnAt = 0.25 }, graphics = { enabled = true, preset = "balanced" },
	markers = { enabled = true, focusMark = "8" }, instanceReset = { enabled = false },
}, movers = {} }
DaylightEssentialsDB = { guide = { welcomed = true, newsSeen = "1.18.0" } }
GetBindingKey = function(action) if action == "TOGGLEGAMEMENU" then return "ESCAPE" end end
"""

MIGRATE_CHECK_B = MIGRATE_HEAD + r"""
local lines = Lines()
check("from Daylight UI's copy: one line naming the four never used", #lines == 1
	and lines[1] == "Essentials: Now off until turned on: Range Cross, Repair Reminder, Graphics Presets, Marker Keys.", lines[1])
for _, k in ipairs({ "range", "repairReminder", "graphics", "markers", "instanceReset" }) do
	check("from Daylight UI's copy: " .. k .. " is off (the line tells the truth)", not on(k))
end
check("from Daylight UI's copy: no Range Cross drawn", not (_G.DaylightEssentialsRangeCross and _G.DaylightEssentialsRangeCross:IsShown()))
return table.concat(out, "\n"), fails
"""


def load(before=""):
    files = []
    for line in text(os.path.join(ROOT, ADDON + ".toc")).splitlines():
        line = line.strip()
        if line and not line.startswith("#") and line.lower().endswith(".lua"):
            files.append(line.replace("\\", "/"))
    L = l51.LuaRuntime(unpack_returned_tuples=True)
    comp = L.eval("function(src, n) local f, e = loadstring(src, n) if not f then error(e, 0) end return f end")
    comp(text(os.path.join(HARNESS, "wow.lua")), "@wow.lua")()
    L.execute(SETUP)
    if before:
        L.execute(before)
    ns = L.eval("{}")
    call = L.eval("function(f, a, ns) local ok, e = pcall(f, a, ns) if not ok then ERRORS[#ERRORS+1] = 'load: ' .. tostring(e) end end")
    for f in files:
        call(comp(text(os.path.join(ROOT, f)), "@" + f), ADDON, ns)
    L.globals().ESS_NS = ns
    L.execute("LOADED_ADDONS = { DaylightEssentials = true } Fire('ADDON_LOADED', 'DaylightEssentials') LOGGED_IN = true "
              "Fire('PLAYER_LOGIN') Fire('PLAYER_ENTERING_WORLD', true, false) RunTimers(30)")
    return L, comp


# Casts Left without Daylight UI (1.19.0: every class with mana): on Host's window, one On row shows
# on the Casts Left page, the class's own switch; for a priest it starts off and a real click on the
# row's switch turns it on; for a mage it starts on (as before) and a click turns it off.
CASTS_CHECK = r"""
local ADDON = "DaylightEssentials"
local out, fails = {}, 0
local function check(tag, ok, detail)
	out[#out + 1] = (ok and "PASS " or "FAIL ") .. tag .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails = fails + 1 end
end
local lib = GloweyHost
local I, S = lib.impl, lib.state
local _, CLASS = UnitClass("player")
local KEY = CLASS == "MAGE" and "castsLeft.enabled" or "castsLeft.on"
I.OpenOptions(ADDON)
RunTimers(1)
S.page = ADDON .. ".castsLeft"
if not S.win:IsShown() then S.win:Show() end
I.Repaint()
RunTimers(1)
local ons = {}
for kind, pool in pairs(S.win.pools) do
	for i = 1, pool.n do
		local f = pool[i]
		if f:IsShown() and kind == "toggle" and f.label and f.label:GetText() == "On" then ons[#ons + 1] = f end
	end
end
check(CLASS .. " standalone: one On row shown on the Casts Left page", #ons == 1, #ons)
local start = CLASS == "MAGE"
check(CLASS .. " standalone: its switch starts " .. (start and "on" or "off"), I.Get(ADDON, KEY) == start, tostring(I.Get(ADDON, KEY)))
if ons[1] then ons[1].switch:Click() RunTimers(1) end
check(CLASS .. " standalone: a click on that row turns it " .. (start and "off" or "on"), I.Get(ADDON, KEY) == not start, tostring(I.Get(ADDON, KEY)))
return table.concat(out, "\n"), fails
"""

# A class without mana (warrior, rogue): no Casts Left at all without Daylight UI: no page in Host's
# list (/glowey), opening it by id lands elsewhere, no Casts Left in the welcome, the 1.17.0 note or
# the tour, 1.19.0 only a hidden entry with no lines, no unlock-mode line, no window.
NOMANA_CHECK = r"""
local ADDON = "DaylightEssentials"
local out, fails = {}, 0
local function check(tag, ok, detail)
	out[#out + 1] = (ok and "PASS " or "FAIL ") .. tag .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails = fails + 1 end
end
local lib = GloweyHost
local I, S = lib.impl, lib.state
local _, CLASS = UnitClass("player")
local ns = ESS_NS
local rec = S.addons[ADDON]
local pages = rec and rec.module and rec.module.options and rec.module.options.pages or {}
local found
for _, p in ipairs(pages) do if p.id == "castsLeft" then found = true end end
check(CLASS .. " standalone: Essentials' pages are listed", #pages > 0, #pages)
check(CLASS .. " standalone: no Casts Left page in /glowey", not found)
I.OpenOptions(ADDON, "castsLeft")
RunTimers(1)
check(CLASS .. " standalone: asking for it opens another page", S.page ~= ADDON .. ".castsLeft", S.page)
local text = {}
for _, n in ipairs(ns.NEWS or {}) do for _, l in ipairs(n.lines or {}) do text[#text + 1] = l end end
local news = table.concat(text, "\n")
local at
for i, n in ipairs(ns.NEWS) do if n.version == "1.19.0" then at = i end end
local hid, above = ns.NEWS[at or 0], ns.NEWS[(at or 0) - 1]
check(CLASS .. " standalone: 1.19.0 only a hidden entry, no lines (right after 1.20.0)", above and above.version == "1.20.0" and not above.hidden
	and hid.hidden == true and #(hid.lines or {}) == 0, at)
check(CLASS .. " standalone: What's New never names Casts Left", not news:find("Casts Left", 1, true))
local key = ns.WhatsNewTour.steps[2].key
if type(key) == "function" then key = key() end
check(CLASS .. " standalone: the tour's Window Position point doesn't name it", type(key) == "string" and not key:find("Casts Left", 1, true), key)
check(CLASS .. " standalone: no Casts Left window", _G.DaylightEssentialsCastsLeft == nil)
check(CLASS .. " standalone: the spell code is idle (no list for the class)", (ns.HasMana and ns.HasMana()) == false)
return table.concat(out, "\n"), fails
"""


def main():
    L, comp = load()
    report, fails = comp(CHECK, "@standalone_parts")()
    print(report)
    for cls in ("PRIEST", "MAGE"):
        L, comp = load('UnitClass = function() return "%s", "%s", 2 end' % (cls.title(), cls))
        report2, fails2 = comp(CASTS_CHECK, "@standalone_parts(castsLeft %s)" % cls)()
        print(report2)
        fails += fails2
    for cls in ("WARRIOR", "ROGUE"):
        L, comp = load('UnitClass = function() return "%s", "%s", 1 end' % (cls.title(), cls))
        report2, fails2 = comp(NOMANA_CHECK, "@standalone_parts(no mana %s)" % cls)()
        print(report2)
        fails += fails2
    for sv, chk, tag in ((MIGRATE_SV, MIGRATE_CHECK, "migrate"), (MIGRATE_SV_B, MIGRATE_CHECK_B, "migrate-dui-copy")):
        L, comp = load(sv)
        report2, fails2 = comp(chk, "@standalone_parts(%s)" % tag)()
        print(report2)
        fails += fails2
    print("%s: %d failed" % ("PASS" if fails == 0 else "FAIL", fails))
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
