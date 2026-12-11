# TimbermawTracker: notes by topic

The details behind `TimbermawTracker/CLAUDE.md`, one file per topic, read when the work touches
that topic. They are outside the addon folder, so they never ship in a release zip.

Moved from `TimbermawTracker/CLAUDE.md` on 2026-12-10 (the user asked for a short CLAUDE.md and a
file per topic), text unchanged. Notes that place code "after", "before" or "in a block" refer to
the single `TimbermawTracker.lua` of 2.17.1 and before; the code itself is the same, now in the
files listed in `TimbermawTracker/CLAUDE.md`.

| File | Read before working on |
|---|---|
| `code.md` | the structure in detail: files, sharing, constants, local limit, global names, saved variables, slash and dev commands |
| `virtual-kills.md` | pops, runners, golden furbolgs, milestones and titles, swarms, giants, the companion itself (size, drag, idle scenes, talk), number formats, the secret (1B) |
| `companion.md` | the companion's wander (10000) and rush (50000) |
| `shop.md` | the shop: currency, items, tiers 4 to 28, cosmetics, shop window |
| `events.md` | golden events (chain, raid, bonus, boss) and their sounds |
| `spells-quests.md` | spells (500M) and quests (5B) |
| `ui.md` | the window, decorations, refresh, loading screens, faction toggle, options and Quartermasters windows, themes, styles, textures |
| `reputation.md` | the kill count, reputation calculation, kill cap watch, game values |
| `history.md` | what each version and branch changed, when, why, and what was tested in game |
| `../raid-bosses.md` | raid bosses (rules R1-R15, a sheet per boss, checklist) |

When a topic changes, update its file here, not only the history; when a new topic grows past a
few lines, give it a file and a line in this table and in `TimbermawTracker/CLAUDE.md`.
