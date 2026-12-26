# Glowey's Essentials

A standalone addon for WoW: Forever that integrates with Daylight UI when it's installed: small combat and play aids, each one switched on or off on its own.

- **Healer Mana:** your group's healers and the mana each has left, working in a fight too.
- **Combat Timer:** how long you've been fighting, and how long the last fight took.
- **Combat Alert:** "+ Combat" and "- Combat" in the middle of the screen as fights start and end.
- **Pet Reminder:** for hunters and warlocks, a warning while your pet is missing or set to passive.
- **Seal Reminder:** for paladins, "Seal Missing" while you have no seal up.
- **Cursor Cooldowns:** your taunt's and dispels' cooldowns beside the mouse pointer while they cool down, and the abilities you pick shown there while they're ready to cast.
- **Enemy Nearby:** the enemy players seen near you lately, who of them targets you and who is in reach, click to target, with a Kill on Sight list and an alert when one of them shows up.
- **Secondary Stats:** the stats that matter for how you play (melee, ranged, caster, healer, tank, or your own pick of six) in a small box docked to the minimap, the damage meters or the chat that folds away with a tab (or free, windowless if you like), live in a fight.
- **Buff Manners:** one click (or one key) to buff a player who buffed you, your target, your group or a passer-by missing your buff, with an optional thank-you.
- **Halo:** hold a key for a ring of your own spells, items, macros, mounts, companion pets and pet abilities at the mouse; point or scroll, let go, and it fires.
- **Casts Left:** the casts left on current mana, on each spell's button.
- **Spell Ranks:** an action button holding a lower rank than the best you know shows it, like R3.
- **Stance / Aura / Form:** your stance, form or paladin aura by name on your player frame (needs Daylight UI).
- **Nameplate Damage:** damage numbers pop off enemy nameplates as they're hit.
- **XP Bar:** an experience bar with the time to level, XP per hour and the XP from quests ready to turn in.
- **Loot Sparkles:** quest items keep their sparkle, and herbs, ore, quest objects and corpses get glints as you near them.
- **Quick Loot:** takes everything the moment the loot window opens.
- **Repair Reminder:** a warning when the most worn item you wear drops to the level you set.
- **Instance Reset Note:** tells the group which instances its leader reset, and which couldn't be.
- **Graphics Presets:** Performance, Balanced or Quality for the game's graphics settings, and back again.
- **Range Cross:** a cross or dot near the middle of the screen, green while your target is in range, red while out.
- **Marker Keys:** keys for world markers, and to focus and mark a unit.

## Requirements

- Nothing. Daylight UI is optional: without it Host.lua (GloweyLib) stands in for it, and the settings are in /glowey.

## Installing

Install it from CurseForge (or WowUp), or unzip it into `World of Warcraft\_forever_\Interface\AddOns`. Make sure it's ticked in the AddOns list on the character screen, then log in or `/reload`.

## How to use it

**On from the start,** each showing by itself when it's needed: Healer Mana, Combat Timer, Combat Alert, Pet Reminder, Seal Reminder, Cursor Cooldowns, Enemy Nearby, Secondary Stats, Buff Manners, Halo (set its key first), Quick Loot (unless another addon that does the same is enabled) and, for mages, Casts Left. The other parts are off until turned on from their page.

**Moving things:** Move Window (Window Position, on each part's page) shows samples to place; press Lock Windows when you're done. The cursor icons follow your pointer.

**Enemies nearby:** the list fills from enemy nameplates, so keep them shown (the switch on its page, or V). Click a name to target (Click to Target on its page, on by default); right-click it to add it to your Kill on Sight list, or type `/kos add Name`, `/kos remove Name`, `/kos list` (with a surname: `/kos add First Surname`). You marks an enemy targeting you, and the circle beside a name shows whether they are in reach.

**Who counts as a healer:** players the group gave the healer role (the group finder, or a leader's role check). When nobody has a role, it lists priests, druids, shamans and paladins, or nobody if you choose so.

## Settings

With Daylight UI: its options > **Plugins > Glowey's Essentials** (**Plugins > Glowey's > Essentials** on a Daylight UI before 3.0.1 with another of Glowey's addons). Without it: the Glowey's Addons window (**/glowey**). Each part has its own page with an **On** switch and its choices.

## Updates

What's new in each version is in [CHANGELOG.md](CHANGELOG.md).

## License

Copyright (c) 2026 Glowey. All rights reserved. Free to download and play with; see [LICENSE](LICENSE).

## Development

The shared code (Host.lua, Hub.lua, Update.lua, ErrorTag.lua, Guide.lua) comes from the GloweyLib repository. The packager puts it in the zip at `Libs/GloweyLib` (`.pkgmeta` externals, a pinned tag). Edit it in that repository, never here, and follow its MINOR rule (its README).
