"""Glowey's Essentials against Daylight UI's REAL code: the parts that join Daylight UI (Stats' fade,
its room for the buff bars and the threat meter, Casts Left's frame hooks, Core's API wrappers, the
Move Window button, Seal Reminder) run on Daylight UI's own files, never on a fake.

    python -I Tools/tests/run.py                every Tools/tests/test_*.lua
    python -I Tools/tests/run.py test_api       one test (name with or without .lua)
    python -I Tools/tests/run.py standalone_parts   only the run without Daylight UI (below)

After the test_*.lua files, standalone_parts.py runs in its own Python (the new parts with NO Daylight
UI, on GloweyLib Host's settings window): one PASS / FAIL line like the others, so the guard (which
runs this file) runs it too. Skipped (SKIP, passes) without the standalone harness.

Each test runs in a fresh Lua 5.1 state (lupa): the standalone harness's wow.lua (a permissive
stand-in for the client: E:/daylight/standalone-harness, or GLOWEY_HARNESS), stand_in.lua here, then
the installed Daylight UI exactly as the client loads it (each .toc in order, every file given its
addon name and namespace; DAYLIGHTUI_ADDONS, else the Forever AddOns folder): the core and the
InfoPanel, Buffs and Chat modules (a test can ask for more on a first line "-- mods: A,B"), then this
addon's own .toc. Login is fired, and time is played frame by frame (Advance: timers, then every
visible frame's OnUpdate). Daylight UI is All Rights Reserved: it is only read from where it is
installed, never copied here. Without it the run says SKIP and passes.

A test returns its report; its last lines are "PASS: n checks, 0 failed" and "other errors: 0".
Left out of the zip players download (.pkgmeta ignores Tools). Needs `pip install lupa`.
"""
import glob
import io
import os
import re
import subprocess
import sys

import lupa.lua51 as l51

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
ADDON = "DaylightEssentials"
ADDONS = os.environ.get("DAYLIGHTUI_ADDONS", r"D:/World of Warcraft/_forever_/Interface/AddOns")
HARNESS = os.environ.get("GLOWEY_HARNESS", r"E:/daylight/standalone-harness")
MODS = ("InfoPanel", "Buffs", "Chat")
# The harness reads HARNESS_CLASS (its own runs as a mana class): cleared here, so a test runs as the
# stand-in's WARRIOR unless it says "-- class: X", whatever the shell has set.
os.environ.pop("HARNESS_CLASS", None)


def text(p):
    with io.open(p, encoding="utf-8-sig") as fh:
        return fh.read()


def toc_files(folder, name):
    out = []
    for line in text(os.path.join(folder, name + ".toc")).splitlines():
        line = line.strip().replace("\\", "/")
        if not line or line.startswith("#"):
            continue
        if line.lower().endswith(".xml"):
            x, d = text(os.path.join(folder, line)), os.path.dirname(line)
            for m in re.finditer(r'<Script\s+file="([^"]+)"', x):
                out.append((d + "/" + m.group(1)).lstrip("/"))
        elif line.lower().endswith(".lua"):
            out.append(line)
    return out


# Saved variables carried from one session to the next (run_sessions): a Lua value as Lua source.
DUMP = r"""function(v)
  local out, seen = {}, {}
  local function put(x)
    local t = type(x)
    if t == "string" then out[#out + 1] = string.format("%q", x)
    elseif t == "number" or t == "boolean" or t == "nil" then out[#out + 1] = tostring(x)
    elseif t == "table" and not seen[x] then
      seen[x] = true
      out[#out + 1] = "{"
      for k, w in pairs(x) do
        local kt, wt = type(k), type(w)
        if (kt == "string" or kt == "number" or kt == "boolean") and wt ~= "function" and wt ~= "userdata" then
          out[#out + 1] = "["
          put(k)
          out[#out + 1] = "]="
          put(w)
          out[#out + 1] = ","
        end
      end
      out[#out + 1] = "}"
    else out[#out + 1] = "nil" end
  end
  put(v)
  return table.concat(out)
end"""
SAVED = ("DaylightEssentialsDB", "DaylightEssentialsSettings")


def run(test_path, ess_root=ROOT):
    """One test. A test with "-- sessions: MAGE,WARRIOR,..." runs once per class, each a fresh game
    whose saved variables are the ones the session before it left at PLAYER_LOGOUT (one account,
    several characters): SESSION and SESSION_CLASS say which; its report is each session's, then one
    summary."""
    src = text(test_path)
    m = re.search(r"^--\s*sessions:\s*([A-Z,]+)\s*$", src, re.M)
    if not m:
        return run_one(test_path, ess_root)
    saved, reports, checks, failed, errors = None, [], 0, 0, 0
    for i, cls in enumerate(m.group(1).split(","), 1):
        report, saved = run_one(test_path, ess_root, cls=cls, session=i, saved=saved)
        report = str(report)
        s = re.search(r"^(PASS|FAIL): (\d+) checks, (\d+) failed", report, re.M)
        o = re.search(r"^other errors: (\d+)", report, re.M)
        checks += int(s.group(2)) if s else 0
        failed += int(s.group(3)) if s else 1
        errors += int(o.group(1)) if o else 1
        body = "\n".join(l for l in report.splitlines() if not re.match(r"^(PASS|FAIL): |^other errors: ", l))
        reports.append("-- session %d (%s)\n%s" % (i, cls, body))
    return "\n".join(reports) + "\n%s: %d checks, %d failed\nother errors: %d" % (
        "PASS" if failed == 0 else "FAIL", checks, failed, errors)


def run_one(test_path, ess_root=ROOT, cls=None, session=None, saved=None):
    src = text(test_path)
    m = re.match(r"--\s*mods:\s*([\w,]+)", src)
    mods = tuple(m.group(1).split(",")) if m else MODS
    L = l51.LuaRuntime(unpack_returned_tuples=True)
    comp = L.eval("function(src, n) local f, e = loadstring(src, n) if not f then error(e, 0) end return f end")
    g = L.globals()
    comp(text(os.path.join(HARNESS, "wow.lua")), "@wow.lua")()
    comp(text(os.path.join(HERE, "stand_in.lua")), "@stand_in.lua")()
    # (A test can be a class from the start, as the files load: "-- class: PALADIN" on a line.)
    c = re.search(r"^--\s*class:\s*([A-Z]+)\s*$", src, re.M)
    cls = cls or (c and c.group(1))
    if cls:
        L.execute('UnitClass = function() return "%s", "%s", 2 end' % (cls.title(), cls))
    # (A session after the first: the saved variables the one before left, as the client loads them.)
    if session:
        L.execute("SESSION, SESSION_CLASS = %d, %r" % (session, cls))
        for name, code in (saved or {}).items():
            L.execute("%s = %s" % (name, code))
    # (And game globals set before any addon loads, as the client has them: a "--[==[before" block,
    # closed by "]==]", run first.)
    b = re.search(r"--\[==\[before\n(.*?)\]==\]", src, re.S)
    if b:
        comp(b.group(1), "@" + os.path.basename(test_path) + "(before)")()
    files = []
    for d in sorted(os.listdir(ADDONS)):
        if d.startswith("DaylightUI"):
            for root, _, fs in os.walk(os.path.join(ADDONS, d)):
                files += [os.path.join(root, f).replace(os.sep, "/") for f in fs if f.endswith(".lua")]
    g.ALL_DUI_FILES = L.table_from(files)
    g.DUI_DIR = ADDONS
    # The addon's own folder, so a test reads its files (XPBar.lua, Bindings.xml) from any working folder.
    g.ADDON_ROOT = os.path.abspath(ess_root).replace(os.sep, "/")
    call = L.eval("function(f, a, ns, rel) local ok, e = pcall(f, a, ns) if not ok then LOADERR[#LOADERR+1] = rel .. ': ' .. tostring(e) end end")
    L.execute("LOADERR = {} NSOF = {}")

    def addon(folder, name):
        ns = L.eval("{}")
        g.NSOF[name] = ns
        for rel in toc_files(folder, name):
            call(comp(text(os.path.join(folder, rel)), "@" + name + "/" + rel), name, ns, name + "/" + rel)
        L.execute("FireAddonLoaded('%s')" % name)

    addon(os.path.join(ADDONS, "DaylightUI"), "DaylightUI")
    for mod in mods:
        addon(os.path.join(ADDONS, "DaylightUI_" + mod), "DaylightUI_" + mod)
    addon(ess_root, ADDON)
    loaderr = list(g.LOADERR.values())
    if loaderr:
        raise RuntimeError("files failed to load: " + "; ".join(loaderr))
    report = comp(src, "@" + os.path.basename(test_path))()
    if not session:
        return report
    # (The session ends as the client ends one: PLAYER_LOGOUT, then the saved variables are written.)
    L.execute('Fire("PLAYER_LOGOUT")')
    dump = L.eval(DUMP)
    return report, {name: dump(g[name]) for name in SAVED if g[name] is not None}


def standalone():
    """standalone_parts.py in a fresh Python: (passed, summary)."""
    script = os.path.join(HERE, "standalone_parts.py")
    if not os.path.exists(os.path.join(HARNESS, "wow.lua")):
        return True, "SKIP no standalone harness at %s (set GLOWEY_HARNESS)" % HARNESS
    p = subprocess.run([sys.executable, "-I", "-X", "utf8", script], capture_output=True, timeout=900,
                       encoding="utf-8", errors="replace")
    lines = (p.stdout or "").splitlines()
    bad = [l for l in lines if l.startswith("FAIL ")]
    summary = next((l for l in reversed(lines) if re.match(r"^(PASS|FAIL): ", l)), "")
    if p.returncode != 0 or bad or not summary.startswith("PASS"):
        return False, " | ".join(bad[:10] or (lines + (p.stderr or "").splitlines())[-10:])
    return True, "%d checks, 0 failed" % sum(1 for l in lines if l.startswith("PASS "))


def main():
    if not os.path.exists(os.path.join(ADDONS, "DaylightUI", "DaylightUI.toc")):
        print("SKIP no Daylight UI at %s (set DAYLIGHTUI_ADDONS)" % ADDONS)
        sys.exit(0)
    wanted = sys.argv[1:]
    tests = sorted(glob.glob(os.path.join(HERE, "test_*.lua")))
    alone = not wanted or any(w.startswith("standalone_parts") for w in wanted)
    if wanted:
        names = {w if w.endswith(".lua") else w + ".lua" for w in wanted}
        tests = [t for t in tests if os.path.basename(t) in names]
    failed = 0
    for path in tests:
        name = os.path.basename(path)
        try:
            report = run(path)
            lines = str(report).splitlines()
            summary = next((l for l in lines if re.match(r"^(PASS|FAIL): ", l)), "")
            other = next((l for l in lines if l.startswith("other errors: ")), "other errors: ?")
            if not (summary.startswith("PASS") and other == "other errors: 0"):
                raise RuntimeError("\n" + str(report))
            print("PASS %-24s %s" % (name, summary[6:]))
        except Exception as err:  # a Lua error is a failed test, never a crash of the runner
            failed += 1
            print("FAIL %-24s %s" % (name, err))
    if alone:
        ok, summary = standalone()
        if not ok:
            failed += 1
        print("%s %-24s %s" % ("PASS" if ok else "FAIL", "standalone_parts.py", summary))
    print("%d tests, %d failed" % (len(tests) + (1 if alone else 0), failed))
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
