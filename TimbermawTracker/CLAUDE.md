# TimbermawTracker

A movable window that tracks Timbermaw Hold reputation (faction 576, "Grumegueules" in the
French client) and, through a toggle, Barkskin Burrow (faction 2747, "Peau-d'écorce"): current
standing, turn-in items held, kills left, items still needed for Exalted. The
window gets more ornate with each standing of the faction shown.
When the user asks for something about Timbermaw or "Grumegueules" without naming an addon,
it is here.

RAID BOSSES (fights set off by a shop tier; not the shop item "World Boss", nor the golden `raid`
event): their rules, open questions, checklist and one sheet per boss are in
`docs/raid-bosses.md` at the repository root. Before any work on a raid boss, read it and tell
the user what is still missing, as its
"For the assistant" section says (the user's request, 2026-12-10).

## Status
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

## Economy simulation
- `tools/economy-sim.html` plays whole games of the virtual kills economy and flags design flaws;
  run it on every branch that changes the economy (root `CLAUDE.md`, "Economy simulation"). It
  reads prices, values and constants from this addon's Lua, but its rules mirror the code by hand:
  a change to how gains are made (catch, swarm, giant, golden events, combo, Well Fed, spells,
  quests) or a new shop effect updates the page in the same commit. The older simulations quoted
  in Status (scratchpad only) are not comparable with it.

## Structure (files)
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
- `GetCurrentRep()` reads `C_Reputation.GetFactionDataByID`, falling back to
  `GetFactionInfoByID`. `Progress(rep)` gives standing, earned and size of the standing.
- `BuildText(rep, style)` returns three texts (above the kills line, the kills line, below it;
  no "Standing:" line since 2026-12-04, user's request: the dial's tooltip shows `DescribeRep`):
  the kills line is its own FontString so it can blink.
- `Refresh()` runs on ADDON_LOADED, PLAYER_ENTERING_WORLD, UPDATE_FACTION, BAG_UPDATE and
  PLAYERBANKSLOTS_CHANGED. A reputation higher than the last one seen calls `Flash()`: golden
  shimmer on the window, and the kills line blinks green while kills still give reputation.
- Loading screens (2026-12-05, branch `fix/loading-screen-models`, untested in game): from
  LOADING_SCREEN_ENABLED to LOADING_SCREEN_DISABLED (both registered in pcall) the window and the
  companion are hidden (`frame.loading`, which `Refresh` checks before showing the companion), so
  no PlayerModel of the addon is drawn, animated or loaded and every OnUpdate pauses (all hang on
  the window or the companion); at the end the window takes `db.shown` again and `Refresh` shows
  the companion, its creature set anew. Why: three players with the addon froze on loading
  screens (hearthstone, instance entrance) with the game window flickering, two without it did
  not; the client stayed alive (Alt+F4 saved the variables cleanly) and logged no Lua error. The
  addon's always-shown, always-animated 3D models are the suspect, not proven. Timers
  (`C_Timer`) still run meanwhile: a pop due then shows its runner frozen until the window is back.
  From `fix/release-models-on-loading` (2026-12-06, uncommitted until ported onto the split files
  on 2026-12-10, untested in game): the loading screen also
  empties every model (`frame.models`, filled by `NewModel`; `ClearModel` in pcall); at its end
  each model still shown gets its creature again through `ShowModel` and its gold fog
  (`model.golden`, set by `SetGoldenRunner`). Why: the user's freeze of 2026-12-06 was logged in
  `Logs\gx.log`: on a loading screen the DX12 client failed to create render targets
  ("AllocDescriptors Failed", "RTV view create failed") with VRAM at 46%, then looped on
  restarting its graphics device (80 times in 70 s). Up to about 130 runner models stay alive
  after a dense swarm (pooled, never freed). The addon's part is unproven; DX11 is tested apart.
- `ApplyStyle(style)` runs only when the style changes (backdrop, colors, ornaments, glow).
- Decorations live on the `decor` child frame, above the border: the standing dial (plaque
  centered on the top edge, standing name and progress bar; it takes the mouse and a left drag
  on it moves the window, the user's wish of 2026-11-28, untested in game), the sprig (bottom center), the two
  laurels (sides, the right one mirrored) and the dragon badge (top right: round portrait with
  the feather icon inside the cropped target-frame dragon).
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
- Faction toggle (2026-12-04, the user's wish, untested in game; two tabs at first, merged into
  one toggle at the user's request the same day): `tabs.button`, a `UIPanelButtonTemplate` button
  18 px under the window, right edge 2 px left of center, "Show <tab>" naming the faction a click
  shows (`tabs.Next`, the next `FACTION_KEYS` entry, cycling). The Quartermasters button sits
  right of it (left edge 2 px right of center, it was centered in 2.7.0), and the combo counter
  44 px under the window, below both (it hung under the Quartermasters button). A click sets
  `db.faction` and clears `currentStyle` so `ApplyStyle` runs again (the badge shows the
  faction's first item). Everything in the window
  follows the faction shown: title, items, kills, style by its standing. `Refresh` watches every
  faction (gains for `killCap`), but only the one shown flashes and makes the
  companion roar. Virtual kills and rewards are shared.
- Options window (2026-11-28, the user's request: a window of its own, not the game's options
  panel; untested in game): `/grume options` or the gear in the window's top right corner
  (`INV_Misc_Gear_01`; user's choice, it was bottom left first; from Revered it sits left of the
  dragon badge, `options.PlaceGear` called by `ApplyStyle`; unverified placement) toggles it, Escape closes it (`UISpecialFrames`).
  Sections: Furbolgs (pops, `db.pop`), Window theme (a dropdown None/Felwood/Winterspring, locked ones
  disabled with "unlocks at N"; the shop themes Azshara and Moonglade listed only once bought;
  "Falling leaves, snow or fireflies", `db.hidden.fall`), Rewards shown (one
  box per `TOGGLES` entry: paws, head (the Hell Bovine too), title, companion, giant (2026-11-28,
  user's request: unchecked, no giant pops; the dev command still forces one), statuette;
  locked until their reward), Cosmetics (2026-12-04, the user's wish: per look a small heading,
  a dropdown of "None" and each item owned, then the Golden Companion checkbox; a look shows once one
  of its items is owned, the section once any is, so nothing unbought is named; same effect as
  the shop's Use buttons until they were removed, through `SHOP.SetLook`). Since then the window's rows are laid out on
  every `options.Sync` (`entries`, `Layout`: `Section`, `Gap` and `Control` take a `visible`
  function) and its height fits what shows. Hiding a reward never locks it. Visual checks use `Shows(key)`
  (unlocked and not hidden); `Unlocked` stays for what is not a visual. `options` is one table
  (`SetPop`, `SetTheme`, `Sync`, `Toggle`, `window`): the slash commands `pop` and `theme` go
  through the same setters, and `Sync` (also called by `Refresh`) keeps the controls in line.
  Check boxes are the stock `UICheckButtonTemplate` with their own labels (`Control`); choices of one among several are dropdowns (`Choice`, since 2026-12-07, the user wanted no more radio buttons).
  Saved variables live in `WTF\`, outside `Interface\AddOns\`: an addon cannot write any other
  file, and this is why an update or a reinstall keeps them.
- Kill total (2026-11-27): the user wanted kills counted after the reputation cap, so not from
  reputation gains. Killing blows from the combat log were tried first: the client refused the
  event (in game). Now `UNIT_HEALTH` on any unit (target, focus, nameplates): a unit that is
  dead, not `UnitIsTapDenied` (credit goes to the player or their group) and whose NPC ID (6th
  field of the creature GUID) is in a faction's `mobs` counts once for that faction (`charDb[killsKey]`) (`countedDeaths` by GUID, session
  only). Missed: furbolgs dying with no nameplate shown and not targeted. Counted wrongly: an
  untapped furbolg killed by an NPC in view. Kills before 1.4.0 are lost.
  In game (2026-12-04, 2.8.5): `UnitGUID("nameplate1")` sometimes returned a secret value, and
  indexing `countedDeaths` with it raised "attempted to index a table that cannot be indexed with
  secret keys". A GUID for which `issecretvalue` is true is skipped: that death is not counted.
  In game (2026-11-27): the first test counted nothing; kills were counted once enemy
  nameplates were on, so the window shows a red reminder while `nameplateShowEnemies` is off
  (refreshed on CVAR_UPDATE).
  Timbermaw's `mobs` hold the 13 normal Deadwood/Winterfall IDs from warcraft.wiki.gg; named furbolgs
  are not counted.
- Virtual kills (2026-11-27, the user's design): while the window is shown, a furbolg model
  (`runner`, a PlayerModel of NPC 7153) pops up every `RUN.delay` (15-50 s, user change, timer
  started after the previous run ends) and runs for `RUN.time` (1-10 s), random direction.
  Since 2026-11-27 (user's wish) it pops anywhere on the screen: a random height and a random
  horizontal stretch of `RUN.distance` (360 px, about the old crossing below the window, so the
  speed is unchanged; the window width no longer changes it) kept on screen. It stays a child of
  the window (hidden with it) but is anchored to UIParent, and so are the paw prints. While it is
  over another frame (action bars...) it takes the clicks there. `/grume pop [on|off]` (`db.pop`,
  default on, account-wide) stops or brings back the pops; `ScheduleRun` does nothing while off,
  the dev `furbolg` command still forces a run. Untested in game. A left click
  counts one in `db.virtualKills` (account-wide), plays the death animation and a rising "+1".
  Hiding the window stops runs (`StopRuns`). `REWARDS` lists the milestones by key; whether
  one is unlocked is derived from the count (`Unlocked(key)`), never stored; a milestone counts
  when crossed, since a golden furbolg adds `GOLDEN.kills` (10). User's milestones: 10 paw
  prints, 25 golden furbolg (`GOLDEN.odds`: 1 in 6 at random since 2026-11-27, was 1 in 20;
  `GOLDEN.sound` 3175 plays when it pops up, both the user's choice; the model itself is golden,
  user's wish: `SetGoldenRunner` gives it a gold body (`SetGoldFog`: gold fog, `GOLD_FOG`
  near 0 far 8, a guess, tuned in game with the dev command `fog <near> <far>`, session only;
  `ClearFog` on a normal run; all unverified, in pcall), the spinning sparkle in front, a
  larger glow behind (`backGlow`, spinning and pulsing, on a frame level below the model) and
  gold paw prints (liked by the user). History in game: a gold `SetLight` on the runner (as on
  the statuette) was "not that bright", then, stronger, rejected: "it is not the light that
  must be golden" but the furbolg itself. The fog works in game and the user kept the default
  near 0 far 8, 2026-11-27), 50 head, 100 companion (`COMPANION.size` 76: 56, then 66, then 76, the user asking twice for it a little
  larger on 2026-11-28; the model frame is `COMPANION.room` (1.6) times that, with
  `SetCamDistanceScale` pulling the camera back as much (`camScale`, applied by `ApplyPose`),
  since animations were cut off in the square (user, 2026-11-28; untested since): `companion.box`
  is the old square, centered, holding the props, and clicks (`SetHitRectInsets`),
  screen clamping and `db.companionAt` keep to it (`companion.margin`); roars on rep gains; since
  2026-11-28, user's wish, untested in game: a left drag moves it (since 2026-12-05, branch
  `fix/companion-drag-fall`, user's wish, untested in game: it plays the free fall while dragged,
  `COMPANION.drag.anims`, Fall 40 else Jump 38, and sits down where dropped; it leans with the
  drag's horizontal speed, the user's "inertia", through the model's `SetRoll` in pcall, eased:
  tested in game by the user: the lean shows; `tilt` -0.001 and `maxTilt` 1 set by the user with
  the dev command `tilt` (the first, positive sign leaned the wrong way); `ease` 10 is the
  assistant's). Since 2026-12-03 (user's wish,
  untested in game) it is NOT TIED TO THE WINDOW: a child of UIParent (window's strata, level
  above `decor`), placed at `db.companionAt` (box's bottom left corner from the screen's bottom
  left), shown by `Refresh` before its early return, so it stays while the window is hidden, and
  its idle scenes and wander go on then. With no `companionAt` (first time, after `reset`, old
  saved variables), `PlaceCompanion` computes it once from the window (old `db.companion` offset or
  `COMPANION.point`, top left of the window), anchored to the window until the window has a place;
  `reset` thus puts it back by the window; from
  2000 virtual kills only (user's choice, 2026-11-28: its own `REWARDS` entry `scenes`, no title,
  beside `legend`; the drag comes with the companion at 100), every
  `COMPANION.idleDelay` (20 s) it plays an idle scene from `IDLE_SCENES`, never the same twice in
  a row: `walk` (60 px to one side and back, `GoAndBack`), `float` and `swim` (the same path
  with AnimationData 41 and 42, the user's picks in game with `anim`, 2026-11-28), `emote`
  (AnimationData 54 in place for 5 s, the user's pick, replacing 47; in place is the assistant's
  reading), `sleep`
  (SleepDown 99, the user's pick in game; Sleep 100 / EmoteSleep 71 glitched, then Death 1 + Dead 6
  was a stopgap; "z" letters drift up from its head) and `flag` (arm out, a small green flag with a gold paw, drawn from color textures and
  `Paw.tga`, waving; since 2026-11-28 it shows only from `COMPANION.flag.delay` to
  `delay + hold` into the animation, while the arm is out, at x, y from the model center: x 32,
  y -1, delay 0.7, set by the user in game with the dev command `flag <x> <y> <delay>` (which also
  prints the animation played), after finding it misplaced and showing before the arm was out). The scenes were the user's examples ("or another"); the walk distance,
  durations and flag look are the assistant's. Each scene lists AnimationData IDs by preference
  and `PickAnim` plays the first one `HasAnimation` confirms (pcall; without it, the first).
  One scene at a time: `companion.scene` (the roar of `Cheer` is a scene too, so a tick never cuts it),
  delayed steps check it with `After`. The constants are one table, `COMPANION`, and the props
  live on the model (`companion.snores`, `.flag`, `.flagWave`) because of Lua's 200 local
  variables limit (see "LOCAL VARIABLE LIMIT")),
  200 Felwood theme (falling leaves) and, as its own `REWARDS` entry with no title (key
  `swarm`), furbolg swarms (2026-11-27, the user's design, untested in game): each pop is a
  swarm 1 in `SWARM.odds` (15) at random; `SWARM.size` (55-65, "about sixty") furbolgs pop up at
  random moments during `SWARM.time` (10 s), each running `RUN.distance` in `SWARM.runTime`
  (1-3 s), golden 1 in `SWARM.goldenOdds` (10), each golden one playing `GOLDEN.sound`. One
  swarm in `SWARM.allGoldenOdds` (6) at random is all golden (2026-11-28, user's wish; untested in
  game; dev command `furbolg goldswarm` forces one). For
  this the single runner became a pool (`runners`, `GetRunner`, `NewRunnerModel`): each runner
  carries its golden effects, "+1" and burst (the last two placed on the screen, since a
  runner may be reused while its "+1" still rises), and `runner.run` is its run. Pending swarm
  pops check their swarm is still `swarm` (`StopRuns` clears it). The next pop is scheduled once
  nothing is busy (`Busy()`: timer, swarm or a runner running). `PAW.pool` went from 40 to 200
  for the swarm. 500 furbolg cry, 1000 Winterspring theme (snow) and, as its own `REWARDS` entry
  with no title (key `giant`), giant furbolgs (2026-11-28, the user's design, untested in game):
  "as often as the golden swarm", read by the assistant as one pop in `GIANT.odds` =
  `SWARM.odds * SWARM.allGoldenOdds` (90), rolled before the swarm. A model over the whole window
  (`SetAllPoints`, above `decor`, facing the player) rises out of a shadow ("shade" effect, the
  user's word. First try, two dark spinning `star4` swirls and a 1.2 s fog, was "not very
  successful", the user asked for something smoother: now `shadeIn` 2 s / `shadeOut` 1.6 s,
  smoothstep easing, the model opaque from halfway (a dark silhouette, then its colors), dark fog
  `GIANT.shade` with far going 0.5 to 200 exponentially so it clears evenly, and `GIANT.smoke`:
  8 puffs of `Smoke.tga` swelling, drifting up and fading (sin squared), half behind the model,
  half in front at lower alpha; a leaving giant's smoke finishes after it is gone), stays
  `GIANT.time` (10 s) and takes the clicks there. The Nth click of a giant gives N virtual kills up
  to `maxHit` (10), then 10 per click (the combo never resets while it is there, the assistant's
  reading); each click plays a hit animation (`PickAnim` of `GIANT.anims.hit`), `PlayCatchSound`
  (shared with the runners) and a "+N" rising from the cursor. Everything lives in the `giant`
  table (`Start`, `Stop`, `active`, `token`); `Busy()` counts it and `StopRuns` stops it;
  2000 golden statuette (+ the companion scenes above). The companion's crown (and its `crowns`
  toggle and dev command `crown`) was removed on 2026-12-03 at the user's request: the
  companion part of 2000 keeps only the scenes; a `db.hidden.crowns` left in saved variables is
  ignored. Titles (the user's list, 2026-12-03, replacing the assistant's first ones): every
  milestone but 25 has a `title` and a `color`, the last one reached shows before the virtual
  kills line (the `title` toggle unlocks at 10). Six ranks (Den Watcher, Warder, WoodBender,
  PathFinder, Champion, Chief, the user's spelling) at 10/20/50/100/200/500, each tier x100:
  "Timbermaw <rank>" green, "Timbermaw Great <rank>" blue from 1000, "Mystic" purple from 100k,
  "Legendary" orange from 10M, and "Timbermaw Secret God" at 1B (the secret). The user asked
  for the milestones with no content to be created anyway: `REWARDS` entries with a title and
  no `key` nor `text` (20, 100000 and up; 10000, 20000 and 50000 until they got the wander, the golden events and the rush), announced and listed like the others
  ("the title X"); code that looks rewards up by key skips them (`REWARD_AT`), and the title
  and the listing test `reward.kills` against `db.virtualKills`. Virtual kills numbers (counter,
  milestones, "+N", shop prices and balance) go through `FormatKills`: unchanged below 10,000,
  then a unit per power of 1000 with at most two decimals rounded up and no trailing zero
  (12568 → 12.57K, 999999 → 1M; the user's rule, "." as separator); reputation, items and real
  kills keep `Format`. Units (the user's list, 2026-12-05, branch `fix/number-suffixes`; k/M/B/T
  before): K M B T q Q s S O N D (10^33), then a letter prefix restarts the list from M, each
  letter worth 10^30: aM (10^36) ... aD (10^63), bM (10^66)... (the user's pick over aM/aB/aT,
  bM...). A relative margin of 10^-13 in the rounding up absorbs the inexact powers of 1000 past
  10^21 (10^36 shows 1aM, not 1.01aM). Untested in game; no Lua here to run it either.
  Shop at 5000 (key `shop`; 2026-12-03, the user's design, items, levels and prices;
  untested in game): `SHOP` holds the items (`key`, `name`, `text`, `prices`, `values`,
  `Describe`) and its functions (`Value`, `Balance`, `Combo`, `Gain`, `Miss`, `Next`, `Buy`, `ShowCombo`, `Sync`, `Toggle`; an item may have `requires`, another item that must be bought first).
  Currency (assistant's proposal, not objected to): `db.virtualKills` stays the lifetime total
  that unlocks rewards, `db.spent` counts what was spent, balance = their difference, so buying
  never relocks a reward; levels in `db.shop[key]`. Items: Bait (pop delay x0.9/0.8/0.7, applied
  in `ScheduleRun`), Golden Eye (single pops golden 1 in 6/5/4; swarms keep `SWARM.goldenOdds`),
  Pure Gold (golden worth 10/15/20, then 40/80 from 1M, swarms too), Heavy Paws (run time x1/1.5/2, swarms too; 1.25/1.5 at first, the user changed it),
  Swarm Frenzy (key `frenzy`, values = level 0-3; 2026-12-05, the user's design: level 1 for
  3000 from the shop on, level 2 for 150M from 1M (`upgrades`; 10M at first, the user raised it), level 3 for 200B from 1B
  (`secret`; 5B at first, the user raised it): the nth furbolg caught in a swarm is worth its base, 1 or the golden value, times
  `SWARM.frenzy.factors[level]`^n (1.2, 1.25, 1.3 on `feat/shop-tiers`, 1.35 for level 3 from 2026-12-05, user; 1.2, 1.3, 1.6 before, level 2 was 1.4 at first) rounded up, before combo and Well Fed; golden
  ones and companion catches count, the user's picks; swarm pops spread over `SWARM.time` +
  `SWARM.frenzy.extra[level]`, so 13, 16, 16 s (level 3 adds no time since `feat/shop-tiers`,
  user, 2026-12-06; 19 s before, each level's 3 s read by the assistant as on top of the one
  before); the count lives in the swarm table, `run.swarm.caught`, so it
  restarts with each swarm. 60 catches give about 340k at x1.2 (30M at x1.3, 5T at x1.6, the old levels)
  before multipliers; the user was told),
  Combo (x2/x3/x4 from the 5th catch in a row; `SHOP.streak`, session only; every catch and giant
  hit counts in the row, only a normal pop getting away breaks it, `run.event` marks swarm runners:
  the user's "events do not break the combo", the rest is the assistant's reading),
  Heavy Combo (key `stack`, 50000, needs Combo: the combo multiplier applies once more every 5
  catches in a row, up to 2 times (3 until 2026-12-04, the user changed it), so x2 gives x2/x4
  from 5/10 in a row; the user's numbers,
  one stack per 5 catches the assistant's reading). While the combo multiplier is above 1, a
  shimmering "Combo: xN" shows centered under the window (`SHOP.ShowCombo`, user's wish; place,
  color sway, breathing alpha and turning sparkle are the assistant's; the "+N" texts no longer
  carry the combo), Giant Blow
  (giant `maxHit` 10/15/20), Well Fed (all gains x2/x3/x5; x2/x5/x15 until 2026-12-04, the user
  changed it). Prices since 2026-12-04 (user's table): Bait 1000/7000/20000, Golden Eye
  2000/15000, Combo 2000/10000/25000. Milestone items (2026-12-04, the user's design, untested in
  game): an item level may need a milestone (`unlocks[n]`, a REWARDS key; `SHOP.Levels` gives the
  levels open, the row shows "level n/open"); an item with no level open is not listed at all, so
  they stay hidden until reached (user's choice; the 1B ones are the secret's anyway). At 1M
  (REWARDS key `upgrades`, added to the title-only 1M entry): Mega Combo (key `mega`, 5M, needs
  Heavy Combo, stacks up to 3 times), Well Fed levels 4-6 (x7/x9/x12 for 4M/20M/50M), Furbolg
  Associate (key `associate`, 10M: rush radius x1.5, rush and back speeds x1.75; the user asked x2
  and x2.5, then had the bonus halved after testing; "clicks twice as far" read as the radius, the
  user's pick), Pure Gold levels 3-4 (worth 40/80 for 20M/100M; 60 until 2026-12-05), Bait level 4 (x0.6 for 50M), and
  three golden events items (all the user's, 2026-12-04): Mega-Boss (`megaboss`, 10M, values = level 0-1: the boss's
  sword gain x3 and shield loss x4, `EVENTS.boss.mega`; both x3 until 2026-12-05), Raid Ready (`ready`, 20M: raid kills worth x2, raid
  `EVENTS.raid.readyTime` 10 s longer; the refund of what a raider stole is not doubled) and
  Crushing Blow (`crush`, 50M since 2026-12-05, 15M before: a click on a raider also hits every living raider whose center is
  within `EVENTS.raid.crush.radius` 60 px of the cursor, the user's pick over a 20 px edge reach;
  every raider killed gives x2, cleave kills too, a bonus the shop texts do not mention (user's
  wish), and one kill in 4 gives x3 on top of it, so x6, shown as "x3!" in gold (user, 2026-12-05,
  branch `fix/crushing-blow-bonus`; before 2.8.9: x3 one time in 4 only; 2.8.9-2.8.10: x2 only,
  a misreading of their request). At 1B (key `secret`): Ultra Combo (`ultra`, 5B, needs
  Mega, up to 4 times), Well Fed 7-9 (x15/x18/x24 for 4B/20B/50B), Best Friend (`best`, 10B,
  needs Associate, x1.5 / x1.75 again). Mega/Ultra and Associate/Best are chains (`SHOP.combo.stacks`,
  `SHOP.associate.chain`): `SHOP.Chain` takes the value of the last one bought; `SHOP.Rush(boost)`
  gives radius and speeds (400/220/120 base, so 600/385/210, then 900/674/368; the shop rounds
  them). The user dropped the assistant's
  "companion hunter" (the companion catches some escaping furbolgs) to make it the reward at
  20000; the rush at 50000 became that, and 20000 got the golden events; the cosmetics proposed
  were not picked. The shop window
  (`options.NewWindow`, shared with the options window) has one row per item and a Buy button
  with the price. Hovering a row (its Buy button included) for 1 s shows its tooltip above the
  row, centered on the cursor (2026-12-05, the user's request, branch `fix/shop-tooltip-delay`,
  untested in game; one shared `C_Timer.NewTimer`, and moving between the row and its Buy button
  neither restarts the wait nor hides the tooltip, through `IsMouseOver`), `SHOP.Text(item)`
  (2026-12-05, the user's request, branch `fix/shop-descriptions`, untested in game): an
  upgrade's `text` is a function of a value, given the next level open's value, or its own level's
  once none is left, so it describes only the level that can be bought next (the user's rule:
  "worth 15", then "worth 20" once that level is open); a click on Buy shows the new text at once.
  Short texts, the user's pick from the assistant's table; Combo, its stacks and the Associate
  chain get theirs after the `SHOP` table (they read `SHOP.combo.from` and `SHOP.DescribeRush`). An item bought to its last level leaves the list unless the "Show owned items"
  checkbox at the top is checked (`db.showOwned`), and the window keeps a fixed size with 5 rows
  in view: the rows sit in a `ScrollFrame` moved by the mouse wheel and a plain `Slider` on the
  right, shown only when rows are out of view (user's wish, 2026-12-03; 5 rows, the hand-made
  slider instead of a client scroll template, and "Everything is bought." are the assistant's).
  The coin button (`INV_Misc_Coin_01`) sits left of the gear (`options.gear`),
  shown once unlocked (`SHOP.Sync`, called by `Refresh`; the user asked for a "shop" button, the
  icon is the assistant's choice). Dev command `shop reset` refunds everything. The README only
  says a shop comes at 5000, with no item list (user's rule, 2026-12-03), and new upgrades and
  cosmetics at 1M (one line per milestone since `feat/shop-tiers-28`, see Status).
  Shop tiers 4 and 5 (2026-12-06, branch `feat/shop-tiers`, untested in game). The user's list, with
  the assistant's readings they did not answer (told as defaults, then "push it to dev"): Swarm
  Frenzy level 3 x1.30, then x1.25, then x1.30 again for 1T (see above). At 1B: Combo level 4 (x5, 10B); Thicc Paws (`thicc`, 100B, needs Heavy
  Paws, run time x3; a chain `SHOP.heavy` read through `SHOP.Chain` wherever Heavy Paws was);
  Swarm Frenzy level 3 now 1T (was 200B; 5T tried) and x1.30 with no time of its own, swarms
  staying at level 2's 16 s (the user's, 2026-12-06; x1.25 with its 3 s tried on this branch).
  Giant Crush (`giantcrush`, 150B since the user's test, 500B at first: giant 5 s longer, Nth hit worth N x 1.1^N rounded (1.15 at first, the user lowered it after a test), no cap,
  `GIANT.crush`); AQ20 (`aq20`, 200B, the user's after a test; 500B the assistant's first guess: raider kills
  x4, and the nth kill of a raid x1.1^n on top (1.05 at first) (`aq20.ramp`, `raid.kills`, the user's "1.05 more
  per monster killed", read as compounding within a raid; AQ40 adds no ramp of its own), steals x8, and past the 8 slots raiders keep coming to an outer ring (`foe.outer`, `SlotPoint`'s
  `outer`, `FreeSlot`), at most `aq20.max` 24 alive, the assistant's cap for the 3D models). At 10T
  (REWARDS key `tier4`, no title): Well Fed levels 10-12 (the user's "7-9", x30/x50/x100 for
  20T/100T/500T), Totem of Greeeed (`greeeed`, 1q; 1Q at first, the user's typo: Totem of Greed
  x100 within 800 px, `SPELLS.totem.greeeed`, read by `SPELLS.Greed`; its shop texts are set after
  `SPELLS`), Giga Combo (`giga`, 10T, needs Ultra, the user's "after Mega" read as the chain's next,
  stacks up to 5), Combo level 5 (x6, 20T) and level 6 (x7, 50q, branch `feat/shop-tier-rework`; the user's 5q raised after a simulation),
  Innervation (`innervate`, 2q, same branch: a mana point every `SPELLS.innervate` 60 s instead
  of `SPELLS.regen` 120, through `SPELLS.Regen()`; texts after `SPELLS`), Pure Gold level 5 (1000; 10q tier, 100q since `feat/shop-tier-rework` (20q the user's before, 100T then 1Q at 10T at first)), Dense Swarm (`dense`, 10Q (1Q the user's, raised after a simulation),
  at 10q since `feat/shop-tier-rework`; it was 200T then 20q at 10T, then alone in a 10Q tier,
  REWARDS key `tier6`, now gone; swarms x`SWARM.dense` 2), AQ40 (`aq40`, needs AQ20, price not given, 500T: raids 5 s
  longer, kills x4 and steals x8 again, so x16 / x64 with AQ20; twice as many raiders, the user's
  on 2026-12-06: `aq40.crowd` 2 raiders per wave and outer-ring cap `aq20.max` x2, so 48 models
  at most; Crushing Blow's lucky kills x`aq40.lucky` 10 instead of x3, the user's the same day,
  read as replacing the x3, not on top of it), World Boss (`worldboss`, needs
  Mega-Boss, 10T, the user's after a test (1q the assistant's first guess): the nth sword hit of a series x10^(n-1), `boss.hits`, a missed
  sword does not reset it, a missed shield does, the user's rule), Chain of Love (`love`, 5T, the user's, added after the first tests:
  golden chain x3 per runner instead of 1.9 and 3 more runners, 12; x2.1 and 11 at first, then
  x2.2, x2.4, x2.5;
  `EVENTS.chain.love`). At 10q (REWARDS key `tier5`): Pure Gold 5 and Dense Swarm (above), Well
  Fed 13-15 (x200/x300/x500 for 1Q/10Q/100Q, the user's levels on `feat/shop-tier-rework`, their 5q/20q/100q raised after a simulation), Shield Wall
  (`wall`, 100q (10q the user's, raised after a simulation), needs World Boss, the user's, same branch: once a fight (`boss.walled`), a shield
  missed while `boss.hits` > 0 is blocked, no loss and the series kept, shown by a Divine Shield
  bubble swelling and fading on the shield's place (`EVENTS.boss.wall`, a frame `bubble` in the
  boss block; icon `Spell_Holy_DivineIntervention` unverified on this client; once a fight rather
  than once a series was the user's pick); it does not count as the player's block for quests),
  and two of the assistant's proposals paid in a share of the balance, as the bonus (`Share` in
  the events block: the balance before the gain, x `events.boost`, no other multiplier): Golden
  Tithe (`tithe`, 20q: each chain runner caught gives 1%, the user's change on
  `feat/shop-tier-rework`; n x 0.2% for the nth before, through `run.onCatch`) and Lucky Find
  (`lucky`, 10q: the bonus 7.5%, one level since the user's `fix/lucky-find-values`, 2026-12-07;
  before, two levels 10q / 10Q giving 10% / 15%, level 2 refunded at load through `SHOP.retired`). Removed by the user on `feat/shop-tier-rework`: Spoils
  of War (50q, each sword hit 1%), Plunder (100q, each raider killed 0.25%) and Golden Instinct
  (200q, a golden swarm catch set off an event 1 in 50); a level of theirs still saved is refunded
  once at load (`SHOP.retired`, all old prices by key, the assistant's choice; an item still in the
  shop keeps its remaining levels and only the levels past them are refunded). Dev command
  `shop set <key> <level>` sets a level for free.
  Shop tiers 6 to 20 (2026-12-06, branch `feat/shop-tiers-20`, untested in game): the user gave
  tiers 6 to 9 and "so on up to tier 20". Tier n is REWARDS key `tier<n>` at 10 x 1000^n (10Q,
  10s, 10S, 10O... 10aN), no title, and opens Pure Gold worth `SHOP.tiers.gold[n - 5]` for
  100 x 1000^n, Well Fed x1 / x2.5 / x5 times 10^(n - 3) for 50 / 500 / 5000 x 1000^n, and Combo
  x(n + 3) for 500 x 1000^n (so Combo x23 and Well Fed x5e17 at tier 20). Pure Gold goes x5 a
  tier, x4 when x5 would give an uneven number (the user's rule, given for 125K -> 500K, read by
  the assistant as "more than two significant digits": 5000, 25K, 125K, 500K, 2.5M, 10M, 50M,
  250M, 1B, 5B, 25B, 100B, 500B, 2.5T, 10T). The user's "o" is the unit O (10^27). Tiers 21 to 28
  added on `feat/shop-tiers-28` (the user's ask, same rules): 10aD, 10bM, 10bB, 10bT, 10bq, 10bQ,
  10bs, 10bS; Pure Gold 50T, 250T, 1q, 5q, 25q, 100q, 500q, 2.5Q; Combo x31 at tier 28. Built at load
  by a `do` block right after `FormatKills` (levels appended to `gold`, `fed`, `combo`, entries
  appended to `REWARDS` before `REWARD_AT`); Pure Gold and Well Fed texts are set there too and
  go through `FormatKills`, since Lua writes 1e17 as "1e+17".
  Shop cosmetics (2026-12-04, the user's list, names and prices; untested in game): SHOP items
  with a `look` (`paws`, `burst`, `combo`, `fur`, `golden`, `theme`), bought once (`values` and
  `Describe` set by the loop after `SHOP.items`), listed after the upgrades under a "Cosmetics"
  heading once their tier is reached. Since 2026-12-04 (user's request, branch `feat/rep-table`)
  they are put on and taken off only in the options window's Cosmetics section: the shop's Use /
  In use toggle is gone, an owned cosmetic shows "Owned" (disabled), with "(in use)" after its
  name, and like any item bought it is listed only with "Show owned items".
  One per look at a time, in `db.looks[look]` (an item key); themes set `db.theme` instead
  (`SHOP.InUse`, `SHOP.Use` (puts on a cosmetic just bought); `SHOP.Look(look)` gives the item in use and owned, so the dev shop
  reset takes them all off). Buying one puts it on (the assistant's choice). Tiers are the user's
  "paliers", read by the assistant as the milestones: 1 = from the shop on, 2 = `upgrades` (1M),
  3 = `secret` (1B). Items: paw prints (`DropPaw`; golden runners too, the user's wish: gold
  only without a paw color) Ember 50k, Frost 150k, Shadow 20M (2), Rainbow 5B (3, each print the next hue,
  `SHOP.Hue`); catch bursts (`SHOP.Burst`, called by `CatchRunner`, so every runner caught, the
  companion's catches too, not giant hits nor raiders: 8 to 10 bits flying 28-54 px out, turning
  and fading in 0.9 s, a pool of 80 on a layer above the runners) Feathers, Beads, Coins, 100k
  each (the user's choice over one item for all three), textures `Feather.tga`, `Bead.tga` and
  the game's `UI-GoldIcon`; combo counter styles (the "Combo: xN" `OnUpdate`: color swaying
  between the style's two `colors`, or through the hues with `rainbow`; `wavy`: one FontString
  per letter riding a sine wave, the text kept transparent under them, a space getting the width
  the whole text has over its letters) Fire 100k, Frost 40M (2), Wavy Gold 150M (2), Wavy Rainbow
  20B (3); companion furs (`SHOP.DressCompanion`, called by `Refresh`: `companion.npc`, set again
  at once when shown) Winterfall 500k (NPC 7440 Winterfall Den Watcher) and Dark Deadwood 500M
  (2; the user asked for another Deadwood NPC than the companion's 7153, placeholder 7158 Deadwood
  Shaman): NEITHER ID IS CHECKED, the dev command `fur <npc>|off` tries one for the session;
  Golden Companion 50B (3): the gold fog of golden runners (`SetGoldFog`) over whichever fur is
  on (the user's rule), applied again on every refresh; themes Azshara 5M (2: dark red, falling
  autumn leaves) and Moonglade 10B (3: night blue, fireflies rising slowly and blinking: theme
  `fall` keys `rise`, `blink`, `speed`; `size` 15-27 px, three times the first 5-9, user's
  request 2026-12-04, branch `fix/moonglade-firefly-size`, same sparkle texture); `SHOP.ThemeOwned` tells a theme reached or bought. Colors,
  NPC picks, burst and wave motion are the assistant's. `/grume theme azshara|moonglade` works
  once bought, and a shop theme whose tier is not reached is not named.
  Wander at 10000 (key `wander`, with the title Timbermaw Great PathFinder; 2026-12-03, the
  user's design, untested in game): every `COMPANION.wander.delay` (60-180 s, the user's "1 to 3
  minutes"; timer chained with `C_Timer.After`, checked again after `retry` 5 s while another scene
  plays or a drag is on) the companion walks to a random spot `min` 80 to `distance` 300 pixels
  away (300 the user's, 80 the assistant's), any angle, so diagonals too, but facing left or right
  only (user's rule), at `speed` 40 px/s with the walk animations; the spot must keep its
  `COMPANION.size` square on the screen (10 random tries, else no move). It is a scene
  (`companion.scene`), and `db.companionAt` is updated on every frame, so where it stops is its new
  place, even when a roar or a drag cuts the walk short (the user's "the position reached becomes
  its new position"). `companion.Wander()` lives in a `do` block; dev command `wander` starts one
  now, even before the reward. No options toggle of its own (hiding the companion stops it).
  Rush at 50000 (key `rush`, with the title Timbermaw Great Chief; 2026-12-03, the user's design,
  untested in game): every `COMPANION.rush.tick` (0.1 s) a ticker looks for the nearest runner
  (single or swarm; not the giant; never a lone or chain golden one: user's rule, 2026-12-04,
  `run.golden`; golden swarm runners yes since `feat/shop-tiers`, user, 2026-12-06, `run.swarm`) within `radius` 400 px of the companion's box center (the
  user's number), and the companion rushes at it, homing on its center every frame at `speed`
  (220 px/s, the assistant's starting value: the user said it is to be tuned, "it may miss a
  furbolg too fast"; runners go 36-360 px/s, swarm runners 120-360, slower with Heavy Paws), facing
  left or right only, with the run animation (`anims`). Within `reach` (20 px) it catches it through
  `CatchRunner(runner, "LeftButton")`, so exactly like a click (gain, combo, sound), plays a
  `strike` animation for `strikeTime` (0.5 s), then runs back to its place at `back` (120 px/s).
  A runner that ends first (got away, caught by the player, window hidden) is given up and it runs
  back; a new runner in reach on the way back becomes its target from where it is. Going back to
  its place instead of staying where the catch happened is the assistant's reading. It is a scene
  (`scene.rush`): it cuts idle scenes (a walk scene's offset is kept, no snap) and a wander (whose
  walk stops where it was); `Cheer` does not cut it; a drag does. While it rushes, `walkX` /
  `walkY` (`walkY` added for it) are its offset from `db.companionAt`, which never moves. The code
  is a `do` block right after `StartRun` (it needs `runners` and `CatchRunner`). Dev command
  `rush [speed]` turns it on for the session even before the reward (`COMPANION.rush.forced`) and
  sets the speed. Untested assumptions: AnimationData 16/17 (`strike`), that runner and companion
  coordinates match (the runner is a child of the window, at the window's scale). Rush catches
  pass `byCompanion` to `CatchRunner`, so they never set off a golden event.
  Golden events at 20000 (key `events`, with the title Timbermaw Great Champion; 2026-12-04, the
  user's design, untested in game): a LONE golden furbolg the PLAYER clicks (not a swarm or event
  runner, `run.event`; not one caught by the companion's rush) always sets off one of four events
  at random (`events.Start`, called by `CatchRunner`), constants in `EVENTS`. User's rules: every
  gain AND every loss but the bonus goes through the shop multipliers, combo and Well Fed ("everything, all the
  time"; `SHOP.Scale` for what is not a catch, `SHOP.Gain` for catches and hits, which count in the
  row); losses and the bonus are on the shop balance: a loss raises `db.spent` (never past the
  balance, so the total never goes down and nothing relocks). `events.active` counts in `Busy()`
  (no pop meanwhile), `events.token` voids delayed steps, `StopRuns` calls `events.Stop`.
  `chain`: 9 golden runners one after another (`run.value` = Pure Gold value x 1.9^n rounded (x 2^n until 2026-12-04; 1.8 tried, the user kept 1.9), `run.onCatch`
  pops the next after 0.6 s, `run.onEscape` ends the chain at the first one that gets away, the
  user's choice), running ANY WAY, vertically too: runs are 2D since then (`run.vy`, `run.t`,
  `run.duration`; a run ends on time, not on `run.to`; paw prints turn and alternate along the
  path; `RunFacing(dx, dy)` faces the camera going down, away going up; `StartRun`'s `anyWay`
  and its returned run); a companion rush leaves chain runners alone (they are golden). `raid` (only while the companion
  shows): for 15 s furbolgs pop up 220-320 px from the companion, at most 8 at once (user), each
  taking a slot on a 46 px ring around it, striking every second for 12 (user; 5 until 2026-12-04) off the balance, dying
  after 3 clicks (user) for 350 (user; 250 until 2026-12-04) plus what that one stole, given back off `db.spent` with no new multiplier (`foe.stolen`, user, 2026-12-04); then no more come and those left run away with what they
  stole (assistant's reading of "15 seconds"); the companion stands guard (`scene.raid`, which
  roars, idle scenes, wanders and rushes leave alone; a drag still ends it). `bonus`: 5% of the
  balance (user), at least 1, with NO multiplier (user, 2026-12-04; multiplied until then). `boss`: NPC 247207 (user), the Blackmaw Behemoth,
  a furbolg (Wowhead Forever), in the middle of the screen, 260 px, a pulsing red glow behind,
  for 20 s (user); the shield (`INV_Shield_06`) shows left of it every 1-2 s (start to start) for
  1 s: clicked, blocked and the boss strikes it; missed, the boss strikes and 200 (100 until 2026-12-04) comes off the
  balance; the sword (`INV_Sword_04`) shows right of it every 1-3 s for 1 s: clicked, a bleeding
  hit for 2300 (2500 until 2026-12-04) and a wound animation; missed, a swing miss (all the user's). Places, sizes,
  animations and the floating texts are the assistant's. Sounds (`EVENTS.boss.sounds`): in the
  first in-game test (user, 2026-12-04) none played, since no ID was set; the user asked for the
  boss to be heard when it strikes and is hit, a shield sound on a block and a strike sound "such
  as Mortal Strike" on a hit. Now, IDs from Wowhead's WoW Forever sound database (the retail
  pages and wago.tools gave nothing; Wowhead's lists only render in a browser): the Behemoth's own
  furbolg sounds, attack 355 (any strike), attack critical 356 (a blow that lands), wound 358 (a
  sword hit), stand 360 (when it comes); block 163 (m2hAxeHitMetalShield1a), bleed 291314
  (SPELL_WR_MORTAL_STRIKE_44_01), miss 369829 (MissWhoosh2Handed); untested in game. Dev command
  `bosssound <key> <id>` changes one for the session. Dev command `event chain|raid|bonus|boss [cursed]`
  plays one now.
  Spells at 500M (key `powers`, added to the title-only 500M entry; 2026-12-05, the user's
  design, branch `feat/spells`, untested in game): constants and texts in `SPELLS`
  (`SPELLS.list`, also indexed by key), code in the "Spells window" block before the slash
  commands, `SPELLS.Frenzy()` and `SPELLS.Greed(x, y)` after the shop functions (they need `db`).
  User's rules: a mana bar up to 200 in the spells window, +1 every 2 minutes (every minute with
  the shop's Innervation, 10T tier), kept across reloads;
  every spell fizzles 1 time in 5. Spells and costs (user's): Companion Frenzy 120, Ancestral
  Call 30, Wake the Giant 60, Inner Focus 20, Call of the Tribe 200, Totem of Greed 80 (100 at
  first, the user lowered it). The English descriptions are the assistant's, approved. The
  assistant's defaults, all approved by the user before the code (2026-12-05): mana and the
  durations (frenzy 1 h, totem 30 min) go only while logged in (a 1 s ticker, `GetTime` deltas, so
  a loading screen counts; window shown or not), the seconds toward the next point are saved
  (`db.manaTime`), mana starts at 0 at 500M and is account-wide; a fizzle spends the mana ("Fizzled"
  in `UIErrorsFrame` and chat); Inner Focus can fizzle too, is used up by the next spell cast and is
  kept across reloads (`db.spells.focus`); Companion Frenzy needs the companion shown, and while it
  lasts (`db.spells.frenzy`, seconds left) the rush reaches the whole screen (`Reach` gives
  `math.huge`), golden furbolgs included, at x2 speeds (`SPELLS.frenzy.speed`), a golden one it
  catches sets off an event (`CatchRunner`'s `byCompanion` no longer stops it then), and a 0.1 s
  ticker makes it hit the giant (`giant.Hit()`, the click code moved there) and fight events
  (`events.CompanionFight`: a raider standing by it every 0.25 s, the boss's shield and sword
  0.3 s after they show, `showing.at`); Ancestral Call starts the event picked at once (Chain, Raid,
  Boss, Bonus buttons in its row; the raid only while the companion shows), its gains x2 through
  `events.boost` (chain values, bonus, raid kills, sword hits; not the losses nor the raid refund),
  and cancels the pending pop like a golden furbolg's event; Wake the Giant, Call of the Tribe
  (`StartPop("giant")` / `"goldswarm"`, the giant even with giants hidden in the options) and
  Ancestral Call are disabled while the window is hidden or a swarm, giant or event is on (no mana
  spent); Totem of Greed: Cast shows a veil over the screen (`<folder>TotemPlacer`, strata
  FULLSCREEN_DIALOG): a left click plants it there and only then spends the mana, a right click or
  Escape cancels; one totem, a new cast moves it and restarts its 30 min (`db.spells.totem` =
  { x, y, left }); catches (player's and companion's), giant hits (at the cursor, or the giant's
  center for the companion's), raiders killed and sword hits within 500 px of it are x10, before
  the combo and Well Fed. The totem shows its icon over a pulsing gold glow and its time left, a
  child of the window, taking no clicks. The spells button (`Spell_Nature_LightningShield`, the
  user's pick of a blue shaman spell) sits left of the shop's coin (`SHOP.button`). Assistant's
  picks, unverified: the spell icons (SpiritWolf, Reincarnation, Earthquake, WindWalkOn, BloodLust,
  ManaRegenTotem), the cast sound (`SOUNDS.cry`), layout and colors. Dev command `mana <n>`.
  Quests at 5B (key `quests`, a new `REWARDS` entry with no title, after the secret; 2026-12-06,
  the user's design, branch `feat/quests` built on `feat/spells`, untested in game): constants in
  `QUESTS` (after `SPELLS`; `items` and `list` also indexed by key), `QUESTS.Mult` /
  `QUESTS.MultText` after `SPELLS.Greed`, the rest in the "Quests window" block after the spells
  window. User's rules: the companion offers a quest, the player takes it by clicking the companion
  (the quest accept sound plays; that click does not play the secret's talk); the first one comes at
  once at 5B, the next one 8 minutes (`delay`) after the last one taken, and none comes while the
  offer is not taken; at most 4 in the log (`max`); a quest can be abandoned (Abandon button, no
  confirmation), which frees its place until it is drawn again; a quest done gives one item, drawn
  by its odds: Green / Blue / Purple / Orange Timbermaw Feather (+1% / +2.5% / +5% / +10%) and Golden
  Beads (+25%), stacking multiplicatively (`(1 + bonus) ^ count` per item; the user first wrote 10
  green = x1.22, then confirmed 1%); the window lists the log, then the items owned in numbers and
  the total, rounded up to two decimals ("arrondi au supérieur"). The first 11 quests and odds are the
  user's (`QUESTS.list`; "Fight 5 bosses" summed to 96%, the user set orange to 5%). After a test the
  user found too many orange and green rewards and asked for more quests in the three lower reward
  tables (`QUESTS.tiers`: easy 85/10/4/1, medium 75/18/6/1, hard 50/30/15/5, green/blue/purple/
  orange): from the assistant's proposals they picked (2026-12-06) easy: catch 50, catch 10 golden,
  companion catches 20, kill 20 raiders, block 5 boss blows (the counts of 20 and 5 are theirs);
  medium: catch 200, catch 30 golden, kill 50 raiders, strike the boss 15 times, combo of 20, a whole
  golden chain (proposed as hard, moved by the user); hard: catch 500, 40 catches in one swarm, a
  boss fight with no blow landing, a raid with nothing lost, witness 2 giants. 27 quests in all.
  Assistant's readings for them, kept by the user: the companion's catches count as catches;
  Companion Frenzy's blocks, sword hits and raider kills count; the combo is `SHOP.streak`, so giant
  hits count in the row as for the shop's combo (user: "ok"); "no blow landing" is no shield missed.
  The raid one was "no raider strike at all" first; the user's rule: no virtual kills lost, so a
  raider who struck must be killed before the end (its theft comes back), `raid.lost` being set by
  `Flee` when a raider runs away with something. The user's review of their first list (2026-12-06):
  "Witness 3 swarms" became 4 (`swarm4`; the assistant proposed 5); the "Earn" quest taken right after
  spending (tiny goal) and 5 Inner Focus casts for "Cast 5 spells" stay possible, the user's choice.
  A saved quest whose key no longer exists leaves the log (`State`). Added by the user the same day:
  "Double your virtual kills" (`double`, kind earn with `total`): earn the lifetime total as it is
  when taken, 100% Golden Beads; 28 quests in all. "Earn X virtual
  kills" asks 3 times the balance when taken (the user's "Gagner 3B" reading), counting every
  `AddVirtualKills` from then on, the text showing the amount only. Assistant's readings, approved
  by the user before the code (2026-12-06): the offer is a bobbing "!" (`QUESTS.marker`, the game's
  AvailableQuestIcon) over `companion.box`, so the companion must show to take one; the 8 minutes
  run only while logged in (`db.quests.wait`, a 1 s ticker); a quest is drawn at random among those
  not in the log; progress counts from the moment it is taken (`QUESTS.Note`, called by
  `AddVirtualKills`, `SPELLS.Cast` on success, `events.Play`, `StartSwarm`, `giant.Start` and
  `giant.Hit`); the multiplier applies in `SHOP.Gain` (every catch, giant hit, raid kill, sword hit,
  chain runner), rounded up, never to losses (`SHOP.Scale`) nor to the 5% bonus; a fizzled spell does
  not count; golden events count whatever starts them (Ancestral Call too); "40/60 clicks" are the
  player's clicks on one giant, at least 40 (Companion Frenzy's hits do not count; progress shows the
  best giant); swarms count golden ones too, golden swarms only all-golden ones (Call of the Tribe
  counts); "Witness every event" needs swarm, golden swarm, giant (the user added it), golden chain,
  raid, bonus and boss once each, a golden swarm checking both swarm boxes. The scroll button
  (`INV_Scroll_03`) sits left of the spells button (`SPELLS.button`). Assistant's picks, unverified:
  the icon, the marker texture, the sound kits (accept: `IG_QUEST_LIST_OPEN` first, "not the right
  sound" (user, 2026-12-06), now `IG_QUEST_LIST_CLOSE`, played by the game on Accept, unconfirmed;
  `IG_QUEST_LIST_COMPLETE`,
  `IG_QUEST_LOG_ABANDON_QUEST`, fallback IDs 876/878/846), item names, layout and colors (feathers
  and beads are `Feather.tga` / `Bead.tga` tinted with the item's quality color). Dev command
  `quest offer|finish|reset|sim <n>`, `questsound accept|done|abandon <id>` (session only).
  Secret reward at 1,000,000,000 (`secret = true`; 5000 until 2026-12-03, when the user moved it
  to 20000 to make room for the shop, then to 100000, then to 1B with its title the same day; a
  player past 5000 loses it, the user accepted that): title Timbermaw Secret God (artifact color
  e6cc80, the user's "pale yellow gold"), and
  Diablo assets the user supplied (2026-11-27, from their Downloads), all in `Secret\`:
  `Tristram.mp3` plays once when the reward is reached (`SECRET.unlock`), each catch from
  then on plays one of `CowDeath1-3.mp3` at random (`SECRET.sounds`), and an animated Hell
  Bovine (`Bovine.tga`, `BOVINE`, `LAYOUT.bovineScale` 1.5 times the head) replaces the furbolg head
  before the virtual kills line. Since 2026-11-28 (user's wish, untested in game), a left click
  on the companion (press and release with no drag, `dragged` flag) plays
  `Secret\CompanionTalk.mp3` (the user's "companion talk.mp3" from their Downloads, origin
  unknown), and a new click plays it again only once it is over: `self.talking` for
  `COMPANION.talk.time` (3.3 s; the file is 3.24 s, 124 MP3 frames at 44.1 kHz, read from its
  header since no audio tool is installed). The Diablo files are Blizzard assets: at first kept out of git, then
  committed to the public repository on 2026-11-27 at the user's request, who accepts the risk
  of a takedown. Every release zip includes `Secret\` (user's rule, 2026-11-27).
  Without the files `PlaySoundFile` returns false and the 357 cry plays, and `SetTexture`
  returns false and the head stays (both return values unverified on this client). The secret is kept
  out of `/grume rewards`, of the "next reward at" text and of the README until reached; then
  the chat announces it and `/grume rewards` lists it.
  Themes (`THEMES`, `db.theme`) are optional and replace only the background color, so the
  standing styles stay the default (`ApplyTheme` runs after `ApplyStyle` on every refresh).
  `ApplyRewards` shows the reward visuals and the virtual kills line (`virtualText`).
- Quartermasters window (2026-12-04, the user's request, untested in game): a "Quartermasters"
  button (`UIPanelButtonTemplate`, `options.quartermasters`) centered under the window, below the
  sprig (user's pick over an icon; the combo line moved under it), toggles a window listing every
  item of `QUARTERMASTERS` (constants at the top: faction, vendor, items with `at` the standing and
  `id`) under its faction: unlocked by the player's standing in white with the standing in green,
  the rest greyed (user's pick over unlocked only); hover shows the item tooltip. A fixed list
  (user's pick over reading the vendor's stock in game). Timbermaw: Meilosh's 14 recipes (zockify,
  IDs from foreverdb.net); Gorn One Eye's Furbolg Medicine Pouch and Totem (zockify only, not in
  client data) and Defender of the Timbermaw (a quest reward) are left out. Barkskin Burrow ("Peau
  d'écorce", the user's second faction; the user first said Blackmaw, which gives Timbermaw
  reputation): Dala Fairmaw's 10 items from three guides, no item IDs (names in English, a question
  mark icon), faction ID 2747 (read in game by the user, 2026-12-04). `GetCurrentRep(factionId)` takes the faction since then. The
  shop's scroll list became `options.NewScrollList`, shared by both windows.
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
  chat and kept), `questsound accept|done|abandon <id>` (a quest sound for the session), `vkills <n>`, `capseen <standing>|off`
  (sets the kill cap seen for the faction shown).

## Calculation
- `mult = Mult() = 1 + 0.02 * rank` (Diplomat legacy perk, spell 1225485, applied to every gain).
  `rank` is read from the character's Legacy Tree (`diplomat.Read`: `C_Traits` config of trait
  system 45, the node whose definition's spell is the Diplomat, `currentRank`; Questie's own
  method), cached on PLAYER_ENTERING_WORLD and the TRAIT_* events (registered in pcall), and by
  `/grume diplo`. While it cannot be read, the rank is 0. `/grume diplo` (any player, not listed
  by the help nor the README, the user's wish of 2026-12-06) reads it again and says whether the
  tree could be read. Until 2.8.0 the rank was only the hand-set, account-wide `db.diplo`; from
  2.8.1 to 2.13.0 `db.diplo` (`/grume diplo 0-5`) stood in while the tree could not be read; the
  reading itself was never confirmed in game.
- Per item (`FACTIONS[key].items`: `per` items give `rep`): one line each, the count held (bank
  included) and `floor(floor(count / per) * rep * mult)` ready, or its rate in grey when none.
  "All turn-ins" sums them and gives the standing reached.
- Kill cap `capId = killCap.Id(key)` (see below), `capRep = THRESHOLDS[capId]`. Kills left:
  `ceil((capRep - rep) / perKill)`, `perKill = killRep * mult`, or the gain learned in game for a
  faction with no `killRep` (Barkskin): "?" until one is seen.
- Reputation still needed for Exalted assumes the kills are done up to the cap first:
  `42000 - max(rep, capRep) - itemRep`, then `ItemsFor` gives it per item, items with the same
  rate grouped: `ceil(missing / (rep * mult)) * per`. Not shown when kills give reputation up to
  Exalted (`capId` 8). The window tells the player to keep items until the cap, since kills stop
  giving reputation there and items do not. Barkskin adds a grey line: keep 40 beads for the
  quartermaster (`keep`).
- Kill cap watch (`killCap`, 2026-12-04, untested in game): 3 s after a counted kill, a gain of
  that faction's reputation from 1 s before the kill on is a "gain", none a "miss"; 3 alike in a
  row at one standing settle it in `db.killCaps[key]`: misses set `seen` (that standing is the
  cap, the "(assumed)" mark goes), gains set `gain` (the cap is above it). One gain event counts
  once, so a pack dying together is one verdict. The assumed cap is `assumed` (`/grume cap`, for
  the faction shown, which also clears `seen` and `gain`) or the faction's `cap`. A `db.cap` from
  2.6.0 or earlier becomes Timbermaw's `assumed` once. Dev command `capseen <standing>|off` sets `seen`.
  Known false verdicts: a named furbolg or a turn-in gaining reputation within the window of a
  normal kill past the cap counts as a gain (it takes 3 such events in a row to matter).

## Styles (the user likes this color scheme: keep it)
| Standing | Border | Ornaments (`accent` tint) |
|---|---|---|
| below Friendly | thin tooltip border, grey | none |
| Friendly | thin, green | sprig (green) |
| Honored | dialog border, steel blue | sprig and laurels (leaf green) |
| Revered | dialog border, gold, title icon | silver, silver rare dragon |
| Exalted | wider gold border, two title icons, breathing glow | gold, gold elite dragon |

## Textures
- `Laurel.tga` (128x256) and `Sprig.tga` (128x64): drawn by `tools/make-laurel.ps1` in light
  grey and tinted in game with `SetVertexColor`.
- `Paw.tga` (32x32, toes up, rotated in game, tinted brown) and `Leaf.tga` (32x32, diagonal,
  Felwood falling leaves, tinted per leaf): drawn by `tools/make-sprites.ps1`, as is `Smoke.tga`
  (128x128, a soft puff of summed gaussian blobs under a radial window, no hard edge; tinted dark
  for the giant furbolg's shadow; the Lua falls back to `star4` without it), `Feather.tga` (32x32,
  a notched feather on the diagonal) and `Bead.tga` (32x32, a shaded bead), the catch bursts of the
  shop (2026-12-04; the script's run from the assistant's shell was refused, the user runs it).
- `Secret\Bovine.tga` (256x256, not committed): `tools/make-bovine.ps1` cuts the 10 idle frames
  facing the viewer out of the user's Diablo II Hell Bovine sprite sheet (a 4427x5307 GIF in
  their Downloads; frames every 141.2 pixels from (2105, 2835), grey 170 background keyed out),
  with one bounding box for all frames so it does not jitter, into 64x64 cells, 4 per row,
  feet at the bottom. Lua plays it at 10 frames per second with `SetTexCoord`.
- `Icon.tga` (64x64, `## IconTexture` in the AddOn list): `tools/make-icon.ps1` crops
  `tools/icon-source.jpg`, a picture the user supplied (it looks like official Blizzard art).
  That picture is ignored by git and exists only on the user's machine; `Icon.tga` is committed.
- Dragon: the game's own `Interface\TargetingFrame\UI-TargetingFrame-Rare` / `-Elite`, cropped
  with `DRAGON.crop`; the crop values are estimates of the 256x128 layout, not checked.
- CurseForge logo: `tools/make-logo.ps1` draws an original furbolg head in the gold wreath into
  `dist/curseforge-logo.png`. The user's picture was not used there: CurseForge rejects
  trademarked assets as logos.

## Game values (WoW Forever, third-party guide of November 2026)
- Normal Deadwood (Felwood) and Winterfall (Winterspring) furbolg: 5 reputation. Named ones give
  15 to 25 and are not counted.
- Deadwood Headdress Feather (21377) and Winterfall Spirit Beads (21383): 5 for 50 reputation.
- Kill cap: Wowhead says Honored on Forever, Classic guides and Zockify (kills "until the end of
  Honored") say Revered, untested on Forever. The user chose Revered as default; the addon now
  watches it (see Calculation).
- Severed Legashi Horn (235256) and Blackmaw Pouch (273050): 5 for 100, to Ekkal (Ruins of
  Eldarath, Azshara, 42.0 38.9), said repeatable up to Exalted. Both item IDs come from one guide
  (conquestcapped), unchecked: `/dump C_Item.GetItemInfo(235256)` in game. The first pouch
  turn-in gives 150. Blackmaw Hold dungeon: 5 per furbolg, 100 per boss, reportedly up to
  Friendly only (not tracked).
- Barkskin Burrow (`barkskin`, 2026-12-04, the user's request "a tab for the new faction";
  "Peau-d'écorce" in the French client; the user first called it "Noiregueule", then corrected):
  faction 2747 (Wowhead, confirmed in game by the user on 2026-12-04), Mount Hyjal, starts Hostile 2600/3000, same standing
  bands. Deadwood Tribal Beads (263439, Wowhead): 8 for 150 to Brerufa, said repeatable to
  Exalted (one database says no repeatable source). Beads are also the quartermaster's currency
  (Dala Fairmaw: Barkskin Satchel 15 at Honored, Defender of the Barkskin 25 at Exalted, 135 for
  the whole list). Kill reputation unknown, kills reportedly stop at Revered (one forum post).
  Counted mobs: Deadwood Den Guardian 252063 (Wowhead), Fel-Tender 252096, Totemic 252116, Warden
  259874, Death Mystic 259876 (one guide only); Chieftain Deeproar 259875 is named, not counted.
  Not tracked: Ceremonial Mastic (269025, used for reputation, amount unverified), one-time
  quests (about 5,050 to 5,600). Sources: Zockify, bald.gg, conquestcapped, Wowhead, all
  November-December 2026.

## Ideas not done yet
- Track Ceremonial Mastic once its reputation is known.
- Make the logo look more like a furbolg (longer snout, mane), if the user asks.
