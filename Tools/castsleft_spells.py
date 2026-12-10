"""castsleft_spells.py - write CastsLeftSpells.lua (Casts Left's spells) from the client's own tables.

Run: python -I Tools/castsleft_spells.py [--data E:/daylight/gamedata/<build>] [--check]
     (no --data: the newest export in E:/daylight/gamedata; --check: say whether the file is current,
     write nothing, exit 1 if not)

Source: the WoW: Forever export made by E:/daylight/tools/gamedata/extract.py (DBFilesClient CSVs):
  ChrClasses / ChrClassesXPowerTypes  which classes have mana (PowerType 0)
  SkillLine (CategoryID 7)            each class's three talent-tree lines
  SkillLineAbility                    the spells on those lines (ClassMask 0 or with the class's bit)
  SpellName / SpellPower / SpellMisc / SpellDuration / SpellEffect   name, cost, flags, duration, effects

INCLUSION RULE (one spell name = every rank of it on the class's lines):
  In: a spell of the class's own trees that costs mana on at least one rank and can be cast in a
      fight: attacks, heals, crowd control, interrupts and defensive spells (shields, wards,
      immunities). Hunters: the shots and stings.
  Out:
    * castable only out of a fight (SpellMisc Attributes[0] & 0x10000000: teleports, portals,
      resurrections, Ritual of Summoning, Demon Charge)
    * conjures and creates (SpellEffect 24, or a name "Conjure ..." / "Create ...")
    * teleports, portals and rituals (SpellEffect 5, 50, 252)
    * summons of pets, guardians and totems (SpellEffect 56; SpellEffect 28 on a "... Totem")
    * resurrections (SpellEffect 18, 109, 113, 329)
    * weapon imbues (SpellEffect 53, 54, 360)
    * toggles with no end: forms, aspects, auras, stances, Shadowform (SpellDuration -1)
    * long buffs: 2 minutes or more, with no effect aimed at an enemy (armors, blessings, Fortitude,
      Inner Fire, Lightning Shield...)
    * friendly dispels and cures (SpellEffect 38 not aimed at an enemy; Purge and Tranquilizing Shot
      stay)
    * the reviewed out-of-combat utility in REVIEWED_OUT below (sight, taming, soothing, flares...)
  The few kept against an automatic rule are in REVIEWED_IN, each with its reason.
  Ranks whose cost is only rage or energy (a druid form's rank of the same spell, e.g. Sunfire
  414687 / 414689) are left out: they spend no mana. Ranks with no SpellPower row at all are kept,
  as the mage list always had them (the same spell's other id).

Keys: the English name in lowerCamelCase ("Polymorph: Cow" -> "polymorphCow"), the same keys the mage
list had, so a saved Main Spell stays. A key two classes share gets the class after it ("cureDiseasePRIEST").
Each id is checked to have a SpellName row in the export; a missing one stops the run.
"""
import argparse, csv, collections, glob, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, "CastsLeftSpells.lua")
csv.field_size_limit(10 ** 9)

# Class token -> (ChrClasses ID, its three talent-tree SkillLine IDs), in the order the file lists them.
TREES = {
	"MAGE": [6, 8, 237], "PRIEST": [56, 78, 613], "PALADIN": [184, 267, 594], "SHAMAN": [373, 374, 375],
	"DRUID": [573, 574, 134], "WARLOCK": [354, 355, 593], "HUNTER": [50, 51, 163],
}
NOT_IN_COMBAT = 0x10000000
ENEMY = {6, 15, 16, 22, 24, 28, 87}         # ImplicitTarget[0]: an enemy, or enemies in an area / cone
LONG_MS = 120000
REVIEWED_OUT = {
	"MAGE": {"Slow Fall": "utility"},
	"PRIEST": {"Mind Vision": "sight", "Mind Soothe": "out-of-combat pull utility"},
	"SHAMAN": {"Far Sight": "sight", "Totemic Call": "totem utility"},
	"DRUID": {"Soothe Animal": "out-of-combat pull utility"},
	"WARLOCK": {"Eye of Kilrogg": "summon (sight)", "Inferno": "summon (an Infernal)", "Soul Link": "toggle"},
	"HUNTER": {"Tame Beast": "utility", "Beast Lore": "utility", "Eagle Eye": "sight", "Flare": "utility",
		"Enchanted Flare": "utility"},
}
REVIEWED_IN = {
	"PALADIN": {"Divine Favor": "no end, but spent on the next heal: a cooldown, not a toggle"},
	"HUNTER": {"Feign Death": "defensive (its 6 min is a cap, it ends on a move)"},
	"PRIEST": {"Lightwell": "a heal (a clickable well, not a portal)"},
	"SHAMAN": {"Earth Shield": "a heal on charges"},
}


def newest():
	dirs = [d for d in glob.glob("E:/daylight/gamedata/*") if os.path.isdir(os.path.join(d, "DBFilesClient"))]
	key = lambda d: [int(x) for x in re.findall(r"\d+", os.path.basename(d))]
	return sorted(dirs, key=key)[-1]


def table(data, name):
	with open(os.path.join(data, "DBFilesClient", name.lower() + ".csv"), encoding="utf-8") as f:
		return list(csv.DictReader(f))


def camel(name):
	words = re.findall(r"[A-Za-z0-9]+", name.replace("'", ""))
	return words[0].lower() + "".join(w[:1].upper() + w[1:] for w in words[1:])


def build(data):
	classes = {r["Filename"]: int(r["ID"]) for r in table(data, "ChrClasses")}
	mana = {int(r["ClassID"]) for r in table(data, "ChrClassesXPowerTypes") if int(r["PowerType"] or 0) == 0}
	mana_tokens = sorted(t for t, i in classes.items() if i in mana)
	if sorted(TREES) != mana_tokens:
		sys.exit("Mana classes in ChrClassesXPowerTypes are %s, the script knows %s: update TREES." % (mana_tokens, sorted(TREES)))
	names = {r["ID"]: r["Name_lang"] for r in table(data, "SpellName")}
	misc = {r["SpellID"]: r for r in table(data, "SpellMisc") if r["DifficultyID"] == "0"}
	dur = {r["ID"]: int(r["Duration"]) for r in table(data, "SpellDuration")}
	eff = collections.defaultdict(list)
	for r in table(data, "SpellEffect"):
		if r["DifficultyID"] == "0":
			eff[r["SpellID"]].append((int(r["Effect"]), int(r["ImplicitTarget[0]"])))
	power = collections.defaultdict(list)
	for r in table(data, "SpellPower"):
		power[r["SpellID"]].append((int(r["PowerType"]), float(r["ManaCost"]), float(r["PowerCostPct"])))
	lines = collections.defaultdict(list)
	for r in table(data, "SkillLineAbility"):
		lines[int(r["SkillLine"])].append(r)

	def why_out(cls, n, i):
		m = misc.get(i, {})
		a0 = int(m.get("Attributes[0]", 0) or 0)
		d = dur.get(m.get("DurationIndex", "0"), 0)
		effects = eff.get(i, [])
		kinds = {e for e, _ in effects}
		if n in REVIEWED_OUT.get(cls, {}): return REVIEWED_OUT[cls][n]
		if n in REVIEWED_IN.get(cls, {}): return None
		if a0 & NOT_IN_COMBAT: return "out of a fight only"
		if 24 in kinds or n.startswith(("Conjure ", "Create ")): return "conjure"
		if kinds & {5, 50, 252}: return "teleport, portal or ritual"
		if 56 in kinds or (28 in kinds and "Totem" in n): return "summon"
		if kinds & {18, 109, 113, 329}: return "resurrection"
		if kinds & {53, 54, 360}: return "weapon imbue"
		if d == -1: return "toggle (no end)"
		if d >= LONG_MS and not any(t in ENEMY for _, t in effects): return "long buff"
		if any(e == 38 and t not in ENEMY for e, t in effects): return "friendly dispel"
		return None

	out, left = collections.OrderedDict(), {}
	for cls in TREES:
		bit = 1 << (classes[cls] - 1)
		groups = collections.OrderedDict()
		for line in TREES[cls]:
			for r in lines[line]:
				cm = int(r["ClassMask"])
				if cm and not cm & bit: continue
				i = r["Spell"]
				if i in names: groups.setdefault(names[i], set()).add(i)
		kept, dropped = [], []
		for n in sorted(groups):
			ids = sorted(groups[n], key=int)
			costs = [p for i in ids for p in power[i]]
			if not any(t == 0 and (c > 0 or pct > 0) for t, c, pct in costs): continue
			first = next((i for i in ids if any(t == 0 for t, _, _ in power[i])), ids[0])
			reason = why_out(cls, n, first)
			if reason:
				dropped.append((n, reason))
				continue
			# (A rank whose cost is only rage or energy spends no mana: left out.)
			ranks = [i for i in ids if not power[i] or any(t == 0 for t, _, _ in power[i])]
			kept.append((n, ranks))
		out[cls], left[cls] = kept, dropped
	# Keys: lowerCamelCase of the English name; shared by two classes: the class after it.
	count = collections.Counter(camel(n) for cls in out for n, _ in out[cls])
	result = collections.OrderedDict()
	for cls in out:
		result[cls] = [(camel(n) + (cls if count[camel(n)] > 1 else ""), n, [int(i) for i in ids]) for n, ids in out[cls]]
		for _, n, ids in result[cls]:
			for i in ids:
				if str(i) not in names: sys.exit("%s %s: id %d has no SpellName row" % (cls, n, i))
	return result, left


def render(build_name, result, left):
	o = ["-- Casts Left's spells, by class: GENERATED by Tools/castsleft_spells.py from the WoW: Forever",
		"-- client's own tables (build %s: ChrClasses, SkillLine, SkillLineAbility, SpellName, SpellPower," % build_name,
		"-- SpellMisc, SpellDuration, SpellEffect). Don't edit by hand: run the script. Its header holds the",
		"-- inclusion rule. Per class: { key, { every rank's id } }, by English name; the first id names it",
		"-- in the game's language. Left out, per class, at the end of each list (with the reason).",
		"local _, ns = ...", "if ns.off then return end", "", "ns.CASTS_LEFT_SPELLS = {"]
	for cls, groups in result.items():
		o.append("\t%s = {" % cls)
		for key, n, ids in groups:
			o.append('\t\t{ "%s", { %s } },   -- %s' % (key, ", ".join(str(i) for i in ids), n))
		reasons = collections.OrderedDict()
		for n, r in left[cls]: reasons.setdefault(r, []).append(n)
		for r, ns in reasons.items():
			text = "\t\t-- Out (%s): %s" % (r, ", ".join(ns))
			while len(text) > 110:
				cut = text.rfind(", ", 0, 110)
				o.append(text[:cut + 1])
				text = "\t\t--   " + text[cut + 2:]
			o.append(text)
		o.append("\t},")
	o.append("}")
	return "\n".join(o) + "\n"


def main():
	ap = argparse.ArgumentParser()
	ap.add_argument("--data"); ap.add_argument("--check", action="store_true")
	a = ap.parse_args()
	data = a.data or newest()
	result, left = build(data)
	text = render(os.path.basename(data.rstrip("/\\")), result, left)
	for cls, groups in result.items():
		print("%-8s %3d spells, %4d ids; %2d left out" % (cls, len(groups), sum(len(g[2]) for g in groups), len(left[cls])))
	if a.check:
		with open(OUT, encoding="utf-8") as f: same = f.read() == text
		print("CastsLeftSpells.lua is", "current" if same else "NOT current: run the script")
		sys.exit(0 if same else 1)
	with open(OUT, "w", encoding="utf-8", newline="\n") as f: f.write(text)
	print("wrote", OUT)


if __name__ == "__main__":
	main()
