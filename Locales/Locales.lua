-- The addon's text in the game's language.
--
-- The English text is the key: L["Size"] is "Size" on an English client, and on any other client
-- whose file has no line for it, so a missing line only shows English. Nothing is ever written to
-- L on a miss.
--
-- One file per language sits next to this one and returns at once on any other client:
--   local _, ns = ...
--   if ns.LOCALE ~= "deDE" then return end
--   local L = ns.L
--   L["Size"] = "Größe"
-- Sentences are whole format strings ("%d yd"), never glued from pieces, so each language can put
-- the words in its own order. What is saved or typed stays English: setting keys, dropdown keys,
-- slash words. Where the game has its own word for a thing (Dodge, Fire Resistance), ns.GameText
-- takes it on other clients.
--
-- Counted words go through ns.Plural(n, one, many, few):
--   ns.Plural(n, L["%d name"], L["%d names"], L["%d names#few"])
-- Russian has three forms; its third ("few": 2-4, 22-24, ...) is a key ending in "#few" that only
-- ruRU.lua carries. French uses "one" for 0 and 1, Korean and Chinese have a single form.

local ADDON, ns = ...

-- The engine is GloweyLib's Locale.lua (Libs\GloweyLib, loaded just before this file): ns.L,
-- ns.LOCALE (Daylight UI's own pick while it runs, else the Language picked on the General page of
-- Glowey's Plugins window, else the game's; enGB reads enUS, esMX esES), ns.GameText, ns.GameTagged
-- and ns.Plural ("format": the form for n, formatted with n). The game's own words (GAME below,
-- ns.GameText, ns.GameTagged) stay in the game's language.

-- Keys whose English is word for word one of the game's global strings (same case, punctuation
-- and holes), in the same sense: on a non-English client the game's own translation stands in
-- for ours, which stays as the fallback when the client lacks the global. English clients keep
-- ours. Left out on purpose: same words in another sense (Clear, Slots, Base, Chat, Left, Top),
-- globals the game leaves in English (Crit, Hit, Def, Regen) or writes in lower case (the spell
-- schools in Russian), and spots too narrow for a longer game word (Offline, Dead in the mana
-- column; the stats' short tags).
local GAME = {
	["Always"] = "ALWAYS",
	["Armor"] = "STAT_ARMOR",
	["Auto"] = "SELF_CAST_AUTO",
	["Block"] = "STAT_BLOCK",
	["Circle"] = "SELF_HIGHLIGHT_MODE_CIRCLE",
	["Colors"] = "COLORS",
	["Combat"] = "COMBAT",
	["Custom"] = "CUSTOM",
	["Defense"] = "DEFENSE",
	["Dispels"] = "DISPELS",
	["Dodge"] = "STAT_DODGE",
	["Expertise"] = "STAT_EXPERTISE",
	["Haste"] = "STAT_HASTE",
	["Healer"] = "HEALER",
	["In Party"] = "AGGRO_WARNING_IN_PARTY",
	["Item"] = "HELPFRAME_ITEM_TITLE",
	["Macro"] = "MACRO",
	["Melee"] = "STAT_CATEGORY_MELEE",
	["Minimap"] = "MINIMAP_LABEL",
	["Misses"] = "MISSES",
	["Name"] = "NAME",
	["None"] = "NONE",
	["Off"] = "OFF",
	["Opacity"] = "OPACITY",
	["Parry"] = "STAT_PARRY",
	["Ranged"] = "STAT_CATEGORY_RANGED",
	["Say"] = "SAY",
	["Show Background"] = "HUD_EDIT_MODE_SETTING_UNIT_FRAME_SHOW_PARTY_FRAME_BACKGROUND",
	["Size"] = "HUD_EDIT_MODE_SETTING_BAGS_SIZE",
	["Tank"] = "TANK",
	["Whisper"] = "WHISPER",
	["Width"] = "HUD_EDIT_MODE_SETTING_CHAT_FRAME_WIDTH",
}

ns.Locale.New(ADDON, ns, GAME, { plural = "format" })
