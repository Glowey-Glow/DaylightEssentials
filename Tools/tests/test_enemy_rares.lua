-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Enemy Nearby: Rare Creatures. Off to start: a rare's nameplate lists nothing. On: the rare's name
-- shows on the list, an alert line reads "Rare: Old Murk-Eye", and a real Click() on its row's
-- secure button runs "/targetexact Old Murk-Eye". A normal mob's plate: nothing. A dead rare:
-- nothing. The minimap's rare icon (VIGNETTE_MINIMAP_UPDATED, atlas VignetteKill) lists its name
-- too; another icon (a chest) doesn't. Its right-click menu has no Kill on Sight item. The row shows
-- on Daylight UI's real options window.
--[==[before
PLATES = {}
local exists, name, level = UnitExists, UnitName, UnitLevel
UnitExists = function(u) if PLATES[u] then return true end return exists(u) end
UnitName = function(u) if PLATES[u] then return PLATES[u].name end return name(u) end
UnitLevel = function(u) if PLATES[u] then return PLATES[u].level end return level(u) end
UnitClassification = function(u) return PLATES[u] and PLATES[u].class or "normal" end
UnitIsPlayer = function(u) return u == "player" end
UnitIsDead = function(u) return PLATES[u] and PLATES[u].dead or false end
UnitCanAttack = function(_, u) return PLATES[u] ~= nil end
UnitIsFriend = function() return false end
UnitIsEnemy = function(_, u) return PLATES[u] ~= nil end
VIGNETTES = {}
C_VignetteInfo = { GetVignetteInfo = function(g) return VIGNETTES[g] end }
]==]
Login() Advance(2)
local D = DaylightUI
local ns = NSOF.DaylightEssentials
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local errBefore = #ERRORS
RAN = {}
local secure = SecureAction
SecureAction = function(s, btn)
	local t = s.__attr and s.__attr["*macrotext1"]
	if type(t) == "string" then RAN[#RAN + 1] = t end
	return secure(s, btn)
end
local list = _G.DaylightEssentialsEnemyNearby
local alert = _G.DaylightEssentialsEnemyAlert
local function Names()
	local found = {}
	local function walk(f)
		for _, r in ipairs({ f:GetRegions() }) do
			if r.GetText and r:IsVisible() and r:GetText() then found[#found + 1] = r:GetText() end
		end
		for _, c in ipairs({ f:GetChildren() }) do if c:IsVisible() then walk(c) end end
	end
	if list:IsVisible() then walk(list) end
	return found
end
local function Listed(n) for _, t in ipairs(Names()) do if t == n then return true end end return false end
local function AlertText()
	local body = alert.__kids[1]
	for _, r in ipairs(body.__regions or {}) do if r.GetText then return alert:IsShown() and r:GetText() end end
end

check("Rare Creatures is off to start (its default)", D:Get("DaylightEssentials", "enemyNearby.rares") == false)
PLATES.nameplate1 = { name = "Old Murk-Eye", level = 20, class = "rareelite" }
Fire("NAME_PLATE_UNIT_ADDED", "nameplate1") Advance(1)
check("off: a rare's plate lists nothing", not Listed("Old Murk-Eye"), table.concat(Names(), " | "))
Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1") PLATES.nameplate1 = nil

D:Set("DaylightEssentials", "enemyNearby.rares", true) Advance(0.5)
PLATES.nameplate2 = { name = "Kobold Miner", level = 8, class = "normal" }
Fire("NAME_PLATE_UNIT_ADDED", "nameplate2") Advance(1)
check("on: a normal mob's plate lists nothing", not Listed("Kobold Miner"))
PLATES.nameplate3 = { name = "Mor'Ladim", level = 35, class = "rare", dead = true }
Fire("NAME_PLATE_UNIT_ADDED", "nameplate3") Advance(1)
check("on: a dead rare lists nothing", not Listed("Mor'Ladim"))
PLATES.nameplate1 = { name = "Old Murk-Eye", level = 20, class = "rareelite" }
Fire("NAME_PLATE_UNIT_ADDED", "nameplate1") Advance(0.3)
check("on: the rare's alert line reads 'Rare: Old Murk-Eye'", AlertText() == "Rare: Old Murk-Eye", tostring(AlertText()))
Advance(1)
check("on: the rare is on the list", Listed("Old Murk-Eye"), table.concat(Names(), " | "))
local b = _G.DaylightEssentialsEnemyNearbyButton1
check("its row's secure button targets it", b and b:IsShown() and b:GetAttribute("*macrotext1") == "/targetexact Old Murk-Eye",
	b and b:GetAttribute("*macrotext1"))
if b then b:Click("LeftButton") end
check("a real click runs /targetexact Old Murk-Eye", RAN[#RAN] == "/targetexact Old Murk-Eye", RAN[#RAN])

-- The right-click menu: no Kill on Sight for a creature.
local items
local menu = ns.Choose.Menu
ns.Choose.Menu = function(_, _, given) items = given end
local row
for _, c in ipairs({ list.__kids[1]:GetChildren() }) do if c.key == "rare:old murk-eye" then row = c end end
if row then row:GetScript("OnMouseUp")(row, "RightButton") end
ns.Choose.Menu = menu
local words = {}
for _, it in ipairs(items or {}) do words[#words + 1] = it[1] end
check("its menu has no Kill on Sight item", items ~= nil and not table.concat(words, ","):find("Kill on Sight"), table.concat(words, ","))

-- The minimap's rare icon.
VIGNETTES["Vignette-1"] = { name = "Gnarlpine Ambusher", atlasName = "VignetteKill", isDead = false, onMinimap = true }
VIGNETTES["Vignette-2"] = { name = "Battered Chest", atlasName = "VignetteLoot", isDead = false, onMinimap = true }
Fire("VIGNETTE_MINIMAP_UPDATED", "Vignette-1", true)
Fire("VIGNETTE_MINIMAP_UPDATED", "Vignette-2", true)
Advance(1)
check("the minimap's rare icon lists 'Gnarlpine Ambusher'", Listed("Gnarlpine Ambusher"), table.concat(Names(), " | "))
check("a chest's icon lists nothing", not Listed("Battered Chest"))

-- The row on Daylight UI's real options window.
local function Row(root, want)
	local seen = {}
	local function walk(fr)
		if seen[fr] then return nil end
		seen[fr] = true
		for _, r in ipairs({ fr:GetRegions() }) do
			if r.GetText and r:IsVisible() and r:GetText() == want then return fr end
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
ns.Host.OpenOptions("enemyNearby") Advance(1.5)
local win = _G.DaylightUIOptions
local r = win and Row(win, "Rare Creatures")
check("shown row 'Rare Creatures'", r ~= nil and r:IsVisible())
D.OptionsPanel.Toggle() Advance(1)

local errs = {} for i = errBefore + 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
