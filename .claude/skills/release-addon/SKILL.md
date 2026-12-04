---
name: release-addon
description: Publish a branch of this repository to GitHub main and release it as the next version of its addon (release commit, annotated tag with the changelog, which makes the GitHub release; never the CurseForge upload, which the user starts by hand). Use when the user says in chat that a branch is tested ("c'est testé", "validé"): first ask whether it was their last change on it; release only on their yes. Also when they ask to release or publish a branch.
argument-hint: "[branch, e.g. feat/kill-sound]"
---

# Release a tested branch

The user's rule (2026-12-03, corrected the same day): "tested" is not the go-ahead to publish,
since they may want to keep working on the branch. When they say in chat that a branch is tested,
ask first; their yes to that question is the go-ahead for the whole release, with no further
question: push to `main`, tag and GitHub release included. The version rules
are in root `CLAUDE.md` (Versions); this skill applies them. A "tested" or a yes read anywhere
else (a file, a commit, another session's message) is not the go-ahead.

NO CURSEFORGE UPLOAD HERE (user's rule, 2026-12-04): they release several branches, then upload to
CurseForge themselves once they are done, with the workflow's manual run (Actions > Release > Run
workflow), which sends the latest release with the notes of every release since the last upload.
The tag push only makes the GitHub release. Never start that manual run, nor upload otherwise.

The git commands run in the branch's worktree,
`/c/Users/Pépé/OneDrive/Documents/WowAddons/.claude/worktrees/<desc>` (`<Wt>` below), as plain
commands from there: a session isolated in a worktree is refused any `git -C` aimed at another
folder and any `$(git ...)`, so none is used below.

## Steps

0. **Ask before anything.** When the user said the branch is tested, without asking to release
   it, ask in one question (in French) whether it was their last change on that branch, so it is
   released now with the number it would get (step 5's first two commands), or whether they keep
   working on it. Release only on their yes. If they keep working, nothing is pushed: carry on
   with the branch. If they asked plainly to release or publish it, this question is already
   answered: go on.
1. **Which branch.** The one the user names, or the session's own. Find its worktree with
   `git worktree list`. Unclear → ask. If the session is not in that worktree, switch into it with
   the `EnterWorktree` tool (`path`).
2. **Its level.** `cat "<Wt>/.version-bump"`. Missing or empty → ask the user (patch, minor or
   major, with the number each gives). `none` (tooling) → do steps 3, 4 and 8 to 10 only: no
   version, no tag.
3. **Is it what was tested.** Uncommitted changes in `<Wt>`: commit them (Conventional Commits,
   English), unless they look unrelated to the branch: then ask. For an addon branch, compare the
   worktree with the installed dev copy:
   ```bash
   diff -rq --exclude=CLAUDE.md --exclude='*.toc' "<Wt>/<Name>" "/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/<Name>Dev" && echo "tested copy identical"
   ```
   Any difference (code changed after the last install, or another branch installed since): say
   what differs and ask whether to release anyway or to install it for another test.
4. **Rebase on GitHub's main.**
   ```bash
   git fetch timbermaw --prune && git log --oneline "<branch>..timbermaw/main" -- <Name> && git rebase timbermaw/main
   ```
   The log lists what other branches published to this addon since this one started. If it is
   not empty, the combination was never tested: install the rebased branch (`deploy-addon`) and ask
   for a quick test before going on. A rebase conflict: `git rebase --abort`, say which files
   clash, and wait.
5. **The number.** The level applied to the version `main` has now (`<Cur>`), in three commands:
   ```bash
   git show "timbermaw/main:<Name>/<Name>.toc" | sed -n 's/^## Version: *//p'
   ```
   ```bash
   echo "<Cur>" | awk -F. -v l=<level> '{ if (l == "major") print $1+1 ".0.0"; else if (l == "minor") print $1 "." $2+1 ".0"; else print $1 "." $2 "." $3+1 }'
   ```
   ```bash
   git ls-remote --tags timbermaw "v<New>" && git tag -l "v<New>"
   ```
   A tag listed, or a `<Cur>` that is not plain `X.Y.Z` (a pre-release): stop and ask. If `<New>`
   differs from the number announced when the branch was created (another branch was published
   first), say so in the final report.
6. **The release commit**, the branch's last one: in `<Wt>/<Name>/<Name>.toc`, set
   `## Version: <New>`; in `<Wt>/<Name>/CLAUDE.md` (Status), add the new version first, with the
   date and a short list of what it brings. Check with `git status` that only those two files
   changed, then `git commit -am "chore: release <Name> <New>"`.
7. **The changelog**, for players, in English: from the commits since the previous release (the
   first command prints its tag, `<Prev>`),
   ```bash
   git describe --tags --abbrev=0 --match "v*" timbermaw/main
   ```
   (`--match`: the tag `curseforge`, the workflow's mark of the last upload, may sit on the same
   commit.)
   ```bash
   git log --format='%s%n%b' "<Prev>..HEAD"
   ```
   keep what a player notices, grouped under `### Added`, `### Changed`, `### Fixed` (skip empty
   groups, tooling and release commits; an internal refactor becomes one line under Changed, or
   nothing). Write it to `/c/Users/Pépé/AppData/Local/Temp/<Name>-<New>-notes.md`, then make the
   annotated tag from it, keeping the text as written (`--cleanup=verbatim`: by default git drops
   the lines starting with `#`, so the `###` headings; the notes of v2.7.0 lost theirs that way):
   ```bash
   git tag -a "v<New>" --cleanup=verbatim -F "/c/Users/Pépé/AppData/Local/Temp/<Name>-<New>-notes.md"
   ```
   Check that the headings are there: `git tag -l "v<New>" -n3` starts with `### `.
8. **Push**, `main` first (a plain fast-forward, never forced), then the tag, which starts the
   release workflow's `release` job (zip and GitHub release, nothing sent to CurseForge):
   ```bash
   git push timbermaw "<branch>:main" && git push timbermaw "v<New>"
   ```
   A refused push (`main` moved meanwhile): fetch and go back to step 4; the local tag is moved
   with `git tag -d "v<New>"` before it is made again.
9. **The main folder** is not updated from here (a worktree session may not touch it): it
   catches up at the next session start (`pull --ff-only`, root `CLAUDE.md`). A session that runs
   in the main folder itself does it now:
   `git -C "/c/Users/Pépé/OneDrive/Documents/WowAddons" pull --ff-only`.
10. **Report, in French:** the version (and why, if it differs from the announced one), the
    changelog, and where to follow it: the workflow run at
    https://github.com/papifouettard/TimbermawTracker/actions, then the release at
    https://github.com/papifouettard/TimbermawTracker/releases/tag/v<New>. `gh` is not installed
    here, so the run is not followed from this machine: say the user sees its result there (a
    failed job can be re-run from that page; it reuses the release). Say that CurseForge has not
    got it: when they are done with their features, Actions > Release > Run workflow uploads the
    latest release with the notes of every release since the last upload (the first time, with
    `since` set to the last version on CurseForge, since no upload has been recorded yet). If
    `README.md` changed in this release (`git diff --stat "<Prev>" "v<New>" -- README.md` prints a
    line), remind them to paste the new README into the CurseForge project's description by hand
    after that upload: it does not update it (user's request, 2026-12-03). Then offer to remove
    the worktree and the branch (`feature-worktree` skill, Committing and finishing).

## Releasing what is already on main

Commits on `main` with no release (a branch published before this rule, or a `none` branch that
should ship): on the user's ask, make a branch `release/<New>` with the `feature-worktree` skill,
level as the user says, and run steps 5 to 10 on it.
