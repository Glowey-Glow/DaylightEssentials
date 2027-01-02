# Glowey's Essentials

**Small combat and play aids for WoW: Forever, in the Daylight UI look when it's installed.** Each one has its own switch and settings page, so you only run what you want.

By Glowey. A standalone addon that **integrates with Daylight UI** when it's installed: its pages sit in Daylight UI's options window, in its look, and ride in its profiles (not part of Daylight UI itself: report its bugs here, not to Daylight UI). Without Daylight UI, its settings are in the Glowey's Addons window (**/glowey**, or Options > AddOns).

---

## New in 1.21.5
- **Show When Targeted:** since 1.21.0, Enemy Nearby marks an enemy targeting you. **Show Range** shows who is in reach, and **Click to Target** and **Show Header** can be switched off.
- **XP Bar and RestedXP:** it goes under Glowey's Docker, the new RestedXP guide window in Addon Skins 1.27.0, as under the other docked guides.
- **Healer Mana:** with Daylight UI 3.4's own healer mana list on, this one steps aside in the groups where that one shows, and its page says so.
- **Kill on Sight:** a player on the list who shows up in a fight while Enemy Nearby is full now gives the alert, once per fight.
- **XP Bar:** turned on in the middle of a session, it counts XP from then on, so the XP per hour is no longer too high.
- **Loot Sparkles:** with Pause the Interact Key on, the key no longer stays paused when an NPC window was still open as a fight ended.
- **Secondary Stats:** turned off or on in a fight, the box no longer stays folded or hidden after it.
- **Daylight UI 3.2:** since 1.21.2, its Undo button no longer switches Daylight UI's own XP bar, combat text or quest item sparkles off for good after a change to XP Bar, Nameplate Damage or Loot Sparkles.

---

## What's in it

### Healer Mana
Your group's healers and the mana each has left, with class icon, name in class color and mana in percent (yellow when low, red when nearly out). It keeps working in a fight, when the game hides other players' mana from addons. Healers are the players given the healer role; with no roles set, it lists priests, druids, shamans and paladins (or nobody, if you prefer). A healer's line glows red below 20% mana. The box widens to fit long names, so nothing is cut off. **While a healer drinks**, their line becomes their mana bar, filling as they drink, with "Drinking" on it; a dead or offline healer's line is grayed out with "Dead" or "Offline".

### Combat Timer
How long you've been fighting, and the last fight's length for a few seconds after. Tenths of a Second and the window behind it are your choice.

### Combat Alert
"+ Combat" as a fight starts and "- Combat" as it ends, in the middle of the screen. Other words, a sound and the size are your choice.
- **More Lines** (each off until turned on): **No Target** (a fight with nothing targeted), **Group Member Died** and **Aggro** (a mob attacks you in a group while you don't have the Tank role).

### Pet Reminder
For hunters and warlocks: "No Pet" or "Pet Is Passive" until it's sorted. Quiet while you're mounted, flying, dead, resting in a town (your choice) or under Demonic Sacrifice. Its sample shows on every character in test mode, so you can place it from anyone. It glows while it shows.
- **Pet Taunt Autocast** (off until turned on): warns when the pet's taunt autocast is wrong for the place (on in dungeons and raids, off when solo outside), with a button under it that sets it out of a fight: **Turn Autocast On** or **Turn Autocast Off**. Its key, **Fix Taunt Autocast**, can be set on the page or in Key Bindings.

### Casts Left
Casts left on current mana, on the button of each attack, heal, control and defense spell, combat totems and the healers' dispels included: in the warning color at **Warn At (Casts)**, a red 0 when there isn't mana for one. **On Halo**, **On the Cooldown Manager** and a larger **Main Spell** line too. In cat or bear form the numbers hide until a form with mana. Off until turned on from its page; mages: on from the start. Warriors and rogues don't see the page.

### Spell Ranks
An action button holding a lower rank than the best you know shows R and the rank, like R3. Every class. Off until turned on from its page.

### Seal Reminder
For paladins: "Seal Missing" while you have no seal up, in the same gentle pulse as the Pet Reminder. Quiet while you're mounted, flying, dead or resting in a town (your choice), and it can wait for a fight (Only in a Fight). In a fight the game hides your buffs from addons, so there it goes by whether Judgement can be used.

### Cursor Cooldowns
- Your taunt and dispel cooldowns as small icons beside the mouse pointer while they cool down, with the game's own sweep and countdown.
- **Ready at the Cursor:** pick up to six abilities, and their icons show in a line beside the pointer while each is ready to cast (off cooldown and usable now). Choose the side (top left through left, 8 spots) and the icon size (24 px to start). Picks are kept per class. An icon glows for a moment as it becomes ready. With Stay Up While Cooling Down (on to start), an ability you cast stays in the line, grayed, with its time left, until it's ready again.

### Enemy Nearby
- A small list of enemy players seen near you lately: level and name in class color, newest at the top. Names fade while unseen and leave after a minute (your choice).
- **Click a name to target that player** (**Click to Target**, on by default). In a fight the list keeps its order, and players seen during it are added below.
- **Who targets you and who is in reach** (both on by default): **Show When Targeted** marks an enemy targeting you with You; **Show Range** puts a circle beside each name, a green dot in reach, a red ring out of reach, gray when the player can't be attacked or is out of sight, or the game can't tell.
- **Choose a Name** and **Target the Top Name** keys; with a controller, D-pad steps the names, A targets, Y opens the row's menu.
- **Kill on Sight:** right-click a name for Essentials' menu, or use `/kos add Name`, `/kos remove Name`, `/kos list` (with a surname: `/kos add First Surname`). Shared by all your characters, and marked in red.
- The alert glows while it's up, red for Kill on Sight.
- **Alerts:** a line mid-screen and a sound when someone on your Kill on Sight list shows up, and, if you like, when any new enemy does.
- **Windowless** leaves off the window behind the list. The words Enemies Nearby above the names stay unless **Show Header** (on by default) is off. The list rests in battlegrounds and dungeons unless you ask otherwise.
- It sees players through nameplates, your target, focus and mouseover, so keep enemy nameplates shown (the switch is on its page).
- **Rare Creatures** (off until turned on): rare and rare elite creatures join the list, with an alert; click to target.

### Secondary Stats
- A small box of the stats that matter for how you play: attack power, crit, hit and haste for melee; ranged stats for hunters; spell power, spell crit and mana regen for casters and healers; armor, defense, dodge, parry and block for tanks. **Auto** picks by your group role or your class.
- **Custom:** pick up to six stats of your own, resistances included, in your order.
- Crit, haste, armor, dodge and the like stay live in a fight; stats the game gives in parts keep their numbers from before it, dimmed (your choice).
- **Hit turns green** (**Green at Hit Cap**) when it's enough to never miss your current target, matching the game's Hit Chance tooltip (5% melee and 4% spells at your level, 8% and 17% against raid bosses).
- **Dock it** flush against the minimap (the default), the damage meters or Daylight UI's chat, at the corner you pick. It slides out of that edge and back in from a fold tab, like Daylight UI's damage meter. By the minimap it slides Daylight UI's buffs aside at a top corner and its debuffs at a bottom one; by the damage meters it steps out of the threat meter's way as your group grows; docked, it fades with what it's docked to (**Fade With Its Dock**). Or set it free anywhere.
- **Windowless** (just the text) docked or free. Per-stat name colors (crit gold, hit blue, haste green...), your class color or plain; a heavier outline and a text shadow you can size; one list or one line.
- **Fold Away in Combat:** docked, it folds when a fight starts and comes back after.
- **Whisper windows:** it steps aside while a whisper conversation is open, and comes back when it closes.

### Buff Manners
- One prompt offering the buff you can give to whoever needs it most: **a player who just buffed you**, then your target, your group (checked again at a ready check), then players right beside you (friends and guildmates first).
- **Click it or press its key** (Key Bindings > AddOns > Glowey's Essentials) and the buff goes out; your own target comes back to you. Nothing is ever cast by itself, and it hides in a fight.
- Mages give Arcane Intellect; priests Fortitude (Divine Spirit and Shadow Protection are choices); druids Mark of the Wild (and Thorns for tanks); paladins Kings first or Wisdom or Might by class, never over a blessing of their own; warlocks Unending Breath while swimming.
- **Thanks:** a /thank and/or a line in say or a whisper ("Thanks for the buff!", "Thank you, Name!", "Much appreciated!" or your own with `/manners line`). For a class with no buffs to give, or a player who already has yours, the prompt still shows who buffed you and offers the thank-you on its own. Only buffs cast on you that last 30 minutes or more count, not shorter ones or auras that are there while someone is near (paladin auras, Trueshot Aura). Buffs to Thank For has a switch for each group buff to always or never thank for it, and the Buff list (or /manners thank, nothank) does the same for any other.
- Skips PvP-flagged players while you aren't flagged, and can be quiet in towns, dungeons and raids. Right-click a row for **Not Now** or **Never Offer** (or press the **Never Offer** key); **Choose a Row** steps the rows with a controller; `/manners never Name`, `/manners allow Name`, `/manners list`.
- **With Daylight UI's Missing Buffs:** you're asked once which reminds you of your own missing buffs (Daylight UI's Missing Buffs, Rebuff Me, or both); change it under Class Buffs > Missing Self Buffs.
- The idea comes from Manners by fpsacha.

### Halo
- **Hold a key and your own spells, items, macros, mounts and pets open in a Halo around the cursor.** Point at one or scroll to it, then let go to use it. Let go in the middle to close it without using anything. Works in a fight.
- **Its own key:** **Set Key** on its page takes the next key or mouse button you press, without touching your key bindings (or bind it under Key Bindings).
- **Up to four Halos:** the base Halo, plus a **Shift, Alt and Ctrl Halo**. Hold the modifier with Halo's key to open that one. Each has its own slots, **its own color** (rim, highlight and label) and **a label** of up to 16 letters.
- Fill the slots by dragging spells, items, macros, **mounts, companion pets and your pet's abilities and commands** onto them in **Edit Halos** (a tab per Halo, or `/halo edit`), or click a slot to choose from a list.
- Choose the shape (circle or arc), the number of slots (2 to 12), the Halo's size, the icon size and where it opens (around the cursor or the screen's center).

### Stance / Aura / Form
- **Your stance, form or paladin aura by name** on your player frame ("Battle Stance", "Bear Form", "Devotion Aura"). Off until turned on from its page; set its position, size and nudges right there. Needs Daylight UI.
- **Shaman weapon imbues:** Rockbiter, Flametongue, Frostbrand or Windfury Weapon, both hands when they differ.
- **Always readable:** white with a dark outline, like Daylight UI's own texts, on any health bar color.

### Nameplate Damage
- **Damage numbers pop off enemy nameplates** as they're hit, in Daylight UI's font, colored by school (fire orange, frost blue...), crits bigger with a quick pop, misses, dodges and parries as words.
- **Spell icons:** the spell's icon left or right of each number, at the size you pick. The game doesn't say which spell landed a hit, so it's worked out from your own and your pet's casts: right nearly always, a guess now and then.
- **On You:** damage taken and healing received in the same look, left and right of the screen's middle or on your player frame, with a minus or plus. They keep showing in a group.
- **Quieter off your target:** numbers on other enemies are smaller and fainter, or show on your target only.
- **Motion:** Fountain, Rise, Fall or Rainfall, set apart for hits, crits and misses, each starting above, below, left or right of the plate; how long they stay, their height, size, and short (1.2K) or full numbers.
- **See and place it:** a live preview on its page shows a nameplate with numbers coming off it as you change the settings; in Design mode, drag where the numbers start.
- **Turn Off Daylight UI's Combat Text:** all of Daylight UI's combat text (damage numbers and the scrolling text around you) switches off while it's on, so no hit shows twice, and comes back as it was when it's off.
- **Only yours and your pet's:** the game gives addons no combat log on Forever, only each hit on a nameplate without who struck it. Alone, that's yours and your pet's; in a group the nameplate numbers pause and the game's own damage numbers show instead, which are only yours and your pet's. Off until turned on from its page.

### XP Bar
- **An experience bar with the numbers you level by:** your level and percent on the bar, with the XP from quests ready to turn in and rested XP right after the fill, in Daylight UI's own XP bar colors.
- **Under it, each on its own switch:** time to level at your rate, XP per hour, XP per kill over the last hour, kills to level, the quests ready to turn in (their XP and where the bar goes when you do), your whole quest log's XP, rested XP and this session's totals. Hover it for everything at once, including the time to level after turning in your quests.
- **Docked under the quest tracker:** as wide as the minimap panel when the tracker hangs under it, following the tracker as it grows and moves, and under RestedXP's guide when that's docked there. Or **Free**, anywhere you move it, with or without its window (Windowless).
- **Minimal Mode:** just the bar; with the mouse on it, the box opens with the details, no tooltip.
- **Fades with the UI:** out and back with the quest tracker, by the tracker's fade choices (free, with Daylight UI's XP bar's).
- **Replace Other XP Bars:** Daylight UI's XP bar (or the game's) steps aside while it shows, and comes back at the level cap, where this one hides. Off until turned on from its page.
- **Party XP** (off until turned on): party members who run Essentials with it on share their level and XP: a mark on the bar for each one at your level, and all of them in its hover. Sent to the party only (never a raid), and taken only from the member it's about.

### Loot Sparkles
- **Quest items keep their sparkle:** the game's own loot sparkle is set again whenever a graphics preset turns it off. **Outline Off Too** also turns off the game's Outline Mode: the outlines around quest objectives and what you point at.
- **Sparkle What's Near:** herbs, ore veins, quest objects, corpses with loot, corpses to skin and lockboxes to pick get glints as you near them, in a color per kind (Color Strength keeps them seen on snow and sand), gray while you can't use them yet. **Only Known Professions** keeps herbs, ore and skinning to the professions you know.
- **Safe Self-Cast:** pauses the interact key in a fight (or near other units too), so a spell cast with no target can't land on what it picked.
- **Plays well with others:** while Daylight UI's Show Quest Item Sparkles is on, Daylight UI keeps quest sparkles (**Who Keeps Quest Sparkles** picks Daylight UI or Essentials); while Forever Loot Sparkles - Herbs & Ores is loaded, the glints wait. Every game setting it changes is put back when it's off.
- **Objective Line** (off until turned on): a quest object's count, like 3/8, under its sparkle.
- Off until turned on from its page.

### Quick Loot
With Auto Loot on (or its key held), everything is taken the moment the loot window opens, instead of one slot after another. What won't fit stays in the window. **On from the start**, unless Daylight UI's Quality of Life, Polestar, Leatrix Plus, Speedy AutoLoot, AutoLootPlus or Faster Loot is enabled for that character: then it starts off, so two addons never take the same loot.

---

### Repair Reminder
"Repair: 18%" pulses in the middle of the screen when the most worn item you wear drops to Warn At (25% to start). Never in a fight, at a merchant, while dead or on a flight; Mute in Towns and Inns, a sound and the size are your choice. Off until turned on from its page.

### Instance Reset Note
After the group leader resets instances, one party or raid line names them all, plus any that couldn't be reset and why (players inside, someone offline, someone zoning in). Off until turned on from its page.

### Graphics Presets
Performance, Balanced or Quality for the game's graphics quality settings, with a Now > Preset table on the page. Nothing changes until **Apply Preset**; **Put Back** restores each setting as it was. Raids and battlegrounds get the next lighter preset. Out of a fight only, no restart. Nameplate, camera and Daylight UI's settings are never touched. Off until turned on from its page.

### Range Cross
A cross or dot near the middle of the screen: green while your target is in range of a class spell (Auto, or pick one), red while out. Hide While in Range, Only in a Fight, shape, size and both colors are your choice. The spell should sit on a shown action bar; on a hidden bar alone, it updates on a target change or when you start or stop moving. Off until turned on from its page.

### Marker Keys
Keys for **Next World Marker** (drops world markers at the pointer, in the order you set), **Clear World Markers** and **Focus and Mark** (focus and mark the unit under the pointer, else your target). Set each key on its page or in Key Bindings; they work in a fight. Off until turned on from its page.

## How to use it

- **On from the start** (each shows itself when needed): Healer Mana, Combat Timer, Combat Alert, Pet Reminder, Seal Reminder, Cursor Cooldowns, Enemy Nearby, Secondary Stats, Buff Manners, Halo (set its key first), Quick Loot (see above), and Casts Left for mages.
- **Off from the start**, each turned on from its page: Casts Left (other classes), Spell Ranks, Stance / Aura / Form, Nameplate Damage, XP Bar, Loot Sparkles, Repair Reminder, Instance Reset Note, Graphics Presets, Range Cross and Marker Keys.
- **Move things:** **Move Window** (Window Position, on each part's page) shows samples to place; press **Lock Windows** when you're done. `/dui test` shows them too.
- **Settings:** with Daylight UI, its options > **Plugins > Glowey's Essentials**, one page per part (on Daylight UI before 3.0.1 with two or more of Glowey's addons: **Plugins > Glowey's > Essentials**). Without it, the Glowey's Addons window (**/glowey**).
- **Key bindings:** Key Bindings > AddOns > Glowey's Essentials (Buff Manners, Enemy Nearby, Secondary Stats, Halo, Marker Keys and Pet Reminder).
- **What's New:** under Help on Essentials' first options page.
- **Newer Version Alert** (Updates, on from the start): tells your guild and group which version you run, and says once in chat when another player has a newer one. Off: nothing is sent or heard.
- **Put Everything Back:** under Help on Essentials' first options page, gives back everything Essentials has taken over from Daylight UI or the game.

---

*Copyright (c) 2026 Glowey. All rights reserved. Free to download and play with.*
