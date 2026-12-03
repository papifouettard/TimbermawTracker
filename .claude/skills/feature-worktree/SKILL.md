---
name: feature-worktree
description: Start any change to this repository (an addon's feature or fix, a refactor, tooling) on its own branch, in its own git worktree under .claude/worktrees/, so that parallel sessions never touch each other's files and main is never committed on. It also picks the version level the branch will be released with. Use at the start of every session whose request changes files, right after the session-start update, before editing any file. Not for questions, reviews, release builds or publishing.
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
   ask whether to continue it (enter that worktree, step 5) or start another.
3. Pick the version level from the request, by the rules of root `CLAUDE.md` (Versions): a fix →
   `patch`, added content or a new feature → `minor`, tooling only → `none`, `major` only when the
   user says so. When the request could be read two ways (a fix that adds an option, a "small"
   feature, a change that alters saved data or a command players use), ask before going on, with
   the levels in question and the number each gives.
4. Create the worktree from `timbermaw/main` (the public `main`, so the branch reaches GitHub by a
   plain fast-forward, root `CLAUDE.md`, Publishing), without tracking it, write the level to
   its `.version-bump` file (ignored by git), and copy the addon's `Dev.lua` into it (the file is ignored by git, so a new worktree has
   none, and without it the dev commands do not exist; skip the copy for tooling-only work). The
   last command prints the version `main` has now:
   ```bash
   cd "/c/Users/Pépé/OneDrive/Documents/WowAddons" && git worktree add --no-track -b "<type>/<desc>" ".claude/worktrees/<desc>" timbermaw/main && echo <level> > ".claude/worktrees/<desc>/.version-bump" && cp "/c/Users/Pépé/OneDrive/Documents/WowAddons/<Name>/Dev.lua" "/c/Users/Pépé/OneDrive/Documents/WowAddons/.claude/worktrees/<desc>/<Name>/Dev.lua" && git show "timbermaw/main:<Name>/<Name>.toc" | sed -n 's/^## Version: *//p'
   ```
   Never edit, commit in or switch the branch of the main folder: other sessions start there.
   The `.toc` version is not changed here: only the release commit does it.
5. Switch the session into it with the `EnterWorktree` tool, `path` set to
   `C:\Users\Pépé\OneDrive\Documents\WowAddons\.claude\worktrees\<desc>`. From then on every read,
   edit and commit happens there. Read the addon's `CLAUDE.md` in the worktree (it is the one of the
   base branch).
6. Tell the user, in French, in two lines: the branch and the worktree folder; the level and the
   number it will get if it is published first (the level applied to the version printed above),
   saying that a branch published before it moves it to the next number. Mention that
   `deploy-addon` installs this branch as `<Name>Dev` for testing, and that once they say it is
   tested, the assistant asks whether it was their last change before releasing it.

## Testing

`deploy-addon` installs the session's own worktree by default, or any branch the user names. The
`<Name>Dev` title in the game's AddOn list shows the installed branch.

## Committing and finishing

- Commit on the feature branch, in the worktree, when the user asks or as the first step of its
  release (Conventional Commits, English).
- When the user says the branch is tested, use the `release-addon` skill: it first asks whether
  that was their last change, and releases only on their yes. A level
  that turns out wrong while working (the fix grew into a feature): say so and write the new one
  to the worktree's `.version-bump`.
- Once the branch is published, or abandoned, offer to remove the worktree and the branch:
  `git worktree remove ".claude/worktrees/<desc>"` then `git branch -d "<type>/<desc>"`. Do it on the
  user's yes only, and if the worktree holds uncommitted changes or unmerged commits, list them and
  ask again before any `--force` or `-D`. Leave the session with `ExitWorktree` (`keep`) first if it
  runs inside that worktree.
