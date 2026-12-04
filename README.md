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

A small window, movable and resizable, with:

- **Your standing** with Timbermaw Hold and your progress in it, on a dial at the top.
- **Your Deadwood Headdress Feathers and Winterfall Spirit Beads**, in your bags and bank: how
  many turn-ins they make and the standing you reach by handing them in.
- **Furbolg kills left** before kills stop giving reputation.
- **Furbolgs killed** by this character since the addon was installed, kills after the
  reputation cap included.
- **Feathers or beads still needed** for Exalted.

The **Quartermasters** button under the window lists what the furbolg quartermasters sell, Meilosh
for Timbermaw Hold and Dala Fairmaw for Barkskin Burrow, with the standing each item needs: what
your standing already unlocks in white, the rest greyed. Hover an item for its tooltip.

The window shimmers on every Timbermaw gain, and the kills line blinks when it goes down. It gets
more ornate as you climb: a green border at Friendly, laurels at Honored, a silver dragon at
Revered and a gold one at Exalted.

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
| 20000 | Golden surprises: each lone golden furbolg you click sets off a random event. A chain of 9 more golden furbolgs, each worth 1.9 times the one before, running any way (the first one that gets away ends it); a raid of furbolgs on your companion for 15 seconds, stealing from your balance on every blow until you beat them (3 clicks each, 350 virtual kills each, and what it stole comes back); a bonus of 5% of your balance; or a boss fight for 20 seconds: click the shield on its left to block its blows, the sword on its right to strike it for 2300. Shop multipliers apply to every gain and every loss, and losses never go below 0 nor take a reward away |
| 50000 | The companion hunts: it rushes at any furbolg running near it and catches it for you, but the fastest ones get away, and golden ones are left to you |
| 1M | New upgrades in the shop: a stronger combo, bigger feasts, richer golden furbolgs, better bait, stronger golden events (boss, raids) and a faster, farther-reaching companion; new cosmetics too, among them the Azshara theme |

Each milestone also gives a title, shown before the virtual kills line. Every reward can be
hidden in the options window, and the pops can be turned off.

## Commands

| Command | Effect |
|---|---|
| `/grume` or `/timbermaw` | Show or hide the window (drag it to move it, drag its bottom right corner to resize it) |
| `/grume options` | Options window (also the gear in the window's top right corner): furbolg pops, window theme, which rewards show, which cosmetics bought in the shop are on |
| `/grume rewards` | Your virtual kills and the rewards unlocked |
| `/grume shop` | The shop, from 5000 virtual kills (also the coin button next to the gear) |
| `/grume pop`, `/grume pop on`, `/grume pop off` | Toggle, turn on or turn off the furbolg pops |
| `/grume theme felwood`, `winterspring` or `off` | Window theme, once unlocked (themes bought in the shop work too) |
| `/grume cap honored` or `/grume cap revered` | Standing at which kills stop giving reputation (default: Revered) |
| `/grume diplo 0-5` | Your Diplomat legacy perk rank (+2% reputation per rank) |
| `/grume reset` | Window back to the center at its default size, companion back to its place |

## Good to know

- **Your progress is safe across updates.** Virtual kills (shared by all your characters) and
  each character's kill total are saved by the game in your `WTF` folder, which updating or
  reinstalling the addon does not touch.
- **Values used:** a normal furbolg kill gives 5 reputation, 5 feathers or 5 beads give 50. Named
  and rare furbolgs are not counted.
- **Reputation cap:** kills are counted until Revered by default. Some sources say they stop at
  Honored on WoW Forever: if kills no longer give you reputation at Honored, use
  `/grume cap honored`.
- **Not tracked yet:** Severed Legashi Horns and Blackmaw Pouches.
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
