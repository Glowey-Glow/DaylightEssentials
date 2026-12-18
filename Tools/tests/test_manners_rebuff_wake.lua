-- class: MAGE
-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Buff Manners' Rebuff Me row keeps its countdown with the 1.5 s look capped (audit OPT-B-4): the
-- row's "n min left on you" changes at each whole minute from a one-shot wake (SelfOffer -> Wake),
-- not from a look every 1.5 s. Arcane Intellect on the mage with 175 s left (Minutes Left to
-- Rebuff Me 3): the row reads "3 min left on you"; with no event from the game it reads "2 min
-- left on you" past 120 s left, and under a minute it counts the seconds, while no more than the
-- capped 20 looks ran.
--[==[before
AI_END = 1e9   -- (set at login: 175 s from then)
LOOKS = 0
local ticker = C_Timer.NewTicker
C_Timer.NewTicker = function(s, fn, n)
	local info = debug.getinfo(fn, "S")
	if info and tostring(info.source):find("BuffManners", 1, true) then
		local inner = fn
		fn = function(...) LOOKS = LOOKS + 1 return inner(...) end
	end
	return ticker(s, fn, n)
end
C_SpellBook = C_SpellBook or {}
C_SpellBook.IsSpellKnown = function(id) return id == 1459 end
C_Spell = C_Spell or {}
C_Spell.GetSpellName = function(id) if id == 1459 then return "Arcane Intellect" end return nil end
C_Spell.IsSpellUsable = function() return true end
C_UnitAuras = C_UnitAuras or {}
C_UnitAuras.GetAuraDataByIndex = function(unit, i)
	if unit == "player" and i == 1 and AI_END then
		return { name = "Arcane Intellect", expirationTime = AI_END, duration = 1800, sourceUnit = "player",
			spellId = 1459 }
	end
	return nil
end
]==]
AI_END = GetTime() + 175
Login() Advance(2)
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local errBefore = #ERRORS
if _G.DaylightUIInstaller then _G.DaylightUIInstaller:Hide() end
Advance(1)
local function Texts()
	local found = {}
	local function walk(f)
		for _, r in ipairs({ f:GetRegions() }) do
			if r.GetText and r:IsVisible() and r:GetText() then found[#found + 1] = r:GetText() end
		end
		for _, c in ipairs({ f:GetChildren() }) do if c:IsVisible() then walk(c) end end
	end
	local f = _G.DaylightEssentialsBuffManners
	if f and f:IsVisible() then walk(f) end
	return found
end
local function Shows(t) for _, s in ipairs(Texts()) do if s == t then return true end end return false end

Advance(1)
check("the Rebuff Me row reads '3 min left on you'", Shows("3 min left on you"), table.concat(Texts(), " | "))
local before = LOOKS
Advance(55)   -- (115 s left)
check("no event, 115 s left: '2 min left on you'", Shows("2 min left on you"), table.concat(Texts(), " | "))
Advance(60)   -- (55 s left)
local function Secs()
	for _, t in ipairs(Texts()) do
		local n = t:match("^(%d+) sec left on you$")
		if n then return tonumber(n) end
	end
end
local s1 = Secs()
check("no event, 55 s left: 'n sec left on you'", s1 and s1 >= 50 and s1 <= 56, table.concat(Texts(), " | "))
Advance(10)
local s2 = Secs()
check("... and it counts down with no event", s1 and s2 and s2 <= s1 - 9 and s2 >= s1 - 11, tostring(s1) .. " -> " .. tostring(s2))
check("while the 1.5 s look ran 20 times at most", LOOKS - before <= 21, LOOKS - before)

local errs = {} for i = errBefore + 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
