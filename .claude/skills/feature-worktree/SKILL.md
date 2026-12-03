---
name: feature-worktree
description: Start any change to this repository (an addon's feature or fix, a refactor, tooling) on its own branch, in its own git worktree under .claude/worktrees/, so that parallel sessions never touch each other's files and main is never committed on. Use at the start of every session whose request changes files, right after the session-start update, before editing any file. Not for questions, reviews, release builds or publishing.
argument-hint: "[short description, e.g. kill-sound]"
---

# Work on a feature in its own branch and worktree

Asked by the user on 2026-12-03: several sessions may run at once, each on its own feature, so
each works in its own folder on its own branch, and the main folder is left alone. Any branch can
then be installed in game as `<Name>Dev` with the `deploy-addon` skill.

Paths below are written in full. The repository is
`/c/Users/Pépé/OneDrive/Documents/WowAddons` (the "main folder"), the worktrees live in
`/c/Users/Pépé/OneDrive/Documents/WowAddons/.claude/worktrees/<desc>` (ignored by git).

## When it applies

- The request changes the code or assets of an addon: it applies, before the first edit.
- A change to the shared tooling (`tools/`, `.claude/`, root `CLAUDE.md`, `.github/`): it applies
  too, with a `chore/` (or `ci/`, `docs/`, `build/`) branch, since `main` is never committed on.
- A question, an explanation, a review, a release build or publishing: it does not.
- Unclear (e.g. "look at this bug" that may end in a fix): ask the user before editing anything.
- The session already runs in a worktree (its folder is under `.claude/worktrees/`, or
  `git rev-parse --git-dir` differs from `git rev-parse --git-common-dir`): do not create another
  one. Check that its branch is not `main` and work there.

## Steps

1. The session-start update has run (root `CLAUDE.md`), so `timbermaw/main` is up to date.
2. Pick the names from the request: `<desc>`, short kebab-case English (`kill-sound`), and the
   branch `<type>/<desc>`, `<type>` being the Conventional Commits type of the work (`feat`,
   `fix`, `refactor`, `chore`...), the repository's existing convention. Check that it does not
   exist yet:
   ```bash
   cd "/c/Users/Pépé/OneDrive/Documents/WowAddons" && git branch --list "*/<desc>" && git worktree list
   ```
   If a branch with that description already has a worktree, it is work in progress: say so and
   ask whether to continue it (enter that worktree, step 4) or start another.
3. Create the worktree from `timbermaw/main` (the public `main`, so the branch reaches GitHub by a
   plain fast-forward, root `CLAUDE.md`, Publishing), without tracking it, and copy the addon's
   `Dev.lua` into it (the file is ignored by git, so a new worktree has none, and without it the dev
   commands do not exist; skip the copy for tooling-only work):
   ```bash
   cd "/c/Users/Pépé/OneDrive/Documents/WowAddons" && git worktree add --no-track -b "<type>/<desc>" ".claude/worktrees/<desc>" timbermaw/main && cp "/c/Users/Pépé/OneDrive/Documents/WowAddons/<Name>/Dev.lua" "/c/Users/Pépé/OneDrive/Documents/WowAddons/.claude/worktrees/<desc>/<Name>/Dev.lua"
   ```
   Never edit, commit in or switch the branch of the main folder: other sessions start there.
4. Switch the session into it with the `EnterWorktree` tool, `path` set to
   `C:\Users\Pépé\OneDrive\Documents\WowAddons\.claude\worktrees\<desc>`. From then on every read,
   edit and commit happens there. Read the addon's `CLAUDE.md` in the worktree (it is the one of the
   base branch).
5. Tell the user, in French, in one line: the branch, the worktree folder, and that
   `deploy-addon` installs this branch as `<Name>Dev` for testing.

## Testing

`deploy-addon` installs the session's own worktree by default, or any branch the user names. The
`<Name>Dev` title in the game's AddOn list shows the installed branch.

## Committing and finishing

- Commit on the feature branch, in the worktree, only when the user asks (Conventional Commits,
  English).
- Publishing, on the user's ask, follows root `CLAUDE.md` (Publishing): rebase on
  `timbermaw/main` if it moved, `git push timbermaw <type>/<desc>:main`, pull in the main folder.
- Once the branch is published, or abandoned, offer to remove the worktree and the branch:
  `git worktree remove ".claude/worktrees/<desc>"` then `git branch -d "<type>/<desc>"`. Do it on the
  user's yes only, and if the worktree holds uncommitted changes or unmerged commits, list them and
  ask again before any `--force` or `-D`. Leave the session with `ExitWorktree` (`keep`) first if it
  runs inside that worktree.
