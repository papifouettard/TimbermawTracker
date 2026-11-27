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
  handlers raised ADDON_ACTION_FORBIDDEN in game (AutoReact 0.3.0). The wiki marks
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
  in-game test by itself, then tells the user to `/reload` or restart. It installs into
  `AddOns\<Name>` itself: a separate `<Name>-test` install was tried on 2026-11-27 and dropped
  by the user (a misunderstanding), never bring it back.
- Each addon has its own `CLAUDE.md` describing what exists: read it before changing the addon.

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
  read from the .toc) with the addon folder at the root, without `Dev.lua`, `CLAUDE.md` and
  subfolders, except the `Secret` folder (TimbermawTracker's Diablo assets, committed at the
  user's request despite the takedown risk): THE USER WANTS IT IN EVERY RELEASE (2026-11-27), so
  the script always includes it; the `-WithSecret` switch and `-with-secret` zips are gone. The assistant's
  attempt to run this script was refused once (2026-11-27), then, asked by the user, it ran
  fine from the Bash tool the same day:
  `powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\Users\Pépé\OneDrive\Documents\WowAddons\tools\make-release.ps1" -Addon <Name>`.
  Run it when the user asks for a release build; if it is refused again, give them the command. Entries are added one by one with "/" separators:
  Windows PowerShell's `CreateFromDirectory` writes "\", which CurseForge and non-Windows unzip
  tools read as part of the file name.
- `dist/` and `tools/*-preview*.png` are generated and ignored by git.

## Dev mode
- An addon's .toc may list `Dev.lua` before its main file. `Dev.lua` exists only on the
  development machine (ignored by git) and sets `ns.devMode = true` through the addon namespace
  (`local _, ns = ...`). Development-only commands check that flag, so they do not exist in a
  release. `make-release.ps1` leaves the file out and removes its lines from the .toc.

## Publishing
- GitHub: https://github.com/papifouettard/wow-Add-Ons, branch `main`. Commit author is set in
  the repository config: papifouettard <papifouettard@users.noreply.github.com>. Commit or push
  only when the user asks.
- TIMBERMAWTRACKER IS NO LONGER IN THIS REPOSITORY'S REMOTE: since 2026-11-27 it has its own
  public repository, https://github.com/papifouettard/TimbermawTracker (branch `main`), and its
  work is pushed there, not to wow-Add-Ons. That repository holds wow-Add-Ons' history without
  AutoReact (rewritten, so commit hashes differ), with the same layout: `TimbermawTracker/`,
  `tools/`, `.claude/skills/`, `.gitignore`, this file. This folder is still a wow-Add-Ons clone
  (`origin`), whose `main` stops at the nameplates reminder (55c801a); the virtual kills are only
  on the local branch `feat/virtual-kills` here and on the new repository's `main`, where the user
  had them pushed directly. They were pushed from a temporary filtered copy.
  How work reaches it since 2026-11-27 (done at the user's request, "push to the public
  repository"): this clone has a second remote `timbermaw` (the new repository) and a local
  branch `timbermaw-main` tracking `timbermaw/main`. TimbermawTracker commits are made here on
  `feat/virtual-kills`, then cherry-picked onto `timbermaw-main` in a temporary worktree (no
  checkout in this folder) and pushed with `git push timbermaw timbermaw-main:main`, a plain
  fast-forward. The cherry-picked commits get other hashes (587fd03 -> 9259305, 4765cb4 ->
  a021b2c). Only commits touching TimbermawTracker (or the shared files) go there, never AutoReact.
- CurseForge: author console at https://authors.curseforge.com. A new project is created first
  (game, general, description, license), then the zip goes to its Files tab. Each file must be
  tagged with the game version "Forever", or Forever players do not see it. The project logo
  must not be a trademarked asset (no Blizzard artwork); summary and description in English.
  The user signs in, picks the categories and clicks the final submit buttons.
