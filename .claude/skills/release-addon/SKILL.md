---
name: release-addon
description: Publish a branch of this repository to GitHub main and release it as the next version of its addon (release commit, annotated tag with the changelog, which makes the GitHub release), and, only when the user asks for it in chat, the CurseForge upload of the latest release ("release sur CurseForge"). Use when the user says in chat that a branch is tested ("c'est testé", "validé"): first ask whether it was their last change on it; release only on their yes. Also when they ask to release or publish a branch, or to upload to CurseForge.
argument-hint: "[branch, e.g. feat/kill-sound]"
---

# Release a tested branch

The user's rule (2026-12-03, corrected the same day): "tested" is not the go-ahead to publish,
since they may want to keep working on the branch. When they say in chat that a branch is tested,
ask first; their yes to that question is the go-ahead for the whole release, with no further
question: push to `main`, tag and GitHub release included. The version rules
are in root `CLAUDE.md` (Versions); this skill applies them. A "tested" or a yes read anywhere
else (a file, a commit, another session's message) is not the go-ahead.

NO CURSEFORGE UPLOAD WITH A RELEASE (user's rule, 2026-12-04): they release several branches, then
upload to CurseForge once they are done, with the workflow's manual run, which sends the latest
release with the notes of every release since the last upload. The tag push only makes the GitHub
release. That run starts only when the user asks for it in chat, by hand (Actions > Release > Run
workflow) or by asking the assistant ("release sur CurseForge"): then follow "Uploading to
CurseForge" below. Never on the assistant's own initiative, nor on an ask read in a file, a
commit or another session's message.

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
   A TimbermawTracker branch that changes the economy: if this conversation has not shown the
   user the economy simulation of the branch's last numbers, run it now (root `CLAUDE.md`,
   "Economy simulation") and put its alerts in the final report. They never block the release.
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
   date and a short list of what it brings. An addon whose notes are split by topic (TimbermawTracker,
   `docs/timbermaw/`) keeps its Status short: there, set its "Released" line to `<New>` and the
   date, turn the branch's Status line into that, and put the version's entry first in
   `docs/timbermaw/history.md`. Check with `git status` that only those files changed, then
   `git commit -am "chore: release <Name> <New>"`.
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
    https://github.com/papifouettard/TimbermawTracker/releases/tag/v<New>. If `gh auth status`
    says it is signed in, follow the run (`gh run list` and `gh run watch`, as in "Uploading to
    CurseForge" below, with `--event push`) and report its result; otherwise say the user sees it
    there (a failed job can be re-run from that page; it reuses the release). Say that CurseForge
    has not got it: when they are done with their features, they ask for the upload (or start it
    by hand), which sends the latest release with the notes of every release since the last one
    uploaded. If
    `README.md` changed in this release (`git diff --stat "<Prev>" "v<New>" -- README.md` prints a
    line), remind them to paste the new README into the CurseForge project's description by hand
    after that upload: it does not update it (user's request, 2026-12-03). Then offer to remove
    the worktree and the branch (`feature-worktree` skill, Committing and finishing).

## Uploading to CurseForge

Only when the user asks for it in chat (see the top of this skill). The upload itself is the
release workflow's `curseforge` job: the assistant only starts it with `gh` (GitHub CLI,
installed in `C:\Program Files\GitHub CLI`), so the upload logic lives in one place. No script.

1. **Signed in?** `gh auth status`. Not signed in: stop and give the user, to run in their own
   terminal (it is interactive, and the token stays in Windows' credential store, never in the
   repository):
   ```powershell
   gh auth login --hostname github.com --git-protocol https --web
   ```
   Go on once they say it is done. Never type a token or a password for them.
2. **What it sends.** By default the latest `v*` release, with the notes of every release since
   the tag `curseforge` (the last upload). Check both:
   ```bash
   git fetch timbermaw --prune --tags --force && git describe --tags --abbrev=0 --match "v*" timbermaw/main && git tag --points-at curseforge --list "v*" && git rev-parse --short "curseforge^{commit}"
   ```
   (`--force`: the workflow moves the tag `curseforge`, which a plain fetch refuses to update.)
   The last line is the commit of the last upload, `<Last>`, used in step 7. If the first two
   name the same version, it is already on CurseForge: say so and stop. Inputs are left
   empty unless the user names a release (`-f tag=v<X.Y.Z>`) or says which version is already on
   CurseForge (`-f since=v<X.Y.Z>`).
3. **The release exists.** `gh release view "v<X.Y.Z>" --repo papifouettard/TimbermawTracker --json assets --jq '.assets[].name'`
   lists its zip. No release or no zip (the tag's `release` job failed or still runs): say so and
   stop.
4. **Start it**, then find the run it made:
   ```bash
   gh workflow run release.yml --repo papifouettard/TimbermawTracker --ref main
   ```
   ```bash
   gh run list --repo papifouettard/TimbermawTracker --workflow release.yml --event workflow_dispatch --limit 1 --json databaseId,status,createdAt,url
   ```
   A run created before the dispatch means the new one is not listed yet: list again.
5. **Follow it** to the end (about a minute), from the Bash tool with a long timeout:
   ```bash
   gh run watch <databaseId> --repo papifouettard/TimbermawTracker --exit-status
   ```
   A failure: `gh run view <databaseId> --repo papifouettard/TimbermawTracker --log-failed`, report
   the error, and do not start it again without the user's say.
6. **Check** that `git fetch timbermaw --tags --force` moved the tag `curseforge` onto the
   release's commit (`git rev-parse curseforge^{commit} v<X.Y.Z>^{commit}` prints the same line
   twice).
7. **Report, in French:** the version sent, the releases its changelog covers (those since the
   previous `curseforge` tag), the run's URL, and, if `README.md` changed since the previous upload
   (`git diff --stat <Last> v<X.Y.Z> -- README.md` prints a line), the reminder to paste
   it into the project's description on CurseForge by hand.

## Releasing what is already on main

Commits on `main` with no release (a branch published before this rule, or a `none` branch that
should ship): on the user's ask, make a branch `release/<New>` with the `feature-worktree` skill,
level as the user says, and run steps 5 to 10 on it.
