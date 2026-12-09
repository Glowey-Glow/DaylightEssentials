-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Graphics Presets: pressing Apply (Daylight UI's real button widget, a real Click) writes the
-- Performance preset into the game's graphics settings and its lighter raid set, keeps the player's
-- own values once, and a second Apply (Quality) doesn't replace them; Put Back restores every one
-- exactly. A value this machine can't use falls to the next lower one. Only graphics quality
-- settings are written (no nameplate, camera or other setting). In a fight Apply waits for its end.
-- The page shows the Now > Preset table with the game's own setting names.
-- Also: an Apply with the raid set off, then one with it on, then Put Back: the raid values come
-- back too (each setting kept from before the first Apply that reached it). PBR Liquid Detail and
-- Secondary Lighting (and their raid twins) are set where the game lists them (IsPBRWaterSupported,
-- IsSecondaryLightingSupported) and left alone where it doesn't. Help > Put Everything Back (its real
-- row on Daylight UI's options) shows while graphics are applied and puts them back. In a fight,
-- Apply then Put Back: chat says Put Back replaces the waiting Apply, and only Put Back runs.
CV = { graphicsShadowQuality = "5", graphicsLiquidDetail = "3", graphicsParticleDensity = "4", graphicsSSAO = "4",
	graphicsDepthEffects = "3", graphicsComputeEffects = "4", graphicsOutlineMode = "0", graphicsTextureResolution = "2",
	graphicsSpellDensity = "0", graphicsProjectedTextures = "1", graphicsViewDistance = "9", graphicsEnvironmentDetail = "9",
	graphicsGroundClutter = "9", nameplateMaxDistance = "41", graphicsQuality = "9", graphicsPBRLiquidDetail = "2",
	graphicsLightMode = "3" }
local names = {} for k in pairs(CV) do names[#names + 1] = k end
for _, k in ipairs(names) do if k:find("^graphics") and k ~= "graphicsQuality" then CV["raidG" .. k:sub(2)] = "0" end end
CV.raidGraphicsShadowQuality = "3"
local ORIGINAL = {} for k, v in pairs(CV) do ORIGINAL[k] = v end
WRITES = {}
C_CVar.GetCVar = function(n) return CV[n] end
C_CVar.SetCVar = function(n, v) WRITES[#WRITES + 1] = n CV[n] = tostring(v) return true end
SetCVar = C_CVar.SetCVar GetCVar = C_CVar.GetCVar
-- (This machine can't do Fair shadows in raids: the game's own check says so.)
IsGraphicsSettingValueSupported = function(cvar, value)
	if cvar == "raidGraphicsShadowQuality" and value == 1 then return 2 end
	return 0
end
PBR, LIT = true, true
C_VideoOptions = { IsOutlineModeSupported = function() return true end, IsSpellVisualDensitySystemSupported = function() return true end,
	IsSecondaryLightingSupported = function() return LIT end, IsPBRWaterSupported = function() return PBR end }
PBR_LIQUID_DETAIL = "PBR Liquid Detail" LIGHTING_MODE = "Secondary Lighting" LEGACY_LIQUID_DETAIL = "Legacy Liquid Detail"
LIQUID_DETAIL = "Liquid Detail" VIDEO_OPTIONS_ULTRA = "Ultra"
SHADOW_QUALITY = "Shadow Quality" VIDEO_OPTIONS_LOW = "Low" VIDEO_OPTIONS_FAIR = "Fair" VIDEO_OPTIONS_ULTRA_HIGH = "Ultra High"
Login() Advance(2)
local D, O, W = DaylightUI, DaylightUI.Options, DaylightUI.Widgets
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local page
for _, p in O.Pages() do if p.label == "Graphics Presets" then page = p end end
check("the Graphics Presets page is on Daylight UI's options", page ~= nil)
local bad = {}
if page then O.ValidatePage(page, bad) end
check("it passes Daylight UI's ValidatePage", page and #bad == 0, table.concat(bad, "; "))
local function Find(label)
	for _, g in ipairs(page and page.groups or {}) do for _, it in ipairs(g.items or {}) do if it.label == label then return it end end end
end
local function Press(label)
	local item = Find(label)
	local row = CreateFrame("Frame", nil, UIParent)
	row.label = row:CreateFontString()
	W.button(row, page, item)
	row.control:Click()
	Advance(0.1)
	return row.control
end
D:Set("DaylightEssentials", "graphics.enabled", true)
D:Set("DaylightEssentials", "graphics.preset", "performance")
Advance(0.2)
local label = page and page.groups[2].items[1].label
local shown = type(label) == "function" and label() or ""
check("the table names the game's setting and both values", shown:find("Shadow Quality: Ultra High > |cffffd100Fair|r", 1, true) ~= nil, shown:sub(1, 120))
check("the table has the raid part", shown:find("Raids and Battlegrounds", 1, true) ~= nil)
check("the table lists PBR Liquid Detail and Secondary Lighting", shown:find("PBR Liquid Detail: Ultra > ", 1, true) ~= nil
	and shown:find("Secondary Lighting: Ultra > ", 1, true) ~= nil, shown)
check("... and names the old liquid setting as the game does with PBR water", shown:find("Legacy Liquid Detail:", 1, true) ~= nil)
WRITES = {}
local b = Press("Apply Preset")
check("the Apply button reads Apply", b.text and b.text:GetText() == "Apply", b.text and b.text:GetText())
check("Performance applied: shadows Fair (1)", CV.graphicsShadowQuality == "1", CV.graphicsShadowQuality)
check("view distance 3 of 10 (2)", CV.graphicsViewDistance == "2", CV.graphicsViewDistance)
check("PBR Liquid Detail Low (0), raid too", CV.graphicsPBRLiquidDetail == "0" and CV.raidGraphicsPBRLiquidDetail == "0",
	CV.graphicsPBRLiquidDetail)
check("Secondary Lighting Fair (0), raid too", CV.graphicsLightMode == "0" and CV.raidGraphicsLightMode == "0", CV.graphicsLightMode)
check("particles never 0 (1)", CV.graphicsParticleDensity == "1", CV.graphicsParticleDensity)
check("raid set: Fair unsupported here, so the next lower (0)", CV.raidGraphicsShadowQuality == "0", CV.raidGraphicsShadowQuality)
local others = {}
for _, n in ipairs(WRITES) do if not n:find("^graphics") and not n:find("^raidGraphics") then others[#others + 1] = n end end
check("nothing but graphics quality settings written", #others == 0, table.concat(others, ","))
check("the overall Graphics Quality and nameplate settings untouched", CV.graphicsQuality == "9" and CV.nameplateMaxDistance == "41")
local was = DaylightEssentialsDB.graphicsWas
check("the player's own values kept", type(was) == "table" and was.graphicsShadowQuality == "5" and was.graphicsViewDistance == "9")
D:Set("DaylightEssentials", "graphics.preset", "quality") Advance(0.1)
Press("Apply Preset")
check("Quality applied: shadows 4", CV.graphicsShadowQuality == "4", CV.graphicsShadowQuality)
check("the first saved values stay (not Performance's)", DaylightEssentialsDB.graphicsWas.graphicsShadowQuality == "5")
Press("Put Back Graphics")
local diff = {}
for k, v in pairs(ORIGINAL) do if CV[k] ~= v then diff[#diff + 1] = k .. "=" .. tostring(CV[k]) end end
check("Put Back: every value exactly as before", #diff == 0, table.concat(diff, ","))
check("and the saved copy is gone (Put Back dims)", DaylightEssentialsDB.graphicsWas == nil and Find("Put Back Graphics").disabled() == true)
COMBAT = true
Press("Apply Preset")
check("in a fight: nothing written yet", CV.graphicsShadowQuality == "5", CV.graphicsShadowQuality)
COMBAT = false Fire("PLAYER_REGEN_ENABLED") Advance(0.2)
check("the fight ends: applied", CV.graphicsShadowQuality == "4", CV.graphicsShadowQuality)
Press("Put Back Graphics")

-- The raid set turned on after the first Apply: Put Back restores it too.
local function Reset() for k, v in pairs(ORIGINAL) do CV[k] = v end DaylightEssentialsDB.graphicsWas = nil end
Reset()
D:Set("DaylightEssentials", "graphics.enabled", true)
D:Set("DaylightEssentials", "graphics.raid", false)
D:Set("DaylightEssentials", "graphics.preset", "performance") Advance(0.2)
Press("Apply Preset")
check("raid set off: raid shadows untouched", CV.raidGraphicsShadowQuality == "3", CV.raidGraphicsShadowQuality)
D:Set("DaylightEssentials", "graphics.raid", true) Advance(0.1)
Press("Apply Preset")
check("raid set on, applied again: raid shadows written", CV.raidGraphicsShadowQuality == "0", CV.raidGraphicsShadowQuality)
check("the main values kept stay the first ones", DaylightEssentialsDB.graphicsWas.graphicsShadowQuality == "5")
Press("Put Back Graphics")
diff = {}
for k, v in pairs(ORIGINAL) do if CV[k] ~= v then diff[#diff + 1] = k .. "=" .. tostring(CV[k]) end end
check("Put Back after the raid set came on: every value, raid ones too, as before", #diff == 0, table.concat(diff, ","))

-- Where the game doesn't list PBR water or Secondary Lighting, they're left alone.
Reset() PBR, LIT = false, false
Press("Apply Preset")
check("not listed by the game: PBR Liquid Detail and Secondary Lighting untouched",
	CV.graphicsPBRLiquidDetail == "2" and CV.graphicsLightMode == "3" and CV.raidGraphicsLightMode == "0"
	and DaylightEssentialsDB.graphicsWas.graphicsLightMode == nil, CV.graphicsLightMode)
local t2 = page.groups[2].items[1].label()
check("... and not in the table, the liquid row back to Liquid Detail", not t2:find("PBR Liquid", 1, true)
	and not t2:find("Secondary Lighting", 1, true) and t2:find("\nLiquid Detail:") ~= nil, t2:sub(1, 200))
PBR, LIT = true, true
Press("Put Back Graphics")

-- Help > Put Everything Back: shown while graphics are applied, and puts them back.
Reset()
local help
for _, p in O.Pages() do
	for _, g in ipairs(p.groups or {}) do for _, it in ipairs(g.items or {}) do
		if it.label == "Put Everything Back" then help = it end
	end end
end
check("Help has Put Everything Back", help ~= nil)
local GP
for _, part in ipairs(NSOF.DaylightEssentials.parts) do if part.key == "graphics" then GP = part end end
check("nothing applied: Graphics Presets has nothing taken", GP.Taken and GP.Taken() == false)
Press("Apply Preset")
check("after Apply: Put Everything Back shows", help and (help.hidden == nil or help.hidden() == false))
check("the Revert description names Graphics Presets", help and help.desc:find("Graphics Presets", 1, true) ~= nil, help and help.desc)
if help then help.func() Advance(0.2) end
diff = {}
for k, v in pairs(ORIGINAL) do if CV[k] ~= v then diff[#diff + 1] = k .. "=" .. tostring(CV[k]) end end
check("Put Everything Back: the graphics back as before", #diff == 0 and DaylightEssentialsDB.graphicsWas == nil, table.concat(diff, ","))

-- In a fight: Apply, then Put Back. The last one asked wins, and chat says so.
Reset()
Press("Apply Preset")
local said = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) said[#said + 1] = m end }
D:Set("DaylightEssentials", "graphics.preset", "quality") Advance(0.1)
COMBAT = true
Press("Apply Preset")
Press("Put Back Graphics")
local replaced = false
for _, m in ipairs(said) do if m:find("replaces the waiting", 1, true) and m:find("Put Back", 1, true) then replaced = true end end
check("in a fight, Put Back after Apply: chat says it replaces the waiting Apply", replaced, said[#said])
COMBAT = false Fire("PLAYER_REGEN_ENABLED") Advance(0.2)
diff = {}
for k, v in pairs(ORIGINAL) do if CV[k] ~= v then diff[#diff + 1] = k .. "=" .. tostring(CV[k]) end end
check("the fight ends: Put Back ran (every value as before), Quality never applied", #diff == 0, table.concat(diff, ","))
D:Set("DaylightEssentials", "graphics.enabled", false) Advance(0.1)
check("off: Apply dims", Find("Apply Preset").disabled(function(k) return D:Get("DaylightEssentials", k) end) == true)
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
