# TimbermawTracker: spells and quests

Moved from TimbermawTracker/CLAUDE.md on 2026-12-10 (see README.md).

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
