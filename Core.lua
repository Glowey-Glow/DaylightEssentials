-- Glowey's Essentials: a DaylightUI plugin of small combat and play aids, each one switched on and
-- set on its own page in DaylightUI's options (Plugins, Essentials):
--   * Healer Mana: your group's healers and the mana each has left.
--   * Combat Timer: how long you've been fighting, and how long the last fight took.
--   * Combat Alert: a short "+ Combat" / "- Combat" in the middle of the screen.
--   * Pet Reminder: a warning while your pet is missing or set to passive.
--   * Seal Reminder: for paladins, a warning while no seal is up.
--   * Cursor Cooldowns: your taunt's and dispels' cooldowns beside the mouse pointer.
--   * Enemy Nearby: enemy players seen near you lately, and your Kill on Sight list.
--   * Secondary Stats: the stats that matter for your role (or your own pick) in a small box.
--   * Buff Manners: one click to buff players who buffed you, your target, group or passers-by.
--   * Halo: hold a key for a ring of your actions at the mouse; point, let go, and it fires.
-- This file is what the parts share: their settings, DaylightUI's look, and the game's and
-- DaylightUI's events handed to each part. Options.lua (loaded last) registers the plugin.
-- Built on DaylightUI.API, or without Daylight UI on Host.lua's stand-in for it.

local ADDON, ns = ...

local DUI = ns.DUI or _G.DaylightUI   -- (ns.DUI: Host.lua; the global only in the offline tests)
local API = ns.API or (DUI and DUI.API)   -- Daylight UI's, or without it Host.lua's stand-in
if not API or API.major ~= 1 then
	ns.off = true
	return
end

ns.ADDON, ns.DUI, ns.API = ADDON, DUI, API
ns.me = API.For(ADDON)

-- ---------------------------------------------------------------------------------------------
-- The parts
-- ---------------------------------------------------------------------------------------------
-- Each part: { key, label, defaults, page, Login, Setting(path), Style, Preview, Taken, Revert } (all
-- but key and label optional). Its settings live under its key: "combatTimer.hold". A part that
-- takes something over from another addon or the game says so with Taken() and gives it back with
-- Revert() (Put Everything Back in the options: EssentialsGuide.lua).
ns.parts = {}
function ns.Part(def)
	ns.parts[#ns.parts + 1] = def
	return def
end

-- ---------------------------------------------------------------------------------------------
-- Settings
-- ---------------------------------------------------------------------------------------------
-- Read once and kept until a setting of ours changes (GloweyLib's Settings.lua): a value Daylight UI
-- (or Host.lua's stand-in) answered, once logged in; else the part's default, walked by the dots of
-- the path ("combatTimer.hold") in ns.defaults (Options.lua fills it with each part's). Made before
-- any handler of ours, so its SettingChanged runs first.
-- ns.Reader(key): a part's own reader, ns.Reader("combatTimer")("hold"); each full key is made once
-- and kept, so a reader called every frame builds no strings.
ns.defaults = {}
ns.settings = ns.Settings.New(ADDON, ns.defaults)
ns.Get, ns.Reader, ns.Forget = ns.settings.Get, ns.settings.Reader, ns.settings.Forget

-- ---------------------------------------------------------------------------------------------
-- Look and small helpers
-- ---------------------------------------------------------------------------------------------

-- DaylightUI's text inks, kept until the style changes (each read of API.Colors makes tables).
local colors
function ns.Colors()
	if not colors then colors = API.Colors() end
	return colors
end

function ns.Ink(fs, role)
	local c = ns.Colors()[role or "TEXT"]
	if type(c) == "table" then fs:SetTextColor(c[1], c[2], c[3]) end
end

-- A keyword inside a sentence (a setting or button name, an amount, a player's name) in the game's
-- gold, the tour key-point band's. The locale strings stay plain: the word comes in as a %s.
function ns.Pop(word)
	return "|cffffd100" .. tostring(word) .. "|r"
end

-- A command's choices in one line ("thank|nothank|unlist"): each bar doubled, so the game draws a
-- bar. A lone one starts an escape: |n is a new line, |r ends a color, |a ends an icon, |c starts
-- one, so "add|remove" showed "addemove". For lines with no color codes of their own.
function ns.Bars(text)
	return (tostring(text):gsub("|", "||"))
end

-- A box of ours in DaylightUI's window shell: its background at DaylightUI's window opacity, or at
-- its part's own ("<key>.opacity") with that part's "Use DaylightUI's opacity" off (each part with
-- a box has the two on its page: Options.lua adds them). extra: the shell's other opts
-- (borderPx...). Each box is remembered (weakly) with them, so a change to either setting, or to
-- DaylightUI's look, dresses them all again. A box whose shell is put away (the combat timer without
-- its ground) is let go with ns.ForgetWindow. Returns API.Skin's.
local windows = setmetatable({}, { __mode = "k" })
function ns.SkinWindow(frame, extra, key)
	windows[frame] = { extra = extra, key = key }
	local opts = { window = true }
	if extra then for k, v in pairs(extra) do opts[k] = v end end
	if key and ns.Get(key .. ".duiOpacity") == false and not opts.noBackground then
		opts.bgAlpha = ns.Get(key .. ".opacity")
	end
	return API.Skin(frame, opts)
end

function ns.ForgetWindow(frame) windows[frame] = nil end

function ns.ReskinWindows()
	for frame, w in pairs(windows) do ns.SkinWindow(frame, w.extra, w.key) end
end

-- Whether a value can be read (the game keeps some values secret from addons in a fight).
function ns.Safe(v)
	return not (issecretvalue and issecretvalue(v))
end

-- Whether you know a spell (the player's spellbook). The client's own call is
-- C_SpellBook.IsSpellKnown (SpellBookDocumentation.lua); the old globals IsPlayerSpell and
-- IsSpellKnown exist only with the loadDeprecationFallbacks setting on
-- (Blizzard_DeprecatedSpellBook/Deprecated_SpellBook.lua:4, not in Wow.exe), so they're only the
-- fallback.
function ns.SpellKnown(id)
	local B = C_SpellBook
	if B and type(B.IsSpellKnown) == "function" then
		local ok, yes = pcall(B.IsSpellKnown, id)
		if ok and ns.Safe(yes) and yes then return true end
	end
	if B and type(B.IsSpellInSpellBook) == "function" then
		local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
		local ok, yes = pcall(B.IsSpellInSpellBook, id, bank, false)
		if ok and ns.Safe(yes) and yes then return true end
	end
	if type(IsPlayerSpell) == "function" and IsPlayerSpell(id) then return true end
	if type(IsSpellKnown) == "function" and IsSpellKnown(id) then return true end
	return false
end

-- A frame's reading (its center, size, level, scale) when it can be read: every value plain, else
-- nothing. Other addons' frames, and ours anchored to them, can answer with secrets in a fight.
function ns.FrameRead(frame, method, ...)
	local fn = type(frame) == "table" and frame[method]
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c, d = pcall(fn, frame, ...)
	if not ok or not ns.Safe(a) or not ns.Safe(b) or not ns.Safe(c) or not ns.Safe(d) then return nil end
	return a, b, c, d
end

-- A frame's number (its width, level, scale), or the fallback when it can't be read plainly.
function ns.FrameNum(frame, method, fallback)
	local v = ns.FrameRead(frame, method)
	if type(v) == "number" then return v end
	return fallback
end

-- Whether the game keeps your buffs secret now (a fight, some maps): their reads then come back
-- secret or empty, which says nothing about whether a buff is up.
function ns.AurasSecret()
	local S = C_Secrets
	if not (S and type(S.ShouldAurasBeSecret) == "function") then return false end
	local ok, yes = pcall(S.ShouldAurasBeSecret)
	return not ok or not ns.Safe(yes) or yes == true
end

-- Whether one spell's aura is kept secret now (by ID or name): the by-spell reads come back empty
-- for it, as if it weren't up.
function ns.SpellAuraSecret(spell)
	local S = C_Secrets
	if not (S and type(S.ShouldSpellAuraBeSecret) == "function") then return ns.AurasSecret() end
	local ok, yes = pcall(S.ShouldSpellAuraBeSecret, spell)
	return not ok or not ns.Safe(yes) or yes == true
end

-- Whether a part shows its samples: frames unlocked (/dui unlock), or test mode with this part
-- ticked in its box. Asked through me.IsPreviewing (API 1.7, within the plugin's needs; Host's
-- stand-in answers its unlock state).
ns.unlocked = false
-- (The What's New tour's own samples: a part shown as in test mode while its step is up,
-- EssentialsGuide.lua. ns.TourPreview({ key = true, ... }) on, nil off.)
local tourShows
function ns.TourPreview(keys)
	local was = tourShows
	tourShows = type(keys) == "table" and next(keys) and keys or nil
	for _, part in ipairs(ns.parts or {}) do
		if (was and was[part.key]) or (tourShows and tourShows[part.key]) then
			if type(part.Preview) == "function" then
				local ok, err = pcall(part.Preview)
				if not ok then geterrorhandler()(err) end
			end
		end
	end
end
function ns.Previewing(key)
	if ns.unlocked or (tourShows and tourShows[key]) then return true end
	local ask = ns.me.IsPreviewing
	if type(ask) ~= "function" then return false end
	local ok, on = pcall(ask, key)
	return ok and on == true
end

-- The frame placed under a mover key ("unitframes.party"), or nil: Daylight UI's API.GetMoverFrame
-- (1.7). Without Daylight UI, Host.lua's own movers (its stand-in table's Movers.Get).
function ns.MoverFrame(key)
	local get = API.GetMoverFrame
	if type(get) == "function" then
		local ok, f = pcall(get, key)
		if ok and type(f) == "table" and f.GetObjectType then return f end
		return nil
	end
	local movers = ns.standalone and type(DUI) == "table" and DUI.Movers
	if type(movers) ~= "table" or type(movers.Get) ~= "function" then return nil end
	local ok, e = pcall(movers.Get, key)
	local f = ok and type(e) == "table" and e.frame
	if type(f) == "table" and f.GetObjectType then return f end
	return nil
end

-- One of Daylight UI's big frames by its API name ("infopanel", "meter", "threat", "chat"...:
-- API.GetFrame, 1.7), or nil: that part is off or not made yet, or no Daylight UI (Host has none).
function ns.DuiFrame(name)
	local get = API.GetFrame
	if type(get) ~= "function" then return nil end
	local ok, f = pcall(get, name)
	if ok and type(f) == "table" and f.GetObjectType then return f end
	return nil
end

-- Stops (or restarts) placing one of our part's frames by its mover: while suspended its spot stays
-- saved, unlock shows no handle for it, and we place it ourselves (a box docked to another frame).
-- Daylight UI's me.SuspendMover (1.7); without Daylight UI, Host.lua's own movers. True when done.
function ns.SuspendMover(partKey, suspended)
	local own = ns.me.SuspendMover
	if not ns.standalone and type(own) == "function" then
		local ok, done = pcall(own, partKey, suspended and true or false)
		return ok and done ~= false
	end
	local movers = ns.standalone and type(DUI) == "table" and DUI.Movers
	if type(movers) ~= "table" or type(movers.Suspend) ~= "function" then return false end
	return (pcall(movers.Suspend, "plugin." .. ADDON .. "." .. partKey, suspended and true or false))
end

-- Text (GloweyLib's Text.lua), by whole letters in UTF-8 (names and spells in other languages take
-- two to four bytes a letter: half a letter shows as a box, or breaks a macro):
--   ns.TextWidth(fs)       a text's natural width (not cut to its box), or nil while it can't be
--                          read (a text holding a secret value has a secret width)
--   ns.FirstChar(s)        the first letter (all its bytes), or ""
--   ns.CharCount(s)        how many letters (not bytes)
--   ns.CutBytes(s, max)    s cut to at most max bytes, at the end of a whole letter
--   ns.Fold(s)             a name in small letters beyond A to Z too, to compare names whatever
--                          their capitals ("Élise" and "élise" match)
--   ns.UpperFirst(s)       s with its first letter a capital
local Text = ns.Text
ns.TextWidth, ns.FirstChar, ns.CharCount = Text.Width, Text.FirstChar, Text.CharCount
ns.CutBytes, ns.Fold, ns.UpperFirst = Text.CutBytes, Text.Fold, Text.UpperFirst

-- A table keyed by ns.Fold whose keys may be string.lower's (A to Z only, as kept before 1.2.0):
-- each such key moves to its folded one (an entry already there wins).
function ns.FoldKeys(t)
	local moves = {}
	for k in pairs(t) do
		if type(k) == "string" and ns.Fold(k) ~= k then moves[#moves + 1] = k end
	end
	for _, k in ipairs(moves) do
		local to = ns.Fold(k)
		if t[to] == nil then t[to] = t[k] end
		t[k] = nil
	end
end

-- Joins DaylightUI's login and /reload fade-in:the frames start unseen and come up with the rest
-- of the UI (its timing, after the loading screen, only when the player has "fade in" on and
-- motion allowed). Nothing more: no fade choices of its own, so they stay fully shown after.
-- Frames whose alpha the part sets itself are never handed over (DaylightUI owns these ones').
function ns.FadeIn(partKey, frames)
	local reg = ns.me.RegisterFade
	if type(reg) ~= "function" then return false end
	local ok, done = pcall(reg, { key = partKey .. ".intro", frames = frames })
	return ok and done == true
end

-- Whether the player lets DaylightUI animate (its "motion" choice). True when it can't be asked.
function ns.MotionOn()
	-- (The public ask, DaylightUI/API.lua:859; Host answers true. Else the read it does.)
	if type(API.MotionOn) == "function" then
		local ok, on = pcall(API.MotionOn)
		if ok then return on ~= false end
	end
	local motion = type(DUI) == "table" and DUI.Motion
	if type(motion) ~= "table" or type(motion.On) ~= "function" then return true end
	local ok, on = pcall(motion.On)
	return not ok or on ~= false
end

-- A page row picking an alert sound: Daylight UI's own alert list with it, the game's alert sounds
-- without it (Host.AlertChoices). defKey / defName: the sound the part played before it had a choice
-- (its default), put in the list when the list hasn't got it. Played with ns.Host.PlayAlert(key).
function ns.AlertRow(row, defKey, defName)
	local function Choices()
		local values, order, titles = ns.Host.AlertChoices()
		if values[defKey] == nil then
			values[defKey] = defName
			table.insert(order, math.min(2, #order + 1), defKey)
		end
		return values, order, titles
	end
	row.type = "dropdown"
	if ns.standalone then
		-- (Host's own page asks values and order.)
		row.values = function() return (Choices()) end
		row.order = function() return select(2, Choices()) end
	else
		-- (Daylight UI's dropdown fetches choices() each time it opens and plays onPick's sample, as its
		-- own sound rows do: DaylightUI/Options/Widgets.lua:3297-3300, :3343; ActionBars CdmCard.lua:399-405.)
		row.choices = Choices
		row.onPick = function(k) ns.Host.PlayAlert(k) end
	end
	return row
end

-- DaylightUI's animated glow (API.GlowAround, 1.9) round a frame of ours, in the style the player
-- picked for DaylightUI's main buttons (none at all when that's "None"); on = false takes it away. It
-- eases in and out, and stays away while the player has motion off. Nothing with an older
-- DaylightUI. opts: GlowAround's (inset, thick, size, r, g, b); style is filled in here.
local glowing = setmetatable({}, { __mode = "k" })
function ns.Glow(frame, on, opts)
	if type(API.GlowAround) ~= "function" or type(frame) ~= "table" then return end
	on = on and true or false
	-- (Taking away a glow that isn't there: nothing to do, before anything is built.)
	if not on and not glowing[frame] then return end
	local o = {}
	if type(opts) == "table" then for k, v in pairs(opts) do o[k] = v end end
	if on and o.style == nil then
		local ok, style = pcall(API.GetSetting, "general", "buttonGlow")
		if ok and style == "none" then on = false end
		if ok and type(style) == "string" and style ~= "none" then o.style = style end
	end
	if not on and not glowing[frame] then return end
	glowing[frame] = on or nil
	pcall(API.GlowAround, frame, on, o)
end

-- A file in DaylightUI's media folder (its art, used where it is, never copied), or nil: API.Media
-- (Host's stand-in answers nil without Daylight UI).
function ns.DaylightMedia(file)
	local media = API.Media
	if type(media) ~= "function" then return nil end
	local ok, path = pcall(media, file)
	return ok and type(path) == "string" and path or nil
end

-- A warning line in the reminders' look (Pet and Seal Reminder's: the "head" text in the look's
-- warning ink, a gentle alpha pulse on the outer frame, the inner body sized by the part's Size).
-- Returns frame, body, text, pulse; the frame starts hidden and is placed by its mover.
-- name: the frame's global name; key/label: the part's (its mover); default: its spot.
function ns.WarnLine(name, key, label, default, w, h)
	w, h = w or 220, h or 30
	local frame = CreateFrame("Frame", name, UIParent)
	frame:SetSize(w, h)
	frame:SetFrameStrata("MEDIUM")
	frame:SetClampedToScreen(true)
	frame:Hide()
	local body = CreateFrame("Frame", nil, frame)
	body:SetSize(w, h)
	body:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	local text = API.Text(body, "head", "CENTER")
	text:SetPoint("CENTER", body, "CENTER", 0, 0)
	ns.Host.Ink(text, "WARN")
	local pulse = frame:CreateAnimationGroup()
	pulse:SetLooping("BOUNCE")
	local a = pulse:CreateAnimation("Alpha")
	a:SetFromAlpha(1)
	a:SetToAlpha(0.45)
	a:SetDuration(0.9)
	a:SetSmoothing("IN_OUT")
	-- (Placed now: after a /reload in a fight, the mover only places it once the fight ends.)
	frame:SetPoint(unpack(default))
	ns.me.RegisterMover(frame, key, label, default)
	return frame, body, text, pulse
end

-- Runs fn for every part that has it.
function ns.Each(name, ...)
	for _, part in ipairs(ns.parts) do
		local fn = part[name]
		if type(fn) == "function" then
			local ok, err = pcall(fn, ...)
			if not ok then geterrorhandler()(err) end
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- DaylightUI's events, handed to the parts
-- ---------------------------------------------------------------------------------------------

ns.me.On("Login", function() ns.Each("Login") end)

ns.me.On("SettingChanged", function(scope, path)
	if scope ~= ADDON then return end
	ns.Forget()
	path = type(path) == "string" and path or ""
	-- (A part's window opacity: its boxes are dressed again.)
	if path:find("%.duiOpacity$") or path:find("%.opacity$") then ns.ReskinWindows() end
	for _, part in ipairs(ns.parts) do
		if type(part.Setting) == "function"
			and (path == "" or path == part.key or string.sub(path, 1, #part.key + 1) == part.key .. ".") then
			local ok, err = pcall(part.Setting, path)
			if not ok then geterrorhandler()(err) end
		end
	end
end)

ns.me.On("StyleChanged", function()
	colors = nil
	ns.ReskinWindows()
	ns.Each("Style")
end)

ns.me.On("UnlockChanged", function(on)
	ns.unlocked = on == true
	ns.Each("Preview")
end)

ns.me.On("TestModeChanged", function() ns.Each("Preview") end)
