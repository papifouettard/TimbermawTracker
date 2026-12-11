# TimbermawTracker: window, options, styles and textures

Moved from TimbermawTracker/CLAUDE.md on 2026-12-10 (see README.md).

## Window, refresh, loading screens, faction toggle, options, themes, Quartermasters
- `GetCurrentRep()` reads `C_Reputation.GetFactionDataByID`, falling back to
  `GetFactionInfoByID`. `Progress(rep)` gives standing, earned and size of the standing.
- `BuildText(rep, style)` returns three texts (above the kills line, the kills line, below it;
  no "Standing:" line since 2026-12-04, user's request: the dial's tooltip shows `DescribeRep`):
  the kills line is its own FontString so it can blink.
- `Refresh()` runs on ADDON_LOADED, PLAYER_ENTERING_WORLD, UPDATE_FACTION, BAG_UPDATE and
  PLAYERBANKSLOTS_CHANGED. A reputation higher than the last one seen calls `Flash()`: golden
  shimmer on the window, and the kills line blinks green while kills still give reputation.
- Loading screens (2026-12-05, branch `fix/loading-screen-models`, untested in game): from
  LOADING_SCREEN_ENABLED to LOADING_SCREEN_DISABLED (both registered in pcall) the window and the
  companion are hidden (`frame.loading`, which `Refresh` checks before showing the companion), so
  no PlayerModel of the addon is drawn, animated or loaded and every OnUpdate pauses (all hang on
  the window or the companion); at the end the window takes `db.shown` again and `Refresh` shows
  the companion, its creature set anew. Why: three players with the addon froze on loading
  screens (hearthstone, instance entrance) with the game window flickering, two without it did
  not; the client stayed alive (Alt+F4 saved the variables cleanly) and logged no Lua error. The
  addon's always-shown, always-animated 3D models are the suspect, not proven. Timers
  (`C_Timer`) still run meanwhile: a pop due then shows its runner frozen until the window is back.
  From `fix/release-models-on-loading` (2026-12-06, uncommitted until ported onto the split files
  on 2026-12-10, untested in game): the loading screen also
  empties every model (`frame.models`, filled by `NewModel`; `ClearModel` in pcall); at its end
  each model still shown gets its creature again through `ShowModel` and its gold fog
  (`model.golden`, set by `SetGoldenRunner`). Why: the user's freeze of 2026-12-06 was logged in
  `Logs\gx.log`: on a loading screen the DX12 client failed to create render targets
  ("AllocDescriptors Failed", "RTV view create failed") with VRAM at 46%, then looped on
  restarting its graphics device (80 times in 70 s). Up to about 130 runner models stay alive
  after a dense swarm (pooled, never freed). The addon's part is unproven; DX11 is tested apart.
- `ApplyStyle(style)` runs only when the style changes (backdrop, colors, ornaments, glow).
- Decorations live on the `decor` child frame, above the border: the standing dial (plaque
  centered on the top edge, standing name and progress bar; it takes the mouse and a left drag
  on it moves the window, the user's wish of 2026-11-28, untested in game), the sprig (bottom center), the two
  laurels (sides, the right one mirrored) and the dragon badge (top right: round portrait with
  the feather icon inside the cropped target-frame dragon).
- Faction toggle (2026-12-04, the user's wish, untested in game; two tabs at first, merged into
  one toggle at the user's request the same day): `tabs.button`, a `UIPanelButtonTemplate` button
  18 px under the window, right edge 2 px left of center, "Show <tab>" naming the faction a click
  shows (`tabs.Next`, the next `FACTION_KEYS` entry, cycling). The Quartermasters button sits
  right of it (left edge 2 px right of center, it was centered in 2.7.0), and the combo counter
  44 px under the window, below both (it hung under the Quartermasters button). A click sets
  `db.faction` and clears `currentStyle` so `ApplyStyle` runs again (the badge shows the
  faction's first item). Everything in the window
  follows the faction shown: title, items, kills, style by its standing. `Refresh` watches every
  faction (gains for `killCap`), but only the one shown flashes and makes the
  companion roar. Virtual kills and rewards are shared.
- Options window (2026-11-28, the user's request: a window of its own, not the game's options
  panel; untested in game): `/grume options` or the gear in the window's top right corner
  (`INV_Misc_Gear_01`; user's choice, it was bottom left first; from Revered it sits left of the
  dragon badge, `options.PlaceGear` called by `ApplyStyle`; unverified placement) toggles it, Escape closes it (`UISpecialFrames`).
  Sections: Furbolgs (pops, `db.pop`), Window theme (a dropdown None/Felwood/Winterspring, locked ones
  disabled with "unlocks at N"; the shop themes Azshara and Moonglade listed only once bought;
  "Falling leaves, snow or fireflies", `db.hidden.fall`), Rewards shown (one
  box per `TOGGLES` entry: paws, head (the Hell Bovine too), title, companion, giant (2026-11-28,
  user's request: unchecked, no giant pops; the dev command still forces one), statuette;
  locked until their reward), Cosmetics (2026-12-04, the user's wish: per look a small heading,
  a dropdown of "None" and each item owned, then the Golden Companion checkbox; a look shows once one
  of its items is owned, the section once any is, so nothing unbought is named; same effect as
  the shop's Use buttons until they were removed, through `SHOP.SetLook`). Since then the window's rows are laid out on
  every `options.Sync` (`entries`, `Layout`: `Section`, `Gap` and `Control` take a `visible`
  function) and its height fits what shows. Hiding a reward never locks it. Visual checks use `Shows(key)`
  (unlocked and not hidden); `Unlocked` stays for what is not a visual. `options` is one table
  (`SetPop`, `SetTheme`, `Sync`, `Toggle`, `window`): the slash commands `pop` and `theme` go
  through the same setters, and `Sync` (also called by `Refresh`) keeps the controls in line.
  Check boxes are the stock `UICheckButtonTemplate` with their own labels (`Control`); choices of one among several are dropdowns (`Choice`, since 2026-12-07, the user wanted no more radio buttons).
  Saved variables live in `WTF\`, outside `Interface\AddOns\`: an addon cannot write any other
  file, and this is why an update or a reinstall keeps them.
  Themes (`THEMES`, `db.theme`) are optional and replace only the background color, so the
  standing styles stay the default (`ApplyTheme` runs after `ApplyStyle` on every refresh).
  `ApplyRewards` shows the reward visuals and the virtual kills line (`virtualText`).
- Quartermasters window (2026-12-04, the user's request, untested in game): a "Quartermasters"
  button (`UIPanelButtonTemplate`, `options.quartermasters`) centered under the window, below the
  sprig (user's pick over an icon; the combo line moved under it), toggles a window listing every
  item of `QUARTERMASTERS` (constants at the top: faction, vendor, items with `at` the standing and
  `id`) under its faction: unlocked by the player's standing in white with the standing in green,
  the rest greyed (user's pick over unlocked only); hover shows the item tooltip. A fixed list
  (user's pick over reading the vendor's stock in game). Timbermaw: Meilosh's 14 recipes (zockify,
  IDs from foreverdb.net); Gorn One Eye's Furbolg Medicine Pouch and Totem (zockify only, not in
  client data) and Defender of the Timbermaw (a quest reward) are left out. Barkskin Burrow ("Peau
  d'écorce", the user's second faction; the user first said Blackmaw, which gives Timbermaw
  reputation): Dala Fairmaw's 10 items from three guides, no item IDs (names in English, a question
  mark icon), faction ID 2747 (read in game by the user, 2026-12-04). `GetCurrentRep(factionId)` takes the faction since then. The
  shop's scroll list became `options.NewScrollList`, shared by both windows.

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
  Felwood falling leaves, tinted per leaf): drawn by `tools/make-sprites.ps1`, as is `Smoke.tga`
  (128x128, a soft puff of summed gaussian blobs under a radial window, no hard edge; tinted dark
  for the giant furbolg's shadow; the Lua falls back to `star4` without it), `Feather.tga` (32x32,
  a notched feather on the diagonal) and `Bead.tga` (32x32, a shaded bead), the catch bursts of the
  shop (2026-12-04; the script's run from the assistant's shell was refused, the user runs it).
- `Secret\Bovine.tga` (256x256, not committed): `tools/make-bovine.ps1` cuts the 10 idle frames
  facing the viewer out of the user's Diablo II Hell Bovine sprite sheet (a 4427x5307 GIF in
  their Downloads; frames every 141.2 pixels from (2105, 2835), grey 170 background keyed out),
  with one bounding box for all frames so it does not jitter, into 64x64 cells, 4 per row,
  feet at the bottom. Lua plays it at 10 frames per second with `SetTexCoord`.
- `Icon.tga` (64x64, `## IconTexture` in the AddOn list): `tools/make-icon.ps1` crops
  `tools/icon-source.jpg`, a picture the user supplied (it looks like official Blizzard art).
  That picture is ignored by git and exists only on the user's machine; `Icon.tga` is committed.
- Dragon: the game's own `Interface\TargetingFrame\UI-TargetingFrame-Rare` / `-Elite`, cropped
  with `DRAGON.crop`; the crop values are estimates of the 256x128 layout, not checked.
- CurseForge logo: `tools/make-logo.ps1` draws an original furbolg head in the gold wreath into
  `dist/curseforge-logo.png`. The user's picture was not used there: CurseForge rejects
  trademarked assets as logos.

