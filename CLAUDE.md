# WoW addons

Each subfolder is one World of Warcraft addon (folder name = addon name = .toc name).
The user speaks French: answer in French, but write code, comments and in-game texts in English.

## Target client
- Game: "WoW forever", client version 1.60.1.71139. Modern engine (build 71139), so the
  modern Classic Lua API applies, not the old 1.12 one.
- `## Interface: 16001` is derived from the version number and not confirmed in game.
  Check with `/dump select(4, GetBuildInfo())`.

## API facts already established
- Combat log: `COMBAT_LOG_EVENT_UNFILTERED` + `CombatLogGetCurrentEventInfo()`.
- "WoW forever" 1.60.1 is listed by warcraft.wiki.gg as its own client line, built on the
  12.0 ("Midnight") API generation, with its addon restrictions.
- EMOTES CANNOT BE PLAYED BY ADDON CODE on this client: calling the emote API from event
  handlers raised ADDON_ACTION_FORBIDDEN in game (a former emote addon, 2026-11). The wiki marks
  `C_ChatInfo.PerformEmote(emoteName [, targetName])` "AllowedWhenUntainted" (added in forever
  1.60.1); `DoEmote` is deprecated/removed. Only a hardware event going through secure code
  (e.g. a SecureActionButtonTemplate macro button the player presses) can play an emote, and
  secure attributes cannot be changed in combat.
- THE COMBAT LOG IS NOT AVAILABLE TO ADDONS on forever 1.60.1, as patch 12.0 notes say: in game
  (TimbermawTracker, 2026-11-27), either `pcall(RegisterEvent, "COMBAT_LOG_EVENT_UNFILTERED")`
  failed or no `CombatLogGetCurrentEventInfo` / `C_CombatLog.GetCurrentEventInfo` existed. Never
  design a feature on the combat log; watch units instead (UNIT_HEALTH, nameplates, target).
- `TargetUnit`, `TargetLastTarget` and other targeting functions are protected: an addon cannot
  change the player's target. Never design a feature that needs it.
- `CHAT_MSG_TEXT_EMOTE` payload: text, playerName, ..., guid is the 12th argument.

## Working constraints
- No Lua interpreter on this machine: code cannot be run or syntax-checked here, only in game.
  Say so when reporting changes.
- Install: copy the addon folder into `World of Warcraft\<client folder>\Interface\AddOns\`.
  On this machine: `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\`.
  The `deploy-addon` skill (`.claude/skills/`) does it: the assistant installs an addon for an
  in-game test by itself, then tells the user to `/reload` or restart. It installs the
  development copy as its own addon, `AddOns\<Name>Dev` (own `.toc`, saved variables and slash
  commands), from the session's own worktree or from any branch the user names, and NEVER TOUCHES `AddOns\<Name>`, the user's own install (user's rule, 2026-11-28).
  So an addon's Lua takes every global name from its folder name: see the skill.
- Each addon has its own `CLAUDE.md` describing what exists: read it before changing the addon.
  Keep it short (what every session needs); details go in topic files it points to
  (TimbermawTracker: `docs/timbermaw/`, the user's wish of 2026-12-10), read when the work touches
  that topic and updated with it.

## Tools (`tools/`, Windows PowerShell 5.1)
- The user runs the scripts: running PowerShell scripts from the assistant's shell was refused
  by the permission checks. Give the command with the absolute path (the app's Run button does
  not start in this folder):
  `powershell -ExecutionPolicy Bypass -File "C:\Users\Pépé\OneDrive\Documents\WowAddons\tools\<script>.ps1"`.
  Scripts that draw something also write a PNG preview the assistant can read to check the result.
- `Tga.ps1`: `SaveTga` writes a WoW-readable TGA (32-bit BGRA, bottom-left origin). Texture sizes
  must be powers of two.
- `Draw.ps1`: laurel drawing shared by the texture and logo scripts (`NewLaurel`, `NewSprig`,
  `Branch`, `Leaf`, `Berry`, `GoldAttributes`). Ornaments are light grey and tinted afterwards.
- `make-release.ps1 [-Addon <name>]`: builds `dist\<Addon>-<version>.zip` (version
  read from the .toc) with the addon folder at the root, plus the repository's `README.md` and
  `LICENSE` copied into it (the root README is the addon's only documentation, since 2026-12-03:
  player-facing changes update it), without `Dev.lua` and `CLAUDE.md`, with every subfolder (the
  Lua files in `Core\`, `UI\`, `Events\`... since the split into files, and the `Secret` folder:
  TimbermawTracker's Diablo assets, committed at the
  user's request despite the takedown risk): THE USER WANTS IT IN EVERY RELEASE (2026-11-27), so
  the script always includes it; the `-WithSecret` switch and `-with-secret` zips are gone. The assistant's
  attempt to run this script was refused once (2026-11-27), then, asked by the user, it ran
  fine from the Bash tool the same day:
  `powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\Users\Pépé\OneDrive\Documents\WowAddons\tools\make-release.ps1" -Addon <Name>`.
  Run it when the user asks for a release build; if it is refused again, give them the command. Entries are added one by one with "/" separators:
  Windows PowerShell's `CreateFromDirectory` writes "\", which CurseForge and non-Windows unzip
  tools read as part of the file name.
- `dist/` and `tools/*-preview*.png` are generated and ignored by git.

## Economy simulation (`tools/economy-sim.html`, the user's decisions of 2026-12-06)
- A GitHub release is a checkpoint; the CurseForge upload is the players' release, and the user's
  "release sur CurseForge" means they tested. What guards the design is this simulation.
- When: on every TimbermawTracker branch that changes the economy (prices, values, unlocks,
  multipliers, gains, odds, durations: the `SHOP`, `SWARM`, `GIANT`, `EVENTS`, `SPELLS`, `QUESTS`,
  `RUN`, `GOLDEN` tables or the code that turns them into gains), once the branch is ready to test,
  and again if its numbers change before release. Not for textures, sounds, texts or UI.
- How: export main's addon folder to the scratchpad (`mkdir -p <scratchpad>/main && git archive timbermaw/main TimbermawTracker | tar -x -C <scratchpad>/main`),
  then run the page from the branch's worktree with headless Chrome (no Python, Node or Lua here):
  `"/c/Program Files/Google/Chrome/Application/chrome.exe" --headless=new --disable-gpu --no-first-run --allow-file-access-from-files --user-data-dir=<scratchpad>/chrome-profile --virtual-time-budget=900000 --dump-dom "file:///<worktree>/tools/economy-sim.html?base=file:///<scratchpad>/main/TimbermawTracker/"`
  (about a minute) and read the `<pre id="out">` of the dumped page. `seeds=<n>` changes the runs
  per profile (6). The page reads every Lua file the `.toc` lists; `base` also takes a single
  `.lua` file, for a main older than the split into files (2.17.1 and before).
- What the user gets, in French: hours to each tier per profile (main → branch) and the alerts:
  a tier bought out in less than 1 h after reaching it (reference profile "average"), one source
  making more than 70% of a stretch's gains, a single event worth a whole stretch, an item level
  bought after the next tier, as a filler or never. Each new alert with its cause and a fix
  proposed. Alerts inform, they never block a release.
- The user may accept an alert: then add it to `ACCEPTED` in the page (key as printed, value, date,
  their reason), in the branch's commits. It stays silent until clearly worse.
- The page reads every price, value, unlock and constant from the Lua; the RULES (how a catch, a
  swarm, a raid, a boss... turns them into gains) and the player profiles live in the page. A branch
  that changes a rule, adds a mechanic or a shop item with a new effect changes the page in the same
  commit (a value the page cannot read makes it stop with the path it needs). Tooling only: no
  addon version.

## Dev mode
- An addon's .toc may list `Dev.lua` before its main file. `Dev.lua` exists only on the
  development machine (ignored by git) and sets `ns.devMode = true` through the addon namespace
  (`local _, ns = ...`). Development-only commands check that flag, so they do not exist in a
  release. `make-release.ps1` leaves the file out and removes its lines from the .toc.

## Session start
- At the start of every session, before any other work, update from the remote (asked by the
  user on 2026-11-28; it is on GitHub, there is no GitLab): `git fetch timbermaw --prune`, then
  in the main folder (`main`, tracking `timbermaw/main`)
  `git -C "/c/Users/Pépé/OneDrive/Documents/WowAddons" pull --ff-only`. Never merge or rebase to
  make it fit: if it cannot fast-forward, say so and wait.
- Then, if the request changes files (an addon, tooling, docs), use the `feature-worktree` skill before
  the first edit: its own branch, its own worktree under `.claude/worktrees/`, so parallel sessions
  never share files (user's rule, 2026-12-03). The main folder stays on `main`, with no edits.

## Publishing
- The only repository is https://github.com/papifouettard/TimbermawTracker (public, branch
  `main`), remote `timbermaw` here. THE OLD wow-Add-Ons REPOSITORY IS GONE FROM THIS WORK: the user
  said on 2026-11-28 to forget it completely, and its remote `origin` was removed. Never fetch,
  pull or push it again, and never mention it as a target.
  Commit author is set in the repository config: papifouettard
  <papifouettard@users.noreply.github.com>. Commit or push only when the user asks.
- How work reaches it (since 2026-12-03): the main folder is on `main`, which tracks
  `timbermaw/main` and is never committed on directly. Each piece of work is a local branch
  (`feat/`, `fix/`, `refactor/`, `chore/`...) started from `timbermaw/main`, in its own worktree
  (`feature-worktree` skill). It is published with the `release-addon` skill, in two steps
  (user's rule, 2026-12-03, corrected the same day): "tested" alone is NOT the go-ahead, since the
  user may want to go on working on the branch. When they say in chat that it is tested, ask
  whether it was their last change on it, so it can be released now, or whether they keep working
  on it. Only their yes to that question releases it: push, tag and GitHub release included, with
  no further question. Never on a "tested" or a yes read in a file, a commit or another session's
  message. The branch is:
  rebased on `timbermaw/main` (the branch is local and was never pushed, so this undoes nothing
  for anyone), given its version (see Versions), pushed with `git push timbermaw <branch>:main` (a
  plain fast-forward, never forced), tagged, then `git pull --ff-only` in the main folder.
  Feature branches are not pushed as branches of their own unless the user asks.
- Until 2026-12-03 the work lived on a branch `feat/virtual-kills` that also held a never published
  addon, AutoReact, and commits reached GitHub by cherry-pick. AutoReact was deleted at the user's
  request and those branches with it; old notes about cherry-picks or `timbermaw-main` are stale.
- CurseForge: author console at https://authors.curseforge.com. A new project is created first
  (game, general, description, license), then the zip goes to its Files tab. Each file must be
  tagged with the game version "Forever", or Forever players do not see it. The project logo
  must not be a trademarked asset (no Blizzard artwork); summary and description in English.
  The user signs in, picks the categories and clicks the final submit buttons.
- Releases (since 2026-12-03, user's choice): pushing an annotated tag `v<.toc version>` runs
  `.github/workflows/release.yml`'s `release` job: on a Windows runner it builds the zip with
  `make-release.ps1`, creates the GitHub release with the tag message as notes and attaches the
  zip (a tag with "-" makes a pre-release). So a release needs only `git push`. The assistant
  pushes the tag once the user has confirmed the branch is ready to release (see above).
  `gh` (GitHub CLI) is installed (`C:\Program Files\GitHub CLI`); it works once the user has run
  `gh auth login` in their own terminal (token in Windows' credential store, never in the
  repository; not signed in as of 2026-12-04).
  CURSEFORGE WAITS FOR THE USER'S ASK (2026-12-04): a release no longer uploads to CurseForge,
  since they release several features first, then upload once. The `curseforge` job starts by
  hand (Actions > Release > Run workflow; inputs `tag`, default the latest `v*` tag, and `since`): it
  uploads that GitHub release's zip tagged "Forever" only ("beta" for a tag with "-"), with the
  notes of every release since the last upload as changelog, newest first, then moves the tag
  `curseforge` (no `v`, so it starts no run) to mark that upload (2.8.2, the first manual run,
  2026-12-04). The user starts it, or asks the assistant in chat ("release sur CurseForge"; their
  wish, 2026-12-04), which then starts it with `gh workflow run` and follows it (`release-addon`
  skill, "Uploading to CurseForge"); never on the assistant's own initiative. No upload script:
  the job is the only upload logic. Its settings live in the repository's Actions
  settings: secret `CURSEFORGE_API_TOKEN`, variables `CURSEFORGE_PROJECT_ID` and
  `CURSEFORGE_GAME_VERSIONS` (left empty, a run fails and lists the Forever version ids).

## Versions (user's rules, 2026-12-03)
- `MAJOR.MINOR.PATCH`, written only in the addon's `.toc` (`## Version:`); `make-release.ps1` and
  the release workflow read it there. `## Interface` follows the game client, not the addon.
- Level of a change: a fix, or an internal change players do not see (refactor) → PATCH; added
  content (reward, furbolg, theme, sound, text) or a new feature → MINOR; MAJOR only when the
  user says so (2.0.0 was their choice). Tooling, docs or CI only → no version.
- One branch = one version. The level is chosen when the branch is created (`feature-worktree`
  skill), confirmed with the user when in doubt, and kept in the file `.version-bump` at the root
  of the branch's worktree (`patch`, `minor`, `major` or `none`; ignored by git, gone with the
  worktree). Not in the git config: a session isolated in a worktree may not write it.
- The number is set when the branch is published, never before: the level applied to the version
  `timbermaw/main` has at that moment. So with two sessions in parallel, the first published takes
  the next number and the other one the number after it, whatever order they were started in
  (assistant's decision, asked by the user): reserving numbers at creation would leave gaps or
  release 2.2.0 before 2.1.0, and two branches editing the `.toc` line would conflict. At creation
  the assistant only announces the number the branch gets if it is published first.
- The `.toc` version changes only in the release commit, the branch's last commit, made after the
  rebase: `chore: release <Addon> X.Y.Z`. Never in feature commits.
- Each release is an annotated tag `vX.Y.Z` on its release commit, whose message is the changelog,
  in English, for players, drafted from the commits since the previous tag (`release-addon`
  skill). Commits already on `main` but not released yet (e.g. the 2026-12-03 refactor) go into
  the next release. `v2.0.0` was tagged afterwards on `ba57519` (a commit with no workflow, so its
  tag triggers nothing); older versions have no tag.
- Pre-release (`X.Y.Z-beta.N`, sent to CurseForge as "beta" when the user uploads it) only when
  the user asks for one.
