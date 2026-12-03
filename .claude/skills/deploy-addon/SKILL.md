---
name: deploy-addon
description: Install the development copy of an addon of this repository into the user's WoW Forever client, as its own addon "<Name>Dev" next to the user's release, so they can test it in game. It installs the session's own folder (worktree) by default, or any branch the user names. Use after changing an addon when the user wants to test it, when they ask to push, deploy or install an addon in the game, or to test a given branch in game.
argument-hint: "[addon folder name, e.g. TimbermawTracker] [branch, e.g. feat/kill-sound]"
---

# Deploy the development copy of an addon to the WoW Forever client

Installs one version of the addon as a separate addon, `<Name>Dev`, in the game's AddOns folder.
The user's own install, `AddOns\<Name>` (a release), is never touched: the user asked on 2026-11-28
that the development copy no longer overwrite it, and that it show as an addon of its own.
There is one `<Name>Dev` slot: installing a branch replaces whatever branch was there. Its title in
the game's AddOn list shows the installed branch, with `*` when uncommitted changes were included.

The assistant runs it with the Bash tool, plain shell commands: PowerShell scripts with
`-ExecutionPolicy Bypass` were refused by the permission checks.

The game's AddOns folder is
`/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns`, writable by the user
without administrator rights.

Write every path in full, with the addon name typed in (`<Name>` below). Never build an `rm`
target from shell variables: Claude Code's safety check refuses it.

## How the copy becomes its own addon

The client names an addon after its folder and needs `<Folder>.toc` inside it. So the copy goes to
`AddOns\<Name>Dev`, its `.toc` is renamed `<Name>Dev.toc`, and on the `## ` lines of that `.toc`
`<Name>` becomes `<Name>Dev` (saved variables, icon path), and the title gets an orange
"(Dev <branch>)". The Lua must take every global name (frames, fonts, saved variables, slash
commands, texture paths) from the folder name (`local ADDON_NAME = ...`), as TimbermawTracker does:
`TimbermawTrackerDev` gets its own saved variables (`TimbermawTrackerDevDB`) and `/grumedev`. Before
deploying an addon for the first time, check its Lua for hard-coded global names; fix them first,
or the two copies clash when both are enabled.

## Steps

1. Pick the addon: the argument if given, otherwise the addon changed in this conversation. If
   that is unclear, ask. It must be a folder holding `<Name>.toc`.
2. Pick the source folder `<Src>` (the folder that holds `<Name>/`) and the label `<Label>`:
   - No branch named: the session's own folder (`git rev-parse --show-toplevel`): its worktree
     under `.claude/worktrees/`, or the main folder `/c/Users/Pépé/OneDrive/Documents/WowAddons`.
     Uncommitted changes are included.
   - A branch named (the user may give it loosely, "the kill-sound one": match it against
     `git branch --list`, and ask if several match): look for its worktree with
     `git worktree list`. If it has one, that is `<Src>`, uncommitted changes included. If it has
     none, export its last commit (with the main folder's `Dev.lua`, which no commit holds):
     ```bash
     rm -rf "/c/Users/Pépé/AppData/Local/Temp/WowAddonsExport" && mkdir -p "/c/Users/Pépé/AppData/Local/Temp/WowAddonsExport" && git archive "<branch>" <Name> | tar -x -C "/c/Users/Pépé/AppData/Local/Temp/WowAddonsExport" && cp "/c/Users/Pépé/OneDrive/Documents/WowAddons/<Name>/Dev.lua" "/c/Users/Pépé/AppData/Local/Temp/WowAddonsExport/<Name>/"
     ```
     and `<Src>` is `/c/Users/Pépé/AppData/Local/Temp/WowAddonsExport`.

   Git commands here are plain ones run from the session's folder: a session isolated in a
   worktree is refused `git -C` aimed at another folder. `<Label>` is the branch name (from
   `git worktree list`), followed by `*` when `<Src>` is the session's own folder and
   `git status --porcelain -- <Name>` prints anything. A worktree
   without `<Name>/Dev.lua` (made before the `feature-worktree` skill copied it): copy it from the
   main folder first, or the dev commands are missing in game.
3. Check that the installed dev folder is not a junction or link to the repository (deleting it
   would delete the source):
   ```bash
   powershell.exe -NoProfile -Command "(Get-Item -LiteralPath 'C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\<Name>Dev' -ErrorAction SilentlyContinue).LinkType"
   ```
   Any output (`Junction`, `SymbolicLink`) → stop and tell the user.
4. Replace the dev folder with `<Src>/<Name>`, turn it into `<Name>Dev`, and say whether its `.toc`
   changed apart from its title (the title only names the branch; any other change needs a game
   restart):
   ```bash
   OLD=$(grep -v '^## Title:' "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>Dev/<Name>Dev.toc" 2>/dev/null | md5sum); rm -rf "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>Dev" && cp -r "<Src>/<Name>" "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>Dev" && rm -f "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>Dev/CLAUDE.md" && mv "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>Dev/<Name>.toc" "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>Dev/<Name>Dev.toc" && sed -i -e '/^## /s/<Name>/<Name>Dev/g' -e 's%^## Title: .*%& |cffff8000(Dev <Label>)|r%' "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>Dev/<Name>Dev.toc" && { [ "$OLD" = "$(grep -v '^## Title:' "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>Dev/<Name>Dev.toc" | md5sum)" ] && echo "toc unchanged" || echo "toc changed or new"; }
   ```
5. Check the copy (it ends with "copy identical") and show the `.toc` header:
   ```bash
   diff -rq --exclude=CLAUDE.md --exclude='*.toc' "<Src>/<Name>" "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>Dev" && echo "copy identical"; grep '^## \(Title\|IconTexture\|SavedVariables\)' "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>Dev/<Name>Dev.toc"
   ```
   Never touch `AddOns\<Name>` (the user's release), the game's `WTF` folder (saved variables) or
   any other folder in AddOns (other addons, the user's `*.old` backups).
6. Tell the user, in French, what to do in game:
   - Which branch is now installed (`<Label>`), and that it replaced the one before.
   - `.toc` unchanged: `/reload` (the game can stay open during the copy). The AddOn list may keep
     showing the previous branch in the title until the next restart; the code is the new one.
   - `.toc` changed or first install: quit and restart the game, since the client reads the
     `.toc` and the file list only at startup.
   - Both addons show in the AddOn list; enable the one to play with (both at once also works,
     with two windows). The dev copy has its own data, shared by every branch installed in it, so
     its virtual kills start at 0 the first time (`vkills` dev command), and its commands end in
     "dev" (`/grumedev`).
   - Suggest `/console scriptErrors 1` to see Lua errors, and say what to check for the change
     being tested.
