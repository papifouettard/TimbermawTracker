# TimbermawTracker: the shop

Moved from TimbermawTracker/CLAUDE.md on 2026-12-10 (see README.md).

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
