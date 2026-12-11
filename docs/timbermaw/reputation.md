# TimbermawTracker: reputation, kills and game values

Moved from TimbermawTracker/CLAUDE.md on 2026-12-10 (see README.md).

## Kill total
- Kill total (2026-11-27): the user wanted kills counted after the reputation cap, so not from
  reputation gains. Killing blows from the combat log were tried first: the client refused the
  event (in game). Now `UNIT_HEALTH` on any unit (target, focus, nameplates): a unit that is
  dead, not `UnitIsTapDenied` (credit goes to the player or their group) and whose NPC ID (6th
  field of the creature GUID) is in a faction's `mobs` counts once for that faction (`charDb[killsKey]`) (`countedDeaths` by GUID, session
  only). Missed: furbolgs dying with no nameplate shown and not targeted. Counted wrongly: an
  untapped furbolg killed by an NPC in view. Kills before 1.4.0 are lost.
  In game (2026-12-04, 2.8.5): `UnitGUID("nameplate1")` sometimes returned a secret value, and
  indexing `countedDeaths` with it raised "attempted to index a table that cannot be indexed with
  secret keys". A GUID for which `issecretvalue` is true is skipped: that death is not counted.
  In game (2026-11-27): the first test counted nothing; kills were counted once enemy
  nameplates were on, so the window shows a red reminder while `nameplateShowEnemies` is off
  (refreshed on CVAR_UPDATE).
  Timbermaw's `mobs` hold the 13 normal Deadwood/Winterfall IDs from warcraft.wiki.gg; named furbolgs
  are not counted.

## Calculation
- `mult = Mult() = 1 + 0.02 * rank` (Diplomat legacy perk, spell 1225485, applied to every gain).
  `rank` is read from the character's Legacy Tree (`diplomat.Read`: `C_Traits` config of trait
  system 45, the node whose definition's spell is the Diplomat, `currentRank`; Questie's own
  method), cached on PLAYER_ENTERING_WORLD and the TRAIT_* events (registered in pcall), and by
  `/grume diplo`. While it cannot be read, the rank is 0. `/grume diplo` (any player, not listed
  by the help nor the README, the user's wish of 2026-12-06) reads it again and says whether the
  tree could be read. Until 2.8.0 the rank was only the hand-set, account-wide `db.diplo`; from
  2.8.1 to 2.13.0 `db.diplo` (`/grume diplo 0-5`) stood in while the tree could not be read; the
  reading itself was never confirmed in game.
- Per item (`FACTIONS[key].items`: `per` items give `rep`): one line each, the count held (bank
  included) and `floor(floor(count / per) * rep * mult)` ready, or its rate in grey when none.
  "All turn-ins" sums them and gives the standing reached.
- Kill cap `capId = killCap.Id(key)` (see below), `capRep = THRESHOLDS[capId]`. Kills left:
  `ceil((capRep - rep) / perKill)`, `perKill = killRep * mult`, or the gain learned in game for a
  faction with no `killRep` (Barkskin): "?" until one is seen.
- Reputation still needed for Exalted assumes the kills are done up to the cap first:
  `42000 - max(rep, capRep) - itemRep`, then `ItemsFor` gives it per item, items with the same
  rate grouped: `ceil(missing / (rep * mult)) * per`. Not shown when kills give reputation up to
  Exalted (`capId` 8). The window tells the player to keep items until the cap, since kills stop
  giving reputation there and items do not. Barkskin adds a grey line: keep 40 beads for the
  quartermaster (`keep`).
- Kill cap watch (`killCap`, 2026-12-04, untested in game): 3 s after a counted kill, a gain of
  that faction's reputation from 1 s before the kill on is a "gain", none a "miss"; 3 alike in a
  row at one standing settle it in `db.killCaps[key]`: misses set `seen` (that standing is the
  cap, the "(assumed)" mark goes), gains set `gain` (the cap is above it). One gain event counts
  once, so a pack dying together is one verdict. The assumed cap is `assumed` (`/grume cap`, for
  the faction shown, which also clears `seen` and `gain`) or the faction's `cap`. A `db.cap` from
  2.6.0 or earlier becomes Timbermaw's `assumed` once. Dev command `capseen <standing>|off` sets `seen`.
  Known false verdicts: a named furbolg or a turn-in gaining reputation within the window of a
  normal kill past the cap counts as a gain (it takes 3 such events in a row to matter).

## Game values (WoW Forever, third-party guide of November 2026)
- Normal Deadwood (Felwood) and Winterfall (Winterspring) furbolg: 5 reputation. Named ones give
  15 to 25 and are not counted.
- Deadwood Headdress Feather (21377) and Winterfall Spirit Beads (21383): 5 for 50 reputation.
- Kill cap: Wowhead says Honored on Forever, Classic guides and Zockify (kills "until the end of
  Honored") say Revered, untested on Forever. The user chose Revered as default; the addon now
  watches it (see Calculation).
- Severed Legashi Horn (235256) and Blackmaw Pouch (273050): 5 for 100, to Ekkal (Ruins of
  Eldarath, Azshara, 42.0 38.9), said repeatable up to Exalted. Both item IDs come from one guide
  (conquestcapped), unchecked: `/dump C_Item.GetItemInfo(235256)` in game. The first pouch
  turn-in gives 150. Blackmaw Hold dungeon: 5 per furbolg, 100 per boss, reportedly up to
  Friendly only (not tracked).
- Barkskin Burrow (`barkskin`, 2026-12-04, the user's request "a tab for the new faction";
  "Peau-d'écorce" in the French client; the user first called it "Noiregueule", then corrected):
  faction 2747 (Wowhead, confirmed in game by the user on 2026-12-04), Mount Hyjal, starts Hostile 2600/3000, same standing
  bands. Deadwood Tribal Beads (263439, Wowhead): 8 for 150 to Brerufa, said repeatable to
  Exalted (one database says no repeatable source). Beads are also the quartermaster's currency
  (Dala Fairmaw: Barkskin Satchel 15 at Honored, Defender of the Barkskin 25 at Exalted, 135 for
  the whole list). Kill reputation unknown, kills reportedly stop at Revered (one forum post).
  Counted mobs: Deadwood Den Guardian 252063 (Wowhead), Fel-Tender 252096, Totemic 252116, Warden
  259874, Death Mystic 259876 (one guide only); Chieftain Deeproar 259875 is named, not counted.
  Not tracked: Ceremonial Mastic (269025, used for reputation, amount unverified), one-time
  quests (about 5,050 to 5,600). Sources: Zockify, bald.gg, conquestcapped, Wowhead, all
  November-December 2026.

