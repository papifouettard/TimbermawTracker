---
name: deploy-addon
description: Install an addon of this repository into the user's WoW Forever client so they can test it in game. Use after changing an addon when the user wants to test it, or when they ask to push, deploy or install an addon in the game.
argument-hint: "[addon folder name, e.g. TimbermawTracker]"
---

# Deploy an addon to the WoW Forever client

Copies the addon folder as it is on disk (the checked-out branch, uncommitted changes included)
into the game's AddOns folder. The assistant runs it with the Bash tool, plain shell commands:
PowerShell scripts with `-ExecutionPolicy Bypass` were refused by the permission checks.

The game's AddOns folder is
`/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns`, writable by the user
without administrator rights.

Write every path in full, with the addon name typed in (`<Name>` below). Never build an `rm`
target from shell variables: Claude Code's safety check refuses it.

THE TEST BUILD IS INSTALLED AS `<Name>-test`, never as `<Name>` (user's rule, 2026-11-27): the
folder `AddOns/<Name>` is left for the release build the user installs, as their friends do.
The client needs the folder and the `.toc` to share a name, so the copy's `.toc` is renamed
`<Name>-test.toc`, its title gets " (test)" and its `Interface\AddOns\<Name>\` paths point to the
new folder. Consequences to tell the user the first time:
- Saved variables files are named after the folder: `<Name>-test` keeps its own settings and
  counters in `WTF`, apart from the release's.
- `<Name>` and `<Name>-test` must never be enabled together: they define the same globals, frame
  names and slash commands. The user disables one in the AddOns list.
- Addon code builds its paths from the folder name (`local ADDON_NAME = ...`), so they follow.

The Bash tool turns `\\` into `\` inside commands, which breaks sed, perl and awk patterns with
backslashes: below, a backslash comes from `printf '\134'` and reaches awk through `ENVIRON`.
The awk record is written `$(0)`, never with a dollar sign directly followed by a digit: loading
this skill replaces that pattern with the skill's argument, which broke the command once.

## Steps

1. Pick the addon: the argument if given, otherwise the addon changed in this conversation. If
   that is unclear, ask. It must be a folder of the repository holding `<Name>.toc`.
2. Check that the installed test folder is not a junction or link to the repository (the game
   would already read the repository, and deleting it would delete the source):
   ```bash
   powershell.exe -NoProfile -Command "(Get-Item -LiteralPath 'C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\<Name>-test' -ErrorAction SilentlyContinue).LinkType"
   ```
   Any output (`Junction`, `SymbolicLink`) → stop: nothing to copy, the user only needs `/reload`.
3. Note whether the `.toc` differs from the installed one (title and icon lines aside), before
   replacing it:
   ```bash
   diff -q <(grep -v -e '^## Title:' -e '^## IconTexture:' "/c/Users/Pépé/OneDrive/Documents/WowAddons/<Name>/<Name>.toc" | tr -d '\r') <(grep -v -e '^## Title:' -e '^## IconTexture:' "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>-test/<Name>-test.toc" 2>/dev/null | tr -d '\r') >/dev/null && echo "toc unchanged" || echo "toc changed or new"
   ```
4. Replace the installed test folder with the repository's, without the assistant notes, rename
   and adapt its `.toc`, and check the copy (it ends with "copy identical"):
   ```bash
   rm -rf "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>-test" && cp -r "/c/Users/Pépé/OneDrive/Documents/WowAddons/<Name>" "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>-test" && rm -f "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>-test/CLAUDE.md" && B=$(printf '\134') && FROM="AddOns${B}<Name>${B}" TO="AddOns${B}<Name>-test${B}" awk '{ sub(/\r$/, "") } /^## Title:/ { $(0) = $(0) " (test)" } { i = index($(0), ENVIRON["FROM"]); if (i) $(0) = substr($(0), 1, i - 1) ENVIRON["TO"] substr($(0), i + length(ENVIRON["FROM"])) } { print }' "/c/Users/Pépé/OneDrive/Documents/WowAddons/<Name>/<Name>.toc" > "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>-test/<Name>-test.toc" && rm "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>-test/<Name>.toc" && diff -rq --exclude=CLAUDE.md --exclude='*.toc' "/c/Users/Pépé/OneDrive/Documents/WowAddons/<Name>" "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>-test" && grep -e '^## Title:' -e '^## IconTexture:' "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>-test/<Name>-test.toc" && echo "copy identical"
   ```
   Read the printed title and icon lines: they must say "(test)" and `<Name>-test`.
   `Dev.lua` and ignored local folders (`Secret\`) are copied on purpose: this is the
   development machine, so dev commands and the user's local assets are on.
   Never touch the game's `WTF` folder: saved variables live there and must survive.
   Never touch other folders in AddOns (`<Name>` itself, other addons, the user's `*.old`
   backups).
5. Tell the user, in French, what to do in game:
   - `.toc` unchanged: `/reload` (the game can stay open during the copy).
   - `.toc` changed, new addon or file added: quit and restart the game, since the client reads
     the `.toc` and the file list only at startup.
   - Suggest `/console scriptErrors 1` to see Lua errors, and say what to check for the change
     being tested.
