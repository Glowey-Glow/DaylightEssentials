-- luacheck: ignore 113 (the game stand-in's globals)
-- A test with no "-- class:" line runs as the stand-in's default WARRIOR, whatever the shell has set:
-- the standalone harness reads HARNESS_CLASS (for its own runs as a mana class), and run.py and
-- standalone_parts.py clear it, so this suite's results never depend on the shell.
-- (Fails with HARNESS_CLASS=MAGE set in the shell before run.py cleared it.)
local out, fails, checks = {}, {}, 0
local function check(tag, ok, detail)
	checks = checks + 1
	out[#out + 1] = (ok and "ok   " or "FAIL ") .. tag .. (detail and ("  [" .. tostring(detail) .. "]") or "")
	if not ok then fails[#fails + 1] = tag end
end
local _, token = UnitClass("player")
check("the player is a WARRIOR", token == "WARRIOR", token)
check("HARNESS_CLASS is not set for the tests", os.getenv("HARNESS_CLASS") == nil, os.getenv("HARNESS_CLASS"))
local errs = {} for i = 1, #ERRORS do errs[#errs + 1] = ERRORS[i]:sub(1, 400) end
return table.concat(out, "\n") .. string.format("\n%s: %d checks, %d failed%s\nother errors: %d\n%s",
	#fails == 0 and "PASS" or "FAIL", checks, #fails, #fails > 0 and (" (" .. table.concat(fails, "; ") .. ")") or "", #errs, table.concat(errs, "\n--\n"))
