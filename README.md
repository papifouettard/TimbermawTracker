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
across all your characters. Virtual kills unlock rewards:

| Virtual kills | Reward |
|---|---|
| 10 | Paw prints behind the running furbolg |
| 25 | Golden furbolgs, worth more |
| 50 | A furbolg head |
| 100 | A furbolg companion on your screen (drag it anywhere) |
| 200 | The Felwood theme and furbolg swarms |
| 500 | Furbolg sounds |
| 1000 | The Winterspring theme and giant furbolgs |
| 2000 | A golden statuette, and the companion comes to life |
| 5000 | The shop: upgrades and cosmetics |
| 10000 | The companion goes exploring |
| 20000 | Golden surprises: a lone golden furbolg you click sets off a random event |
| 50000 | The companion hunts furbolgs for you |
| 1M | New shop upgrades and cosmetics |
| 500M | Spells |
| 5B | Quests from your companion |
| 10T | And so on... |

Each milestone also gives a title, shown before the virtual kills line. Every reward can be
hidden in the options window, and the pops can be turned off.

From the shop on, a "Bank" line under the virtual kills shows what you have left to spend, and
for a few seconds its last gain or loss (`Bank: 10T +1B`).

Far up the tiers, raid bosses guard some milestones: once you reach one, your virtual kills stop
there and the boss comes. Beat him to open his tier and earn his badge, shown above your portrait.
Lose, and your virtual kills fall back to a lower tier, but your bank, your purchases and your
rewards stay. If you log out or reload before the fight, a button under the window lets you face
him when you are ready (the shop stays open meanwhile).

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
| `/grume reset` | Window back to the center at its default size, companion back to its place |

## Good to know

- **Your progress is safe across updates.** Virtual kills (shared by all your characters) and
  each character's kill total are saved by the game in your `WTF` folder, which updating or
  reinstalling the addon does not touch.
- **Values used (Timbermaw):** a normal furbolg kill gives 5 reputation, 5 feathers or 5 beads
  give 50, 5 Legashi Horns or 5 Blackmaw Pouches give 100 (turned in to Ekkal in Azshara).
  Named and rare furbolgs are not counted.
- **Diplomat bonus included, nothing to set.** Every reputation figure counts your Diplomat
  legacy perk (+2% reputation per rank), read by itself from your character's Legacy Tree.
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
