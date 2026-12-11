# TimbermawTracker

A movable window that tracks Timbermaw Hold reputation (faction 576, "Grumegueules" in the
French client) and, through a toggle, Barkskin Burrow (faction 2747, "Peau-d'écorce"): current
standing, turn-in items held, kills left, items still needed for Exalted. The window gets more
ornate with each standing of the faction shown. On top of it, a clicker game: furbolgs pop up on
the screen, each catch is a virtual kill, and virtual kills unlock rewards, a shop, golden events,
spells, quests and raid bosses. When the user asks for something about Timbermaw or
"Grumegueules" without naming an addon, it is here.

## Read first, by topic

This file holds what every session needs. The details are in `docs/timbermaw/` at the repository
root, one file per topic (its `README.md` lists them): read the file of the topic you touch
before changing it, and update it with the change.
- `code.md`: structure, sharing, constants, local limit, global names, saved variables, every
  slash and dev command.
- `virtual-kills.md`: pops, golden furbolgs, milestones and titles, swarms, giants, the companion
  itself, number formats, the secret. `companion.md`: its wander and rush.
- `shop.md`, `events.md` (golden events), `spells-quests.md`, `ui.md` (window, options, themes,
  styles, textures), `reputation.md` (kill count, calculation, kill cap, game values).
- `history.md`: each version and branch, why, and what was tested in game.
- RAID BOSSES (fights set off by a shop tier; not the shop item "World Boss", nor the golden `raid`
  event): `docs/raid-bosses.md`. Before any work on a raid boss, read it and tell the user what is
  still missing, as its "For the assistant" section says (the user's request, 2026-12-10).

## Status
- Released: 2.18.1 (2026-12-10). Most features since 2.4.0 were released without an in-game
  test; `history.md` says which were tested.
- Branch `feat/raid-boss-cthun` (level minor, untested in game, uncommitted until the user asks):
  the first raid boss, C'Thun at tier 9, and the rules every raid boss shares. Details in
  `history.md` (its first entry) and `docs/raid-bosses.md`.

## Structure (details in `code.md`)
- Split into files since 2.18.0, loaded in the `.toc`'s order, which matters: values that read
  each other at load first (`Core\Core.lua`, `Events\EventsData.lua`, `Shop\Shop.lua`,
  `Spells\Spells.lua`, `Quests\Quests.lua`, `RaidBoss\RaidBossData.lua`, `Core\Rewards.lua`), then
  the window, the companion, `UI\Window.lua` (`Refresh`), the catches, the golden events (one file
  per kind after `Events\Events.lua`), the raid bosses, the other windows, and last
  `TimbermawTracker.lua` (game events, kills, slash commands).
- Sharing: every file starts with `local ADDON_NAME, ns = ...`, makes locals of what files loaded
  BEFORE it put on `ns`, and shares at its end what others use (`ns.Refresh = Refresh`). What a
  file loaded later defines is read through `ns.X` at call time. A value replaced after load lives
  in a table field, never in a file local (`db` and `charDb` are tables that never change; the
  saved variables are copied into them at ADDON_LOADED; `ns.loaded` is false until then). No
  globals.
- A new feature out of the ordinary is a new file in its feature's folder, listed in the `.toc`
  after what it uses; data other values read at load goes with the values, before
  `Core\Rewards.lua`. A new file needs a game restart, not a `/reload`.
- LUA LIMITS: at most 200 local variables in a file (the single file had reached 184, hence the
  split) and 60 upvalues in a function. A new constant goes in its theme's table (`RUN`, `SWARM`,
  `GIANT`, `EVENTS`, `SHOP`, `SPELLS`, `QUESTS`, `RAIDBOSS`, `LAYOUT`...), a new widget or state on
  its parent frame or in a `do` block; never a top-level `local` without need.
- Global names come from the folder name (`ADDON_NAME`, `DEV_SUFFIX`, `SLASH`), so the dev copy
  `TimbermawTrackerDev` runs beside the release with its own saved variables and `/grumedev`.
  Never hard-code a global name.

## Rules of the code
- Virtual kills: `db.virtualKills` is the lifetime total, `db.spent` what the shop and losses
  took, the balance (`SHOP.Balance`) their difference. Unlocks read `db.peakKills`, the highest
  total reached, and a raid boss's tier and every tier above it wait for his badge (`Unlocked`,
  `Reached`, `Holds`): spending or losing never relocks anything. `db.spent` may be below 0 after
  a raid boss defeat: never clamp it to 0.
- Every gain goes through `AddVirtualKills` (it caps at a raid boss, announces milestones, counts
  quests and returns what it kept; show it with `GainText`); every loss through `events.Lose`
  (never more than the balance). Gains go through the shop's multipliers (`SHOP.Gain` for catches
  and hits, `SHOP.Scale` for the rest) unless the user said otherwise (shares of the balance).
- `Shows(key)` (unlocked and not hidden in the options) for anything visual, `Unlocked(key)` for
  the rest; the portrait theme through `PortraitTheme()`.
- Pops: `Busy()` and `ScheduleRun` decide when the next one comes; `StopRuns` clears everything
  on the screen; one scene at a time on the companion (`companion.scene`, `frozen` during a raid
  boss).
- Untested client APIs go in `pcall` (models, fog, sounds, music, menus).

## Rules of the user
- Texts in English, answers in French (root `CLAUDE.md`).
- The README lists no shop items, gives one short line per milestone, stops at "10T | And so
  on..." and never names the secret before it is reached; the secret is also kept out of
  `/grume rewards` and the "next reward" text until reached.
- Window styles: the user likes the color scheme per standing (`ui.md`): keep it.
- Dev commands exist only with `Dev.lua` (`DEV_MODE`) and are never listed by the help, even on
  the development machine. Their list is in `code.md`; the ones used most: `vkills <n>`,
  `bank <n>`, `shop set <key> <level>`, `shop reset`, `event <kind> [cursed]`,
  `furbolg [golden|swarm|goldswarm|giant]`, `mana <n>`, `quest offer|finish|reset`,
  `raidboss start|win|lose|badge on|off|size <px> <facing> <cam>`.
- The Diablo assets in `Secret\` are committed and ship in every release (the user's rule).
- Economy: run `tools/economy-sim.html` on every branch that changes prices, values, unlocks or
  how gains are made, and update the page in the same commit when a rule changes (root
  `CLAUDE.md`, "Economy simulation").

## Ideas not done yet
- Track Ceremonial Mastic once its reputation is known.
- Make the logo look more like a furbolg (longer snout, mane), if the user asks.
