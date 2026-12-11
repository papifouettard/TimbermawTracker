# TimbermawTracker: golden events

The tribute (2.13.0) and C'Thun's curse (2.17.0) are described in history.md. Moved from
TimbermawTracker/CLAUDE.md on 2026-12-10 (see README.md).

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
