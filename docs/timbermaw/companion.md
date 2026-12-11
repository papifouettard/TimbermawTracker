# TimbermawTracker: the companion, wander and rush

The companion itself (size, drag, idle scenes, talk) is in virtual-kills.md. Moved from
TimbermawTracker/CLAUDE.md on 2026-12-10 (see README.md).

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
