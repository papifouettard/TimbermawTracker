# TimbermawTracker

A movable window that tracks Timbermaw Hold reputation (faction 576, "Grumegueules" in the
French client): current standing, feathers and beads held, furbolg kills left, items still
needed for Exalted. The window gets more ornate with each standing.
When the user asks for something about Timbermaw or "Grumegueules" without naming an addon,
it is here.

## Status
- Version 1.5.0 (virtual kills, branch `feat/virtual-kills`). CurseForge project "Timbermaw
  Tracker" created by the user on 2026-11-27, with 1.3.0.
- Virtual kills never tested in game. Unconfirmed: `PlayerModel:SetCreature(7153)` (empty model
  if the creature is not cached), `FACING_RIGHT`, the `ANIM` IDs on the furbolg model (sit 97
  may not exist), `OnModelLoaded`, the table form of `SetLight`, the textures `star4` and
  `UI-Group-LeaderIcon`, all sizes and offsets. Sound kit IDs come from the "Sounds" tab of a
  Wowhead NPC page and are checked in game with `/run PlaySound(id)`: `CRY_SOUND` 357 was
  chosen by the user in game. The secret reward sounds are files (see below).
- Never tested in game so far. Unconfirmed: the Interface number (16001), the dragon crop and
  badge position, the laurel and sprig positions, `SetPortraitToTexture` with an icon file ID,
  whether a login can trigger one spurious gain flash, whether the kill total counts (12.0 may
  hide unit data in combat), and the furbolg NPC IDs on Forever.
- Tested in game by the user on 2026-11-27: the window shows, with the French client's standing
  names; the combat log was refused.

## Structure (TimbermawTracker.lua)
- Constants at the top: game values (`FACTION_ID`, `REP_PER_KILL`, `REP_PER_TURNIN`,
  `ITEMS_PER_TURNIN`, `ITEMS`), standing thresholds in absolute reputation (`THRESHOLDS`,
  1 = Hated ... 8 = Exalted), `CAPS` for the kill cap, `STYLES` per standing, texture paths
  and the dragon crop.
- `GetCurrentRep()` reads `C_Reputation.GetFactionDataByID`, falling back to
  `GetFactionInfoByID`. `Progress(rep)` gives standing, earned and size of the standing.
- `BuildText(rep, style)` returns three texts (above the kills line, the kills line, below it):
  the kills line is its own FontString so it can blink.
- `Refresh()` runs on ADDON_LOADED, PLAYER_ENTERING_WORLD, UPDATE_FACTION, BAG_UPDATE and
  PLAYERBANKSLOTS_CHANGED. A reputation higher than the last one seen calls `Flash()`: golden
  shimmer on the window, and the kills line blinks green while kills still give reputation.
- `ApplyStyle(style)` runs only when the style changes (backdrop, colors, ornaments, glow).
- Decorations live on the `decor` child frame, above the border: the standing dial (plaque
  centered on the top edge, standing name and progress bar), the sprig (bottom center), the two
  laurels (sides, the right one mirrored) and the dragon badge (top right: round portrait with
  the feather icon inside the cropped target-frame dragon).
- Saved variables `TimbermawTrackerDB` (account): `cap` ("honored"/"revered"), `diplo` (0-5),
  `shown`, `point` (window position), `virtualKills`, `theme` (nil or a `THEMES` key). `TimbermawTrackerCharDB` (per character): `kills`.
  Saved variables live in `WTF\`, outside `Interface\AddOns\`: an addon cannot write any other
  file, and this is why an update or a reinstall keeps them.
- Kill total (2026-11-27): the user wanted kills counted after the reputation cap, so not from
  reputation gains. Killing blows from the combat log were tried first: the client refused the
  event (in game). Now `UNIT_HEALTH` on any unit (target, focus, nameplates): a unit that is
  dead, not `UnitIsTapDenied` (credit goes to the player or their group) and whose NPC ID (6th
  field of the creature GUID) is in `FURBOLGS` counts once (`countedDeaths` by GUID, session
  only). Missed: furbolgs dying with no nameplate shown and not targeted. Counted wrongly: an
  untapped furbolg killed by an NPC in view. Kills before 1.4.0 are lost.
  In game (2026-11-27): the first test counted nothing; kills were counted once enemy
  nameplates were on, so the window shows a grey reminder while `nameplateShowEnemies` is off
  (refreshed on CVAR_UPDATE).
  `FURBOLGS` holds the 13 normal Deadwood/Winterfall IDs from warcraft.wiki.gg; named furbolgs
  are not counted.
- Virtual kills (2026-11-27, the user's design): while the window is shown, a furbolg model
  (`runner`, a PlayerModel of NPC 7153) crosses below it every `RUN_DELAY` (15-50 s, user change, timer
  started after the previous run ends) in `RUN_TIME` (1-10 s), random direction. A left click
  counts one in `db.virtualKills` (account-wide), plays the death animation and a rising "+1".
  Hiding the window stops runs (`StopRuns`). `REWARDS` lists the 8 milestones by key; whether
  one is unlocked is derived from the count (`Unlocked(key)`), never stored; a milestone counts
  when crossed, since a golden furbolg adds `GOLDEN_KILLS` (10). User's milestones: 10 paw
  prints, 25 golden furbolg 1/20, 50 head, 100 companion (sits top left, roars on rep gains),
  200 Felwood theme (falling leaves), 500 furbolg cry, 1000 Winterspring theme (snow),
  2000 crowns + golden statuette. From 50, each reward also has a `title` (user's wish: titles
  closer to "legend" each time), shown before the virtual kills line in item quality colors:
  Furbolg Spotter, Furbolg Tracker, Deadwood Hunter, Winterfall Bane, Timbermaw Champion,
  Timbermaw Legend. Titles proposed by the assistant, not reviewed by the user yet.
  Secret reward at 5000 (`secret = true`): title Timbermaw Secret God (artifact color), and
  each catch plays one of `SECRET_SOUNDS` at random (user's choice): `Sounds\Secret1.ogg` and
  `Sounds\Secret2.ogg`, sounds from another game the user supplies. Being third-party assets,
  they stay on this machine: `TimbermawTracker/Sounds/` is ignored by git and make-release.ps1
  copies no subfolder. Without the files `PlaySoundFile` returns false and the 357 cry plays
  (that return value is unverified on this client). The secret is kept
  out of `/grume rewards`, of the "next reward at" text and of the README until reached; then
  the chat announces it and `/grume rewards` lists it.
  Themes (`THEMES`, `db.theme`) are optional and replace only the background color, so the
  standing styles stay the default (`ApplyTheme` runs after `ApplyStyle` on every refresh).
  `ApplyRewards` shows the reward visuals and the virtual kills line (`virtualText`).
- Slash commands `/grume` and `/timbermaw`: no argument toggles the window; `cap`, `diplo`,
  `rewards`, `theme felwood|winterspring|off`, `reset`. Dev mode only, and not listed by the help (user's choice): `preview <standing>|off`
  (shows a standing's style and flashes), `furbolg [golden]` (a run now), `vkills <n>`.

## Calculation
- `mult = 1 + 0.02 * diplo` (Diplomat legacy perk, applied to every gain).
- Turn-ins ready: `floor(count / 5)` per item type, `50 * mult` each. Counts include the bank.
- Kills left: `ceil((capRep - rep) / (5 * mult))` while below the cap.
- Items still needed for Exalted assume the kills are done up to the cap first:
  `ceil((42000 - max(rep, capRep) - itemRep) / (50 * mult)) * 5`. The window tells the player to
  keep items until the cap, since kills stop giving reputation there and items do not.

## Styles (the user likes this color scheme: keep it)
| Standing | Border | Ornaments (`accent` tint) |
|---|---|---|
| below Friendly | thin tooltip border, grey | none |
| Friendly | thin, green | sprig (green) |
| Honored | dialog border, steel blue | sprig and laurels (leaf green) |
| Revered | dialog border, gold, title icon | silver, silver rare dragon |
| Exalted | wider gold border, two title icons, breathing glow | gold, gold elite dragon |

## Textures
- `Laurel.tga` (128x256) and `Sprig.tga` (128x64): drawn by `tools/make-laurel.ps1` in light
  grey and tinted in game with `SetVertexColor`.
- `Paw.tga` (32x32, toes up, rotated in game, tinted brown) and `Leaf.tga` (32x32, diagonal,
  Felwood falling leaves, tinted per leaf): drawn by `tools/make-sprites.ps1`.
- `Icon.tga` (64x64, `## IconTexture` in the AddOn list): `tools/make-icon.ps1` crops
  `tools/icon-source.jpg`, a picture the user supplied (it looks like official Blizzard art).
  That picture is ignored by git and exists only on the user's machine; `Icon.tga` is committed.
- Dragon: the game's own `Interface\TargetingFrame\UI-TargetingFrame-Rare` / `-Elite`, cropped
  with `DRAGON_CROP`; the crop values are estimates of the 256x128 layout, not checked.
- CurseForge logo: `tools/make-logo.ps1` draws an original furbolg head in the gold wreath into
  `dist/curseforge-logo.png`. The user's picture was not used there: CurseForge rejects
  trademarked assets as logos.

## Game values (WoW Forever, third-party guide of November 2026)
- Normal Deadwood (Felwood) and Winterfall (Winterspring) furbolg: 5 reputation. Named ones give
  15 to 25 and are not counted.
- Deadwood Headdress Feather (21377) and Winterfall Spirit Beads (21383): 5 for 50 reputation.
- Kill cap: Wowhead says Honored on Forever, Classic guides say Revered, untested on Forever.
  The user chose Revered as default.
- Not tracked yet: Severed Legashi Horns and Blackmaw Pouches (Forever additions, 5 for 100,
  turned in to Ekkal in Azshara). Their item IDs are unknown, and the horns' repeatability is
  unconfirmed.

## Ideas not done yet
- Track Legashi Horns and Blackmaw Pouches once their item IDs are known.
- Make the logo look more like a furbolg (longer snout, mane), if the user asks.
