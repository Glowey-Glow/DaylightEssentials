# Glowey's Essentials

A plugin for Daylight UI on WoW: Forever: small combat aids in the Daylight UI look, each one switched on or off on its own.

- **Healer Mana:** your group's healers and the mana each has left, working in a fight too.
- **Combat Timer:** how long you've been fighting, and how long the last fight took.
- **Combat Alert:** "+ Combat" and "- Combat" in the middle of the screen as fights start and end.
- **Pet Reminder:** for hunters and warlocks, a warning while your pet is missing or set to passive.
- **Seal Reminder:** for paladins, "Seal Missing" while you have no seal up.
- **Cursor Cooldowns:** your taunt's and dispels' cooldowns beside the mouse pointer while they cool down, and the abilities you pick shown there while they're ready to cast.
- **Enemy Nearby:** the enemy players seen near you lately, click to target, with a Kill on Sight list and an alert when one of them shows up.
- **Secondary Stats:** the stats that matter for how you play (melee, ranged, caster, healer, tank, or your own pick of six) in a small box docked to the minimap, the damage meters or the chat that folds away with a tab (or free, windowless if you like), live in a fight.
- **Buff Manners:** one click (or one key) to buff a player who buffed you, your target, your group or a passer-by missing your buff, with an optional thank-you.
- **Halo:** hold a key for a ring of your own spells, items, macros, mounts, companion pets and pet abilities at the mouse; point or scroll, let go, and it fires.

## Requirements

- Nothing. Daylight UI is optional: without it Host.lua (GloweyLib) stands in for it, and the settings are in /glowey.

## Installing

Install it from CurseForge (or WowUp), or unzip it into `World of Warcraft\_forever_\Interface\AddOns`. Make sure it's ticked in the AddOns list on the character screen, then log in or `/reload`.

## How to use it

Everything is on from the start and shows by itself when it's needed: the healer list in a group with a healer, the timer and alert in a fight, the pet warning when your pet is missing or passive, and a cooldown icon at your pointer after you taunt or dispel.

**Moving things:** type `/dui unlock`. Samples of the healer list, timer, alerts, pet warning, enemy list and stats box (when it's set free) show so you can place them; `/dui lock` when you're done. The cursor icons follow your pointer.

**Enemies nearby:** the list fills from enemy nameplates, so keep them shown (the switch on its page, or V). Click a name to target; right-click it to add it to your Kill on Sight list, or type `/kos add Name`, `/kos remove Name`, `/kos list`.

**Who counts as a healer:** players the group gave the healer role (the group finder, or a leader's role check). When nobody has a role, it lists priests, druids, shamans and paladins, or nobody if you choose so.

## Settings

Open the Daylight UI options and go to **Plugins → Essentials**. Each part has its own page with an **On** switch and its choices.

## Updates

What's new in each version is in [CHANGELOG.md](CHANGELOG.md).

## License

Copyright (c) 2026 Glowey. All rights reserved. Free to download and play with; see [LICENSE](LICENSE).

## Development

The shared code (Host.lua, Hub.lua, Update.lua, ErrorTag.lua, Guide.lua) is GloweyLib, in its own repository (`E:\daylight\GloweyLib`). The packager puts it in the zip at `Libs/GloweyLib` (`.pkgmeta` externals, a pinned tag); for local work `Libs\GloweyLib` is a junction to that folder (`New-Item -ItemType Junction -Path Libs\GloweyLib -Target E:\daylight\GloweyLib`). Edit it there, never here, and follow its MINOR rule (its README).
