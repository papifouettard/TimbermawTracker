# TimbermawTracker: virtual kills

Pops, runners, golden furbolgs, milestones and titles, swarms, giants, the companion itself (size,
drag, idle scenes, talk), number formats, the secret. Moved from TimbermawTracker/CLAUDE.md on
2026-12-10 (see README.md).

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
