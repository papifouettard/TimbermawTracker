# TimbermawTracker: raid bosses

Status: the common rules and the first boss, C'Thun, released in TimbermawTracker 2.19.0
(2026-12-12); the fight was tried in game by the user while it was tuned (models, beams,
tentacles), the win, the defeat and their rewards not confirmed. The rules below are the user's (2026-12-10). Each boss comes with
its own sheet, mechanics, music and art direction. Code: `TimbermawTracker\RaidBoss\`
(`RaidBossData.lua` the table, `RaidBoss.lua` the common rules, one file per boss).

A raid boss is a fight that a shop tier sets off. The name is the user's (2026-12-10), chosen so
it is not confused with the shop item "World Boss" (key `worldboss`, the sword series of the
golden boss event), which keeps its name. The golden `raid` event (`Events\Raid.lua`) keeps its
name too: the user sees no need to set them further apart. In the code: `raidBoss`, folder
`RaidBoss\`.

## For the assistant: the reminder

Before writing, changing or reviewing a raid boss (code, data, assets, texts), read this file and
tell the user, in French, before coding:
1. every open question below that the work depends on and that has no answer yet;
2. every line of that boss's sheet (section "Boss sheets") that is still empty or marked `?`;
3. every item of "Checklist for each new raid boss" that the branch does not cover yet.
Then ask for what is missing. Do not fill a gap with a default without saying so. When the user
answers, write the answer here (with the date), so the next session does not ask again.

## Rules common to every raid boss (the user's, 2026-12-10)

Trigger
- R1. A shop tier may have a raid boss (its sheet names the tier). Gains are capped at that
  tier's threshold as soon as it is reached: the rest of the gain is lost. Example: a boss at
  1N, the player at 900o gains 2N at once: they get 100o only and stand at exactly 1N.
- R2. On reaching the threshold, a red "Raid Boss Approaching" message shows; the event under
  way (swarm, giant, golden event...) goes on, but every gain in it shows "Denied" and gives
  nothing. 2 seconds later the raid boss appears and the event stops (confirmed by the user over
  an earlier "the event stops at once", 2026-12-10).
- R3. Waiting bosses: a player already past a boss's tier when that boss is released, or whose
  fight was cut by a `/reload` or a logout, gets a button to start the fight when ready. Only
  one boss waits at a time, the lowest tier's; once beaten, the next one's button shows at once
  if the player is already past its tier (confirmed, 2026-12-10); otherwise that boss starts
  when its tier is reached, as usual (R1).
- R4. Until a waiting boss's fight is accepted, the clicker is blocked as in a fight (R6), but
  the shop stays open: the player can buy what they had not bought yet.

Fight
- R5. The boss has life points, and so has the player: 25 by default, raised later by the shop
  or something else (not specified yet). Each boss has its own mechanics (its sheet): attacks,
  phases, time limit if any.
- R6. During a fight (and while a boss waits, R4) the clicker pauses: furbolg pops, swarms,
  giants and golden events are paused (their timers resume after), and so are quests and spell
  regeneration. Real furbolg kills in game are still counted: they are not part of the clicker
  (they never add virtual kills, `AddVirtualKills` is fed only by the clicker).
- R7. The companion does nothing: it no longer moves by itself and plays no animation; the
  player can still drag it. Later branches may make it take part (then it may get life points);
  until then it has none.
- R8. A click on the boss takes 1 life point from it, unless the boss's sheet says otherwise.
  No usual multiplier applies (combo, Well Fed, Giant Blow, frenzy...).
- R9. The boss shows in the middle of the screen, like the golden boss event (`Events\Boss.lua`).
- R10. Music plays during the fight, supplied by the user for each boss, maybe one per phase.
  Each boss has its own art direction, given by the user.
- R14. Every time the player takes damage, the screen flashes red (the user's, 2026-12-10).
- R15. The player's life bar shows centered at the bottom of the screen, right above where the
  action bar of a player with no UI addon sits (the user's, 2026-12-10).

End
- R11. Victory: the player gets the boss's badge, shown in the window above the portrait at the
  bottom left. It only marks the victory: the tier is unlocked (its shop items, title and reward
  text) and progression goes on. A boss whose badge the player has never comes back.
- R12. Defeat: the lifetime total goes back to a previous tier's threshold, named on each boss's
  sheet (no percentage), so the tier is reached again later and the fight comes back.
- R13. A defeat does not touch the bank (the balance spent in the shop), and nothing unlocked or
  bought is taken back: unlocks read a "highest total reached" counter (`db.peakKills`), the
  lifetime total `db.virtualKills` only drives tier progress and the boss trigger. A tier with a
  boss also needs its badge.

## Facts from the code that the design must handle

- F1. `Unlocked(key)` (`Core\Rewards.lua`) is `db.virtualKills >= REWARD_AT[key]`: everything a
  milestone unlocks (features, shop tiers, titles) reads the lifetime total. R13 moves these
  reads to `db.peakKills`, which starts equal to `db.virtualKills` for existing players.
- F2. The balance is `db.virtualKills - db.spent` (`SHOP.Balance`). Lowering the lifetime total
  without touching the bank means lowering `db.spent` by the same amount (it may go negative).
- F3. Every clicker gain goes through `AddVirtualKills` (`Catch\Runners.lua`): runners, giant,
  golden events, chain tithe, raid, boss. The cap of R1 and the "Denied" of R2 belong there.
- F4. The tribute golden event already takes from the balance through `Lose`, which grows
  `db.spent` and never lowers the lifetime total: not the same mechanic.
- F5. `PlayMusic(file)` replaces the game's music and plays nothing when the player has music
  turned off; `StopMusic()` gives the zone music back. Unverified on this client.
- F6. A defeat changes the economy (R12) and R1 caps gains: the economy simulation
  (`tools/economy-sim.html`) must model raid bosses in the branch that adds the first one.

## Open questions

None left on the common rules (2026-12-10). Each boss's open points live in its sheet.

## Checklist for each new raid boss

A branch that adds a raid boss is not ready to test until every line is done or answered:
- [ ] Sheet complete below (no `?` left), art direction included.
- [ ] Data in the raid boss table, read by the code (no value in the code itself).
- [ ] Trigger tier set; gains capped at it (R1); the tier waits for the badge (R11) and its
      reward text warns of the fight.
- [ ] "Raid Boss Approaching", "Denied" and the 2 s delay (R2).
- [ ] Waiting button for players past the tier and after a reload or logout (R3, R4).
- [ ] Model: NPC or display id, scale, facing, zoom checked in game (dev command).
- [ ] Life bars: boss and player (R5), the player's above the default action bar (R15).
- [ ] Red screen flash on every damage the player takes (R14).
- [ ] Every attack of the boss, each phase: damage, period, warning, the player's answer.
- [ ] Click rule (R8, or the sheet's exception).
- [ ] Victory: badge above the portrait, tier unlocked, texts, sound.
- [ ] Defeat: lifetime total set to the sheet's tier, bank untouched, nothing relocked.
- [ ] Music files from the user, per phase if any; start, loop, stop; zone music back after.
- [ ] Sounds: appearance, hit taken, attack, player hit, death, defeat.
- [ ] Texts in English (announce, button, victory, defeat, tooltips).
- [ ] Clicker, quests and spell regeneration paused and resumed (R6); companion idle (R7).
- [ ] Dev commands: start the fight, win it, lose it, take or give the badge.
- [ ] Economy simulation updated and run (root `CLAUDE.md`, "Economy simulation").
- [ ] Player-facing changes in the root `README.md`; the addon `CLAUDE.md` and its topic files
      (`docs/timbermaw/`) updated.
- [ ] Local variable limit kept: the boss in its own file, in the `.toc`.

## Boss sheets

One sheet per boss, copied from the template. `?` = not decided yet.

### Template

- Key / in-game name: ?
- Tier that sets it off: ?
- Defeat: lifetime total back to the threshold of tier: ?
- Art direction: ?
- Model (NPC or display id), scale, facing: ?
- Life: boss ? / player 25 + upgrades
- Phases (for each: trigger, attacks, music): ?
- Attacks (name, damage, period, warning, the player's answer): ?
- Click rule (R8 unless stated): 1 life point a click, no multiplier
- Special mechanics (adds, enrage, time limit): ?
- Badge (look): ?
- Victory texts and sound: ?
- Defeat texts and sound: ?
- Music (files from the user, per phase, loop): ?
- Sounds: ?
- Dev command: ?

### C'Thun (the user's, 2026-12-10; branch `feat/raid-boss-cthun`)

The first raid boss, so its branch also builds the common rules above (R1 to R15).

Checklist on the branch (2026-12-10): every line coded; left to check in game: the models
(15727, 15725, 15726: size, facing, animations; dev command `raidboss size <px> <facing>`), the
music by FileDataID, the beams (`CreateLine`) and every place and size. No sound when the boss
is hit nor when the player is (the user's); he has no attack of his own.

- Key / in-game name: `cthun` / C'Thun
- Tier that sets it off: 9 (`tier9`, 10O)
- Defeat: lifetime total back to the threshold of tier: 7 (`tier7`, 10s)
- Art direction: nothing beyond the common rules (the user's, 2026-12-10); the fight's details
  come with the phases.
- Model (NPC or display id), scale, facing: NPC 15727, the one of his tier-7 portrait (the user's
  yes); scale, facing and zoom checked in game with a dev command. His model was cut by its frame
  (the user, 2026-12-11): the camera stands 1.8 times farther (`cam`, tune with `raidboss size`), the frame keeping its size.
  At 2.6 he no longer showed at all (the user, same day).
  Then NPC 15589, Eye of C'Thun (2026-12-11): the user found the 15727 model "holed" (it is his
  shell, with holes, and has only Birth, DressingRoom and Stand); the eye is a whole globe with
  CombatWound and Death, so his wounds and death play real animations. Size 340 px, `cam` 1.5:
  checked in game and kept by the user (2026-12-12). The
  user liked its animation, but it looked to the left: facing 1.57 (a quarter turn), to check.
  Claw tentacles 20% larger (156 px), each shield in a bright pulsing yellow frame (the user,
  2026-12-11). After a game start the eye showed nothing (2026-12-12): the fight's models load by
  creature display id (eye 15556, claw tentacle 15789, eye tentacle 15788), which needs no
  creature cache. A rule for every raid boss: give each model its display id.
- Life: boss 5000 / player 25 + upgrades
- Phases (for each: trigger, attacks, music): the user's, 2026-12-10, below ("Phases"). The music
  ignores them.
- Attacks (name, damage, period, warning, the player's answer): the boss does not attack
  (the user's, 2026-12-10); whatever hurts the player comes with the phases, below.
- Click rule (R8 unless stated): 1 life point a click, no multiplier. 5000 clicks is on purpose:
  the phases will bring ways to lower his life faster (the user's, 2026-12-10).
- Special mechanics (adds, enrage, time limit): claw tentacles and eye tentacles (phases, below);
  no enrage nor time limit given.
- Badge (look): a green eye, like the warlock's Eye of Kilrogg icon (`Spell_Shadow_EvilEye`,
  the assistant's pick of icon for the user's "the warlock spell that looks like a green eye";
  unverified on this client).
- Victory texts and sound (the user's, 2026-12-10: the sound is theirs, the text the
  assistant's to write): `CThunDeath.ogg` (the user's file, at the addon's root). C'Thun plays a
  death animation if his model has one (AnimationData 1, Death, through `HasAnimation`), else he
  fades out slowly. Then, in big letters in the middle of the screen and in the chat:
  "C'Thun is slain! The Old God's eye closes at last, and the sands of Ahn'Qiraj fall silent.
  Your furbolgs will sing of this for ages." and the badge "Eye of C'Thun" is earned.
- Defeat texts and sound: no sound, the text "C'Thun's gaze consumes you. Death is close... and
  he will be waiting." then what the lifetime total fell back to (the assistant's proposal,
  accepted by the user's "Oui, code", 2026-12-10).
- Music (files from the user, per phase, loop): the three Ahn'Qiraj interior tracks, played
  from the game's own files by FileDataID (the user's pick: nothing shipped), whatever the phase,
  in order 1, 2, 3 then again from 1. Wowhead Forever lists them in sound kit 361513
  `AhnQirajInterior1`: `AhnQirajInterior1` 53265, `AhnQirajInterior2` 53266,
  `AhnQirajInterior3` 53267 (2026-12-10; unverified in game). The game says nothing when a music
  ends, so the next track starts on a timer: 52.0 s, 81.4 s, 67.3 s, measured on the user's
  copies (MPEG-1 Layer III, 160 kbit/s constant, 44.1 kHz; size and frame count agree). A player
  who turned the game's music off hears none: accepted by the user (F5).
- Sounds: `CThunDeathIsClose` when the boss appears; one of `CThunWoundA-C` each time he has lost
  another 50 life points (the user's, 2026-12-10). No sound when the player takes damage, only
  the red flash (R14); `CThunDeath` on victory (above).
- Life bar and hit feedback (the user's, 2026-12-10): the boss's life bar shows above his model,
  in the middle of the screen. Each time he has lost another 50 life points, with the wound sound,
  the model plays a hit animation; if the model has none (`HasAnimation`), a quick change of
  color instead (the assistant's pick to try first: AnimationData 9, CombatWound, through
  `PickAnim`; the color flash a short red tint of the model; both checked in game).
- Dev command: start the fight, win it, lose it, take or give the badge (the checklist's).

#### Phases (the user's, 2026-12-10)

Mechanics shared by the phases:
- Beam: a ray from its caster to the player's life bar (R15). While it is not blocked, the
  player loses 1 life point every 3 s. The companion blocks it when the player drags it into the
  ray's path (R7: the companion only moves by drag).
- The companion does not block within 100 px of the player's life bar (the assistant's proposal,
  the user's yes): parked on the bar it would block every beam at once, so it must stand on each
  beam, nearer its caster.
- The companion shows during the whole fight, even when hidden in the options (the user's yes),
  else the player could not block.
- Eye beam (C'Thun's): it never stops by itself; once the companion has blocked it for 10 s IN A
  ROW (leaving the beam restarts the count), it ends.
- The eye beam bends and hits the player's life bar at changing places, so the player cannot
  leave the companion in one spot (the user's, 2026-12-11). The assistant's way, to tune in game
  (`RAIDBOSS` `eye`): its path glides without stopping, 5 s per leg (smoother, the user's), to
  a new one, ending anywhere along the
  bar (up to 90% of its half width either side of the center) and bowed 60 to 260 px either way.
  It cannot be blocked on C'Thun's own model (the assistant's addition: every path starts at his
  eye, so the companion parked there would block them all). The 100 px around the bar are now
  measured from the bar's edges, no longer from its center (the beam's end moves along it).
- Event 1, claw tentacles (NPC 15725, Claw Tentacle, the user's pick): a tentacle shows at a
  random place within 600 px of the boss's center (the user, 2026-12-12; anywhere on the screen
  until then), never on the boss, and sets off 4 shields to click (2 to 4 until
  2026-12-11, the user's change), the way the golden boss event does (`Events\Boss.lua`): one
  shield at a time per tentacle, each at a random place all around it, just outside its model
  (above it until 2026-12-11, the user's change), shown 1 s,
  the next 1 to 2 s later (start to start). A second tentacle shows 5 s later, a third 5 s after
  it, at random places too; several may be up at once. Each shield missed: the player loses 1
  life point. The event ends once the three tentacles have shown all their shields, missed or
  not; then C'Thun loses 200 life points.
- Event 2, eye tentacles (NPC 15726, Eye Tentacle; the user replaced the Qiraji Brainwashers
  with them): one shows at a random place, then another every 2 s (3 s until 2026-12-11, the
  user's change), 5 in all. Each tentacle showing makes a short wet sound (the user's, 2026-12-11). 1 s after showing,
  each channels a beam on the player (2 points every 3 s unless the companion blocks that beam; 1
  until 2026-12-11, the user's change). Each dies after 10 clicks (5, then 8, until 2026-12-11,
  the user's changes). The event ends once all 5 are dead; then C'Thun loses 300 life points (400
  until 2026-12-11, the user's change).
- The end-of-event losses were 100 and 200; the user doubled them (2026-12-10).
- Each loss of the boss (clicks, 200, 300) counts toward the wound sound and hit animation every
  50 life points.

Phase 1 (from the start, 5000 life points):
- 2 s after C'Thun shows, his eye beam starts.
- Once it ends (the user wrote "phase 2" there, then confirmed phase 1's events), events follow one another: each starts 10 s after the previous one ended, drawn
  at random between event 1 and event 2 each time (the same one may come several times in a row).
- If that first eye beam still runs 20 s after it started, the events start then, the beam going
  on until blocked 10 s in a row (the user, 2026-12-11).

Phase 2 (once C'Thun is down to 2000 life points):
- His eye beam starts again (or goes on) and never ends, blocked or not (the user, 2026-12-11;
  until then it ended like phase 1's and a new one came 25 s later).
- The events of phase 1 go on meanwhile, on their own, with the same rules.

Model ids from Wowhead Forever (2026-12-10), unverified in game. Pacing, as the user knows: in
phase 1, 3000 life points to take; an event is worth 200 or 400 about every 25 to 30 s.

Tier-7 C'Thun theme (the user's, 2026-12-10, same branch): the curse on golden events stays
whatever the options say. What only dresses C'Thun up (his portrait from tier 7, and the sounds
of his theme) can now be turned off in the options: "C'Thun" becomes a choice of the dropdown
where the Hell Bovine theme is picked. Settled with the user (2026-12-10):
- The Hell Bovine checkbox ("Rewards shown", `TOGGLES.bovine`) becomes a dropdown
  "None / Hell Bovine / C'Thun", one theme at a time (the user's yes). A theme not picked plays
  nothing of its own: with C'Thun picked, no cow cries and no companion voice; with the Hell
  Bovine picked, no C'Thun portrait nor C'Thun sounds.
- The C'Thun theme is his portrait, `CThunDeathIsClose` on reaching tier 7 and the wound every
  20th furbolg (the assistant's reading, confirmed). The raid boss fight is apart: it keeps its
  own sounds and music whatever the choice.
- Assistant's defaults, not asked: Hell Bovine listed from the secret (1B), C'Thun from tier 7,
  each locked with "unlocks at N" before (as `Choice` does); the default choice is the one that
  shows the portrait today: C'Thun from tier 7, else the Hell Bovine (None for a player who had
  unchecked it).

No other boss yet.
