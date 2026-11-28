---
name: deploy-addon
description: Install the development copy of an addon of this repository into the user's WoW Forever client, as its own addon "<Name>Dev" next to the user's release, so they can test it in game. Use after changing an addon when the user wants to test it, or when they ask to push, deploy or install an addon in the game.
argument-hint: "[addon folder name, e.g. TimbermawTracker]"
---

# Deploy the development copy of an addon to the WoW Forever client

Installs the addon folder as it is on disk (the checked-out branch, uncommitted changes and
`Dev.lua` included) as a separate addon, `<Name>Dev`, in the game's AddOns folder. The user's own
install, `AddOns\<Name>` (a release), is never touched: the user asked on 2026-11-28 that the
development copy no longer overwrite it, and that it show as an addon of its own.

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
`<Name>` becomes `<Name>Dev` (saved variables, icon path), and the title gets an orange "(Dev)".
The Lua must take every global name (frames, fonts, saved variables, slash commands, texture paths)
from the folder name (`local ADDON_NAME = ...`), as TimbermawTracker does: `TimbermawTrackerDev`
gets its own saved variables (`TimbermawTrackerDevDB`) and `/grumedev`. Before deploying an addon
for the first time, check its Lua for hard-coded global names; fix them first, or the two copies
clash when both are enabled.

## Steps

1. Pick the addon: the argument if given, otherwise the addon changed in this conversation. If
   that is unclear, ask. It must be a folder of the repository holding `<Name>.toc`.
2. Check that the installed dev folder is not a junction or link to the repository (deleting it
   would delete the source):
   ```bash
   powershell.exe -NoProfile -Command "(Get-Item -LiteralPath 'C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\<Name>Dev' -ErrorAction SilentlyContinue).LinkType"
   ```
   Any output (`Junction`, `SymbolicLink`) → stop and tell the user.
3. Replace the dev folder with the repository's, turn it into `<Name>Dev`, and say whether its
   `.toc` changed:
   ```bash
   OLD=$(md5sum 2>/dev/null < "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>Dev/<Name>Dev.toc"); rm -rf "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>Dev" && cp -r "/c/Users/Pépé/OneDrive/Documents/WowAddons/<Name>" "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>Dev" && rm -f "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>Dev/CLAUDE.md" && mv "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>Dev/<Name>.toc" "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>Dev/<Name>Dev.toc" && sed -i -e '/^## /s/<Name>/<Name>Dev/g' -e 's/^## Title: .*/& |cffff8000(Dev)|r/' "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>Dev/<Name>Dev.toc" && { [ "$OLD" = "$(md5sum < "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>Dev/<Name>Dev.toc")" ] && echo "toc unchanged" || echo "toc changed or new"; }
   ```
4. Check the copy (it ends with "copy identical") and show the `.toc` header:
   ```bash
   diff -rq --exclude=CLAUDE.md --exclude='*.toc' "/c/Users/Pépé/OneDrive/Documents/WowAddons/<Name>" "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>Dev" && echo "copy identical"; grep '^## \(Title\|IconTexture\|SavedVariables\)' "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>Dev/<Name>Dev.toc"
   ```
   Never touch `AddOns\<Name>` (the user's release), the game's `WTF` folder (saved variables) or
   any other folder in AddOns (other addons, the user's `*.old` backups).
5. Tell the user, in French, what to do in game:
   - `.toc` unchanged: `/reload` (the game can stay open during the copy).
   - `.toc` changed or first install: quit and restart the game, since the client reads the
     `.toc` and the file list only at startup.
   - Both addons show in the AddOn list; enable the one to play with (both at once also works,
     with two windows). The dev copy has its own data, so its virtual kills start at 0 (`vkills`
     dev command), and its commands end in "dev" (`/grumedev`).
   - Suggest `/console scriptErrors 1` to see Lua errors, and say what to check for the change
     being tested.
