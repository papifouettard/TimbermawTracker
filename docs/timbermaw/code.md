# TimbermawTracker: code structure in detail

Moved from TimbermawTracker/CLAUDE.md on 2026-12-10 (see README.md). The short version is in
TimbermawTracker/CLAUDE.md.

## Economy simulation, structure, sharing, global names, saved variables
- `tools/economy-sim.html` plays whole games of the virtual kills economy and flags design flaws;
  run it on every branch that changes the economy (root `CLAUDE.md`, "Economy simulation"). It
  reads prices, values and constants from this addon's Lua, but its rules mirror the code by hand:
  a change to how gains are made (catch, swarm, giant, golden events, combo, Well Fed, spells,
  quests) or a new shop effect updates the page in the same commit. The older simulations quoted
  in Status (scratchpad only) are not comparable with it.
- Since `refactor/split-files` (2026-12-10, the user's request: "a feature out of the ordinary
  makes a new file") the code is in several files, loaded in the `.toc`'s order, which matters:
  `Core\Core.lua` (constants, saved variables, number formats, `Print`, `options` table), the
  values that read each other at load (`Events\EventsData.lua` EVENTS, `Shop\Shop.lua` SHOP and
  its rules, `Spells\Spells.lua`, `Quests\Quests.lua`, `Core\Rewards.lua` TITLES, REWARDS,
  THEMES, the shop tiers built at load, `Unlocked`, `Shows`), `Core\Reputation.lua`, the window
  (`UI\Frame.lua`, `UI\Models.lua`), `Companion\Companion.lua`, `UI\Window.lua` (`Refresh`), the
  catches (`Catch\Runners.lua`, `Companion\Rush.lua`, `Catch\Giant.lua`, `Catch\Swarm.lua` with
  `StartPop`), the golden events (`Events\Events.lua`, then one file per kind: `Chain.lua`,
  `Raid.lua`, `Boss.lua`), the windows (`UI\Options.lua`, `UI\Quartermasters.lua`,
  `Shop\ShopWindow.lua`, `Spells\SpellsWindow.lua`, `Quests\QuestsWindow.lua`) and last
  `TimbermawTracker.lua` (game events, kills, slash commands). The economy simulation reads every
  file of the `.toc`; `make-release.ps1` ships every subfolder.
- Sharing between files (the assistant's design, from the plan the user said to start): every file starts with
  `local ADDON_NAME, ns = ...` and makes locals of what it uses from files loaded before it
  (`local SHOP, db = ns.SHOP, ns.db`); a file shares at its end what other files use
  (`ns.Refresh = Refresh`; an event file's helpers on `events`: `events.Float`...). No globals.
  A file reads what a file loaded AFTER it defines through `ns` when called (`ns.Unlocked`,
  `ns.QUESTS`... in `Shop\Shop.lua`, `ns.StartPop` in `Catch\Runners.lua`): its locals are
  made at load, when that file has not run yet. A value that is REPLACED after load never goes in
  a file local (each file would keep the old one): it lives in a table field instead. Hence
  `db` and `charDb` are two tables made in `Core\Core.lua` that never change: at ADDON_LOADED the
  saved tables' fields are copied into them and the saved variables' globals then name them, so
  the game saves them; `ns.loaded` (false until then) replaced the old `if not db` checks. Also
  `frame.style` (was `currentStyle`), `frame.preview` (`previewStanding`), `runners.swarm`
  (`swarm`), `runners.timer` (`runTimer`).
- Golden events: each kind is its own file and registers in `events.starters[kind]` (plays it),
  `events.stops` (what `events.Stop` clears) and `events.fights` (what Companion Frenzy does in
  it, `events.CompanionFight`). A new event or boss is a new file after `Events\Events.lua`, plus
  its line in the `.toc`; a new kind is also added to `events.Start`'s draw.
- New feature: data that other values read at load (a shop item reading its constants) goes with
  the values, before `Core\Rewards.lua`; the rest in a file of its own, in its feature's folder,
  placed in the `.toc` after what it uses. A new file in the `.toc` needs a game restart, not a
  `/reload`, to be loaded.
- Constants (`Core\Core.lua`): game values (`FACTIONS`, one entry per faction, and `FACTION_KEYS`, the toggle
  order), standing thresholds in absolute reputation (`THRESHOLDS`,
  1 = Hated ... 8 = Exalted), `CAPS` for the kill cap, `STYLES` per standing, then constants
  grouped in tables by theme: `TEXTURES`, `DRAGON` (texture, crop, size, portrait), `RUN`,
  `COMPANION`, `GOLDEN`, `PAW`, `SWARM`, `GIANT`, `SOUNDS`, `SECRET`, `BOVINE`, and `LAYOUT`
  (window width, head size) before the window.
- LOCAL VARIABLE LIMIT: Lua 5.1 compiles a file as one function, which may hold at most 200
  local variables; past that the file does not load and the addon is gone. Each file has its own
  limit since the split into files: at the split the fullest file, `UI\Window.lua`, had 66 (its
  imports included); the single file had reached about 184 inside the golden events block (its
  own locals added to the 140 above it). The single file had
  188 at 2.0.0; grouping constants in tables (2026-11-28, the user's choice, untested in game)
  brought it to 161, then hanging UI pieces and state on the frame they belong to (same day,
  untested in game) to 135: `dial.text`, `dial.bar`, `dial.bar.bg`, `badge.portrait`,
  `badge.dragon`, `flash.anim`, `glow.anim`, `themeLight.anim` (`NewLight` returns the texture
  with its `anim`), `killsText.anim`, `textFont.path/.size/.flags`, `statue.glow`,
  `companion.scene` / `.lastIdle` (the playing scene, the last idle kind),
  `COMPANION.facing`, `fall.particles` / `.style`, `paws.index`, `grip.sizing`, `bovine.loaded`
  (the flipbook's other locals sit in a `do ... end` block, which frees them for the rest of the
  file). Rules: a new constant goes in its theme's table, a new widget or state on its parent
  frame or in a `do` block; never a new top-level `local` without need. A function may also
  use at most 60 outer locals (upvalues); the slash command handler and `Refresh` use about 34.
- Global names come from the folder name (`ADDON_NAME`, `DEV_SUFFIX`, `SLASH`), so the
  development copy installed as `TimbermawTrackerDev` by the deploy-addon skill runs beside the
  user's release: frames `<folder>Frame`, font `<folder>TextFont`, saved variables `<folder>DB` and
  `<folder>CharDB`, slash commands `/grume` + suffix and `/timbermaw` + suffix (`/grumedev`),
  chat prefix "Timbermaw Tracker Dev:". Never hard-code one of those names (2026-11-28).
- Saved variables `TimbermawTrackerDB` (account): `faction` (the `FACTIONS` key shown), `killCaps` (per faction: `seen`, `gain`, `assumed`, `rep`, see the kill cap),
  `shown`, `point` (window position), `width` (text width, nil = default; a `height` from an
  earlier build is ignored),
  `virtualKills`, `pop` (furbolgs pop up, default true), `theme` (nil or a `THEMES` key),
  `companionAt` (companion place on the screen { x, y }, nil = computed from the window; an old
  `companion` key, the offset from the window used until 2026-12-03, is converted once then cleared), `spent`, `shop`, `showOwned` and `looks` (see the shop), `mana`, `manaTime` and `spells` (see the spells), `quests` (see the quests: `active`, `items`, `wait`, `offered`), `hidden` (set of `TOGGLES` keys and
  `fall`, turned off in the options window). `TimbermawTrackerCharDB` (per character): `kills`
  (Timbermaw) and `barkskinKills` (each faction's `killsKey`).

## Slash commands, player and dev
- Slash commands `/grume` and `/timbermaw`: no argument toggles the window; `cap`,
  `rewards`, `options`, `shop`, `spells`, `quests`, `pop [on|off]`, `theme felwood|winterspring|off`, `reset`. Dev mode only, and not listed by the help (user's choice): `preview <standing>|off`
  (shows a standing's style and flashes), `furbolg [golden|swarm|goldswarm|giant]` (a run, a swarm or a giant now, even before it is unlocked), `idle walk|float|swim|emote|sleep|flag` (that
  companion scene now, once the companion shows, even before the scenes are unlocked), `fog <near> <far>`
  (golden run with that gold fog), `flag <x> <y> <delay>` (places and times the flag, plays the scene, session only),
  `shop reset` (refunds the shop), `shop set <key> <level>` (an item's level for free), `bank <n>` (sets the shop balance by moving `db.spent`, keeping the levels bought; a balance above the lifetime total raises it first, as `vkills` does), `wander` (the companion walks to a new spot now), `event chain|raid|bonus|boss [cursed]`
  (that golden event now, cursed by C'Thun with `cursed`), `cthun <npc> <zoom>` (C'Thun's portrait for the session), `bosssound attack|blow|wound|come|block|bleed|miss <id>` (boss fight sound, session only), `rush [speed]`
  (the companion rushes at furbolgs from now on, session only, at that speed), `fur <npc>|off`
  (the companion as that NPC for the session, to pick the shop's furs), `anim <id>` (plays that
  animation on the companion for 10 s and says whether the model has it), `tilt <factor> <max>`
  (the drag's lean for the session; a negative factor leans the other way), `mana <n>` (the
  spells' mana), `quest offer|finish|reset|sim <n>` (the companion offers a quest now; every quest in the log
  is done now; empty log and no item; n random quests done at once, the items they gave counted in
  chat and kept), `questsound accept|done|abandon <id>` (a quest sound for the session), `vkills <n>` (going up stops at a raid boss as in play; going down lowers the peak too), `bank <n>` (the shop balance, by moving `db.spent`), `raidboss start [key]|win|lose|badge [key] on|off|size <px> <facing> <cam>` (a raid boss fight now, ended so, his badge, C'Thun's model for the session), `capseen <standing>|off`
  (sets the kill cap seen for the faction shown).
