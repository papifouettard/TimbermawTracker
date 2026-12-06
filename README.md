# Timbermaw Tracker

A World of Warcraft: Forever addon that tells you how far you are from Exalted with
**Timbermaw Hold**, and turns the grind into a little game: furbolgs pop up on your screen, and
catching them unlocks cosmetic rewards.

## Download

- **CurseForge**: [Timbermaw Tracker](https://legacy.curseforge.com/wow/addons/timbermaw-tracker),
  also in the CurseForge app with the game version set to *Forever*.
- **GitHub**: every release has its zip on the
  [Releases page](https://github.com/papifouettard/TimbermawTracker/releases).

To install by hand, unzip it and copy the `TimbermawTracker` folder into
`World of Warcraft\_forever_\Interface\AddOns\`, then restart the game.

## What it shows

A small window, movable and resizable, for two factions: **Timbermaw Hold** and **Barkskin
Burrow** (the new furbolg faction of Mount Hyjal). The button under the window switches from one
to the other. For each, the window shows:

- **Your standing** with the faction and your progress in it, on a dial at the top: hover it for
  your exact reputation.
- **Each turn-in item**, in your bags and bank, with the reputation its full turn-ins give:
  feathers, beads, Severed Legashi Horns and Blackmaw Pouches for Timbermaw, Deadwood Tribal
  Beads for Barkskin.
- **Kills left** before kills stop giving reputation. The addon watches where they stop: until it
  has seen it, the line says "(assumed)".
- **Furbolgs killed** by this character since the addon was installed, kills after the
  reputation cap included.
- **Reputation still needed** for Exalted once kills stop, and what it takes in each item.

The **Quartermasters** button under the window lists what the furbolg quartermasters sell, Meilosh
for Timbermaw Hold and Dala Fairmaw for Barkskin Burrow, with the standing each item needs: what
your standing already unlocks in white, the rest greyed. Hover an item for its tooltip.

The window shimmers on every gain of the faction shown, and the kills line blinks when it goes
down. It gets more ornate as you climb with that faction: a green border at Friendly, laurels at
Honored, a silver dragon at Revered and a gold one at Exalted.

> **Turn enemy nameplates on (Ctrl+V by default) for kills to be counted.** The addon sees a
> furbolg die through its nameplate or your target. The window reminds you when they are off.

## Virtual kills

While the window is shown, a small furbolg pops up somewhere on your screen every 15 to 50 seconds
and runs for 1 to 10 seconds. Click it before it gets away: each catch is a virtual kill, counted
across all your characters. Virtual kills unlock cosmetic rewards:

| Virtual kills | Reward |
|---|---|
| 10 | Paw prints behind the running furbolg |
| 25 | Golden furbolgs (1 in 6, with a sound when one pops up), worth 10 virtual kills |
| 50 | A furbolg head |
| 100 | A furbolg companion that lives on your screen, even with the window hidden, roaring on every Timbermaw gain (drag it anywhere) |
| 200 | The Felwood theme with falling leaves and furbolg swarms: now and then, about sixty furbolgs rush across the whole screen for 10 seconds |
| 500 | Furbolg sounds |
| 1000 | The Winterspring theme with falling snow and giant furbolgs: a furbolg as big as the window rises in front of it, and each click hits harder than the last |
| 2000 | A golden statuette. The companion comes to life: it walks around, takes naps and waves a Timbermaw flag |
| 5000 | A shop, where virtual kills are spent on upgrades and on cosmetics: colored paw prints, catch bursts, combo counter styles, companion furs and more |
| 10000 | The companion goes exploring: every 1 to 3 minutes it walks off to a new spot nearby, and stays there |
| 20000 | Golden surprises: each lone golden furbolg you click sets off a random event. A chain of 9 more golden furbolgs, each worth 1.9 times the one before, running any way (the first one that gets away ends it); a raid of furbolgs on your companion for 15 seconds, stealing from your balance on every blow until you beat them (3 clicks each, 350 virtual kills each, and what it stole comes back); a bonus of 5% of your balance, with no multiplier; or a boss fight for 20 seconds: click the shield on its left to block its blows, the sword on its right to strike it for 2300. Shop multipliers apply to every other gain and every loss, and losses never go below 0 nor take a reward away |
| 50000 | The companion hunts: it rushes at any furbolg running near it and catches it for you, but the fastest ones get away, and lone golden ones are left to you (it takes those of a swarm) |
| 1M | New upgrades in the shop: a stronger combo, bigger feasts, richer golden furbolgs, better bait, stronger golden events (boss, raids) and a faster, farther-reaching companion; new cosmetics too, among them the Azshara theme |
| 500M | Spells: mana fills up while you play (1 point every 2 minutes, up to 200, kept between sessions), and the lightning shield button next to the shop opens your spells. Wake a giant, call a golden swarm, pick the next golden event and double its rewards, plant a totem that makes catches around it worth x10, or let your companion play on its own for an hour. Every spell has a 20% chance to fizzle, unless you focus first |
| 5B | Quests: when your companion shows a "!", click it to take a quest (the first one at once, then one every 8 minutes of play after you take the last one; up to 4 at a time, and any can be abandoned). Catch furbolgs, beat raids and bosses, witness swarms and giants, cast spells, earn three times your balance... Each quest done gives a Timbermaw Feather (green +1%, blue +2.5%, purple +5%, orange +10%) or Golden Beads (+25%), and every one you own multiplies all your gains again. The scroll button next to the spells shows your quests and rewards |
| 10T | New upgrades in the shop: a longer, stronger combo, bigger feasts, longer and richer golden chains, bigger, tougher raids, a world boss, a greedier totem and faster mana |
| 10q | New upgrades in the shop: far richer golden furbolgs, a stronger combo, even bigger feasts, denser swarms, a shield that saves your world boss series once a fight, golden chains that pay a share of your balance and a bigger bonus |
| 10Q, 10s, 10S... up to 10aN | Each step of x1000 opens new shop upgrades: richer golden furbolgs, a stronger combo and bigger feasts. From 10s, a lone golden furbolg may also take a tribute of 5% of your balance |

Each milestone also gives a title, shown before the virtual kills line. Every reward can be
hidden in the options window, and the pops can be turned off.

## Commands

| Command | Effect |
|---|---|
| `/grume` or `/timbermaw` | Show or hide the window (drag it to move it, drag its bottom right corner to resize it) |
| `/grume options` | Options window (also the gear in the window's top right corner): furbolg pops, window theme, which rewards show, which cosmetics bought in the shop are on |
| `/grume rewards` | Your virtual kills and the rewards unlocked |
| `/grume shop` | The shop, from 5000 virtual kills (also the coin button next to the gear) |
| `/grume spells` | Your spells and mana, from 500M virtual kills (also the lightning shield button next to the shop's coin) |
| `/grume quests` | Your quests and their rewards, from 5B virtual kills (also the scroll button next to the spells) |
| `/grume pop`, `/grume pop on`, `/grume pop off` | Toggle, turn on or turn off the furbolg pops |
| `/grume theme felwood`, `winterspring` or `off` | Window theme, once unlocked (themes bought in the shop work too) |
| `/grume cap honored` or `/grume cap revered` | For the faction shown: standing at which kills are assumed to stop giving reputation until the addon sees it (default: Revered); what it saw is forgotten |
| `/grume diplo` | Your Diplomat legacy perk rank (+2% reputation per rank), read from your character's Legacy Tree |
| `/grume diplo 0-5` | Sets that rank by hand, used only when the Legacy Tree cannot be read |
| `/grume reset` | Window back to the center at its default size, companion back to its place |

## Good to know

- **Your progress is safe across updates.** Virtual kills (shared by all your characters) and
  each character's kill total are saved by the game in your `WTF` folder, which updating or
  reinstalling the addon does not touch.
- **Values used (Timbermaw):** a normal furbolg kill gives 5 reputation, 5 feathers or 5 beads
  give 50, 5 Legashi Horns or 5 Blackmaw Pouches give 100 (turned in to Ekkal in Azshara).
  Named and rare furbolgs are not counted.
- **Values used (Barkskin):** 8 Deadwood Tribal Beads give 150 (Brerufa, outside the burrow).
  The reputation of a kill is learned from your own kills. The quartermaster sells for beads:
  keep 40 for the Barkskin Satchel (15) and the Defender of the Barkskin (25).
- **Reputation cap:** the addon watches whether your kills still give reputation. After 3 kills
  in a row with no gain at one standing, it takes that standing as the cap.
- **Missed kills:** a furbolg that dies with no nameplate shown and not targeted is not counted.

## Compatibility

Made for the **World of Warcraft: Forever** client (1.60.x). The addon only reads what the game
shows you: it does not use the combat log, which this client keeps from addons.

## Bugs and ideas

Open an [issue](https://github.com/papifouettard/TimbermawTracker/issues) and say which version you
use (the `## Version` line of `TimbermawTracker.toc`). For a Lua error, turn errors on with
`/console scriptErrors 1` and copy the message.

## Development

- `TimbermawTracker/` is the addon itself; `tools/` holds the PowerShell scripts that draw its
  textures and build the release zip (`make-release.ps1`).
- Versions follow `MAJOR.MINOR.PATCH`, read from the `.toc`: a fix bumps PATCH, new content or a
  new feature bumps MINOR.
- Pushing a tag `vX.Y.Z` builds the zip, publishes the GitHub release and uploads it to CurseForge
  (`.github/workflows/release.yml`).
- Commits follow [Conventional Commits](https://www.conventionalcommits.org/).
- This README is the addon's only documentation: `make-release.ps1` puts it in the release zip,
  with the `LICENSE`.

## License

All rights reserved: see [LICENSE](LICENSE). You may download and use the addon, but not copy,
modify or redistribute it without the author's permission.

---

World of Warcraft and Blizzard Entertainment are trademarks or registered trademarks of Blizzard
Entertainment, Inc. This addon is a fan project, not made or endorsed by Blizzard.
