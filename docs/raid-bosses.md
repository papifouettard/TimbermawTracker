# TimbermawTracker: raid bosses

Status: SPEC IN PROGRESS, nothing built. The rules below are the user's (2026-12-10). No boss is
specified yet: each one comes with its own sheet, mechanics, music and art direction.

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
- [ ] Life bars: boss and player (R5).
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
- [ ] Player-facing changes in the root `README.md`; the addon `CLAUDE.md` updated.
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

No boss yet.
