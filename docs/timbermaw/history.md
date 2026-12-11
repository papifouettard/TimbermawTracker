# TimbermawTracker: version history and per-branch notes

Newest first. The rules of a topic are in its own file (see README.md); this one tells when and why
things changed, and what was tested in game. Moved from TimbermawTracker/CLAUDE.md on 2026-12-10.

- 2.19.0 (2026-12-12; branch `feat/raid-boss-cthun`, started 2026-12-10; the fight tried in game
  by the user while it was tuned, as below; the win, the defeat and their rewards not confirmed):
  the first raid boss, C'Thun at tier 9, with the rules every raid boss shares
  (`docs/raid-bosses.md`, R1-R15 and the C'Thun sheet hold the user's decisions). Files:
  `RaidBoss\RaidBossData.lua` (`RAIDBOSS`, before `Core\Rewards.lua`: rewards read it at load),
  `RaidBoss\RaidBoss.lua` (common: `raidBoss.Cap`, `Blocks`, `Waiting`, `Approach`, the fight's
  `layer`, the player's life bar and red flash, beams, music by FileDataID with a timer chain,
  `Win`, `Lose`, the waiting button) and `RaidBoss\CThun.lua` (the fight, registered in
  `raidBoss.fights.cthun` = `Start`, `Stop`, `Hurt`), both after `Events\Boss.lua`. Unlocks now read
  `db.peakKills` (the highest lifetime total, set from `virtualKills` at load), and a boss's tier
  is reached only with his badge (`db.badges[key]`): `Holds`, `Unlocked`, `Reached` in
  `Core\Rewards.lua`. `AddVirtualKills` goes through `raidBoss.Cap` (gains stop at the next unbeaten
  boss's threshold, and none while one comes, fights or waits), announces milestones when the PEAK
  crosses them, returns what it kept; every floating gain uses `GainText` ("Denied" when nothing was
  kept). Defeat: `virtualKills` back to the `defeat` tier's threshold and `db.spent` lowered as much
  (bank untouched). While a boss blocks (`Busy`, `ScheduleRun`, `StartPop`, `events.Start`) nothing
  pops, the mana and quest offers pause, spells say "Not while a raid boss is here."; the companion
  is `frozen` (no scene, wander, rush, roar) but can be dragged, and shows even if hidden in the
  options, raised above the fight's layer, since it blocks the beams. Badges show as icons above the
  portrait (`badges` in `UI\Window.lua`). The Hell Bovine toggle became the options' "Portrait
  theme" dropdown (None / Hell Bovine / C'Thun, `db.portrait`, `PortraitTheme()`): only the picked
  theme plays its sounds (cow cries and companion voice, or C'Thun's whispers and wounds); the curse
  stays. Dev commands `raidboss start|win|lose|badge [key] on|off|size <px> <facing>`; `vkills`
  going up stops at a boss as in play, going down lowers the peak too. Unverified: NPC models
  15727/15725/15726 and their animations (wound 9/8, death 1), music FileDataIDs 53265-53267,
  `CreateLine`, `PlayMusic`/`StopMusic`, every size and place. Simulation (2026-12-10, 6 runs, main
  → branch): 10O 0.1-0.8 h later, defeats median 0 (at most 1-2 a run, at the page's guessed win
  odds `PROFILES.bossWin`): a defeat costs little since the peak keeps every unlock and purchase;
  no new alert. Rebased on 2.18.1: its `bank <n>` raises the total through `AddVirtualKills`, so
  it stops at a raid boss's threshold too (the balance is then set from the total reached).
  2026-12-11, the user's changes before any in-game test: eye tentacles die after 8 clicks (was
  5); claw tentacles show 4 shields each (was 2-4), each at a random place around the tentacle
  (was above it); C'Thun's eye beam bends and its end moves along the player's life bar, a new
  path every 5 s (`raidBoss.RunBeam`'s `path`; no block on his own model). Then, smoother beams
  (the user's): 32 segments, a 2.5 s glide, each segment a thin whiter core over a wide faint
  additive halo, breathing slowly instead of flickering (`RAIDBOSS.beam`); and C'Thun's model, cut
  by its frame, seen from 1.8 times farther (`cam`, `SetCamDistanceScale`; dev command
  `raidboss size <px> <facing> <cam>`). Then (the user's, same day): a wet sound as each tentacle
  shows (the claw tentacle's mSlimeWound files), eye tentacles one every 2 s (was 3), a beam
  smoother still (48 segments, always gliding, wider fainter halo, slower breath), `cam` 2.6. At
  2.6 C'Thun no longer showed at all (the user), so `cam` went back to 1.8. Then the model became
  NPC 15589, Eye of C'Thun: the NPC 15727 model is his holed shell (the user found it "holed") with
  no wound or death animation; `cam` 1.5, to tune. The window's C'Thun portrait keeps the shell
  (the user's choice), zoomed out a little (`EVENTS.curse.cthun.cam` 1.3). The user liked the
  eye's animation; it looked to the left, so `facing` 1.57 (a quarter turn, to check). Claw
  tentacles 20% larger (156 px), shields in a bright pulsing yellow frame (`claws.frame`). Then:
  the phase 2 eye beam never ends; in phase 1 the events start 20 s after the first beam if it
  still runs (`eye.events`); eye tentacles 10 clicks, worth 300, beam damage 2 (`eyes.damage`,
  each beam carries its own `damage` now). 2026-12-12: after a game start the eye showed nothing
  (the Dev copy unchanged): the fight's models now load by creature display id (`display`: eye
  15556, claw 15789, eye tentacle 15788, Wowhead Forever) through `SetDisplayInfo`, which needs
  no creature cache (`ShowModel` falls back to the NPC without it). The eye then showed, and the
  user kept its size (340 px frame, `cam` 1.5), checked in game. But only at the fight's second
  start: the first one after a game start or a /reload still showed no eye. So `ShowModel` sets a
  display model again 1, 2 and 3 s after showing it, whatever `GetModelFileID` says (untested).
  Claw tentacles show within 600 px of the boss's center (`claws.reach`, `RandomSpot`'s `near`).
- Version 2.18.1 (2026-12-10, released at the user's request, "commit met en prod", with no
  in-game test of the command), branch `feat/dev-bank`: dev command `bank <n>` sets the shop
  balance by moving `db.spent` (the user's case: after `vkills` lowered the lifetime total below
  what was spent, the balance stayed at 0 while gains raised the total). Nothing players see.
- Version 2.18.0 (2026-12-10, released at the user's request, "push sur main", with no in-game
  test; they plan a full test soon), branch `refactor/split-files`: the split into files, plus
  the ported work of `feat/shop-tiers-5-7` (shop items of tiers 5 to 7),
  `fix/cthun-portrait-sound` (Hell Bovine toggle, option dropdowns, C'Thun fixes),
  `fix/release-models-on-loading` and `fix/caught-runner-cleanup`, all described below.
- Branch `refactor/split-files` (2026-12-10, level minor since the branches below were ported onto it, untested in game): the single
  `TimbermawTracker.lua` is split into 25 files (see "Structure"), because the golden events
  block had reached about 184 of Lua's 200 local variables. No change players see. The code was
  moved by a generator from line ranges of the old file, then fixed by hand where values are
  replaced after load (see "Sharing between files"); `events.Stop` and `events.CompanionFight`
  now go through the event files' `stops` / `fights`. Checks run here (no Lua on this machine):
  a scope analysis of every file (headless Chrome, scratchpad only) finds no name that is not a
  local of its file, a WoW API or a Lua global; every line of the old file is in a new one but
  the ones changed on purpose; the economy simulation gives the same numbers as 2.17.1 for every
  tier and profile. Older notes below that place code "after", "before" or "in a block" refer to
  the single file; the code itself is the same.
- Ported onto `refactor/split-files` on 2026-12-10 at the user's request, then their branches and
  worktrees removed: `feat/shop-tiers-5-7`, `fix/cthun-portrait-sound` (below),
  `fix/release-models-on-loading` (see "Loading screens") and `fix/caught-runner-cleanup` (the
  user saw a golden furbolg stay on the screen for good, cause not reproduced: a caught runner's
  1 s removal is now scheduled right after the catch is marked, before the gain and
  `events.Start`, and an escaping runner is hidden, `EndRun`, before `SHOP.Miss` and
  `onEscape`). Only `feat/pet-talents` was left apart, to be ported later.
- Branch `feat/shop-tiers-5-7` (2026-12-08, the user's list, untested in game; supersedes the
  older facts below on Golden Tithe, spell costs, the quest log and Giant Crush). Tier 5 (10q):
  Golden Tithe 0.5% a runner (was 1%); Scribble (`scribble`, 1Q: log of `QUESTS.max` +
  `QUESTS.scribble` = 6, `QUESTS.Max()`; the quest window lays its rewards out under the rows
  shown, `Layout`); Shamelem (`shamelem`, 5Q: mana 250, fizzle 15%, `SPELLS.shamelem`,
  `SPELLS.Max()` / `SPELLS.Fail()`). Tier 6 (10Q): Shield Wall level 2 (100Q, the user's "Improved
  Shield Wall": `boss.walled` now counts, 2 blows a fight); Giant Crush level 2 (20Q, the user's
  "Giant Blow x1.15", read as Crush's level since Giant Blow is another item: `GIANT.crush.factors`);
  Questie Installed (`questie`, 50Q: offers every 7 min, `QUESTS.Delay()`); Call of the Elder
  (`elder`, 1s, on Ancestral Call only, the user's pick: 10% one more Totem of Greed at a random
  spot, and 50% half the cost back, fizzled or not (assistant's reading), `SPELLS.elder`). Several
  totems may stand at once (the user's rule, 2026-12-08): the player's own stays
  `db.spells.totem`, moved by a new cast; the Elder's go to the list `db.spells.elder`, never
  moved, each with its 30 min; `SPELLS.Totems()` lists them all, one frame each (`TotemFrame`
  pool), and `SPELLS.Greed` multiplies by the factor once per totem in reach, so totems stack
  where they overlap (x100 for two, x10000 with Totem of Greeeed; the user's rule, 2026-12-08); Beefy Raiders (`beefy`, 5s: raiders +2 hits, 2% of
  kills drop a quest item at the easy quests' odds, the user's 1% then 2%, `QUESTS.Drop`). The
  user's Arcane Intellect (mana 300, 500Q) was dropped by them for a later tier. Tier 7 (10s): T2.5
  (`t25`, 50s, needs Crushing Blow: cleave radius x2, each raider a blow touches dies at once 5%,
  cleave and Companion Frenzy blows included); Ultimate Combo (`ultimate`, 200s, after Giga: 6
  stacks; the user's "UltraCombo", renamed since Ultra Combo exists); Giant Burst (`giantburst`,
  100s: giants 5 s longer, on top of Crush's); Decursive (`decursive`, 1S: +15 mana a cursed event,
  `SPELLS.Decurse` from `events.Play`, mana up to 300); Swarm Frenzy level 4 (100s: x1.30 still,
  swarms 19 s); Swarmageddon (`aggedon`, 5S: all-golden swarms twice as rare, the giant's odds
  unchanged; each of their catches, the companion's too, is worth 1% of the balance INSTEAD of
  its value, the user's pick, through `run.share` like a cursed chain). Spell costs: Ancestral
  Call 60, Wake the Giant 30 (swapped, the user's). Tier 6+ reward texts list the tier's own items
  (the tier loop reads `unlocks`). Simulation (20 runs a profile, main → branch): no change before
  10Q; from 10S every tier is shorter, all bought at 177 h good (313), 253 h regular (423), 422 h
  average (625), 408 h casual (609); the stretch 10S → 10O falls to 1-5 h (13-21 h). Removing one
  item at a time: Questie + Scribble about a third of the gain, Beefy Raiders a fifth (both through
  the quest multiplier), Ultimate Combo, Frenzy 4 and Swarmageddon about 5% each: the tier-7 swarm
  boosts multiply. New alerts: one swarm worth a whole stretch for the average profile at 10s and
  10S (60% of runs); Shamelem, Beefy, Call of the Elder (not modelled: the page casts no Ancestral
  Call), Swarmageddon (5S, past its tier's width) and Decursive bought late. The page models
  Scribble and Questie by assumption (`ASSUME.scribbleQph`, offers-bound players).
- Branch `fix/cthun-portrait-sound` (2026-12-07, untested in game, not released): the user found
  C'Thun's portrait too close, so `EVENTS.curse.cthun.zoom` is 0 (whole model; tune with the dev
  command `cthun <npc> <zoom>`), and did not hear `CThunDeathIsClose` on reaching tier 7. The
  sound only plays from `AddVirtualKills`, which the dev command `vkills` bypassed: going up, it
  now goes through `AddVirtualKills(amount, dev)` (`dev`: no quest counts those kills), so every
  milestone crossed prints its message and plays its sound as in play. Whether the user had
  crossed it in play is not known; if so, a `/reload` instead of a restart after the new .ogg
  files would also leave it silent. Then, the user's further requests on the same branch, so its
  level became `minor`: `CThunWoundA-C.ogg` are 20% louder (they could not be heard; re-encoded
  by the assistant with Python soundfile through uv, gain 1.2, a few samples clipped since their
  peaks were near full scale); a silithid killed in a cursed raid plays its own death, sound kit
  718 (`EVENTS.curse.raid.death`, mSilithidWaspDeathA, the Vekniss Soldier's on Wowhead Forever),
  where the Hell Bovine's cow covered it; a `TOGGLES` entry `bovine` (reward `secret`, listed in
  the options only once the secret is reached, `secret = true`) turns the whole Hell Bovine theme
  off: cow cries, its portrait and the companion's voice (`Shows("bovine")` instead of
  `Unlocked("secret")`; the user's choice); and the options' radio buttons (window theme, each
  cosmetic look) became dropdowns (`Choice`, the client's `WowStyle1DropdownTemplate` menu API,
  unverified on this client).
- Version 2.17.1 (2026-12-08, released at the user's request, "push en prod", with no in-game
  test), branch `fix/lucky-find-values`: Lucky Find has one level, 10q, the bonus 7.5% (was 10% /
  15% for 10q / 10Q); a saved level 2 is refunded (10Q) at load, through `SHOP.retired`, which
  now also refunds levels taken out of an item still in the shop. Simulated against 2.17.0: tier
  times within noise, two new jackpot alerts at 33% of runs (average swarm 10s → 10S, casual chain
  10N → 10D).
- Version 2.17.0 (2026-12-07, released at the user's request, "tu peux mettre en prod"), branch
  `feat/cursed-events`, as described just below: cursed golden events and C'Thun at tier 7.
- Branch `feat/cursed-events` (2026-12-06, the user's design, released as 2.17.0):
  C'Thun's curse at tier 7 (`EVENTS.curse`). The tribute ("chance maudite", the user's name) takes
  10% (was 5%). From tier 7 a chain, boss or raid set off by a lone golden furbolg is cursed one
  time in 4 / 3 / 5 (`events.Start` rolls it, `events.Play`'s `cursed`, `events.cursed`; Ancestral
  Call never curses, the assistant's reading), the golden furbolg looking the same. Shares of the
  balance, no multiplier, ADDED to the usual gains and losses (the user's answer): cursed chain
  (red sparkles and glow on its gold runners, `SetGoldenRunner`'s `cursed`, `StartRun`'s 6th
  argument) goes on to its last runner, each one getting away -1%, each caught worth 0.5% of the
  balance INSTEAD of its usual value, with no multiplier (`run.share`, read by `CatchRunner`, which
  then skips `SHOP.Gain`, so it does not count in the combo row; the user's correction after the
  simulation; Golden Tithe still applies, the assistant's reading), the "whole golden chain"
  quest only with none missed; cursed boss (a larger spinning red aura,
  `glow.curse`, and a red fog `EVENTS.curse.fog` on its body; the user asked for a red aura, the
  normal boss already had a red glow) -2% for each shield missed (the user's pick; Shield Wall
  still blocks it), +0.5% for each sword hit; cursed raid: one raider in 4 is a silithid
  (`foe.silithid`, NPC 15229 Vekniss Soldier, unverified) stealing 1% a strike, never given back
  (the user's rule), so the flawless raid quest fails; killed, it is worth a raider. C'Thun's
  portrait (`head` as NPC 15727 at the Bovine's size, zoom 1, both unverified; dev command
  `cthun <npc> <zoom>`) takes the Hell Bovine's frame from tier 7 (the user's "the frame of the
  Hell Bovine"). Sounds (the user's files, `CThun*.ogg` at the addon's root): `CThunDeathIsClose`
  when tier 7 is reached, and every 20th furbolg killed from then on (catches, the companion's
  too, raiders; not giant hits nor silithids; session count) one of `CThunWoundA-C` instead of the
  usual sound (`PlayCatchSound(kill)`). Dev command `event <kind> cursed`. Simulation (main →
  branch): with the cursed chain still paying its usual value on top, it was a jackpot for the
  average profile (it never stops, so its last runners, x3^12 with Chain of Love, came far more
  often), hence the user's correction. After it: 10S later (regular +4.6 h, average +12 h, casual
  +7 h), the rest 0-5% later; new alerts, swarms make 71-77% of the average profile's gains in
  several stretches past 10aM, and one swarm is worth a whole stretch for the casual profile in a
  third of the runs (10aT, 10aQ, 10bq stretches): the cursed events drain the balance, so swarms
  weigh more.
- Version 2.16.0 (2026-12-06, tested in game by the user, released at their request, "ok testé,
  met en prod"), branch `feat/bank-total`: from the shop
  (5000), the virtual kills line ends with a second line "Bank: <balance>" (`SHOP.BankLine`,
  the shop balance, read as the user's "banque" since losses only lower it), followed for
  `SHOP.bank.show` (3) seconds by its last change in green "+N" or red "-N". `ApplyRewards`
  compares the balance with the last one it saw (`SHOP.bank.last`), so every change counts:
  catches, hits, losses, the raid refund (one change with the kill, as its floating text), and
  purchases too (the assistant's choice, nothing excludes them). Only the last change shows, not
  a sum. Changes made while the window is hidden show once it is back.
- Version 2.15.0 (2026-12-06, released at the user's request, "tu peux mettre en prod", with no
  in-game test reported), branch `feat/tier-titles`: the user's titles for
  shop tiers 4 (10T) to 28, the same six ranks per group (`TITLES`, before `REWARDS`; set on the
  `tier<n>` entries after the tier loop): Timbermaw Divine <rank> (4-9, Secret God color
  e6cc80), Timbermaw Godly <rank> (10-15, same color, shining), Ultimate <rank> (16-21, rainbow),
  Ultimate God of <rank> (22-27, rainbow, shining), Ultimate God Among Gods (28, rainbow, shining,
  waving). The user wrote "Gost", then confirmed "Gods". Effects are per
  letter color codes in the virtual kills line (`TITLES.Text`), redrawn every 0.05 s by
  `virtualText.fx` while an animated title shows: shine = a white band sweeping the title every
  3 s; wave = the rainbow hues flowing along the title under a ripple of light (the letters do
  not move: the title is inline in a wrapping line). Chat texts get the still colors.
- Version 2.14.0 (2026-12-06, released at the user's request, "push en prod", with no in-game
  test reported), branch `feat/shop-tiers-28`:
  tiers 21 (10aD) to 28 (10bS), same rules as tiers 6 to 20 (`SHOP.tiers.to` 28); Pure Gold
  50T, 250T, 1q, 5q, 25q, 100q, 500q, 2.5Q; Combo up to x31, Well Fed up to x5e25 (5bO).
  README (the user's rule, same day): the rewards table gives one short line per milestone (what
  makes the difference: "Spells" at 500M, "Quests" at 5B, golden surprises at 20000 without the
  list of events) and stops at "10T | And so on...", so later tiers are not spoiled.
  Also brought in (the user's ask): the uncommitted work of `fix/diplomat-auto-only` (a session
  of 2026-12-06, never committed): the Diplomat rank is only read from the Legacy Tree, no rank
  set by hand any more; `/grume diplo` is left out of the help and the README, kept as an
  unlisted check (see Calculation), a saved `db.diplo` is cleared at load, and the README says
  the Diplomat bonus is counted by itself.
- Version 2.13.0 (2026-12-06, released at the user's request, "pousse en prod", with no in-game
  test reported), branch `feat/shop-tiers-20` (the user's list):
  tier 5 gets Combo level 7 (x8, 500q) and cheaper Well Fed 13-15 (50q/500q/5Q, was
  1Q/10Q/100Q); tiers 6 (10Q) to 20 (10aN), one every x1000, each with a Pure Gold level, three
  Well Fed levels and a Combo level, see "Shop tiers 6 to 20" below. Simulation (assistant, the
  user's request, headless Chrome, sim3's model with World Boss x10, scratchpad only): tiers do
  NOT get longer: from 10S (P8) each tier takes about the same time, 12-14 h good, 16-18 h regular,
  21-25 h average or casual (P5 and P6 only 3-12 h); 10aN at 165 h good, 235 h regular, 370 h
  average. The quest multiplier compounds (x1e14-1e18 at P20) and sets the pace: without the shares
  of the balance (bonus, Golden Tithe) times barely change; with quests frozen from 10q, P7 takes
  61 h (regular) and P9 is never reached, since a tier's items give about x10-15 for a x1000 step.
  The user wants features next that tune that time. Also on this branch (the user's, 2026-12-06):
  the Tribute golden event from tier 7 (`EVENTS.tribute`, `starters.tribute`): a fifth event in
  `events.Start`, played `EVENTS.tribute.odds` (40%) of the time whether the raid can play or not,
  the others sharing the rest evenly: 15% each, 20% each without the raid, 25% each before tier 7
  (the user's, same day; as likely as the others at first, then 40% among weights that gave it 47%
  without the raid, which the user refused), taking 5% of the balance with no multiplier nor boost
  (through `Lose`, so `db.spent` grows and nothing relocks), a red "Tribute! -N" and the furbolg
  cry; tier 7's reward text warns of it. A new theme at tier 7 is planned by the user for another
  session, the tribute being one of its effects. Assistant's defaults, unanswered: the name,
  sound and text; Ancestral Call does not offer it; "Witness every event" does not ask for it (its
  `Mark` now counts only `QUESTS.allNames` keys, else the tribute would have counted). Simulated:
  10aN reached 3-6% later (good 165 → 170 h, regular 235 → 248 h, average 372 → 381 h, casual
  unchanged), per tier within noise: tiers unlock on the lifetime total, which a loss never
  lowers, so the tribute only slows the bonus, Golden Tithe and shop buys. At 40% (24 runs each):
  10aN 6-7% later for good (168 → 179 h) and regular (236 → 248 h), 1-2% for average and casual;
  the stretch 10s → 10S takes 30-50% longer (regular 13 → 19.6 h, average 21.5 → 30.4 h), the
  later tiers stay flat (the simulation always has the raid, so the fixed 40% changes nothing in
  it). The dev command `event tribute` plays it.
- Version 2.12.0 (2026-12-06, released at the user's request, "publie, j'avais déjà test"; the Dev slot still held `feat/shop-tiers` when they asked, so this code's own in-game test is unconfirmed), branch `feat/shop-tier-rework`: the
  user's tier 4 and 5 changes, see "Shop tiers 4 and 5" below. At 10T Innervation and Combo x7;
  at 10q Shield Wall, Well Fed 13-15 and Dense Swarm (the 10Q tier is gone); Golden Tithe 1% a
  runner; Spoils of War, Plunder and Golden Instinct removed, refunded at load. The user dropped
  a golden AQ40 raider they had asked for in the same list. A progression simulation (assistant,
  headless Chrome, scratchpad only), redone with players who miss (the user's remark: swarm clicks
  60-80% accurate, a boss fight with no shield missed 0.6-12% of the time): 10q at about 13 h of
  play for a good player, 27 h regular, 79 h casual, and every 10q item bought within 20 min to
  2 h after it (T5 has no life of its own). From 10T the World Boss makes 50-65% of a good
  player's gains, 15-30% of a regular's, about 1% of a casual's, whose gains come from raids
  (60-85%); World Boss x3 instead of x10 slows nothing. Past the last item, the bonus (a share of
  a balance nothing is left to spend) makes 60-80% of the gains. Applied at the user's yes: T5
  prices Combo x7 50q (was 5q), Pure Gold 1000 100q (20q), Shield Wall 100q (10q), Well Fed 13-15
  1Q/10Q/100Q (5q/20q/100q), Dense Swarm 10Q (1Q), Lucky Find 2 10Q (1Q); T5 then lasts about
  3 h good, 9 h regular, 14 h casual. Proposed, not applied: a 10q item with many levels as a
  lasting sink. A 10T item making quests twice as frequent was dropped: the quest multiplier,
  already x90 for a casual player, reached x1850. The user finds the average player still
  overrated; a trace of 10T to 10q with the applied prices: regular player 1.2-6 h (median 4.4 h),
  an "average" profile (swarm 1.2 clicks/s at 60%, raid 1.5 clicks/s, half the swords, 55% of the
  shields) 6.5-17 h (median 10 h, 10T at 75 h of play). What carries it: the combo multiplier at a
  gain is x7776 (Combo x6, 5 stacks) for the regular, x625 for the average, on top of Well Fed,
  and a few jackpot raids (AQ20 ramp, AQ40 crits, totem) give up to 1e16-8e16 at once, a whole
  tier. Unverified sim assumptions: the companion catches 80% of the lone runners the player
  misses (so the combo rarely breaks), raid kills per second. AQ20's ramp at 1.05 instead of 1.1
  (asked by the user, simulated; they kept 1.1): 10T to 10q 4.4 → 5.3 h regular, 10.9 → 13.2 h
  average; the raids' share of 10T-10q 66 → 44% (regular) and 79 → 69% (average), the best raid
  of the stretch 8e16 → 7.5e15 (regular); swarms make up most of the difference.
- Version 2.11.0 (2026-12-06, released at the user's request, "met en prod", after testing it by
  hand in the Dev slot; Giant Crush's crash was fixed during that test), branch `feat/shop-tiers`: Swarm Frenzy level 3 x1.30 for 1T, no longer making swarms longer (was x1.35 and 3 s for 200B); 1B tier gets Combo x5
  (10B), Thicc Paws (100B), Giant Crush (500B), AQ20 (500B); new 10T tier (`tier4`) and 10q tier
  (`tier5`), see "Shop tiers 4 and 5" below. A progression simulation (assistant, headless Chrome,
  not in the repository) gave about 8 h of active play to 10T and 30-60 min more to 10q: the
  swarms (Frenzy) make 92-100% of the gains from 1M on; the user was told. Also on this branch
  (user, 2026-12-06): the companion's rush catches the golden runners of a swarm too; lone golden
  ones and the chain's stay the player's, but during Companion Frenzy (unchanged).
- Version 2.10.0 (2026-12-06, tested in game by the user with the dev commands, released at
  their request, "pousse en prod"), branch `feat/quests`: companion quests at 5B, 28 quests
  giving Timbermaw Feathers and Golden Beads that multiply every gain (see "Quests" below).
- Version 2.9.0 (2026-12-06, released at the user's request, "push", with no in-game test
  reported), branch `feat/spells`: spells at 500M, a mana bar up to 200 (+1 every 2 minutes),
  six spells that fizzle 1 time in 5 (see "Spells" below).
- Version 2.8.16 (2026-12-05, tested in game by the user after the rebase on 2.8.15, released at
  their request, "Testé, push"), branch `fix/frenzy-price`: Swarm Frenzy level 3 costs 200B (was 5B).
- Version 2.8.15 (2026-12-05, released at the user's request, "tu peux push", with no in-game
  test reported), branch `fix/number-suffixes`: short virtual kills numbers use K (was k) and
  units up to D (10^33), then aM, aB... (see `FormatKills` below).
- Version 2.8.14 (2026-12-05, tested in game by the user, released at their request, "tu peux
  pousser"), branch `fix/companion-drag-fall`: the dragged companion plays the free fall and
  leans with the motion, then sits down where dropped (see the companion below).
- Version 2.8.13 (2026-12-05, released at the user's request, "push en prod", with no in-game
  test reported), branch `fix/loading-screen-models`: the window and the companion are hidden
  during loading screens (see "Loading screens" below), against freezes on loading screens.
- Version 2.8.12 (2026-12-05, released at the user's request, "publier sans test", with no
  in-game test reported), branch `fix/shop-tooltip-delay`: shop tooltips show after 1 s of hover,
  above the row and centered on the cursor (see the shop below).
- Version 2.8.11 (2026-12-05, released at the user's request, "vasy push", with no in-game test
  reported), branch `fix/crushing-blow-bonus`: Crushing Blow keeps x2 on every kill, unsaid in
  the shop, and gets back its x3 one kill in 4, on top of the x2 (x6 in all).
- Version 2.8.10 (2026-12-05, released at the user's request, "pousse sur la prod", with no
  in-game test of the version rebased on 2.8.9; the user gave the shop texts priority in the
  conflict), branch `fix/shop-descriptions`: shop tooltips describe only the next level that can
  be bought, in short texts, and show over the whole row (see the shop below).
- Version 2.8.9 (2026-12-05, released at the user's request, "pousse ça en prod", with no
  in-game test reported), branch `fix/upgrade-tuning`: Pure Gold level 4 worth 80 (was 60), Swarm
  Frenzy x1.2/1.25/1.35 (was 1.2/1.3/1.6), Mega-Boss gains x3 and losses x4 (both x3 before),
  Crushing Blow gives x2 on every kill (was x3 one time in 4) and costs 50M (was 15M).
- Version 2.8.8 (2026-12-05, released at the user's request, "push en prod", with no in-game
  test reported), branch `fix/swarm-frenzy-level2`: Swarm Frenzy level 2 gives x1.3 per catch
  (was x1.4) and costs 150M (was 10M).
- Version 2.8.7 (2026-12-05, released at the user's request, "push", with no in-game test
  reported; level patch, the user's "take it as a fix"), branch `fix/swarm-frenzy`: shop item
  Swarm Frenzy, three levels (see the shop below).
- Version 2.8.6 (2026-12-05, tested in game by the user), branch `fix/secret-nameplate-guid`: a
  nameplate death whose GUID is a secret value is skipped instead of raising "attempted to index
  a table that cannot be indexed with secret keys"; that death is not counted.
- Version 2.8.5 (2026-12-04, released at the user's request, "push et met en prod", with no
  in-game test reported), branch `fix/bonus-no-multiplier`: the golden `bonus` event gives 5% of
  the balance with no multiplier (neither combo nor Well Fed).
- Version 2.8.4 (2026-12-04, released at the user's request, "push en prod", with no in-game
  test reported), branch `fix/moonglade-firefly-size`: the Moonglade theme's fireflies are three
  times bigger (15-27 px), same sprite.
- Version 2.8.3 (2026-12-04, tested in game by the user), branch `fix/shop-hidden-row-price`:
  opening the shop below 1M raised "attempt to compare nil with number" in `FormatKills`, since
  `SyncWindow` filled the hidden rows too and a cosmetic with no level open has no price; hidden
  rows are no longer filled.
- Version 2.8.2 (2026-12-04, tested in game by the user), branch `fix/standing-tooltip`: the
  "Standing:" line is gone from the window; hovering the standing dial shows the faction and its
  reputation (`DescribeRep`) in a tooltip.
- Version 2.8.1 (2026-12-04, released at the user's request, "publie là", with no in-game test
  reported; not uploaded to CurseForge), branch `fix/heritage-rep-bonus`: the Diplomat rank is
  read from the character's Legacy Tree (see Calculation), `/grume diplo` alone reports it, the
  hand-set rank is only a fallback.
- Version 2.8.0 (2026-12-04, released at the user's request, "mettre en prod", with no in-game
  test reported; not uploaded to CurseForge), branch `feat/rep-table`: per-item lines (with Legashi
  Horns and Blackmaw Pouches), reputation still needed with per-item equivalents, kill cap watch,
  and Barkskin Burrow behind a faction toggle (session pace lines added, then removed at the
  user's request: no longer in the window). The user picked these from the
  assistant's research proposals (1, 2, 3 and 5; not picked: a "next step" line, one-time quest
  checklist, named furbolgs). Rebased on 2.7.0: `QUARTERMASTERS` takes its faction IDs from
  `FACTIONS`, and the Quartermasters button sits right of the toggle. Also on this branch (user's
  request): the shop's Use / In use toggle for cosmetics is gone (options window only).
- Version 2.7.0 (2026-12-04, released at the user's request after an in-game test of the
  rebased branch): the Quartermasters button under the window and its list of what Meilosh
  (Timbermaw Hold) and Dala Fairmaw (Barkskin Burrow, faction 2747) sell, unlocked items in
  white; the shop and this list share `options.NewScrollList`.
- Version 2.6.0 (2026-12-04, released at the user's request; the dev slot was taken by another
  branch before an in-game test, the user released anyway): shop cosmetics (see "Shop cosmetics"
  below): paw colors (golden runners too), catch bursts, combo counter styles, companion furs
  (NPC IDs unchecked), Golden Companion, Azshara and Moonglade themes, and a Cosmetics section in
  the options window, whose rows are now laid out on every sync.
- Version 2.5.0 (2026-12-04, released at the user's request): shop items unlocked at 1M and 1B,
  new prices for Bait, Golden Eye and Combo (see the shop below), tested in game by the user. Then,
  untested in game: the companion's rush stopped catching golden furbolgs, the Associate / Best
  Friend bonus was halved, the raid, boss and chain values changed with the raid refund, and 1M got
  Pure Gold 3-4, Bait 4, Mega-Boss, Raid Ready and Crushing Blow. A rough simulation (assistant,
  perfect player, combo always maxed) gave about 16 h of play to 1M and 40 min more to 1B: golden
  events with the full multipliers are worth about 1M each from 20000; the user released as is.
- Version 2.4.1 (2026-12-04, released at the user's request with no in-game test reported; not
  uploaded to CurseForge): shop rebalance, Heavy Combo stacks up to 2 times (was 3), Well Fed
  x2/x3/x5 (was x2/x5/x15).
- Version 2.4.0 (2026-12-04, released at the user's request; first in-game test of the boss fight
  found no sounds, the sounds added after it were not tested; not uploaded to CurseForge): golden
  events at 20000 (golden chain, raid on the companion, 5% bonus, Blackmaw Behemoth fight with
  sounds), runs in any direction.
- Version 2.3.0 (2026-12-04, released at the user's request with no in-game test reported; not
  uploaded to CurseForge, the user does it later): the companion rushes at furbolgs running within
  400 px and catches them from 50000 virtual kills (dev command `rush [speed]`, speed to tune).
- Version 2.2.0 (2026-12-03, tested in game by the user: "on est tout bon"): the companion
  wanders to a new spot every 1 to 3 minutes from 10000 virtual kills (dev command `wander`), and
  it is no longer tied to the window (own place on the screen, shown while the window is hidden).
- Version 2.1.0 (2026-12-03, released at the user's request; no in-game test was reported): the
  companion's crown removed, the upgrade shop at 5000 (combo counter, owned items hidden, scroll
  list), a title at every milestone (title-only milestones up to 500M), short virtual kills
  numbers (12.57k, 1M, 1B, 1T), the secret moved to 1B.
- Version 2.0.1 (2026-12-03, tested in game by the user): internal refactor only, constants and
  UI state grouped in tables (188 to 135 top-level locals), no change players see; README and
  LICENSE now ship in the zip.
  2.0.0 (2026-11-28, the user's numbering): options window, all-golden swarms, giant
  furbolgs (1000), companion drag, idle scenes (2000) and talk sound (5000), crown on the
  companion only, the development copy as `TimbermawTrackerDev`, model load retries at login.
  1.7.0: furbolg swarms from 200 virtual kills. 1.6.0: furbolgs pop anywhere on the
  screen, `/grume pop`, golden 1 in 6 with a sound, a gold body, a glow and gold paw prints. `dist\` also holds a 1.5.1 zip whose .toc says 1.5.0, origin unknown. CurseForge project "Timbermaw Tracker" created by the user on
  2026-11-27, with 1.3.0.
- Repository: https://github.com/papifouettard/TimbermawTracker (public, its own repository
  since 2026-11-27), not wow-Add-Ons any more: see "Publishing" in the root CLAUDE.md.
- In game (user's screenshot, 2026-11-27, at 2003 virtual kills): the companion with its crown,
  the statuette by the dial, the head, the legend title and the snow all show. The virtual kills
  line overflowed the window (it was 270 wide plus the head's indent), hence the wider default and
  the resize grip. Second screenshot: the grip works, the overflow is gone, but the 16-pixel head
  could hardly be seen (now `LAYOUT.headSize` 28, centered on its line) and resizing only added empty
  space, so the user asked for a responsive resize.
- Window size: text `LAYOUT.width` (300) by default, or `db.width` set with the resize grip in the
  bottom right corner (`LAYOUT.widthBounds` 260-520). Responsive (the assistant's choice, asked by
  the user): `LayoutText` scales the window font (`textFont`, GameFontHighlightSmall + 1 pixel at
  the default width) and the head with the width, so lines wrap the same at any size; the height
  always fits the text (a dragged height is not kept). While the grip is dragged (`grip.sizing`) the
  text follows live and Refresh leaves the size alone. Dial, ornaments and models do not scale.
  `/grume reset` also clears the size. Untested in game.
- Virtual kills not fully tested in game. In game (user, 2026-11-28): at game start the unlocked
  companion often did not show until a `/reload`. Cause: `ShowModel` called `SetCreature` once,
  on ADDON_LOADED, before the creature was in the client cache, and never again (runners did not
  suffer, they set it on every run). Fix, untested in game: `ShowModel` retries `SetCreature` every
  second while the model is shown with no model file (`GetModelFileID`, or `OnModelLoaded`'s
  `loaded` flag on a client without it), 30 times at most. Unconfirmed: `RUN.facingRight`, the `ANIM` IDs on the furbolg model (sit 97
  may not exist), `OnModelLoaded`, the table form of `SetLight`, the textures `star4` and
  `UI-Group-LeaderIcon`, all sizes and offsets. Sound kit IDs come from the "Sounds" tab of a
  Wowhead NPC page and are checked in game with `/run PlaySound(id)`: `SOUNDS.cry` 357 was
  chosen by the user in game. The secret reward sounds are files (see below).
- Never tested in game so far. Unconfirmed: the Interface number (16001), the dragon crop and
  badge position, the laurel and sprig positions, `SetPortraitToTexture` with an icon file ID,
  whether a login can trigger one spurious gain flash, whether the kill total counts (12.0 may
  hide unit data in combat), and the furbolg NPC IDs on Forever.
- Tested in game by the user on 2026-11-27: the window shows, with the French client's standing
  names; the combat log was refused.
