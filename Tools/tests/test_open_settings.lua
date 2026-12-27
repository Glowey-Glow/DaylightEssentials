-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Without Daylight UI: "Open Settings" on a plugin's page in the game's Options > AddOns (audit 2026-12-26, ruling 16). In a
-- fight the game refuses addon code to hide its Settings window ("action blocked"), so ours opens and the game's stays; out of
-- a fight the game's goes away, as before.
-- Real: GloweyLib's Host.lua, a copy of its own started for a plugin of the test's, with no Daylight UI there. Pressed: the
-- button Host.lua made. The test's own: the game's Settings window, which refuses a hide in a fight as the game does.
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end

local source = loadfile(ADDON_ROOT .. "/Libs/GloweyLib/Host.lua") or assert(loadfile(ADDON_ROOT .. "/../GloweyLib/Host.lua"))
local realUI, realHost = DaylightUI, GloweyHost
DaylightUI, GloweyHost = nil, nil

-- The plugin loads and the player logs in: this Host alone is told.
local panel
Settings.RegisterCanvasLayoutCategory = function(frame, name)
	panel = frame
	return { GetID = function() return name end }
end
local PLUGIN = "GloweyTestPlugin"
local ns = { L = {} }
source(PLUGIN, ns)
local lib = GloweyHost
check("(without Daylight UI)", ns.standalone == true, ns.standalone)
ns.DUI:RegisterPlugin(PLUGIN, { title = "Test Plugin", short = "Test" })
ns.DUI:RegisterModule(PLUGIN, { plugin = PLUGIN, title = "Test Plugin", defaults = { on = true },
	options = { pages = { { id = "main", label = "Main", groups = { { label = "All", items = { { type = "toggle", key = "on", label = "On" } } } } } } } })
local events = lib.state.frame:GetScript("OnEvent")
events(lib.state.frame, "ADDON_LOADED", PLUGIN)
events(lib.state.frame, "PLAYER_LOGIN")

-- (Read from the button itself: Host.lua's A.Button sets its words with the button's own SetText.)
local button
for _, kid in ipairs(panel and { panel:GetChildren() } or {}) do
	if kid:IsObjectType("Button") and kid:GetText() == "Open Settings" then button = kid end
end
check("(the plugin's page in the game's options has its button)", button ~= nil)

-- The game's window: hidden through HideUIPanel; in a fight that is refused, and the game says so.
local asked, blocked = 0, 0
HideUIPanel = function(frame)
	if frame == SettingsPanel then
		asked = asked + 1
		if InCombatLockdown() then
			blocked = blocked + 1
			return
		end
	end
	frame:Hide()
end
local function Ours() return lib.state.win ~= nil and lib.state.win:IsShown() end
local function Press()
	if Ours() then lib.state.win:Hide() end
	SettingsPanel:Show()
	asked, blocked = 0, 0
	if button then button:Click("LeftButton") end
end

COMBAT = true
Press()
check("in a fight: nothing is blocked", blocked == 0, blocked)
check("in a fight: the game's Settings window stays", SettingsPanel:IsShown() == true)
check("in a fight: ours opens", Ours())
check("in a fight: on the plugin's page", lib.state.page == PLUGIN .. ".main", lib.state.page)

COMBAT = false
Press()
check("out of a fight: the game's Settings window is hidden, once", asked == 1 and not SettingsPanel:IsShown(), asked)
check("out of a fight: ours opens", Ours())
check("out of a fight: on the plugin's page", lib.state.page == PLUGIN .. ".main", lib.state.page)

if lib.state.win then lib.state.win:Hide() end
DaylightUI, GloweyHost = realUI, realHost
local errs = {}
for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
