-- luacheck: ignore 111 112 113 121 122 131 142 143 (the game stand-in's globals, set and read here)
-- Chat lines with a command's choices ("thank|nothank|unlist") show their bars: a lone | starts the
-- game's escapes (|n a new line, |r a color's end, |a an icon's end, |c a color), so each is ||.
-- The lines: /dui all's list (Daylight UI's real Core.lua prints each command's help), /manners and
-- /halo with a word they don't know, /manners thank with no buff.
Login()
Advance(3)
local D = DaylightUI
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local lines = {}
local was = DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage = function(_, msg) lines[#lines + 1] = tostring(msg) end
local oldPrint = print
print = function(...)
	local t = {}
	for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end
	lines[#lines + 1] = table.concat(t, " ")
end
D.RunCommand("all")
D.RunCommand("manners whatever")
D.RunCommand("manners thank")
D.RunCommand("halo whatever")
print = oldPrint
DEFAULT_CHAT_FRAME.AddMessage = was

-- A line's text as the game draws it: colors, icons and links out, || a bar. A | left after that
-- is an escape the line never meant.
local function Stray(s)
	s = s:gsub("||", "")
	s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	return s:find("|", 1, true) ~= nil
end
local want = { manners = 0, kos = 0, halo = 0 }
for _, l in ipairs(lines) do
	for word in pairs(want) do
		if l:find(word, 1, true) and l:find("|", 1, true) and (l:find(word .. " ", 1, true)) then
			want[word] = want[word] + 1
			check("a " .. word .. " line has no stray bar", not Stray(l), l)
		end
	end
end
check("/dui all lists manners' help", want.manners >= 1, want.manners)
check("/dui all lists kos' help", want.kos >= 1, want.kos)
check("/dui all lists halo's help", want.halo >= 1, want.halo)
local joined = table.concat(lines, "\n")
check("/manners thank names thank, nothank and unlist with bars", joined:find("thank||nothank||unlist", 1, true) ~= nil)
check("/halo's help names [shift||alt||ctrl]", joined:find("[shift||alt||ctrl]", 1, true) ~= nil)

local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "",
	#errs, table.concat(errs, "\n--\n"))
