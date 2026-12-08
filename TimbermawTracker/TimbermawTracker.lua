-- Timbermaw Tracker: Timbermaw Hold reputation, kills left and pending turn-ins.
-- Values are those reported for WoW Forever (November 2026).

local ADDON_NAME, ns = ...
local DEV_MODE = ns.devMode == true -- set by Dev.lua, present only on a development machine
-- The deploy-addon skill installs the development copy as its own addon, "TimbermawTrackerDev",
-- next to the player's release. Every global name (frames, saved variables, slash commands) comes
-- from the folder name, so the two never share or overwrite anything.
local DEV_SUFFIX = ADDON_NAME:match("^TimbermawTracker(.*)$") or ""
local SLASH = "/grume" .. DEV_SUFFIX:lower()

-- Factions shown in the window, one tab each (FACTION_KEYS gives the tab order; db.faction is the
-- one shown). Per faction:
--   id        faction ID
--   killRep   reputation per normal kill, nil when unknown: then the one seen in game is used
--   cap       standing (CAPS key) where kills are assumed to stop giving reputation, until seen
--   killsKey  charDb field holding the kill total ("kills" is Timbermaw's since 1.0)
--   mobs      normal mobs counted in the kill total, by NPC ID (named and rare ones are not)
--   items     turn-in items: `per` items give `rep` reputation (before the Diplomat bonus)
--   keep      items worth keeping to buy rewards from the quartermaster (Barkskin only)
-- Values are those of third-party WoW Forever guides (November 2026); the ones marked
-- "unverified" come from one source only.
local FACTIONS = {
    timbermaw = {
        id = 576, title = "Timbermaw Hold", tab = "Timbermaw", killRep = 5, cap = "revered", killsKey = "kills",
        -- Deadwood (Felwood) and Winterfall (Winterspring), warcraft.wiki.gg.
        mobs = {
            [7153] = true, [7154] = true, [7155] = true, [7156] = true, [7157] = true, [7158] = true,
            [7438] = true, [7439] = true, [7440] = true, [7441] = true, [7442] = true,
            [10916] = true, [14372] = true,
        },
        items = {
            { id = 21377, label = "Feathers", per = 5, rep = 50 },            -- Deadwood Headdress Feather
            { id = 21383, label = "Beads", per = 5, rep = 50 },               -- Winterfall Spirit Beads
            { id = 235256, label = "Legashi Horns", per = 5, rep = 100 },     -- Severed Legashi Horn, ID unverified
            { id = 273050, label = "Blackmaw Pouches", per = 5, rep = 100 },  -- Blackmaw Pouch, ID unverified
        },
    },
    -- Barkskin Burrow, Mount Hyjal (new in Forever; "Peau-d'écorce" in the French client). Faction
    -- ID from Wowhead, confirmed in game by the user. Kill reputation unknown; kills reportedly
    -- stop at Revered.
    barkskin = {
        id = 2747, title = "Barkskin Burrow", tab = "Barkskin", cap = "revered", killsKey = "barkskinKills",
        -- Deadwood Den Guardian, Fel-Tender, Totemic (Deadwood Den), Warden, Death Mystic (Chieftain
        -- Deeproar's camp); only 252063 confirmed on Wowhead, the others from one guide.
        mobs = { [252063] = true, [252096] = true, [252116] = true, [259874] = true, [259876] = true },
        items = {
            { id = 263439, label = "Tribal Beads", per = 8, rep = 150 }, -- Deadwood Tribal Beads, to Brerufa
        },
        -- Dala Fairmaw sells for beads: Barkskin Satchel (15, Honored), Defender of the Barkskin (25, Exalted).
        keep = { count = 40, text = "Barkskin Satchel (15) and Defender of the Barkskin (25)" },
    },
}
local FACTION_KEYS = { "timbermaw", "barkskin" }

-- Lower bound of each standing, in absolute reputation (1 = Hated ... 8 = Exalted).
local THRESHOLDS = { -42000, -6000, -3000, 0, 3000, 9000, 21000, 42000 }
local EXALTED_MAX = 43000
local CAPS = { honored = 6, revered = 7 }
local STANDING_KEYS = { neutral = 4, friendly = 5, honored = 6, revered = 7, exalted = 8 }
local STANDING_FALLBACK = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }

-- What the furbolg quartermasters sell, with the standing each item needs (`at`: 5 Friendly ...
-- 8 Exalted), listed by the quartermasters window (user's request, 2026-12-04). Unconfirmed in
-- game. Timbermaw Hold: Meilosh's stock per zockify.com, item IDs from foreverdb.net (client data,
-- build 71139). Barkskin Burrow (new in WoW Forever): Dala Fairmaw's stock per zockify.com,
-- wow-pro.com and wowhandbook.com, which give no item IDs (foreverdb.net lists no item needing that
-- standing at all); faction ID 2747 read in game by the user. A nil `faction` shows the standing
-- as unknown.
local QUARTERMASTERS = {
    {
        faction = FACTIONS.timbermaw.id, name = "Timbermaw Hold", vendor = "Meilosh, Felwood",
        items = {
            { at = 5, id = 13484, name = "Recipe: Transmute Earth to Water" },
            { at = 5, id = 22392, name = "Formula: Enchant 2H Weapon - Agility" },
            { at = 5, id = 20253, name = "Pattern: Warbear Harness" },
            { at = 5, id = 20254, name = "Pattern: Warbear Woolies" },
            { at = 6, id = 19445, name = "Formula: Enchant Weapon - Agility" },
            { at = 6, id = 19202, name = "Pattern: Heavy Timbermaw Belt" },
            { at = 6, id = 19326, name = "Pattern: Might of the Timbermaw" },
            { at = 6, id = 19215, name = "Pattern: Wisdom of the Timbermaw" },
            { at = 7, id = 228982, name = "Formula: Enchant Shield - Law of Nature" },
            { at = 7, id = 19218, name = "Pattern: Mantle of the Timbermaw" },
            { at = 7, id = 251470, name = "Plans: Bagh Nakh" },
            { at = 7, id = 251469, name = "Plans: Stormcarver" },
            { at = 7, id = 19204, name = "Pattern: Heavy Timbermaw Boots" },
            { at = 7, id = 19327, name = "Pattern: Timbermaw Brawlers" },
        },
    },
    {
        faction = FACTIONS.barkskin.id, name = "Barkskin Burrow", vendor = "Dala Fairmaw, Mount Hyjal",
        items = {
            { at = 5, name = "Recipe: Sweetpaw Jam" },
            { at = 6, name = "Barkskin Satchel" },
            { at = 6, name = "Pattern: Mooncloth Reagent Bag" },
            { at = 6, name = "Formula: Enchant Gloves - Lotus Claw" },
            { at = 7, name = "Barkskin Baubles" },
            { at = 7, name = "Burrow Barricade" },
            { at = 7, name = "Bear Poking Stick" },
            { at = 7, name = "Wisepaw Totem" },
            { at = 8, name = "Defender of the Barkskin" },
            { at = 8, name = "Recipe: Alchemist's Stone" },
        },
    },
}

-- Window style per standing: anything below Friendly uses the Neutral one.
local TOOLTIP_BORDER = "Interface\\Tooltips\\UI-Tooltip-Border"
local DIALOG_BORDER = "Interface\\DialogFrame\\UI-DialogBox-Border"
local STYLES = {
    [4] = { edge = TOOLTIP_BORDER, size = 16, inset = 4, pad = 10, border = { 0.6, 0.6, 0.6 }, bg = { 0, 0, 0 }, title = "ffd100" },
    -- accent: tint of the ornaments (bottom sprig from Friendly, laurels from Honored).
    [5] = { edge = TOOLTIP_BORDER, size = 16, inset = 4, pad = 10, border = { 0.25, 0.85, 0.25 }, bg = { 0, 0.04, 0 }, title = "40ff40",
            accent = { 0.25, 0.85, 0.25 } },
    [6] = { edge = DIALOG_BORDER, size = 24, inset = 6, pad = 14, border = { 0.55, 0.75, 1 }, bg = { 0.02, 0.05, 0.12 }, title = "4da6ff",
            accent = { 0.45, 0.85, 0.4 }, laurel = true },
    [7] = { edge = DIALOG_BORDER, size = 24, inset = 6, pad = 14, border = { 1, 0.82, 0.2 }, bg = { 0.08, 0.03, 0.12 }, title = "c080ff", icons = 1,
            accent = { 0.85, 0.88, 0.95 }, laurel = true, dragon = "Rare" },
    [8] = { edge = DIALOG_BORDER, size = 32, inset = 8, pad = 16, border = { 1, 0.75, 0.1 }, bg = { 0.12, 0.07, 0 }, title = "ff8000", icons = 2, glow = true,
            accent = { 1, 0.8, 0.25 }, laurel = true, dragon = "Elite" },
}

-- Constants are grouped in tables by theme: a table is one local variable, and the main chunk
-- must stay under Lua's limit of 200 local variables.
local TEXTURES = {
    -- Ornaments drawn by tools/make-laurel.ps1: the left laurel branch (mirrored for the right
    -- side) and the small sprig on the bottom edge.
    laurel = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Laurel",
    sprig = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Sprig",
    leaf = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Leaf", -- tools/make-sprites.ps1
    feather = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Feather", -- tools/make-sprites.ps1
    bead = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Bead", -- tools/make-sprites.ps1
    coin = "Interface\\MoneyFrame\\UI-GoldIcon",
    sparkle = "Interface\\Cooldown\\star4",
}
-- Dragon taken from the game's own target frame (silver = rare, gold = elite). The crop keeps the
-- portrait ring and the dragon around it; the values are estimates of the 256x128 texture layout.
local DRAGON = {
    texture = "Interface\\TargetingFrame\\UI-TargetingFrame-",
    crop = { 146 / 256, 1, 0, 100 / 128 },
    size = { 110, 100 },
    portrait = { x = 4, y = -12, size = 64 },
}

-- Virtual kills: a small furbolg pops up anywhere on the screen now and then and runs a stretch,
-- and a click on it counts one. Unverified in game: the model, its facing, its animations, the
-- sizes and offsets.
local RUN = {
    npc = 7153,                -- Deadwood Warrior, shown with PlayerModel:SetCreature
    delay = { 15, 50 },        -- seconds before the next furbolg
    time = { 1, 10 },          -- seconds a run lasts
    distance = 360,            -- pixels a run covers (about the old crossing below the window)
    size = 56,
    facingRight = math.pi / 2, -- model facing when running to the right; flip if it runs backwards
}
local ANIM = { stand = 0, death = 1, run = 5, roar = 55, sit = 97 } -- AnimationData IDs
-- Companion (reward): dragged anywhere around the window (saved as an offset from the window's top
-- left corner), and every COMPANION.idleDelay seconds it plays an idle scene, never the same twice
-- in a row. Each scene lists AnimationData IDs by preference: the first one the furbolg model has
-- is played (Walk 4, Run 5; EmotePoint 84, SpellCastDirected 53, Stand 0); the sleep has fixed
-- ones (see `sleep`). Unverified in game: which ones the model has, sizes and offsets. The dev
-- command `anim <id>` plays any animation on the companion to find better ones.
-- One table: the main chunk is close to Lua's limit of 200 local variables.
local COMPANION = {
    size = 76,           -- pixels (was 56, then 66; enlarged twice at the user's request)
    facing = RUN.facingRight * 0.3, -- model facing while it sits
    room = 1.6,          -- model frame / size: room for the animations (see companion.box)
    point = { 8, -14 },  -- default offset of its bottom left corner
    idleDelay = 20,      -- seconds
    -- From the secret reward, a click plays this sound (Secret\, supplied by the user); a new click
    -- plays it again only once it is over: `time` is its length (3.24 s, from its MP3 header) plus
    -- a little margin.
    talk = { file = "CompanionTalk.mp3", time = 3.3 },
    -- While it is dragged it plays the free fall (AnimationData Fall 40, else Jump 38; the user's
    -- wish, 2026-12-05), then sits down again where it is dropped. It leans with the motion (the
    -- user's "inertia": leaning right while going right) through the model's roll: `tilt` radians
    -- per pixel per second of horizontal speed, at most `maxTilt`, eased in at `ease` per second.
    -- `tilt` and `maxTilt` set by the user in game with the dev command `tilt` (2026-12-05; a
    -- positive tilt leaned the wrong way); `ease` is the assistant's.
    drag = { anims = { 40, 38 }, tilt = -0.001, maxTilt = 1, ease = 10 },
    walk ={ distance = 60, speed = 30, anims = { 4, 5 } }, -- pixels, pixels per second
    -- Sleep: SleepDown 99, chosen by the user in game with the dev command `anim` (2026-11-28; the
    -- Sleep 100 / EmoteSleep 71 picks glitched, Death 1 then Dead 6 was a stopgap).
    sleep = { time = 8, anim = 99 },
    -- Two more moving scenes on the walk's path, with AnimationData 41 (SwimIdle in the list) and
    -- 42 (Swim), the user's choices in game (2026-11-28).
    float = { anims = { 41 } },
    swim = { anims = { 42 } },
    -- A scene in place with AnimationData 54 (SpellCastOmni in the list), the user's choice in game
    -- (2026-11-28, replacing 47); not said to move, so it plays where it sits for `time` seconds.
    emote = { time = 5, anim = 54 },
    -- Flag: shown only while the arm is out (user, 2026-11-28: it showed from the start and was
    -- misplaced): from `delay` to `delay + hold` seconds into the animation, the scene ending
    -- right after. x, y: the pole's foot (the hand) from the model's center. x 32, y -1, delay 0.7
    -- set by the user in game with the dev command `flag <x> <y> <delay>` (2026-11-28).
    flag = { anims = { 84, 53, 0 }, delay = 0.7, hold = 3, x = 32, y = -1 },
    -- Wander (reward at 10000, the user's design, 2026-12-03): every `delay` seconds (1 to 3
    -- minutes, the user's numbers) it walks to a new spot up to `distance` pixels away (the user's
    -- number), in any direction. `min` (so the move shows), `speed` (pixels per second) and
    -- `retry` (seconds to wait while another scene plays) are the assistant's.
    wander = { delay = { 60, 180 }, distance = 300, min = 80, speed = 40, retry = 5, anims = { 4, 5 } },
    -- Rush (reward at 50000, the user's design, 2026-12-03): a furbolg running within `radius`
    -- pixels of it (the user's number) makes it rush at the furbolg at `speed` pixels per second and
    -- catch it on contact (`reach` pixels between centers), as a click would. A furbolg faster than
    -- the rush gets away (the user's "it may miss a furbolg too fast"). Then it runs back to its
    -- place at `back` pixels per second. `speed` is to be tuned in game (dev command `rush
    -- <speed>`); `tick` (seconds between two looks around), `strike` (AnimationData by preference:
    -- AttackUnarmed 16, Attack1H 17, BattleRoar 55, played `strikeTime` seconds on a catch) and the
    -- other numbers are the assistant's.
    rush = { radius = 400, speed = 220, back = 120, reach = 20, tick = 0.1, anims = { 5, 4 },
             strike = { 16, 17, 55 }, strikeTime = 0.5 },
}
local GOLDEN = {
    odds = 6,     -- one run in `odds` is golden, at random (user's choice)
    sound = 3175, -- plays when a golden furbolg pops up, chosen by the user in game
    kills = 10,   -- virtual kills for a golden furbolg
}
local PAW = {
    texture = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Paw", -- tools/make-paw.ps1
    step = 14,    -- pixels between two paw prints
    pool = 200,   -- enough for a swarm (prints are recycled oldest first)
}
-- Swarm (reward, the user's design): about one pop in `odds`, at random, is a swarm instead of
-- one furbolg: `size` furbolgs pop up at random moments during `time` seconds, each running for
-- `runTime` seconds, golden 1 in `goldenOdds`. One swarm in `allGoldenOdds`, at random, is all
-- golden (user's wish). Each level of the shop's Swarm Frenzy multiplies the catches of a swarm by
-- its `frenzy.factors` entry, and `frenzy.extra[level]` seconds are added to `time` (user's numbers).
local SWARM = {
    odds = 15,
    size = { 55, 65 },
    time = 10,
    -- Level 3: x1.30 and no time of its own (user, 2026-12-06; x1.35 and 3 s more until 2.10.0).
    frenzy = { factors = { 1.2, 1.25, 1.3 }, extra = { [0] = 0, 3, 6, 6 } },
    dense = 2,          -- Dense Swarm (10q tier, 10Q): that many times SWARM.size furbolgs
    runTime = { 1, 3 },
    goldenOdds = 10,
    allGoldenOdds = 6,
}
-- Giant furbolg (reward at 1000, the user's design): as often as an all-golden swarm (one pop in
-- SWARM.odds * SWARM.allGoldenOdds), a furbolg the size of the window rises out of a shadow in front
-- of it and stays `time` seconds. Each click is a hit: the Nth click gives N virtual kills, up to
-- `maxHit`, then `maxHit` per click. Animations by preference, as for the companion: ReadyUnarmed
-- 25 or Stand 0 between hits, CombatWound 9, StandWound 8 or CombatCritical 10 for a hit, BattleRoar
-- 55 when it comes. The shadow (smoother since the first try, user's feedback): eased transitions,
-- a dark fog clearing evenly off the model while it fades in (reversed when it goes) and soft dark
-- smoke puffs around it. Unverified in game: animations, fog values, look.
local GIANT = {
    odds = SWARM.odds * SWARM.allGoldenOdds,
    time = 10,
    maxHit = 10,
    -- Giant Crush (1B tier, user's): the giant stays `time` seconds longer and the Nth hit is worth
    -- N x factor^N, with no cap (the user's "x1.15 per click on top of the growing hit", then 1.1
    -- after their test, 2026-12-06).
    crush = { time = 5, factor = 1.1 },
    hitTime = 0.5,                          -- seconds of a hit animation
    shadeIn = 2, shadeOut = 1.6,            -- seconds of the shadow effect when it comes and goes
    shade = { 0.22, 0.05, 0.32 },           -- fog and smoke color
    -- Smoke puffs (Smoke.tga, tools/make-sprites.ps1): how many, peak alpha behind and in front.
    smoke = { texture = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Smoke", puffs = 8, alpha = 0.85, frontAlpha = 0.5 },
    anims = { idle = { 25, 0 }, hit = { 9, 8, 10 }, come = { 55, 0 } },
}
-- Golden events (reward at 20000, the user's design, 2026-12-04): a lone golden furbolg the player
-- clicks (not one of a swarm or an event, not one the companion catches) sets off one of these at
-- random. Every gain and every loss goes through the shop multipliers, combo and Well Fed (the
-- user's rule: "everything, all the time"); losses come off the shop balance, never below 0, so no
-- reward nor title is locked again (the user's choice). Numbers marked "user" are theirs, the rest
-- the assistant's. Animations by preference, as for the companion. Unverified in game: the
-- animations, the boss's sounds, places and sizes.
local EVENTS = {
    -- 9 more golden furbolgs (user), one after another, each worth 1.9 times the one before (user;
    -- twice until 2026-12-04), rounded, running any way, vertically too (user); the first that gets
    -- away ends the chain (user).
    -- time: seconds a run lasts (longer with Heavy Paws); gap: seconds before the next one pops.
    -- Golden Tithe (10q): each runner caught also gives `tithe` of the balance (the user's 1%,
    -- 2026-12-06; the nth gave n x 0.2% until then). Chain of
    -- Love (10T tier, the user's, 2026-12-06): each runner x`love.factor` the one before, and
    -- `love.extra` more runners (x2.1 and 2 more at first, then x2.2 and 12 in all, then x2.4, x2.5, x3).
    chain = { count = 9, factor = 1.9, time = { 2, 5 }, gap = 0.6, tithe = 0.01, love = { factor = 3, extra = 3 } },
    -- Furbolgs pop up for `time` seconds (user: 15), at most `max` at once (user: 8), every `spawn`
    -- seconds, and attack the companion: each strikes every `every` seconds and steals `steal` (user:
    -- 12, was 5), dies after `hits` clicks (user: 3) and is worth `worth` (user: 350, was 250), plus
    -- what it stole, given back (user, 2026-12-04). They come from `from`
    -- pixels away at `speed` pixels per second (slower with Heavy Paws) and stand `ring` pixels from
    -- the companion's center; when the time is over, those left run away for `flee` seconds.
    -- Shop (user, 2026-12-04): Raid Ready adds `readyTime` seconds (and doubles the gains); with
    -- Crushing Blow a click hits every raider whose center is within `crush.radius` pixels of it
    -- (the user's 60, measured center to click), every raider killed gives `factor` times, a bonus
    -- the shop does not mention, and one in `odds` gives `lucky` times on top of it (user,
    -- 2026-12-05: x2 then x3, so x6; x3 one time in 4 only until 2.8.9, x2 only in 2.8.9-2.8.10).
    raid = {
             readyTime = 10, crush = { radius = 60, factor = 2, odds = 4, lucky = 3 }, time = 15, max = 8, spawn = { 0.3, 1 }, every = 1, steal = 12, hits = 3, worth = 350,
             from = { 220, 320 }, speed = 140, ring = 46, flee = 1.2,
             -- AQ20 (1B tier) and AQ40 (10T tier, needs AQ20), the user's: kills worth `worth` times,
             -- strikes steal `steal` times, each on top of the other; with AQ20 raiders keep coming
             -- past `max`, sharing the ring's slots; AQ40 adds `time` seconds. With AQ20 the nth raider killed in a
             -- raid is also worth `ramp`^n (the user's "per monster killed", 2026-12-06: x1.05, then 1.1).
             -- AQ40 also brings `crowd` times as many raiders (the user's, 2026-12-06): each wave
             -- spawns `crowd` of them, and the outer ring's cap `aq20.max` is multiplied too. With
             -- AQ40 Crushing Blow's crit gives `lucky` times instead of `crush.lucky` (the user's, same day).
             aq20 = { worth = 4, steal = 8, max = 24, ramp = 1.1 },
             aq40 = { worth = 4, steal = 8, time = 5, crowd = 2, lucky = 10 },
             anims = { run = { 5, 4 }, attack = { 16, 17 }, wound = { 9, 8, 10 }, guard = { 25, 0 } } },
    -- The player gets `share` of their balance (user: 5%), at least 1 before the multipliers.
    -- Lucky Find (10q tier) raises it: SHOP.Value("lucky").
    bonus = { share = 0.05 },
    -- Tribute (the user's, 2026-12-06): from tier 7 (`from`, a REWARDS key) a fifth event takes
    -- `share` of the balance, with no multiplier. It plays `odds` of the time, raid or not, and
    -- the others share the rest evenly: 15% each, 20% each without the raid. `share` 10% since
    -- the C'Thun curse (the user's, 2026-12-06; 5% before).
    tribute = { share = 0.1, from = "tier7", odds = 0.4 },
    -- C'Thun's curse (tier 7, the user's design, 2026-12-06): a chain, boss or raid set off by a
    -- lone golden furbolg (not Ancestral Call, the assistant's reading) is cursed one time in
    -- `odds[kind]`, the golden furbolg looking the same. Shares are of the balance, with no
    -- multiplier, on top of the event's usual gains and losses (the user's "they add up").
    -- Cursed chain: it does not end when a runner gets away, each one getting away takes
    -- `chain.loss`, each caught gives `chain.gain` INSTEAD of its usual value (the user's, after the
    -- simulation made it a jackpot); the runners have a red aura. Cursed boss: a red
    -- aura, each shield missed takes `boss.loss` (Shield Wall still blocks it), each sword hit
    -- gives `boss.gain`. Cursed raid: one raider in `raid.odds` is a silithid (`raid.npc`, Vekniss
    -- Soldier, the assistant's unverified pick) whose strikes take `raid.steal` each, never given
    -- back (the user's rule); killed, it is worth a raider.
    -- C'Thun (same date): from tier 7 his portrait (`npc`, `zoom`; unverified, dev command
    -- `cthun <npc> <zoom>`) takes the Hell Bovine's place before the virtual kills line, `unlock`
    -- plays when the tier is reached, and every `every`th furbolg killed (catches, the companion's
    -- too, and raiders; not giant hits nor silithids) plays one of `wounds` instead of the usual
    -- sound. `kills` counts them, session only. `aura` and `fog`: the red of the cursed look.
    curse = {
        from = "tier7",
        odds = { boss = 3, chain = 4, raid = 5 },
        chain = { loss = 0.01, gain = 0.005 },
        boss = { loss = 0.02, gain = 0.005 },
        raid = { odds = 4, steal = 0.01, npc = 15229 },
        aura = { 1, 0.1, 0.05 },
        fog = { r = 0.85, g = 0.05, b = 0.05, near = 0, far = 20 },
        cthun = { npc = 15727, zoom = 1, every = 20, kills = 0, wounds = {} }, -- files set below
    },
    -- A boss (user: NPC 247207) faces the player for `time` seconds (user: 20) in the middle of the
    -- screen, `size` pixels. A shield shows on its left every 1 to 2 seconds for 1 second (user): a
    -- click blocks the blow, otherwise it hits for `loss` (user: 200, was 100). A sword shows on its
    -- right every 1 to 3 seconds for 1 second (user): a click is a bleeding hit worth `worth` (user:
    -- 2300, was 2500),
    -- otherwise the swing misses. The boss strikes when the shield is clicked or when its blow lands.
    -- With the shop's Mega-Boss, gains are multiplied by `mega.gain` and losses by `mega.loss`
    -- (user, 2026-12-05; both x3 until then).
    -- World Boss (10T tier, needs Mega-Boss, user's): the nth sword hit of a fight is worth `world`
    -- ^ (n - 1) times the first. Shield Wall (10q tier, needs World Boss, the user's, 2026-12-06):
    -- once a fight, a shield missed while a series is on is blocked all the same (no loss, the series
    -- goes on), shown by a Divine Shield bubble (`wall`: icon unverified on this client, size in
    -- pixels and fade in seconds the assistant's) where the shield was.
    boss = { npc = 247207, mega = { gain = 3, loss = 4 }, world = 10, time = 20,
             wall = { icon = "Interface\\Icons\\Spell_Holy_DivineIntervention", size = 110, fade = 1.5 }, size = 260, button = 48, gap = 40,
             shield = { every = { 1, 2 }, show = 1, loss = 200, icon = "Interface\\Icons\\INV_Shield_06" },
             sword = { every = { 1, 3 }, show = 1, worth = 2300, icon = "Interface\\Icons\\INV_Sword_04" },
             anims = { come = { 55, 0 }, ready = { 26, 25, 0 }, strike = { 17, 16, 18 }, wound = { 9, 8, 10 } },
             -- Sound kit IDs, all listed in Wowhead's WoW Forever sound database (2026-12-04; the
             -- user asked for the boss to be heard when it strikes and is hit, a shield sound on a
             -- block and a strike sound such as Mortal Strike on a hit). The boss is the Blackmaw
             -- Behemoth, a furbolg: its own sounds (Wowhead's Sounds tab of NPC 247207) are
             -- mFurbolgAttack1 355 (`attack`, any strike), mFurbolgAttackCritical1 356 (`blow`, a
             -- blow that lands), mFurbolgWound1 358 (`wound`), mFurbolgStand3 360 (`come`).
             -- m2hAxeHitMetalShield1a 163 (`block`), SPELL_WR_MORTAL_STRIKE_44_01 291314
             -- (`bleed`), MissWhoosh2Handed 369829 (`miss`). Tune with the dev command `bosssound`.
             sounds = { attack = 355, blow = 356, wound = 358, come = 360, block = 163, bleed = 291314, miss = 369829 } },
}
-- C'Thun's sound files, in the addon folder (outside the table, which the economy simulation
-- reads: it cannot evaluate ADDON_NAME).
EVENTS.curse.cthun.unlock = "Interface\\AddOns\\" .. ADDON_NAME .. "\\CThunDeathIsClose.ogg"
for _, letter in ipairs({ "A", "B", "C" }) do
    table.insert(EVENTS.curse.cthun.wounds, "Interface\\AddOns\\" .. ADDON_NAME .. "\\CThunWound" .. letter .. ".ogg")
end
-- Shop (reward at 5000; items, levels and prices are the user's, 2026-12-03): virtual kills are
-- spent on upgrades with levels. db.virtualKills stays the lifetime total that unlocks rewards and
-- db.spent what was spent, so spending never locks a reward; the balance is their difference.
-- db.shop[key] is an item's level (nil = 0); values[1] is the value without it, values[n + 1] at
-- level n, prices[n] the price of level n. Describe(value) says what a value does. `text`, the
-- tooltip, is a string or a function(value) given the next level's value (SHOP.Text). The functions
-- and the window are added further down (Value, Balance, Combo, Gain, Miss, Next, Buy, ShowCombo,
-- Sync, Toggle).
-- Combo: from the `combo.from`th catch in a row, gains are multiplied; a normal furbolg getting
-- away breaks the row, a swarm runner getting away does not ("events do not break the combo").
-- unlocks[n]: the REWARDS key that must be reached before level n can be bought or is shown (an
-- item whose first level is locked is not listed at all). Levels past the shop's own come with
-- the 1M milestone (`upgrades`) and the 1B one (`secret`, so they stay hidden until then).
-- A chain (`combo.stacks`, `associate.chain`) is items each needing the one before: the value of
-- the last one bought holds (SHOP.Chain), so each item's values[1] is the one before's top value.
local SHOP = {
    combo = { from = 5, stacks = { "stack", "mega", "ultra", "giga" } },
    heavy = { "heavy", "thicc" }, -- Heavy Paws, then Thicc Paws: a chain (SHOP.Chain)
    -- The companion's rush: radius x1.5 and speeds x1.75 per item of the chain bought (the user's
    -- x2 / x2.5, then their bonus halved at their request).
    associate = { chain = { "associate", "best" }, radius = 1.5, speed = 1.75 },
    streak = 0, -- catches and giant hits in a row, this session
    -- Items or levels taken out of the shop, with all their old prices: a saved level past the
    -- levels the item still has (none for an item gone) is refunded once, at load (the user's
    -- removals of 2026-12-06, and Lucky Find's level 2 on 2026-12-07; the refund the assistant's).
    retired = { spoils = { 5e16 }, plunder = { 1e17 }, instinct = { 2e17 }, lucky = { 1e16, 1e19 } },
    -- Tiers 6 to 28 (the user's, 2026-12-06; 20 at first): tier n (REWARDS key "tier" .. n, reached at
    -- 10 x 1000^n) opens a Pure Gold level worth gold[n - from + 1] for 100 x 1000^n, three Well
    -- Fed levels x fed[i] times 10^(n - 3) for fedPrices[i] x 1000^n (50 / 500 / 5000), and a
    -- Combo level x(n + 3) for 500 x 1000^n. Added after FormatKills, with their REWARDS
    -- entries. Pure Gold goes x5 a tier, x4 when x5 would give an uneven number (the user's rule).
    tiers = { from = 6, to = 28, fed = { 1, 2.5, 5 }, fedPrices = { 50, 500, 5000 },
              gold = { 5000, 25000, 125000, 500000, 2.5e6, 1e7, 5e7, 2.5e8, 1e9, 5e9, 2.5e10,
                       1e11, 5e11, 2.5e12, 1e13, 5e13, 2.5e14, 1e15, 5e15, 2.5e16, 1e17, 5e17,
                       2.5e18 } },
    items = {
        { key = "bait", name = "Bait", text = function(v) return "Furbolgs pop up " .. math.floor((1 - v) * 100 + 0.5) .. "% sooner." end,
          prices = { 1000, 7000, 20000, 50000000 }, values = { 1, 0.9, 0.8, 0.7, 0.6 },
          unlocks = { nil, nil, nil, "upgrades" },
          Describe = function(v) return "delay between pops x" .. v end },
        { key = "eye", name = "Golden Eye", text = function(v) return "1 furbolg in " .. v .. " is golden." end,
          prices = { 2000, 15000 }, values = { GOLDEN.odds, 5, 4 },
          Describe = function(v) return "1 in " .. v .. " is golden" end },
        -- Text and Describe set after FormatKills: values reach 10T. Levels 6+ come with the tiers.
        { key = "gold", name = "Pure Gold",
          -- Level 5 (10q tier): 100q since 2026-12-06 (assistant's proposal after a simulation, the user's yes; 20q the user's before, 10T tier for 100T at first, then 1Q).
          prices = { 1500, 4000, 20000000, 100000000, 1e17 }, values = { GOLDEN.kills, 15, 20, 40, 80, 1000 },
          unlocks = { nil, nil, "upgrades", "upgrades", "tier5" } },
        { key = "heavy", name = "Heavy Paws", text = function(v) return "Furbolgs run x" .. v .. " slower." end,
          prices = { 1000, 2500 }, values = { 1, 1.5, 2 },
          Describe = function(v) return "run time x" .. v end },
        -- Thicc Paws (1B tier, the user's): Heavy Paws from x2 to x3 (SHOP.heavy chain).
        { key = "thicc", name = "Thicc Paws", text = function(v) return "Furbolgs run x" .. v .. " slower." end,
          prices = { 100000000000 }, values = { 2, 3 }, requires = "heavy", unlocks = { "secret" },
          Describe = function(v) return "run time x" .. v end },
        -- Swarm Frenzy (the user's, 2026-12-05). Value: the level bought (0-3). The nth furbolg
        -- caught in a swarm is worth its base times SWARM.frenzy.factors[level]^n, rounded up
        -- (x1.2, x1.44, x1.728... at level 1), and swarms last SWARM.frenzy.extra[level] seconds
        -- longer. Companion catches count too (user's choice). Level 2 comes with 1M, 3 with 1B.
        { key = "frenzy", name = "Swarm Frenzy", text = function(v)
              return "Each swarm catch worth x" .. SWARM.frenzy.factors[v] .. " the last; swarms last "
                  .. SWARM.time + SWARM.frenzy.extra[v] .. " s."
          end,
          -- Level 3: 1T since 2026-12-06 (200B before, the user's).
          prices = { 3000, 150000000, 1000000000000 }, values = { 0, 1, 2, 3 }, unlocks = { nil, "upgrades", "secret" },
          Describe = function(v)
              return v == 0 and "no frenzy"
                  or ("x" .. SWARM.frenzy.factors[v] .. " per catch, swarms last "
                      .. SWARM.time + SWARM.frenzy.extra[v] .. " s")
          end },
        -- Dense Swarm (the user's; 10q tier since 2026-12-06, for 10Q (the assistant's price after a simulation, 1Q the user's); a 10Q tier of its own before,
        -- 10T tier for 200T at first, then 20q). Value: what SWARM.size is multiplied by.
        { key = "dense", name = "Dense Swarm", text = "Swarms bring " .. SWARM.dense .. " times as many furbolgs.",
          prices = { 1e19 }, values = { 1, SWARM.dense }, unlocks = { "tier5" },
          Describe = function(v) return v == 1 and "normal swarms" or ("x" .. v .. " furbolgs per swarm") end },
        -- The texts of Combo and its stacks are set after this table: they read SHOP.combo.from.
        -- Level 6 (x7, 10T tier): the user's, 2026-12-06, at 5q, then 50q (assistant's proposal after a simulation, the user's yes).
        -- Level 7 (x8, 10q tier, 500q): the user's, 2026-12-06. Levels 8+ come with the tiers.
        { key = "combo", name = "Combo",
          prices = { 2000, 10000, 25000, 10000000000, 2e13, 5e16, 5e17 }, values = { 1, 2, 3, 4, 5, 6, 7, 8 },
          unlocks = { nil, nil, nil, "secret", "tier4", "tier4", "tier5" },
          Describe = function(v) return v == 1 and "no combo" or ("x" .. v .. " from 5 in a row") end },
        -- The combo multiplier applies once more every `combo.from` catches in a row, up to `value`
        -- times: with Combo x2, x2 from 5, x4 from 10 (the user's numbers; one stack per 5 catches
        -- is the assistant's reading). Needs Combo first (`requires`).
        { key = "stack", name = "Heavy Combo",
          prices = { 50000 }, values = { 1, 2 }, requires = "combo",
          Describe = function(v) return v == 1 and "combo applies once" or ("combo stacks up to " .. v .. " times") end },
        -- Mega and Ultra Combo: the same, up to 3 and 4 times (1M and 1B, the user's).
        { key = "mega", name = "Mega Combo",
          prices = { 5000000 }, values = { 2, 3 }, requires = "stack", unlocks = { "upgrades" },
          Describe = function(v) return "combo stacks up to " .. v .. " times" end },
        { key = "ultra", name = "Ultra Combo",
          prices = { 5000000000 }, values = { 3, 4 }, requires = "mega", unlocks = { "secret" },
          Describe = function(v) return "combo stacks up to " .. v .. " times" end },
        -- Giga Combo (10T tier, the user's "after Mega", read as after Ultra to keep the chain).
        { key = "giga", name = "Giga Combo",
          prices = { 1e13 }, values = { 4, 5 }, requires = "ultra", unlocks = { "tier4" },
          Describe = function(v) return "combo stacks up to " .. v .. " times" end },
        { key = "giant", name = "Giant Blow", text = function(v) return "Hits on a giant can reach " .. v .. "." end,
          prices = { 1500, 3000 }, values = { GIANT.maxHit, 15, 20 },
          Describe = function(v) return "up to " .. v .. " per hit" end },
        -- Giant Crush (1B tier, the user's): see GIANT.crush.
        { key = "giantcrush", name = "Giant Crush", text = "Giants stay " .. GIANT.crush.time
              .. " s longer; hits have no cap and grow x" .. GIANT.crush.factor .. " per click.",
          prices = { 150000000000 }, values = { 0, 1 }, unlocks = { "secret" }, -- 150B (500B at first, the user lowered it)
          Describe = function(v) return v == 0 and "giant hits capped"
              or ("giant hits uncapped, x" .. GIANT.crush.factor .. " per click") end },
        -- Golden events items, from 1M (the user's, 2026-12-04).
        -- Value: the level bought (0-1); the multipliers are EVENTS.boss.mega.
        { key = "megaboss", name = "Mega-Boss", text = "Boss fight gains x" .. EVENTS.boss.mega.gain
              .. ", losses x" .. EVENTS.boss.mega.loss .. ".",
          prices = { 10000000 }, values = { 0, 1 }, unlocks = { "upgrades" },
          Describe = function(v)
              local mega = EVENTS.boss.mega
              return v == 0 and "boss gains and losses x1"
                  or ("boss gains x" .. mega.gain .. ", losses x" .. mega.loss)
          end },
        -- World Boss (10T tier, the user's; 10T since their test, 1q the assistant's first guess):
        -- EVENTS.boss.world.
        { key = "worldboss", name = "World Boss", text = "Each sword hit of a boss fight is worth x"
              .. EVENTS.boss.world .. " the one before, until a blow gets past your shield.",
          prices = { 1e13 }, values = { 0, 1 }, requires = "megaboss", unlocks = { "tier4" },
          Describe = function(v) return v == 0 and "sword hits all alike"
              or ("each sword hit x" .. EVENTS.boss.world .. " the one before") end },
        -- Shield Wall (10q tier, the user's, 2026-12-06; 100q, the assistant's price after a simulation, 10q the user's): see EVENTS.boss.wall.
        { key = "wall", name = "Shield Wall", text = "Once a boss fight, a blow that would break your World Boss series is blocked.",
          prices = { 1e17 }, values = { 0, 1 }, requires = "worldboss", unlocks = { "tier5" },
          Describe = function(v) return v == 0 and "no shield wall"
              or "one missed shield blocked per fight during a series" end },
        { key = "ready", name = "Raid Ready", text = function(v)
              return "Raid kills x" .. v .. "; raids last " .. EVENTS.raid.time + EVENTS.raid.readyTime .. " s."
          end,
          prices = { 20000000 }, values = { 1, 2 }, unlocks = { "upgrades" },
          Describe = function(v)
              return "raid gains x" .. v .. ", " .. EVENTS.raid.time + (v > 1 and EVENTS.raid.readyTime or 0) .. " s"
          end },
        { key = "crush", name = "Crushing Blow", text = "Raid clicks also hit raiders within "
              .. EVENTS.raid.crush.radius .. " px; 1 kill in " .. EVENTS.raid.crush.odds .. " gives x"
              .. EVENTS.raid.crush.lucky .. ".",
          prices = { 50000000 }, values = { 0, 1 }, unlocks = { "upgrades" },
          Describe = function(v)
              local set = EVENTS.raid.crush
              return v == 0 and "one raider per click"
                  or ("clicks cleave " .. set.radius .. " px, 1 in " .. set.odds .. " kills x" .. set.lucky)
          end },
        -- AQ20 (1B tier) and AQ40 (10T tier), the user's; prices not given, 500B and 500T the
        -- assistant's. See EVENTS.raid.aq20 / aq40.
        { key = "aq20", name = "AQ20", text = "Raiders worth x" .. EVENTS.raid.aq20.worth .. " and steal x"
              .. EVENTS.raid.aq20.steal .. "; each kill of a raid worth x" .. EVENTS.raid.aq20.ramp
              .. " the last; they keep coming even when the ring is full.",
          prices = { 200000000000 }, values = { 0, 1 }, unlocks = { "secret" }, -- 200B, the user's
          Describe = function(v) return v == 0 and "no AQ20" or ("raiders x" .. EVENTS.raid.aq20.worth
              .. ", x" .. EVENTS.raid.aq20.ramp .. " per kill, steal x" .. EVENTS.raid.aq20.steal .. ", no limit") end },
        { key = "aq40", name = "AQ40", text = "Raids last " .. EVENTS.raid.aq40.time .. " s longer and bring x"
              .. EVENTS.raid.aq40.crowd .. " raiders; raiders worth x"
              .. EVENTS.raid.aq40.worth .. " and steal x" .. EVENTS.raid.aq40.steal
              .. " again; Crushing Blow's lucky kills give x" .. EVENTS.raid.aq40.lucky .. ".",
          prices = { 5e14 }, values = { 0, 1 }, requires = "aq20", unlocks = { "tier4" },
          Describe = function(v) return v == 0 and "no AQ40" or ("raids +" .. EVENTS.raid.aq40.time .. " s, x"
              .. EVENTS.raid.aq40.crowd .. " raiders, raiders x"
              .. EVENTS.raid.aq40.worth .. ", steal x" .. EVENTS.raid.aq40.steal .. " again, lucky kills x"
              .. EVENTS.raid.aq40.lucky) end },
        -- Chain of Love (10T tier, 5T, the user's): EVENTS.chain.love.
        { key = "love", name = "Chain of Love", text = "Golden chains: each furbolg worth x" .. EVENTS.chain.love.factor
              .. " the one before, and " .. EVENTS.chain.love.extra .. " more furbolgs.",
          prices = { 5000000000000 }, values = { 0, 1 }, unlocks = { "tier4" },
          Describe = function(v) return v == 0 and "chains as they are"
              or ("chains x" .. EVENTS.chain.love.factor .. " per furbolg, "
                  .. EVENTS.chain.count + EVENTS.chain.love.extra .. " furbolgs") end },
        -- Golden Tithe (10q tier, the assistant's proposal; 1% a runner, the user's): EVENTS.chain.tithe.
        { key = "tithe", name = "Golden Tithe", text = "Each furbolg of a golden chain also gives "
              .. EVENTS.chain.tithe * 100 .. "% of your balance.",
          prices = { 2e16 }, values = { 0, 1 }, unlocks = { "tier5" },
          Describe = function(v) return v == 0 and "no tithe"
              or ("chain catches give " .. EVENTS.chain.tithe * 100 .. "% of the balance") end },
        -- Lucky Find (10q tier, the assistant's proposal). Value: the bonus event's share.
        { key = "lucky", name = "Lucky Find", text = function(v) return "The bonus event gives " .. v * 100 .. "% of your balance." end,
          prices = { 1e16 }, values = { EVENTS.bonus.share, 0.075 }, unlocks = { "tier5" },
          Describe = function(v) return "bonus " .. v * 100 .. "% of the balance" end },
        -- Text and Describe set after FormatKills: values reach 5e17. Levels 16+ come with the tiers.
        { key = "fed", name = "Well Fed",
          prices = { 20000, 100000, 500000, 4000000, 20000000, 50000000, 4000000000, 20000000000, 50000000000,
                     2e13, 1e14, 5e14, 5e16, 5e17, 5e18 },
          values = { 1, 2, 3, 5, 7, 9, 12, 15, 18, 24, 30, 50, 100, 200, 300, 500 },
          -- Levels 13-15 (x200/x300/x500, 10q tier): the user's, 2026-12-06, at 5q/20q/100q, then 1Q/10Q/100Q (assistant's prices after a simulation, the user's yes), then 50q/500q/5Q (the user's, same day).
          unlocks = { nil, nil, nil, "upgrades", "upgrades", "upgrades", "secret", "secret", "secret",
                      "tier4", "tier4", "tier4", "tier5", "tier5", "tier5" } },
        -- Totem of Greeeed (10T tier, the user's; 1q, 1Q at first by a typo):
        -- SPELLS.totem.greeeed; text and Describe are set after SPELLS, which comes later.
        { key = "greeeed", name = "Totem of Greeeed",
          prices = { 1e15 }, values = { 0, 1 }, unlocks = { "tier4" } },
        -- Innervation (10T tier, 2q, the user's, 2026-12-06): a mana point every
        -- SPELLS.innervate seconds instead of SPELLS.regen (SPELLS.Regen); texts set after SPELLS.
        { key = "innervate", name = "Innervation",
          prices = { 2e15 }, values = { 0, 1 }, unlocks = { "tier4" } },
        -- Value: how many items of SHOP.associate.chain are bought (0, 1 or 2); see COMPANION.rush.
        -- Describe and text come from SHOP.DescribeRush, set where it is defined.
        { key = "associate", name = "Furbolg Associate",
          prices = { 10000000 }, values = { 0, 1 }, unlocks = { "upgrades" } },
        { key = "best", name = "Best Friend",
          prices = { 10000000000 }, values = { 1, 2 }, requires = "associate", unlocks = { "secret" } },

        -- Cosmetics (the user's list, names and prices, 2026-12-04): bought once, then used or not
        -- from the options window, one per `look` at a time; `theme` ones are THEMES keys
        -- and set db.theme. Tiers are the milestones: none (from the shop on), `upgrades` (1M),
        -- `secret` (1B). The rest of each entry is what SHOP.Look gives the code that draws it.
        -- Paw prints (`color`, or `rainbow`: each print the next hue), behind golden runners too.
        { key = "pawEmber", look = "paws", name = "Ember Paws", text = "Paw prints glow like embers.",
          prices = { 50000 }, color = { 1, 0.4, 0.08 } },
        { key = "pawFrost", look = "paws", name = "Frost Paws", text = "Icy blue paw prints.",
          prices = { 150000 }, color = { 0.55, 0.85, 1 } },
        { key = "pawShadow", look = "paws", name = "Shadow Paws", text = "Paw prints dark as shadow.",
          prices = { 20000000 }, unlocks = { "upgrades" }, color = { 0.3, 0.1, 0.45 } },
        { key = "pawRainbow", look = "paws", name = "Rainbow Paws", text = "Every paw print a new color.",
          prices = { 5000000000 }, unlocks = { "secret" }, rainbow = true },
        -- Catch bursts: `count` bits of `texture`, tinted with one of `colors`, `size` pixels,
        -- flying out of every furbolg caught (each a 100k item: the user's choice).
        { key = "burstFeathers", look = "burst", name = "Feather Burst", text = "A catch scatters Deadwood feathers.",
          prices = { 100000 }, texture = TEXTURES.feather, count = 8, size = { 12, 18 },
          colors = { { 0.95, 0.93, 0.85 }, { 0.75, 0.22, 0.12 }, { 0.25, 0.22, 0.2 } } },
        { key = "burstBeads", look = "burst", name = "Bead Burst", text = "A catch scatters Winterfall spirit beads.",
          prices = { 100000 }, texture = TEXTURES.bead, count = 10, size = { 6, 9 },
          colors = { { 0.35, 0.6, 1 }, { 0.4, 0.95, 0.85 }, { 0.85, 0.95, 1 } } },
        { key = "burstCoins", look = "burst", name = "Coin Burst", text = "A catch scatters gold coins.",
          prices = { 100000 }, texture = TEXTURES.coin, count = 8, size = { 9, 12 }, colors = { { 1, 1, 1 } } },
        -- "Combo: xN" styles: its color sways between `colors` (or runs through the hues with
        -- `rainbow`); `wavy`: its letters ride a wave.
        { key = "comboFire", look = "combo", name = "Fire Combo", text = "The combo counter burns.",
          prices = { 100000 }, colors = { { 1, 0.2, 0 }, { 1, 0.8, 0.15 } } },
        { key = "comboFrost", look = "combo", name = "Frost Combo", text = "The combo counter turns to ice.",
          prices = { 40000000 }, unlocks = { "upgrades" }, colors = { { 0.35, 0.65, 1 }, { 0.9, 0.97, 1 } } },
        { key = "comboGold", look = "combo", name = "Wavy Gold Combo", text = "The combo counter's golden letters ride a wave.",
          prices = { 150000000 }, unlocks = { "upgrades" }, colors = { { 1, 0.7, 0.05 }, { 1, 0.95, 0.55 } }, wavy = true },
        { key = "comboRainbow", look = "combo", name = "Wavy Rainbow Combo", text = "The combo counter's letters ride a wave in every color.",
          prices = { 20000000000 }, unlocks = { "secret" }, rainbow = true, wavy = true },
        -- Companion furs: another furbolg NPC as the companion (`npc`). Neither ID is checked in
        -- game yet: the dev command `fur <npc>` tries one on the companion.
        { key = "furWinterfall", look = "fur", name = "Winterfall Fur", text = "Your companion in a white Winterfall fur.",
          prices = { 500000 }, npc = 7440 },     -- Winterfall Den Watcher
        { key = "furDeadwood", look = "fur", name = "Dark Deadwood Fur", text = "Your companion in a dark Deadwood fur.",
          prices = { 500000000 }, unlocks = { "upgrades" }, npc = 7158 }, -- Deadwood Shaman
        -- Gold body over whichever fur is on (the user's rule).
        { key = "goldenCompanion", look = "golden", name = "Golden Companion", text = "Your companion turns to gold, whatever its fur.",
          prices = { 50000000000 }, unlocks = { "secret" } },
        { key = "azshara", look = "theme", name = "Azshara Theme", text = "A window theme with falling autumn leaves.",
          prices = { 5000000 }, unlocks = { "upgrades" } },
        { key = "moonglade", look = "theme", name = "Moonglade Theme", text = "A night window theme with fireflies.",
          prices = { 10000000000 }, unlocks = { "secret" } },
    },
    -- The combo counter's colors without a combo style.
    comboColors = { { 1, 0.82, 0.2 }, { 1, 1, 0.9 } },
}
for _, item in ipairs(SHOP.items) do
    SHOP.items[item.key] = item
    if item.look then
        item.values = { 0, 1 }
        item.Describe = function(v) return v == 1 and "owned" or "not owned" end
    end
end
SHOP.items.combo.text = function(v)
    return "From " .. SHOP.combo.from .. " catches in a row, gains x" .. v .. "."
end
for _, key in ipairs(SHOP.combo.stacks) do
    SHOP.items[key].text = function(v)
        return "The combo applies " .. (v == 2 and "twice" or (v .. " times")) .. " from "
            .. SHOP.combo.from * v .. " in a row."
    end
end
-- Spells (reward at 500M, the user's design, 2026-12-05): cast with mana from the spells window
-- (the lightning shield button left of the shop's coin). Mana goes up to `max`, one point every
-- `regen` seconds while the player is logged in (saved: db.mana, and db.manaTime the seconds toward
-- the next point). Every spell has `fail` chance to fizzle, its mana spent all the same, unless
-- Inner Focus was cast before (db.spells.focus). Spells, costs and the 20% are the user's; the
-- English texts are the assistant's, approved by the user. Effects that last (db.spells.frenzy,
-- db.spells.totem) count down only while the player is logged in and survive a reload.
-- frenzy: Companion Frenzy lasts `time` seconds: the rush reaches the whole screen, golden furbolgs
-- included, at `speed` times its speeds; it hits a raider by it or the giant every `strike` seconds
-- and clicks the boss's shield and sword `reaction` seconds after they show (the assistant's numbers).
-- call: Ancestral Call multiplies the gains of the event chosen by `factor` (not its losses).
-- totem: Totem of Greed stays `time` seconds; catches, giant hits, raiders killed and sword hits
-- within `radius` pixels of it are worth `factor` times.
local SPELLS = {
    max = 200, regen = 120, innervate = 60, fail = 0.2,
    icon = "Interface\\Icons\\Spell_Nature_LightningShield",
    frenzy = { time = 3600, speed = 2, strike = 0.25, reaction = 0.3 },
    call = { factor = 2 },
    -- greeeed: Totem of Greeeed (10T tier shop item, user's) makes it that radius and factor.
    totem = { time = 1800, radius = 500, factor = 10, size = 40, greeeed = { radius = 800, factor = 100 } },
    -- Icons are the assistant's picks among the game's own, unverified on this client.
    list = {
        { key = "frenzy", name = "Companion Frenzy", cost = 120, icon = "Interface\\Icons\\Spell_Nature_SpiritWolf",
          text = "For 1 hour, your companion plays on its own: it catches every furbolg, golden ones too, anywhere on screen, twice as fast, and fights off raids and bosses." },
        { key = "call", name = "Ancestral Call", cost = 30, icon = "Interface\\Icons\\Spell_Nature_Reincarnation",
          text = "Choose the next golden event. Its rewards are doubled." },
        { key = "giant", name = "Wake the Giant", cost = 60, icon = "Interface\\Icons\\Spell_Nature_Earthquake",
          text = "A giant rises at once." },
        { key = "focus", name = "Inner Focus", cost = 20, icon = "Interface\\Icons\\Spell_Frost_WindWalkOn",
          text = "Your next spell cannot fail." },
        { key = "tribe", name = "Call of the Tribe", cost = 200, icon = "Interface\\Icons\\Spell_Nature_BloodLust",
          text = "A golden swarm comes at once." },
        { key = "totem", name = "Totem of Greed", cost = 80, icon = "Interface\\Icons\\Spell_Nature_ManaRegenTotem",
          text = "Plant a totem where you click. For 30 minutes, furbolgs caught within 500 px of it are worth x10." },
    },
}
for _, spell in ipairs(SPELLS.list) do
    SPELLS.list[spell.key] = spell
end
do
    local greeeed = SPELLS.totem.greeeed
    SHOP.items.greeeed.text = "Your Totem of Greed gives x" .. greeeed.factor .. " within " .. greeeed.radius .. " px."
    SHOP.items.greeeed.Describe = function(v)
        return v == 0 and "totem as it is" or ("totem x" .. greeeed.factor .. " within " .. greeeed.radius .. " px")
    end
end
-- Seconds of play for a mana point: Innervation (shop) shortens it.
function SPELLS.Regen()
    return SHOP.Value("innervate") > 0 and SPELLS.innervate or SPELLS.regen
end
-- "minute" or "N minutes", for a mana point's time.
function SPELLS.Minutes(seconds)
    return seconds == 60 and "minute" or (seconds / 60 .. " minutes")
end
SHOP.items.innervate.text = "Mana comes back 1 point every " .. SPELLS.Minutes(SPELLS.innervate) .. "."
SHOP.items.innervate.Describe = function(v)
    return "+1 mana every " .. SPELLS.Minutes(v == 0 and SPELLS.regen or SPELLS.innervate)
end
-- Quests (reward at 5B, the user's design, 2026-12-06): the companion offers a quest, shown by a
-- "!" over its head, and a click on it takes the quest. The first comes at once; the next one
-- `delay` seconds of play (8 minutes) after the last quest taken, and only once that one was taken
-- (no click, no new quest) and while fewer than `max` quests are in the log. A quest is drawn at
-- random among those not in the log; abandoning one frees its place. A quest done gives one item,
-- drawn by its `odds` (percents, by item key); every item owned multiplies every gain by
-- 1 + its `bonus`, so they stack multiplicatively (all the user's numbers). A quest with a `tier`
-- takes that tier's odds (`tiers`: easy, medium, hard; the user's second list of quests, picked
-- from the assistant's proposals, 2026-12-06). The quest `kind`s, counted by QUESTS.Note from the
-- moment the quest is taken (QUESTS.best: the progress is the best value seen, not a sum):
-- event (a golden event), spell (a spell cast that did not fizzle), boss (a boss fight), giant
-- (clicks of the player on one giant), giants (a giant rising), swarm (any swarm, golden ones
-- too), goldswarm (an all-golden swarm), all (every one of `all` at least once), earn (virtual
-- kills earned: `goal` times the balance when it is taken, or the lifetime total with `total`;
-- the text shows the amount, not the factor), catch (a furbolg caught, by the player or the
-- companion), goldcatch (a golden one),
-- companioncatch (caught by the companion), swarmcatch (catches in one swarm), raider (a raider
-- killed), block (a boss blow blocked), strike (a sword hit on the boss), combo (catches and hits
-- in a row, SHOP.streak), chain (a golden chain caught to its end), flawlessboss (a boss fight
-- with no blow landing), flawlessraid (a raid that ends with nothing lost: every raider who
-- stole was killed, so all came back).
-- Names, icons and sounds are the assistant's; the sound kit
-- fallback IDs are unverified on this client. `accept` was the quest window's opening sound
-- (IG_QUEST_LIST_OPEN), "not the right sound" (user, 2026-12-06): now the sound of the quest
-- window closing, which the game plays when Accept is clicked. Try others in game with the dev
-- command `questsound <key> <id>`.
local QUESTS = {
    delay = 480, max = 4,
    icon = "Interface\\Icons\\INV_Scroll_03",
    marker = "Interface\\GossipFrame\\AvailableQuestIcon",
    sounds = {
        accept = SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_CLOSE or 876,
        done = SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE or 878,
        abandon = SOUNDKIT and SOUNDKIT.IG_QUEST_LOG_ABANDON_QUEST or 846,
    },
    items = {
        { key = "green", name = "Green Timbermaw Feather", bonus = 0.01, color = "1eff00", texture = TEXTURES.feather },
        { key = "blue", name = "Blue Timbermaw Feather", bonus = 0.025, color = "0070dd", texture = TEXTURES.feather },
        { key = "purple", name = "Purple Timbermaw Feather", bonus = 0.05, color = "a335ee", texture = TEXTURES.feather },
        { key = "orange", name = "Orange Timbermaw Feather", bonus = 0.1, color = "ff8000", texture = TEXTURES.feather },
        { key = "beads", name = "Golden Beads", bonus = 0.25, color = "e6cc80", texture = TEXTURES.bead },
    },
    tiers = {
        easy = { green = 85, blue = 10, purple = 4, orange = 1 },
        medium = { green = 75, blue = 18, purple = 6, orange = 1 },
        hard = { green = 50, blue = 30, purple = 15, orange = 5 },
    },
    best = { giant = "clicks on one giant", combo = "in a row", swarmcatch = "in one swarm" },
    list = {
        -- Easy.
        { key = "events3", kind = "event", goal = 3, name = "Witness 3 golden events", tier = "easy" },
        { key = "catch50", kind = "catch", goal = 50, name = "Catch 50 furbolgs", tier = "easy" },
        { key = "gold10", kind = "goldcatch", goal = 10, name = "Catch 10 golden furbolgs", tier = "easy" },
        { key = "pet20", kind = "companioncatch", goal = 20, name = "Let your companion catch 20 furbolgs", tier = "easy" },
        { key = "raiders20", kind = "raider", goal = 20, name = "Kill 20 raiders", tier = "easy" },
        { key = "block5", kind = "block", goal = 5, name = "Block 5 boss blows", tier = "easy" },
        -- Medium.
        { key = "boss2", kind = "boss", goal = 2, name = "Fight 2 bosses", tier = "medium" },
        { key = "catch200", kind = "catch", goal = 200, name = "Catch 200 furbolgs", tier = "medium" },
        { key = "gold30", kind = "goldcatch", goal = 30, name = "Catch 30 golden furbolgs", tier = "medium" },
        { key = "raiders50", kind = "raider", goal = 50, name = "Kill 50 raiders", tier = "medium" },
        { key = "strike15", kind = "strike", goal = 15, name = "Strike the boss 15 times", tier = "medium" },
        { key = "combo20", kind = "combo", goal = 20, name = "Reach a combo of 20", tier = "medium" },
        { key = "chain", kind = "chain", goal = 1, name = "Catch a whole golden chain", tier = "medium" },
        -- Hard.
        { key = "boss5", kind = "boss", goal = 5, name = "Fight 5 bosses", tier = "hard" },
        { key = "giant40", kind = "giant", goal = 40, name = "Click a giant 40 times", tier = "hard" },
        { key = "catch500", kind = "catch", goal = 500, name = "Catch 500 furbolgs", tier = "hard" },
        { key = "swarm40", kind = "swarmcatch", goal = 40, name = "Catch 40 furbolgs in one swarm", tier = "hard" },
        { key = "flawlessboss", kind = "flawlessboss", goal = 1, name = "Win a boss fight without a blow landing", tier = "hard" },
        { key = "flawlessraid", kind = "flawlessraid", goal = 1, name = "Beat a raid without losing anything", tier = "hard" },
        { key = "giants2", kind = "giants", goal = 2, name = "Witness 2 giants", tier = "hard" },
        -- The user's first list, with odds of their own.
        { key = "spells2", kind = "spell", goal = 2, name = "Cast 2 spells",
          odds = { blue = 50, purple = 35, orange = 14, beads = 1 } },
        { key = "spells5", kind = "spell", goal = 5, name = "Cast 5 spells",
          odds = { purple = 50, orange = 35, beads = 15 } },
        { key = "giant60", kind = "giant", goal = 60, name = "Click a giant 60 times",
          odds = { blue = 50, purple = 35, orange = 14, beads = 1 } },
        { key = "swarm4", kind = "swarm", goal = 4, name = "Witness 4 swarms",
          odds = { blue = 50, purple = 35, orange = 14, beads = 1 } },
        { key = "goldswarm3", kind = "goldswarm", goal = 3, name = "Witness 3 golden swarms",
          odds = { purple = 50, orange = 35, beads = 15 } },
        { key = "all", kind = "all", name = "Witness every event",
          odds = { purple = 50, orange = 35, beads = 15 } },
        { key = "earn", kind = "earn", goal = 3, name = "Earn %s virtual kills",
          odds = { orange = 75, beads = 25 } },
        -- The user's, 2026-12-06: double the lifetime virtual kills, always Golden Beads.
        { key = "double", kind = "earn", goal = 1, total = true, name = "Double your virtual kills: earn %s",
          odds = { beads = 100 } },
    },
    -- What "Witness every event" asks for, in order, with the names shown.
    all = { "swarm", "goldswarm", "giant", "chain", "raid", "bonus", "boss" },
    allNames = { swarm = "Swarm", goldswarm = "Golden swarm", giant = "Giant", chain = "Golden chain",
                 raid = "Raid", bonus = "Bonus", boss = "Boss" },
}
for _, list in ipairs({ QUESTS.items, QUESTS.list }) do
    for _, entry in ipairs(list) do
        list[entry.key] = entry
        entry.odds = entry.odds or (entry.tier and QUESTS.tiers[entry.tier])
    end
end
-- Sound kit IDs (Wowhead's "Sounds" tab of an NPC lists them; check with /run PlaySound(id)).
local SOUNDS = {
    catch = SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND or 120,
    cry = 357, -- furbolg cry from the 500 reward, chosen by the user in game
}
-- Secret reward: sounds and art from another game (Diablo) supplied by the user, in Secret\.
-- Releases include that folder; should the files be missing, PlaySoundFile does not play
-- (the unlock is silent and a click plays the furbolg cry) and the furbolg head stays.
local SECRET = { dir = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Secret\\" }
SECRET.unlock = SECRET.dir .. "Tristram.mp3" -- once, when the secret reward is reached
SECRET.sounds = {                            -- one at random on each click from then on
    SECRET.dir .. "CowDeath1.mp3",
    SECRET.dir .. "CowDeath2.mp3",
    SECRET.dir .. "CowDeath3.mp3",
}
-- Hell Bovine replacing the furbolg head: idle flipbook built by tools/make-bovine.ps1, 256x256,
-- 64x64 frames, 4 per row.
local BOVINE = { texture = SECRET.dir .. "Bovine", frames = 10, perRow = 4, cell = 64 / 256, frameTime = 0.1 }

-- Titles of the shop tiers (the user's, 2026-12-06): from tier 4 (10T) each tier gives a title,
-- six ranks per group. Divine in the Secret God's color; Godly the same, shining; Ultimate in
-- rainbow; Ultimate God of in rainbow, shining; tier 28 rainbow, shining and waving. Effects are
-- per letter (`TITLES.Text`): `rainbow` a hue per letter, `shine` a bright band sweeping across
-- the title every `shine.period` seconds, `wave` the hues flowing along it under a ripple of light.
-- Look and timings are the assistant's.
local TITLES = {
    ranks = { "Den Watcher", "Warder", "WoodBender", "PathFinder", "Champion", "Chief" },
    groups = {
        { from = 4, name = "Timbermaw Divine %s", color = "e6cc80" },
        { from = 10, name = "Timbermaw Godly %s", color = "e6cc80", shine = true },
        { from = 16, name = "Ultimate %s", rainbow = true },
        { from = 22, name = "Ultimate God of %s", rainbow = true, shine = true },
    },
    lastTier = 28, -- a title of its own:
    last = { title = "Ultimate God Among Gods", rainbow = true, shine = true, wave = true },
    shine = { period = 3, sweep = 1.2, width = 3 }, -- seconds, seconds, letters
    spread = 0.85, -- share of the hue circle a rainbow title spans (not 1: red would meet red)
    pastel = 0.25, -- white mixed into rainbow hues, so blue reads on a dark window
    flow = 0.3,    -- hue turns per second along a waving title
    tick = 0.05,   -- seconds between two redraws of an animated title
}

-- A title in its colors at the time `now` (GetTime), or still when `now` is nil (chat).
function TITLES.Text(reward, now)
    local title = reward.title
    if not (reward.rainbow or reward.shine) then
        return "|cff" .. reward.color .. title .. "|r"
    end
    local shine, length = TITLES.shine, #title
    -- Where the bright band is along the title; nil between two sweeps.
    local band
    if now and reward.shine then
        local phase = now % shine.period
        if phase < shine.sweep then
            band = -shine.width + (length + 2 * shine.width) * phase / shine.sweep
        end
    end
    local r, g, b
    if not reward.rainbow then
        r, g, b = tonumber(reward.color:sub(1, 2), 16) / 255, tonumber(reward.color:sub(3, 4), 16) / 255,
            tonumber(reward.color:sub(5, 6), 16) / 255
    end
    local parts = {}
    for i = 1, length do
        local cr, cg, cb = r, g, b
        if reward.rainbow then
            local hue = (i - 1) / length * TITLES.spread
            if now and reward.wave then
                hue = hue - now * TITLES.flow
            end
            cr, cg, cb = SHOP.Hue(hue)
            local p = TITLES.pastel
            cr, cg, cb = cr + (1 - cr) * p, cg + (1 - cg) * p, cb + (1 - cb) * p
        end
        if now and reward.wave then
            local ripple = 0.8 + 0.2 * math.sin(now * 5 - i * 0.6)
            cr, cg, cb = cr * ripple, cg * ripple, cb * ripple
        end
        local light = band and math.max(0, 1 - math.abs(i - band) / shine.width) or 0
        cr, cg, cb = cr + (1 - cr) * light, cg + (1 - cg) * light, cb + (1 - cb) * light
        parts[i] = string.format("|cff%02x%02x%02x%s", math.floor(cr * 255 + 0.5), math.floor(cg * 255 + 0.5),
            math.floor(cb * 255 + 0.5), title:sub(i, i))
    end
    return table.concat(parts) .. "|r"
end

-- Rewards unlocked by virtual kills, in order. Themes are named after their reward key.
-- Every milestone but 25 gives a title (titles chosen by the user, 2026-12-03), in item quality
-- colors: green, then blue (Great) from 1000, purple (Mystic) from 100k, orange (Legendary) from
-- 10M. The window shows the last one reached. Entries with a title and no key or text are
-- milestones that bring only their title (until content is added to them, e.g. 100000).
local REWARDS = {
    { kills = 10,   key = "paws",         text = "paw prints behind the running furbolg", title = "Timbermaw Den Watcher", color = "1eff00" },
    { kills = 20,   title = "Timbermaw Warder", color = "1eff00" },
    { kills = 25,   key = "golden",       text = "golden furbolgs (1 in " .. GOLDEN.odds .. ", worth " .. GOLDEN.kills .. ")" },
    { kills = 50,   key = "spotter",      text = "a furbolg head", title = "Timbermaw WoodBender", color = "1eff00" },
    { kills = 100,  key = "companion",    text = "a furbolg companion on your screen (drag it anywhere)", title = "Timbermaw PathFinder", color = "1eff00" },
    { kills = 200,  key = "felwood",      text = "the Felwood theme (" .. SLASH .. " theme felwood)", title = "Timbermaw Champion", color = "1eff00" },
    { kills = 200,  key = "swarm",        text = "furbolg swarms (about 1 pop in " .. SWARM.odds .. ", 1 swarm in " .. SWARM.allGoldenOdds .. " all golden)" },
    { kills = 500,  key = "sounds",       text = "furbolg sounds", title = "Timbermaw Chief", color = "1eff00" },
    { kills = 1000, key = "winterspring", text = "the Winterspring theme (" .. SLASH .. " theme winterspring)", title = "Timbermaw Great Den Watcher", color = "0070dd" },
    { kills = 1000, key = "giant",        text = "giant furbolgs (about 1 pop in " .. GIANT.odds .. "; each click hits harder, up to " .. GIANT.maxHit .. ")" },
    { kills = 2000, key = "legend",       text = "a golden statuette", title = "Timbermaw Great Warder", color = "0070dd" },
    { kills = 2000, key = "scenes",       text = "companion scenes every " .. COMPANION.idleDelay .. " seconds (walks, moves around, naps, waves a flag)" },
    { kills = 5000, key = "shop",         text = "the shop: spend virtual kills on upgrades (" .. SLASH .. " shop)", title = "Timbermaw Great WoodBender", color = "0070dd" },
    { kills = 10000, key = "wander",      text = "the companion wanders to a new spot every " .. COMPANION.wander.delay[1] / 60 .. " to " .. COMPANION.wander.delay[2] / 60 .. " minutes", title = "Timbermaw Great PathFinder", color = "0070dd" },
    { kills = 20000, key = "events",      text = "a lone golden furbolg you click sets off a surprise: a golden chain, a raid on your companion, a bonus or a boss fight", title = "Timbermaw Great Champion", color = "0070dd" },
    { kills = 50000, key = "rush",        text = "the companion rushes at furbolgs running within " .. COMPANION.rush.radius .. " pixels and catches them (the fastest get away; lone golden ones are left to you)", title = "Timbermaw Great Chief", color = "0070dd" },
    { kills = 100000,    title = "Timbermaw Mystic Den Watcher", color = "a335ee" },
    { kills = 200000,    title = "Timbermaw Mystic Warder", color = "a335ee" },
    { kills = 500000,    title = "Timbermaw Mystic WoodBender", color = "a335ee" },
    { kills = 1000000,   key = "upgrades",   text = "new shop upgrades: Mega Combo, three more Well Fed levels, Furbolg Associate", title = "Timbermaw Mystic PathFinder", color = "a335ee" },
    { kills = 2000000,   title = "Timbermaw Mystic Champion", color = "a335ee" },
    { kills = 5000000,   title = "Timbermaw Mystic Chief", color = "a335ee" },
    { kills = 10000000,  title = "Timbermaw Legendary Den Watcher", color = "ff8000" },
    { kills = 20000000,  title = "Timbermaw Legendary Warder", color = "ff8000" },
    { kills = 50000000,  title = "Timbermaw Legendary WoodBender", color = "ff8000" },
    { kills = 100000000, title = "Timbermaw Legendary PathFinder", color = "ff8000" },
    { kills = 200000000, title = "Timbermaw Legendary Champion", color = "ff8000" },
    { kills = 500000000, key = "powers", text = "spells: mana fills up over time, cast them with the lightning shield button next to the shop (" .. SLASH .. " spells)", title = "Timbermaw Legendary Chief", color = "ff8000" },
    -- Secret: not listed by /grume rewards nor announced as the next reward until reached.
    { kills = 1000000000, key = "secret", text = "a new furbolg cry and new shop upgrades: Ultra Combo, Combo x5, three more Well Fed levels, Best Friend, Thicc Paws, Giant Crush, AQ20", title = "Timbermaw Secret God", color = "e6cc80", secret = true },
    { kills = 5000000000, key = "quests", text = "quests: your companion offers one every " .. QUESTS.delay / 60 .. " minutes, click it when it shows a \"!\"; feathers and beads earned raise every gain (" .. SLASH .. " quests)" },
    -- Tiers 4 and 5 (2026-12-06, branches feat/shop-tiers and feat/shop-tier-rework): shop upgrades
    -- only, no title. Mostly the user's lists; Golden Tithe and Lucky Find were the assistant's
    -- proposals. A tier 6 (10Q) held only Dense Swarm until the user moved it to tier 5.
    { kills = 1e13, key = "tier4", text = "new shop upgrades: Giga Combo, Combo x6 and x7, three more Well Fed levels, AQ40, World Boss, Chain of Love, Totem of Greeeed, Innervation" },
    { kills = 1e16, key = "tier5", text = "new shop upgrades: Pure Gold 1000, Combo x8, three more Well Fed levels, Dense Swarm, Shield Wall, and for the golden events Golden Tithe and Lucky Find" },
    -- Tiers 6 to 28 are added after FormatKills, from SHOP.tiers.
}
-- fall: what drifts down over the window. size in pixels, colors picked at random per particle,
-- spin in radians per second (random sign).
local THEMES = {
    felwood = { bg = { 0.03, 0.1, 0.02 }, light = { 0.4, 1, 0.15 },
                fall = { texture = TEXTURES.leaf, blend = "BLEND", alpha = 0.85, size = { 9, 15 }, spin = 1.5,
                         sway = 10, colors = { { 0.45, 0.8, 0.1 }, { 0.65, 0.75, 0.15 }, { 0.55, 0.4, 0.12 } } } },
    winterspring = { bg = { 0.06, 0.09, 0.16 },
                     fall = { texture = TEXTURES.sparkle, blend = "ADD", alpha = 0.5, size = { 6, 12 }, spin = 0,
                              sway = 4, colors = { { 0.8, 0.9, 1 } } } },
    -- Shop themes (cosmetics, see SHOP). Moonglade's fireflies `rise` slowly (`speed` times the
    -- usual) and `blink`.
    azshara = { bg = { 0.12, 0.04, 0.05 }, light = { 1, 0.45, 0.2 },
                fall = { texture = TEXTURES.leaf, blend = "BLEND", alpha = 0.85, size = { 9, 15 }, spin = 1.5,
                         sway = 10, colors = { { 0.85, 0.25, 0.1 }, { 0.95, 0.5, 0.12 }, { 0.9, 0.72, 0.2 } } } },
    moonglade = { bg = { 0.02, 0.03, 0.1 }, light = { 0.55, 0.65, 1 },
                  fall = { texture = TEXTURES.sparkle, blend = "ADD", alpha = 0.8, size = { 15, 27 }, spin = 0,
                           sway = 14, rise = true, blink = true, speed = 0.5,
                           colors = { { 0.75, 1, 0.4 }, { 0.5, 1, 0.75 }, { 0.9, 1, 0.6 } } } },
}
local PARTICLES = 12

-- hidden: reward visuals (TOGGLES keys) and "fall" (theme particles) turned off in the options.
-- spent, shop: virtual kills spent and item levels bought in the shop (see SHOP).
-- looks: the cosmetic in use per `look` (an item key), but for themes, which use `theme`.
-- faction: the FACTIONS key shown; killCaps: per faction, the kill cap seen or assumed (killCap).
-- mana, manaTime, spells: the spells' mana, the seconds toward its next point, and the spells in
-- effect (frenzy: seconds left; totem: { x, y, left }; focus: true), see SPELLS.
-- quests: active (the quest log: { key, progress, goal (earn only), seen (all only) }), items
-- (count owned by QUESTS.items key), wait (seconds of play before the next offer), offered (the
-- companion has a quest to give), see QUESTS.
local DEFAULTS = { shown = true, virtualKills = 0, pop = true, hidden = {},
                   spent = 0, shop = {}, looks = {}, faction = "timbermaw", killCaps = {},
                   mana = 0, manaTime = 0, spells = {}, quests = {} }

local GetCount = (C_Item and C_Item.GetItemCount) or GetItemCount
local GetIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
local GetCVarBool = (C_CVar and C_CVar.GetCVarBool) or GetCVarBool
local db, charDb -- account-wide settings, per-character kill total
local countedDeaths = {} -- GUIDs already counted this session: a death is seen by several units
local lastReps, previewStanding, currentStyle = {} -- lastReps: last reputation seen, by FACTIONS key

local function Format(n)
    return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n)
end

-- Virtual kills (and shop prices), short from 10,000 on, as the user asked: at most two decimals,
-- rounded up, no trailing zeros. 12568 -> "12.57K", 12500 -> "12.5K", 999999 -> "1M" (a rounding
-- that reaches 1000 moves to the next unit). Units, one per power of 1000 (the user's list):
-- K M B T q Q s S O N D (10^33); from 10^36 a letter prefix starts the list again from M, each
-- letter worth 10^30: aM (10^36) ... aD (10^63), bM (10^66) ... A double ends near 10^308 ("j").
local FormatKills
do
    local UNITS = { "K", "M", "B", "T", "q", "Q", "s", "S", "O", "N", "D" }

    -- The unit of 1000^group (group >= 1).
    local function Unit(group)
        if group <= #UNITS then
            return UNITS[group]
        end
        local prefix = math.floor((group - 2) / 10) -- 12 (10^36) -> 1 ("a") with M
        return string.char(96 + prefix) .. UNITS[group - 10 * prefix]
    end

    function FormatKills(n)
        if n < 10000 or n ~= n or n == math.huge then
            return Format(n)
        end
        local group, size = 1, 1000
        while n >= size * 1000 do
            group, size = group + 1, size * 1000
        end
        -- From 10^24 size is not exact (each * 1000 rounds, at most about 10^-14 off in all): the
        -- relative margin keeps 10^36 at "1aM", not "1.01aM", and is too small to hide one kill
        -- while numbers are exact (1,000,000,000,001 still gives "1.01T").
        local margin = 1 - 1e-13
        local hundredths = math.ceil(n * 100 / size * margin)
        if hundredths >= 100000 then
            group, size = group + 1, size * 1000
            hundredths = math.ceil(n * 100 / size * margin)
        end
        local unit = Unit(group)
        local whole, cents = math.floor(hundredths / 100), hundredths % 100
        if cents == 0 then
            return whole .. unit
        elseif cents % 10 == 0 then
            return whole .. "." .. cents / 10 .. unit
        end
        return string.format("%d.%02d%s", whole, cents, unit)
    end
end

-- Pure Gold and Well Fed values grow past what Lua writes without an exponent ("1e+17"), so
-- their texts go through FormatKills. Then the shop tiers 6 and up (see SHOP.tiers): their levels
-- and their REWARDS entries, in order after tier 5.
do
    local items, tiers = SHOP.items, SHOP.tiers
    local gold, fed, combo = items.gold, items.fed, items.combo
    gold.text = function(v) return "Golden furbolgs worth " .. FormatKills(v) .. "." end
    gold.Describe = function(v) return "worth " .. FormatKills(v) end
    fed.text = function(v) return "Every gain x" .. FormatKills(v) .. ", on top of the combo." end
    fed.Describe = function(v) return "gains x" .. FormatKills(v) end

    -- One more level of `item` worth `value` for `price`, opened by the milestone `key`.
    local function AddLevel(item, price, value, key)
        local n = #item.prices + 1
        item.prices[n], item.values[n + 1], item.unlocks[n] = price, value, key
    end

    for n = tiers.from, tiers.to do
        local key, unit = "tier" .. n, 1000 ^ n
        local worth = tiers.gold[n - tiers.from + 1]
        AddLevel(gold, 100 * unit, worth, key)
        for i, factor in ipairs(tiers.fed) do
            AddLevel(fed, tiers.fedPrices[i] * unit, factor * 10 ^ (n - 3), key)
        end
        AddLevel(combo, 500 * unit, n + 3, key)
        local text = "new shop upgrades: Pure Gold " .. FormatKills(worth) .. ", Combo x" .. n + 3
            .. ", three more Well Fed levels"
        if key == EVENTS.tribute.from then
            text = text .. "; beware, a golden furbolg may now take a tribute of "
                .. EVENTS.tribute.share * 100 .. "% of your balance"
        end
        if key == EVENTS.curse.from then
            text = text .. ". C'Thun awakens: death is close, and golden events may be cursed"
        end
        table.insert(REWARDS, { kills = 10 * unit, key = key, text = text })
    end

    -- Tier titles (see TITLES): group by tier, rank by place in the group.
    for _, reward in ipairs(REWARDS) do
        local n = reward.key and tonumber(reward.key:match("^tier(%d+)$"))
        if n == TITLES.lastTier then
            for field, value in pairs(TITLES.last) do
                reward[field] = value
            end
        elseif n then
            for _, group in ipairs(TITLES.groups) do
                local rank = TITLES.ranks[n - group.from + 1]
                if n >= group.from and rank then
                    reward.title = string.format(group.name, rank)
                    reward.color, reward.shine, reward.rainbow = group.color, group.shine, group.rainbow
                end
            end
        end
    end
end

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffd100Timbermaw Tracker" .. (DEV_SUFFIX ~= "" and " " .. DEV_SUFFIX or "") .. ":|r " .. msg)
end

local REWARD_AT = {}
for _, reward in ipairs(REWARDS) do
    if reward.key then
        REWARD_AT[reward.key] = reward.kills
    end
end

local function Unlocked(key)
    return db.virtualKills >= REWARD_AT[key]
end

-- An item's value at the level bought: SHOP.Value("eye") is 6 before any purchase.
function SHOP.Value(key)
    local item = SHOP.items[key]
    return item.values[(db.shop[key] or 0) + 1]
end

-- The value of the last item bought in a chain of items each needing the one before (the first
-- one's value without it when none is bought).
function SHOP.Chain(keys)
    local value = SHOP.Value(keys[1])
    for i = 2, #keys do
        if (db.shop[keys[i]] or 0) > 0 then
            value = SHOP.Value(keys[i])
        end
    end
    return value
end

-- How many levels of an item the milestones reached open (see `unlocks`).
function SHOP.Levels(item)
    for n = 1, #item.prices do
        local key = item.unlocks and item.unlocks[n]
        if key and not Unlocked(key) then
            return n - 1
        end
    end
    return #item.prices
end

-- The companion's rush radius and speeds with `boost` items of SHOP.associate.chain bought.
function SHOP.Rush(boost)
    local set, factors = COMPANION.rush, SHOP.associate
    local speed = factors.speed ^ boost
    return set.radius * factors.radius ^ boost, set.speed * speed, set.back * speed
end

function SHOP.DescribeRush(boost)
    local radius, speed = SHOP.Rush(boost)
    return "rushes within " .. math.floor(radius + 0.5) .. " px at " .. math.floor(speed + 0.5) .. " px/s"
end
for _, key in ipairs(SHOP.associate.chain) do
    SHOP.items[key].Describe = SHOP.DescribeRush
    SHOP.items[key].text = function(boost) return "Your companion " .. SHOP.DescribeRush(boost) .. "." end
end

-- Virtual kills left to spend.
function SHOP.Balance()
    return math.max(db.virtualKills - db.spent, 0)
end

-- The "Bank" line under the virtual kills line: the balance and, for `show` seconds, its last
-- change (a catch, a loss, a purchase). `last` is the balance the window saw last (nil before the
-- first refresh, so logging in shows no change); `token` changes with every change, so only the
-- latest one's timer clears `delta`. Filled in by ApplyRewards, read by SHOP.BankLine.
SHOP.bank = { show = 3, delta = 0, token = 0 }

-- The combo multiplier of the current row (1 when none applies).
function SHOP.Combo()
    local stacks = math.min(math.floor(SHOP.streak / SHOP.combo.from), SHOP.Chain(SHOP.combo.stacks))
    return SHOP.Value("combo") ^ stacks
end

-- A catch or a giant hit worth `base`: counts in the row and returns the gain with the combo and
-- Well Fed multipliers, then the quest items' (QUESTS.Mult, rounded up; gains only, never the
-- losses, which use SHOP.Scale). SHOP.ShowCombo (the shimmering "Combo: xN" line) is set with the
-- window.
function SHOP.Gain(base)
    SHOP.streak = SHOP.streak + 1
    SHOP.ShowCombo()
    QUESTS.Note("combo", SHOP.streak)
    local gain, mult = SHOP.Scale(base), QUESTS.Mult()
    if mult > 1 then
        gain = math.ceil(gain * mult * (1 - 1e-13)) -- the margin keeps a float error from adding 1
    end
    return gain
end

-- `base` with the combo and Well Fed multipliers of the moment, without counting in the row: for
-- the gains that are not a catch and for the losses of the golden events.
function SHOP.Scale(base)
    return base * SHOP.Combo() * SHOP.Value("fed")
end

-- A normal furbolg got away: the row starts again.
function SHOP.Miss()
    SHOP.streak = 0
    SHOP.ShowCombo()
end

-- The cosmetic item in use for a `look` (paws, burst, combo, fur, golden), or nil. One that is
-- not owned (any more, after the dev shop reset) does not count.
function SHOP.Look(look)
    local key = db.looks[look]
    return key and (db.shop[key] or 0) > 0 and SHOP.items[key] or nil
end

function SHOP.Owns(key)
    return (db.shop[key] or 0) > 0
end

-- At least one cosmetic item of that look is owned.
function SHOP.OwnsLook(look)
    for _, item in ipairs(SHOP.items) do
        if item.look == look and SHOP.Owns(item.key) then
            return true
        end
    end
    return false
end

function SHOP.InUse(item)
    if item.look == "theme" then
        return db.theme == item.key
    end
    return db.looks[item.look] == item.key
end

-- A THEMES key the player may use: its reward reached, or bought in the shop.
function SHOP.ThemeOwned(key)
    if not THEMES[key] then
        return false
    end
    if REWARD_AT[key] then
        return Unlocked(key)
    end
    return (db.shop[key] or 0) > 0
end

-- Full color of a hue (0 to 1, wrapping): red, yellow, green, cyan, blue, magenta.
function SHOP.Hue(h)
    h = (h % 1) * 6
    local x = 1 - math.abs(h % 2 - 1)
    if h < 1 then
        return 1, x, 0
    elseif h < 2 then
        return x, 1, 0
    elseif h < 3 then
        return 0, 1, x
    elseif h < 4 then
        return 0, x, 1
    elseif h < 5 then
        return x, 0, 1
    end
    return 1, 0, x
end

-- Companion Frenzy is in effect (see SPELLS).
function SPELLS.Frenzy()
    return db ~= nil and (db.spells.frenzy or 0) > 0
end

-- The Totem of Greed's multiplier for a gain at (x, y), from the screen's bottom left corner:
-- SPELLS.totem.factor within its radius while it stands, else 1. The shop's Totem of Greeeed
-- raises both (SPELLS.totem.greeeed).
function SPELLS.Greed(x, y)
    local planted = db and db.spells.totem
    local set = SPELLS.totem
    if planted and SHOP.Value("greeeed") > 0 then
        set = set.greeeed
    end
    if planted and (x - planted.x) ^ 2 + (y - planted.y) ^ 2 <= set.radius ^ 2 then
        return set.factor
    end
    return 1
end

-- What the quest items owned multiply every gain by: the product of (1 + bonus) ^ count.
function QUESTS.Mult()
    local owned = db and db.quests and db.quests.items
    local mult = 1
    for _, item in ipairs(owned and QUESTS.items or {}) do
        mult = mult * (1 + item.bonus) ^ (owned[item.key] or 0)
    end
    return mult
end

-- QUESTS.Mult as shown: "1.56", rounded up to two decimals (the user's rule), "1.5", "2".
function QUESTS.MultText()
    local mult = QUESTS.Mult()
    if mult >= 10000 then
        return FormatKills(math.ceil(mult))
    end
    local text = string.format("%.2f", math.ceil(mult * 100 - 1e-9) / 100)
    return (text:gsub("0+$", ""):gsub("%.$", ""))
end

-- Reward visuals the options window can hide (db.hidden[key] = true), each with the reward that
-- unlocks it. Hiding one never locks it: virtual kills and rewards are unchanged. Also indexed by key.
local TOGGLES = {
    { key = "paws",      reward = "paws",      text = "Paw prints behind running furbolgs" },
    { key = "head",      reward = "spotter",   text = "Furbolg head before the virtual kills line" },
    { key = "title",     reward = "paws",      text = "Title before the virtual kills line" },
    { key = "companion", reward = "companion", text = "Furbolg companion" },
    { key = "giant",     reward = "giant",     text = "Giant furbolgs in front of the window" },
    { key = "statue",    reward = "legend",    text = "Golden statuette by the standing dial" },
}
for _, toggle in ipairs(TOGGLES) do
    TOGGLES[toggle.key] = toggle
end

-- A reward visual is shown: unlocked and not hidden in the options window.
local function Shows(key)
    return Unlocked(TOGGLES[key].reward) and not db.hidden[key]
end

-- Options window, filled in near the end of the file (window, Toggle, Sync, SetPop, SetTheme).
local options = {}

-- "a furbolg head and the title Timbermaw WoodBender", or "the title Timbermaw Warder" alone
local function RewardText(reward)
    if not reward.title then
        return reward.text
    end
    local title = "the title " .. TITLES.Text(reward)
    return reward.text and (reward.text .. " and " .. title) or title
end

-- The reward whose title shows before the virtual kills line: the last one reached, none while
-- the title is hidden.
function TITLES.Current()
    local current
    for _, reward in ipairs(REWARDS) do
        if reward.title and reward.kills <= db.virtualKills and not db.hidden.title then
            current = reward
        end
    end
    return current
end

-- "Bank: 10T +1B", once the shop is unlocked; "" before.
function SHOP.BankLine()
    if not Unlocked("shop") then
        return ""
    end
    local bank, change = SHOP.bank, ""
    if bank.delta ~= 0 then
        change = bank.delta > 0 and ("  |cff66ff66+" .. FormatKills(bank.delta) .. "|r")
            or ("  |cffff4033-" .. FormatKills(-bank.delta) .. "|r")
    end
    return "\nBank: |cffffd100" .. FormatKills(SHOP.Balance()) .. "|r" .. change
end

-- "Timbermaw WoodBender  Virtual kills: 37 (next reward at 50)", then the bank line.
local function VirtualLine()
    local nextReward
    for _, reward in ipairs(REWARDS) do
        if reward.kills > db.virtualKills and not reward.secret then
            nextReward = reward.kills
            break
        end
    end
    local current = TITLES.Current()
    local title = current and (TITLES.Text(current, GetTime()) .. "  ") or ""
    local goal = nextReward and ("next reward at " .. FormatKills(nextReward)) or "all rewards unlocked"
    return string.format("%sVirtual kills: %s (%s)", title, FormatKills(db.virtualKills), goal) .. SHOP.BankLine()
end

local function StandingName(id)
    return _G["FACTION_STANDING_LABEL" .. id] or STANDING_FALLBACK[id]
end

local function StandingOf(rep)
    for id = #THRESHOLDS, 1, -1 do
        if rep >= THRESHOLDS[id] then
            return id
        end
    end
    return 1
end

-- Standing, reputation earned in it and size of it: 6, 5400, 12000.
local function Progress(rep)
    local id = StandingOf(rep)
    local floor = THRESHOLDS[id]
    return id, rep - floor, (THRESHOLDS[id + 1] or EXALTED_MAX) - floor
end

-- "Honored 5,400 / 12,000"
local function DescribeRep(rep)
    local id, earned, size = Progress(rep)
    return string.format("%s %s / %s", StandingName(id), Format(earned), Format(size))
end

-- Absolute reputation with a faction, nil when the client does not know it (or no ID is given).
local function GetCurrentRep(factionId)
    if not factionId then
        return nil
    end
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local data = C_Reputation.GetFactionDataByID(factionId)
        if data and data.name then
            return data.currentStanding
        end
    end
    if GetFactionInfoByID then
        local name, _, _, _, _, barValue = GetFactionInfoByID(factionId)
        if name then
            return barValue
        end
    end
    return nil
end

-- An item's icon in a text; a question mark when the item or its ID is not known.
local function IconTag(itemId)
    return "|T" .. (itemId and GetIcon(itemId) or "Interface\\Icons\\INV_Misc_QuestionMark") .. ":14:14|t"
end

-- Diplomat legacy perk (spell 1225485): +2% reputation per rank, on every gain. Its rank is read
-- from the character's Legacy Tree (trait system 45, the way Questie reads it), on entering the
-- world and when the tree changes; rank 0 while it cannot be read (no rank set by hand since 2.14.0).
local diplomat = { spell = 1225485, traitSystem = 45 }

-- The Diplomat rank in the Legacy Tree; nil when the tree or its Diplomat node cannot be read.
function diplomat.Read()
    if not (C_Traits and C_Traits.GetConfigIDBySystemID) then
        return nil
    end
    local configId = C_Traits.GetConfigIDBySystemID(diplomat.traitSystem)
    local config = configId and C_Traits.GetConfigInfo(configId)
    if not (config and config.treeIDs) then
        return nil
    end
    for _, treeId in ipairs(config.treeIDs) do
        for _, nodeId in ipairs(C_Traits.GetTreeNodes(treeId) or {}) do
            local node = C_Traits.GetNodeInfo(configId, nodeId)
            for _, entryId in ipairs(node and node.entryIDs or {}) do
                local entry = C_Traits.GetEntryInfo(configId, entryId)
                local definition = entry and entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID)
                if definition and definition.spellID == diplomat.spell then
                    return node.currentRank or 0
                end
            end
        end
    end
    return nil
end

-- Reads the rank again (in pcall: the trait API may differ on this client) into diplomat.rank.
function diplomat.Update()
    local ok, rank = pcall(diplomat.Read)
    diplomat.rank = ok and rank or nil
end

-- The rank in use and whether it was read from the Legacy Tree.
function diplomat.Rank()
    return diplomat.rank or 0, diplomat.rank ~= nil
end

local function Mult()
    return 1 + 0.02 * diplomat.Rank()
end

local function Title(style)
    local faction = FACTIONS[db.faction]
    local items = faction.items
    local title = "|cff" .. style.title .. faction.title .. "|r"
    if style.icons == 1 then
        return IconTag(items[1].id) .. " " .. title
    elseif style.icons == 2 then
        return IconTag(items[1].id) .. " " .. title .. " " .. IconTag((items[2] or items[1]).id)
    end
    return title
end

-- Kill cap: the standing where normal kills stop giving reputation. The guides disagree, so the
-- addon watches it (2026-12-04, the user's pick). `wait` seconds after a counted kill, a gain of
-- that faction's reputation since the kill (or up to 1 s before it: the gain may come first) is a
-- "gain", none is a "miss". `streak` verdicts alike in a row at one standing settle it, saved per
-- faction in db.killCaps[key]: misses set `seen` (kills stop at that standing), gains set `gain`
-- (kills still give reputation there). One gain counts once, however many kills share it. A
-- faction with no known killRep also learns its reputation per kill from the gains (`rep`: the
-- smallest gain under 100 seen, so a pack dying at once is not taken for one kill). Session state
-- (`watch`) is per faction: the last gain (time, standing before it, amount, id) and the streak.
local killCap = { wait = 3, streak = 3, watch = {} }

function killCap.State(key)
    db.killCaps[key] = db.killCaps[key] or {}
    return db.killCaps[key]
end

function killCap.Watch(key)
    killCap.watch[key] = killCap.watch[key] or { gainId = 0, count = 0 }
    return killCap.watch[key]
end

-- Standing ID where kills stop: the one seen, else the assumed one, moved above a standing where
-- kills were seen giving reputation; 8 when they give it up to Exalted.
function killCap.Id(key)
    local state = killCap.State(key)
    if state.seen then
        return state.seen
    end
    local id = CAPS[state.assumed or FACTIONS[key].cap]
    if state.gain and state.gain >= id then
        id = state.gain + 1
    end
    return math.min(id, 8)
end

-- Reputation per normal kill, Diplomat bonus included; nil while unknown.
function killCap.Rep(key)
    local known = FACTIONS[key].killRep
    if known then
        return known * Mult()
    end
    return killCap.State(key).rep
end

-- Called by Refresh when a faction's reputation went up from `from` to `to`.
function killCap.OnGain(key, from, to)
    local watch = killCap.Watch(key)
    watch.gainTime, watch.gainStanding, watch.gainDelta = GetTime(), StandingOf(from), to - from
    watch.gainId = watch.gainId + 1
end

-- Verdict on a kill made at `killedAt` (GetTime), `wait` seconds later.
function killCap.Judge(key, killedAt)
    local rep = GetCurrentRep(FACTIONS[key].id)
    if not rep or rep >= THRESHOLDS[8] then
        return
    end
    local watch, state = killCap.Watch(key), killCap.State(key)
    local gained = watch.gainTime ~= nil and watch.gainTime >= killedAt - 1
    if gained then
        if watch.counted == watch.gainId then
            return
        end
        watch.counted = watch.gainId
        if not FACTIONS[key].killRep and watch.gainDelta < 100 then
            state.rep = math.min(state.rep or watch.gainDelta, watch.gainDelta)
        end
    end
    local verdict = gained and "gain" or "miss"
    local standing = gained and watch.gainStanding or StandingOf(rep)
    if watch.verdict ~= verdict or watch.standing ~= standing then
        watch.verdict, watch.standing, watch.count = verdict, standing, 0
    end
    watch.count = watch.count + 1
    if watch.count < killCap.streak then
        return
    end
    if gained then
        state.gain = math.max(state.gain or 0, standing)
        if state.seen and state.seen <= standing then
            state.seen = nil
        end
    else
        state.seen = standing
        if state.gain and state.gain >= standing then
            state.gain = nil
        end
    end
end

-- What `rep` reputation takes in items, items with the same rate together:
-- "2,100 Feathers or Beads, or 1,050 Legashi Horns or Blackmaw Pouches".
local function ItemsFor(items, rep)
    local groups, order = {}, {}
    for _, item in ipairs(items) do
        local rate = item.per .. ":" .. item.rep
        if not groups[rate] then
            groups[rate] = { count = math.ceil(rep / (item.rep * Mult())) * item.per, labels = {} }
            order[#order + 1] = groups[rate]
        end
        table.insert(groups[rate].labels, item.label)
    end
    local parts = {}
    for _, group in ipairs(order) do
        parts[#parts + 1] = Format(group.count) .. " " .. table.concat(group.labels, " or ")
    end
    return table.concat(parts, ", or ")
end

-- Returns the window text in three parts: above the kills line, the kills line, below it.
local function BuildText(rep, style)
    local key = db.faction
    local faction = FACTIONS[key]
    local mult = Mult()
    local top = { Title(style) } -- the standing and its progress are in the dial's tooltip
    local bottom = {}

    -- One line per turn-in item: the count held, then what its full turn-ins give, or the rate.
    local itemRep = 0
    for _, item in ipairs(faction.items) do
        local n = GetCount(item.id, true) or 0
        local gain = math.floor(math.floor(n / item.per) * item.rep * mult)
        itemRep = itemRep + gain
        local line = IconTag(item.id) .. " " .. item.label .. ": " .. Format(n)
        if gain > 0 then
            line = line .. "  |cff40ff40+" .. Format(gain) .. " rep ready|r"
        else
            line = line .. string.format("  |cff999999(%d for %d rep)|r", item.per, item.rep)
        end
        top[#top + 1] = line
    end
    top[#top + 1] = "Furbolgs killed: " .. Format(charDb[faction.killsKey] or 0)
    if not GetCVarBool("nameplateShowEnemies") then
        top[#top + 1] = "|cffff3333Show enemy nameplates (Ctrl+V) to count kills.|r"
    end

    if rep >= THRESHOLDS[8] then
        top[#top + 1] = "|cff00ff00Exalted reached!|r"
        return table.concat(top, "\n"), "", ""
    end

    if itemRep > 0 then
        top[#top + 1] = string.format("All turn-ins: +%s -> %s",
            Format(itemRep), DescribeRep(math.min(rep + itemRep, EXALTED_MAX - 1)))
    end

    -- "(assumed)" until the addon has seen kills stop giving reputation.
    local capId = killCap.Id(key)
    local capRep = THRESHOLDS[capId]
    local seen = killCap.State(key).seen ~= nil
    local kills
    if rep < capRep then
        local perKill = killCap.Rep(key)
        kills = string.format("Kills until %s%s: %s", StandingName(capId), seen and "" or " (assumed)",
            perKill and Format(math.ceil((capRep - rep) / perKill)) or "? (rep per kill not seen yet)")
        if capId < 8 then
            bottom[#bottom + 1] = "|cff999999Keep your items: kills stop giving rep there, items don't.|r"
        end
    else
        kills = string.format("Kills no longer give rep%s: items only.", seen and "" or " (assumed)")
    end

    if capId < 8 then
        local missingRep = THRESHOLDS[8] - (math.max(rep, capRep) + itemRep)
        if missingRep > 0 then
            bottom[#bottom + 1] = "Still needed for Exalted: " .. Format(missingRep) .. " rep"
            bottom[#bottom + 1] = "= " .. ItemsFor(faction.items, missingRep)
        else
            bottom[#bottom + 1] = "|cff00ff00Enough items for Exalted.|r"
        end
    end
    if faction.keep then
        bottom[#bottom + 1] = string.format("|cff999999Keep %d %s to buy the %s.|r",
            faction.keep.count, faction.items[1].label, faction.keep.text)
    end

    return table.concat(top, "\n"), kills, table.concat(bottom, "\n")
end

-- Window --------------------------------------------------------------------

-- Text width: the default, or what the player set with the resize grip (db.width), within
-- LAYOUT.widthBounds. Resizing is responsive: the font and the furbolg head scale with the width,
-- so the lines wrap the same way at any size, and the height always fits the text. The window
-- adds its padding around the text.
local LAYOUT = {
    width = 300,
    widthBounds = { 260, 520 },
    headSize = 28,     -- furbolg head before the virtual kills line, at the default width
    bovineScale = 1.5, -- the secret Hell Bovine is a whole body: 1.5 times the head
}

-- Window font: the small highlight font, one pixel larger (user's wish), scaled by LayoutText.
local textFont = CreateFont(ADDON_NAME .. "TextFont")
textFont:CopyFontObject(GameFontHighlightSmall)
textFont.path, textFont.size, textFont.flags = textFont:GetFont()
textFont.size = textFont.size + 1

local frame = CreateFrame("Frame", ADDON_NAME .. "Frame", UIParent, BackdropTemplateMixin and "BackdropTemplate")
frame:SetWidth(LAYOUT.width + 20)
frame:SetClampedToScreen(true)
frame:SetMovable(true)
frame:SetResizable(true)
if frame.SetResizeBounds then
    frame:SetResizeBounds(LAYOUT.widthBounds[1] + 20, 60, LAYOUT.widthBounds[2] + 32, 600)
else
    frame:SetMinResize(LAYOUT.widthBounds[1] + 20, 60)
    frame:SetMaxResize(LAYOUT.widthBounds[2] + 32, 600)
end
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")

local function SavePoint()
    local point, _, relativePoint, x, y = frame:GetPoint()
    db.point = { point, relativePoint, x, y }
end

frame:SetScript("OnDragStart", frame.StartMoving)
frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    SavePoint()
end)

local function NewText()
    local fs = frame:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(textFont)
    fs:SetWidth(LAYOUT.width)
    fs:SetJustifyH("LEFT")
    return fs
end
local topText, killsText, bottomText, virtualText = NewText(), NewText(), NewText(), NewText()
killsText:SetPoint("TOPLEFT", topText, "BOTTOMLEFT", 0, -2)
bottomText:SetPoint("TOPLEFT", killsText, "BOTTOMLEFT", 0, -2)

-- An additive layer over the background, used by the gain flash and the Exalted glow; its fades
-- go in tex.anim.
local function NewLight()
    local tex = frame:CreateTexture(nil, "ARTWORK")
    tex:SetTexture("Interface\\Buttons\\WHITE8X8")
    tex:SetBlendMode("ADD")
    tex:SetAlpha(0)
    tex.anim = tex:CreateAnimationGroup()
    return tex
end

local function AddFade(group, from, to, duration, order)
    local anim = group:CreateAnimation("Alpha")
    anim:SetFromAlpha(from)
    anim:SetToAlpha(to)
    anim:SetDuration(duration)
    anim:SetOrder(order)
end

-- Soft golden shimmer on any Timbermaw gain.
local flash = NewLight()
flash:SetVertexColor(1, 0.85, 0.4)
AddFade(flash.anim, 0, 0.3, 0.15, 1)
AddFade(flash.anim, 0.3, 0, 0.6, 2)

-- Slow breathing glow at Exalted.
local glow = NewLight()
AddFade(glow.anim, 0.03, 0.12, 1.5, 1)
AddFade(glow.anim, 0.12, 0.03, 1.5, 2)
glow.anim:SetLooping("REPEAT")

-- Toxic pulse of the Felwood theme.
local themeLight = NewLight()
AddFade(themeLight.anim, 0.02, 0.1, 2, 1)
AddFade(themeLight.anim, 0.1, 0.02, 2, 2)
themeLight.anim:SetLooping("REPEAT")

-- The kills line blinks green twice when it goes down.
killsText.anim = killsText:CreateAnimationGroup()
AddFade(killsText.anim, 1, 0.3, 0.12, 1)
AddFade(killsText.anim, 0.3, 1, 0.12, 2)
AddFade(killsText.anim, 1, 0.3, 0.12, 3)
AddFade(killsText.anim, 0.3, 1, 0.12, 4)
killsText.anim:SetScript("OnFinished", function() killsText:SetTextColor(1, 1, 1) end)

-- Decorations drawn above the border: standing dial, sprig from Friendly, laurels from Honored,
-- dragon badge from Revered.
local decor = CreateFrame("Frame", nil, frame)
decor:SetAllPoints()
decor:SetFrameLevel(frame:GetFrameLevel() + 3)

-- Standing dial: a small plaque centered on the top edge, with the standing and a thin bar.
local dial = CreateFrame("Frame", nil, decor, BackdropTemplateMixin and "BackdropTemplate")
dial:SetSize(120, 30)
dial:SetPoint("CENTER", frame, "TOP", 0, 8)
dial:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = TOOLTIP_BORDER,
    tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
})
dial.text = dial:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
dial.text:SetPoint("TOP", 0, -5)
dial.bar = CreateFrame("StatusBar", nil, dial)
dial.bar:SetSize(96, 4)
dial.bar:SetPoint("BOTTOM", 0, 6)
dial.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
dial.bar:SetMinMaxValues(0, 1)
dial.bar.bg = dial.bar:CreateTexture(nil, "BACKGROUND")
dial.bar.bg:SetAllPoints()
dial.bar.bg:SetColorTexture(0, 0, 0, 0.6)
-- The dial sticks out above the window: dragging it moves the window, like the rest of it.
dial:EnableMouse(true)
dial:RegisterForDrag("LeftButton")
dial:SetScript("OnDragStart", function() frame:StartMoving() end)
dial:SetScript("OnDragStop", function() frame:GetScript("OnDragStop")(frame) end)
-- Hovering the dial shows the reputation of the faction shown (`dial.rep`, set by Refresh).
dial:SetScript("OnEnter", function(self)
    if not self.rep then
        return
    end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(FACTIONS[db.faction].title)
    GameTooltip:AddLine(DescribeRep(self.rep), 1, 1, 1)
    GameTooltip:Show()
end)
dial:SetScript("OnLeave", function() GameTooltip:Hide() end)

local sprig = decor:CreateTexture(nil, "ARTWORK")
sprig:SetTexture(TEXTURES.sprig)
sprig:SetSize(64, 32)
sprig:SetPoint("CENTER", frame, "BOTTOM", 0, -2)

local laurels = {}
for side = 1, 2 do
    local tex = decor:CreateTexture(nil, "ARTWORK")
    tex:SetTexture(TEXTURES.laurel)
    tex:SetSize(56, 112)
    if side == 1 then
        tex:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", 14, -10)
    else
        tex:SetTexCoord(1, 0, 0, 1)
        tex:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", -14, -10)
    end
    laurels[side] = tex
end

local badge = CreateFrame("Frame", nil, decor)
badge:SetSize(DRAGON.size[1], DRAGON.size[2])
badge:SetPoint("TOPLEFT", frame, "TOPRIGHT", -46, 44)
badge.portrait = badge:CreateTexture(nil, "BACKGROUND")
badge.portrait:SetSize(DRAGON.portrait.size, DRAGON.portrait.size)
badge.portrait:SetPoint("TOPLEFT", DRAGON.portrait.x, DRAGON.portrait.y)
badge.dragon = badge:CreateTexture(nil, "ARTWORK")
badge.dragon:SetAllPoints()
badge.dragon:SetTexCoord(unpack(DRAGON.crop))
badge:Hide()

-- Furbolg models (virtual kills) ----------------------------------------------

-- Facing, animation and zoom are applied again once the model has loaded, since a model that is
-- still loading ignores them.
local function ApplyPose(model)
    if model.facing then
        model:SetFacing(model.facing)
    end
    if model.anim then
        model:SetAnimation(model.anim)
    end
    if model.zoom then
        model:SetPortraitZoom(model.zoom)
    end
    if model.camScale then
        model:SetCamDistanceScale(model.camScale)
    end
end

local function NewModel(parent, size)
    local model = CreateFrame("PlayerModel", nil, parent)
    model:SetSize(size, size)
    if model:HasScript("OnModelLoaded") then
        model:SetScript("OnModelLoaded", function(self)
            self.loaded = true
            ApplyPose(self)
        end)
    end
    model:Hide()
    return model
end

local function Pose(model, facing, anim)
    model.facing, model.anim = facing, anim
    ApplyPose(model)
end

-- The creature is set when the model is shown: it may be missing from the client cache before.
-- At login it often still is (the companion, head and statuette are shown on ADDON_LOADED), and
-- SetCreature then leaves the model empty for good: a /reload was needed to see them. So while the
-- model is shown and has no model file yet, SetCreature is tried again every second, 30 times at
-- most. GetModelFileID tells whether it has one; on a client without it, OnModelLoaded (`loaded`)
-- does. model.retry tells the current chain of tries, so showing it again starts a single new one.
local function ShowModel(model, shown)
    if shown and not model:IsShown() then
        model:Show()
        model.retry = (model.retry or 0) + 1
        local chain, tries = model.retry, 0
        local function Load()
            model:SetCreature(model.npc or RUN.npc)
            ApplyPose(model)
            tries = tries + 1
            C_Timer.After(1, function()
                local ok, fileId = pcall(model.GetModelFileID, model)
                local loaded = (ok and fileId ~= nil and fileId ~= 0) or (not ok and model.loaded)
                if model.retry == chain and model:IsShown() and not loaded and tries < 30 then
                    Load()
                end
            end)
        end
        Load()
    elseif not shown then
        model:Hide()
    end
end

-- Gold body of the golden runner: gold fog over the model (the user wants the furbolg itself
-- golden; a gold light was tried first and was not it). Fog goes from none at `near` to full
-- gold at `far`, in model space distances from the camera, so a small `far` gives a flat gold
-- silhouette and a large one only a tint. Near 0, far 8 was approved by the user in game; tune
-- with the dev command `/grume fog <near> <far>`. Calls in pcall in case a client lacks them.
local GOLD_FOG = { r = 1, g = 0.78, b = 0.2, near = 0, far = 8 }
-- `fog`: another fog of the same shape (the cursed boss's red one), GOLD_FOG if nil.
local function SetGoldFog(model, gold, fog)
    if gold then
        fog = fog or GOLD_FOG
        pcall(model.SetFogColor, model, fog.r, fog.g, fog.b)
        pcall(model.SetFogNear, model, fog.near)
        pcall(model.SetFogFar, model, fog.far)
    else
        pcall(model.ClearFog, model)
    end
end

-- A runner: a furbolg model above the laurels, with its golden effects (a spinning sparkle on a
-- child frame drawn above the model, a larger pulsing glow on a child frame of a lower level, drawn
-- under it), and the "+1" rising when it is caught, with a sparkle burst for a golden one. Runners are made when needed and reused, so a swarm can show many at once.
local function NewRunnerModel()
    local model = NewModel(frame, RUN.size)
    model:SetFrameLevel(decor:GetFrameLevel() + 2)
    model:EnableMouse(true)
    local front = CreateFrame("Frame", nil, model)
    front:SetAllPoints()
    front:SetFrameLevel(model:GetFrameLevel() + 1)
    local aura = front:CreateTexture(nil, "ARTWORK")
    aura:SetTexture(TEXTURES.sparkle)
    aura:SetBlendMode("ADD")
    aura:SetVertexColor(1, 0.8, 0.2)
    aura:SetAlpha(0.6)
    aura:SetSize(RUN.size * 1.2, RUN.size * 1.2)
    aura:SetPoint("CENTER")
    local auraAnim = aura:CreateAnimationGroup()
    local auraSpin = auraAnim:CreateAnimation("Rotation")
    auraSpin:SetDegrees(-360)
    auraSpin:SetDuration(4)
    auraAnim:SetLooping("REPEAT")
    local back = CreateFrame("Frame", nil, model)
    back:SetAllPoints()
    back:SetFrameLevel(math.max(model:GetFrameLevel() - 1, 0))
    local backGlow = back:CreateTexture(nil, "BACKGROUND")
    backGlow:SetTexture(TEXTURES.sparkle)
    backGlow:SetBlendMode("ADD")
    backGlow:SetVertexColor(1, 0.65, 0.1)
    backGlow:SetSize(RUN.size * 2, RUN.size * 2)
    backGlow:SetPoint("CENTER")
    local backSpinAnim = backGlow:CreateAnimationGroup()
    local backSpin = backSpinAnim:CreateAnimation("Rotation")
    backSpin:SetDegrees(360)
    backSpin:SetDuration(6)
    backSpinAnim:SetLooping("REPEAT")
    local backPulseAnim = backGlow:CreateAnimationGroup()
    AddFade(backPulseAnim, 1, 0.4, 0.8, 1)
    backPulseAnim:SetLooping("BOUNCE")
    aura.gold, backGlow.gold = { 1, 0.8, 0.2 }, { 1, 0.65, 0.1 } -- their colors, red when cursed
    model.goldTextures = { aura, backGlow }
    model.goldAnims = { auraAnim, backSpinAnim, backPulseAnim }

    local catchText = decor:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    local catchAnim = catchText:CreateAnimationGroup()
    local rise = catchAnim:CreateAnimation("Translation")
    rise:SetOffset(0, 24)
    rise:SetDuration(1.2)
    rise:SetOrder(1)
    AddFade(catchAnim, 1, 0, 1.2, 1)
    catchAnim:SetScript("OnFinished", function() catchText:Hide() end)
    local burst = decor:CreateTexture(nil, "OVERLAY")
    burst:SetTexture(TEXTURES.sparkle)
    burst:SetBlendMode("ADD")
    burst:SetVertexColor(1, 0.85, 0.3)
    burst:SetSize(80, 80)
    burst:SetAlpha(0)
    local burstAnim = burst:CreateAnimationGroup()
    local spin = burstAnim:CreateAnimation("Rotation")
    spin:SetDegrees(180)
    spin:SetDuration(0.8)
    spin:SetOrder(1)
    AddFade(burstAnim, 1, 0, 0.8, 1)
    model.catchText, model.catchAnim, model.burst, model.burstAnim = catchText, catchAnim, burst, burstAnim
    return model
end

-- Golden look of a runner: gold body, sparkles in front, a glow behind; `cursed` (a cursed
-- chain's runner): the sparkles and the glow are red, the body stays gold.
local function SetGoldenRunner(model, golden, cursed)
    SetGoldFog(model, golden)
    for _, texture in ipairs(model.goldTextures) do
        texture:SetVertexColor(unpack(cursed and EVENTS.curse.aura or texture.gold))
        texture:SetShown(golden)
    end
    for _, anim in ipairs(model.goldAnims) do
        if golden then
            anim:Play()
        else
            anim:Stop()
        end
    end
end

-- Paw prints left behind the runner (reward), reused from a pool.
local paws = { index = 0 } -- the pool, and the last print placed

-- Companion sitting on the top left edge (reward), golden statuette right of the dial (reward).
-- The companion is not tied to the window (user, 2026-12-03): a child of UIParent, with its own
-- place on the screen and shown even while the window is hidden. Drawn in the window's strata,
-- above its decorations, as when it sat on it.
local companion = NewModel(UIParent, COMPANION.size)
companion:SetFrameStrata(frame:GetFrameStrata())
companion:SetFrameLevel(decor:GetFrameLevel() + 1)
companion.walkX, companion.walkY = 0, 0 -- offset of the walk and rush scenes, added to the saved position
-- Room for its animations: in a COMPANION.size square, an arm, the flag or a swim was cut off
-- (user, 2026-11-28). The model frame is COMPANION.room times larger and the camera pulled back as
-- much, so the furbolg keeps its size with room around it. companion.box is the old square,
-- centered: the props hang on it, clicks and screen clamping keep to it, and db.companionAt
-- is its corner (companion.margin apart from the frame's). Only where the client can move the
-- camera; otherwise the frame stays the square.
companion.box = CreateFrame("Frame", nil, companion)
companion.box:SetSize(COMPANION.size, COMPANION.size)
companion.box:SetPoint("CENTER")
companion.margin = 0
if companion.SetCamDistanceScale then
    local size = COMPANION.size * COMPANION.room
    local margin = (size - COMPANION.size) / 2
    companion:SetSize(size, size)
    companion.camScale, companion.margin = COMPANION.room, margin
    companion:SetHitRectInsets(margin, margin, margin, margin)
    companion:SetClampRectInsets(margin, -margin, -margin, margin)
end
Pose(companion, COMPANION.facing, ANIM.sit)

-- Its place on the screen: db.companionAt, the box's bottom left corner from the screen's bottom
-- left corner (set by a drag or a wander). With none yet (first time, after a reset, or saved
-- variables from before 2026-12-03 holding db.companion, an offset from the window's top left
-- corner), it is computed once from the window: the old offset or COMPANION.point. Until the window
-- has a place on the screen (before ADDON_LOADED), it waits anchored to the window.
local function PlaceCompanion()
    companion:ClearAllPoints()
    local offset = db and db.companion or COMPANION.point
    if db and not db.companionAt and frame:GetLeft() and frame:GetTop() then
        db.companionAt = { math.floor(frame:GetLeft() + offset[1] + 0.5), math.floor(frame:GetTop() + offset[2] + 0.5) }
        db.companion = nil
    end
    if db and db.companionAt then
        companion:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", db.companionAt[1] + companion.walkX - companion.margin,
            db.companionAt[2] + companion.walkY - companion.margin)
    else
        companion:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", offset[1] + companion.walkX - companion.margin,
            offset[2] + companion.walkY - companion.margin)
    end
end
PlaceCompanion()

-- Shop cosmetics on the companion, called by Refresh before it is shown: the fur in use (another
-- furbolg NPC; companion.furTest, set by the dev command `fur`, wins for the session) and the gold
-- body over it (SetGoldFog, as on golden runners).
function SHOP.DressCompanion()
    local fur = SHOP.Look("fur")
    local npc = companion.furTest or (fur and fur.npc) or nil
    if npc ~= companion.npc then
        companion.npc = npc
        if companion:IsShown() then
            companion:SetCreature(npc or RUN.npc)
            ApplyPose(companion)
        end
    end
    local gold = SHOP.Look("golden") ~= nil
    if gold or companion.gold then
        SetGoldFog(companion, gold)
    end
    companion.gold = gold
end

-- Idle scene props, on a child frame drawn above the model: "z" letters drifting up from its head
-- while it sleeps (three staggered loops, companion.snores), and a small Timbermaw flag held out on
-- its right (companion.flag, waved by companion.flagWave). Kept in a block, stored on the model.
do
    local front = CreateFrame("Frame", nil, companion)
    front:SetAllPoints(companion.box)
    front:SetFrameLevel(companion:GetFrameLevel() + 2)
    companion.snores = {}
    for i, letter in ipairs({ "z", "z", "Z" }) do
        local snore = front:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        snore:SetText(letter)
        snore:SetTextColor(0.75, 0.85, 1)
        snore:SetPoint("CENTER", front, "TOP", 8, -18)
        snore:SetAlpha(0)
        local anim = snore:CreateAnimationGroup()
        for order, alpha in ipairs({ { 0, 1 }, { 1, 0 } }) do
            local drift = anim:CreateAnimation("Translation")
            drift:SetOffset(7, 11)
            drift:SetDuration(1.2)
            drift:SetOrder(order)
            AddFade(anim, alpha[1], alpha[2], 1.2, order)
        end
        anim:SetLooping("REPEAT")
        companion.snores[i] = anim
    end

    local flag = CreateFrame("Frame", nil, front)
    flag:SetSize(26, 40)
    flag:Hide()
    local pole = flag:CreateTexture(nil, "ARTWORK")
    pole:SetColorTexture(0.45, 0.3, 0.15)
    pole:SetSize(2, 40)
    pole:SetPoint("BOTTOMLEFT")
    local banner = CreateFrame("Frame", nil, flag)
    banner:SetSize(24, 15)
    banner:SetPoint("TOPLEFT", pole, "TOPRIGHT", 0, -1)
    local cloth = banner:CreateTexture(nil, "ARTWORK")
    cloth:SetAllPoints()
    cloth:SetColorTexture(0.15, 0.45, 0.15)
    local emblem = banner:CreateTexture(nil, "OVERLAY")
    emblem:SetTexture(PAW.texture)
    emblem:SetSize(11, 11)
    emblem:SetPoint("CENTER")
    emblem:SetVertexColor(1, 0.85, 0.4)
    local wave = banner:CreateAnimationGroup()
    local flutter = wave:CreateAnimation("Scale")
    flutter:SetScale(0.8, 1)
    flutter:SetOrigin("LEFT", 0, 0)
    flutter:SetDuration(0.4)
    wave:SetLooping("BOUNCE")
    companion.flag, companion.flagWave = flag, wave
end
local statue = NewModel(decor, 40)
statue:SetPoint("BOTTOMLEFT", dial, "BOTTOMRIGHT", 0, -6)
Pose(statue, RUN.facingRight * 0.3, ANIM.stand)
statue.glow = decor:CreateTexture(nil, "ARTWORK")
statue.glow:SetTexture(TEXTURES.sparkle)
statue.glow:SetBlendMode("ADD")
statue.glow:SetVertexColor(1, 0.75, 0.15)
statue.glow:SetSize(56, 56)
statue.glow:SetPoint("CENTER", statue)
-- Gold light on the statuette; the light table form is unverified on this client, so it may fail.
if CreateColor then
    pcall(statue.SetLight, statue, true, {
        omnidirectional = true,
        ambientIntensity = 1, ambientColor = CreateColor(1, 0.75, 0.2),
        diffuseIntensity = 1, diffuseColor = CreateColor(1, 0.85, 0.35),
    })
end

-- Furbolg head left of the virtual kills line (reward), centered on that line. At 16 pixels it
-- could hardly be seen in game.
local head = NewModel(frame, LAYOUT.headSize)
head.zoom = 1
head:SetPoint("RIGHT", virtualText, "LEFT", -4, 0)

-- From the secret reward on, an animated Hell Bovine takes the head's place, a little larger since
-- it is a whole body. SetTexture is expected to return false when the file is missing (a release
-- or a clone without Secret\), in which case the head stays; that return value is unverified.
local bovine = CreateFrame("Frame", nil, frame)
bovine:SetPoint("RIGHT", virtualText, "LEFT", -4, 0)
bovine:Hide()
-- The flipbook's locals live in a block, so they do not count toward the main chunk's limit;
-- only bovine.loaded is read elsewhere.
do
    local texture = bovine:CreateTexture(nil, "ARTWORK")
    texture:SetAllPoints()
    bovine.loaded = texture:SetTexture(BOVINE.texture)
    local index, elapsedTotal = 0, 0
    local function ShowFrame()
        local col, row = index % BOVINE.perRow, math.floor(index / BOVINE.perRow)
        texture:SetTexCoord(col * BOVINE.cell, (col + 1) * BOVINE.cell, row * BOVINE.cell, (row + 1) * BOVINE.cell)
    end
    ShowFrame()
    bovine:SetScript("OnUpdate", function(_, elapsed)
        elapsedTotal = elapsedTotal + elapsed
        if elapsedTotal >= BOVINE.frameTime then
            elapsedTotal = elapsedTotal % BOVINE.frameTime
            index = (index + 1) % BOVINE.frames
            ShowFrame()
        end
    end)
end

-- Particles of a theme (leaves, snowflakes) drifting down over the window.
local fall = CreateFrame("Frame", nil, frame)
fall:SetAllPoints()
fall:SetFrameLevel(frame:GetFrameLevel() + 1)
fall:Hide()
fall.particles = {}
for i = 1, PARTICLES do
    local particle = fall:CreateTexture(nil, "ARTWORK")
    -- Position as a fraction of the window, fall speed in window heights per second.
    particle.x, particle.y, particle.speed, particle.phase = math.random(), math.random(), 0.04 + math.random() * 0.06, math.random() * 6
    particle.angle = 0
    fall.particles[i] = particle
end
fall.style = nil -- the theme's fall table the particles are set up for

local function SetFall(style)
    fall:SetShown(style ~= nil)
    if not style or style == fall.style then
        return
    end
    fall.style = style
    for _, particle in ipairs(fall.particles) do
        particle:SetTexture(style.texture)
        particle:SetBlendMode(style.blend)
        particle:SetAlpha(style.alpha)
        particle:SetVertexColor(unpack(style.colors[math.random(#style.colors)]))
        local size = math.random(style.size[1], style.size[2])
        particle:SetSize(size, size)
        particle.spin = style.spin * (math.random() + 0.5) * (math.random(2) == 1 and 1 or -1)
        particle:SetRotation(0)
    end
end

fall:SetScript("OnUpdate", function(self, elapsed)
    local width, height = self:GetWidth(), self:GetHeight()
    local style = fall.style
    local speed = (style.speed or 1) * (style.rise and -1 or 1)
    for _, particle in ipairs(fall.particles) do
        particle.y = particle.y + particle.speed * speed * elapsed
        if particle.y > 1 then
            particle.x, particle.y = math.random(), 0
        elseif particle.y < 0 then
            particle.x, particle.y = math.random(), 1
        end
        particle.phase = particle.phase + elapsed
        if style.blink then
            particle:SetAlpha(style.alpha * (0.55 + 0.45 * math.sin(particle.phase * 2.5)))
        end
        if particle.spin ~= 0 then
            particle.angle = particle.angle + particle.spin * elapsed
            particle:SetRotation(particle.angle)
        end
        particle:SetPoint("CENTER", self, "TOPLEFT",
            10 + particle.x * (width - 20) + math.sin(particle.phase) * fall.style.sway,
            -(8 + particle.y * (height - 16)))
    end
end)

-- Companion scenes: an idle scene every COMPANION.idleDelay seconds, the roar on a Timbermaw gain.
-- One scene plays at a time; companion.scene is the playing one (compared by identity), so the delayed
-- steps of a scene that was stopped do nothing.
-- companion.scene, companion.lastIdle: the scene playing, the kind of the last idle scene

-- The first of `anims` the model has, or the first one if the client cannot tell.
local function PickAnim(model, anims)
    if model.HasAnimation then
        for _, anim in ipairs(anims) do
            local ok, has = pcall(model.HasAnimation, model, anim)
            if ok and has then
                return anim
            end
        end
    end
    return anims[1]
end

local function StopIdle()
    companion.scene = nil
    companion:SetScript("OnUpdate", nil)
    companion.walkX, companion.walkY = 0, 0
    for _, snore in ipairs(companion.snores) do
        snore:Stop()
    end
    companion.flagWave:Stop()
    companion.flag:Hide()
    PlaceCompanion()
    Pose(companion, COMPANION.facing, ANIM.sit)
end

local function After(scene, seconds, step)
    C_Timer.After(seconds, function()
        if companion.scene == scene then
            step()
        end
    end)
end

-- Goes COMPANION.walk.distance to one side with the first of `anims` the model has, turns around,
-- comes back and sits down again.
local function GoAndBack(anims)
    local anim = PickAnim(companion, anims)
    local goal = (math.random(2) == 1 and 1 or -1) * COMPANION.walk.distance
    Pose(companion, goal > 0 and RUN.facingRight or -RUN.facingRight, anim)
    companion:SetScript("OnUpdate", function(self, elapsed)
        local step = COMPANION.walk.speed * elapsed
        if math.abs(goal - self.walkX) <= step then
            self.walkX = goal
            if goal == 0 then
                StopIdle()
                return
            end
            goal = 0
            Pose(self, -self.facing, anim)
        else
            self.walkX = self.walkX + (goal > self.walkX and step or -step)
        end
        PlaceCompanion()
    end)
end

local IDLE_SCENES = {
    walk = function() GoAndBack(COMPANION.walk.anims) end,
    float = function() GoAndBack(COMPANION.float.anims) end,
    swim = function() GoAndBack(COMPANION.swim.anims) end,
    -- Lies down to sleep, "z" letters drifting up from its head.
    sleep = function(scene)
        Pose(companion, COMPANION.facing, COMPANION.sleep.anim)
        for i, snore in ipairs(companion.snores) do
            After(scene, (i - 1) * 0.8, function() snore:Play() end)
        end
        After(scene, COMPANION.sleep.time, StopIdle)
    end,
    -- Plays COMPANION.emote's animation where it is.
    emote = function(scene)
        Pose(companion, COMPANION.facing, COMPANION.emote.anim)
        After(scene, COMPANION.emote.time, StopIdle)
    end,
    -- Holds its arm out; a waving Timbermaw flag shows in its hand while the arm is out.
    flag = function(scene)
        local set = COMPANION.flag
        Pose(companion, COMPANION.facing, PickAnim(companion, set.anims))
        companion.flag:ClearAllPoints()
        companion.flag:SetPoint("BOTTOMLEFT", companion, "CENTER", set.x, set.y)
        After(scene, set.delay, function()
            companion.flag:Show()
            companion.flagWave:Play()
        end)
        After(scene, set.delay + set.hold, function()
            companion.flagWave:Stop()
            companion.flag:Hide()
        end)
        After(scene, set.delay + set.hold + 0.3, StopIdle)
    end,
}
local idleKinds = {}
for kind in pairs(IDLE_SCENES) do
    idleKinds[#idleKinds + 1] = kind
end

-- kind: nil for a random scene other than the last one, or an IDLE_SCENES key (dev command).
local function StartIdle(kind)
    if not kind then
        repeat
            kind = idleKinds[math.random(#idleKinds)]
        until kind ~= companion.lastIdle
    end
    StopIdle()
    companion.lastIdle = kind
    local scene = {}
    companion.scene = scene
    IDLE_SCENES[kind](scene)
end

C_Timer.NewTicker(COMPANION.idleDelay, function()
    if companion:IsVisible() and Unlocked("scenes") and not companion.dragging and not companion.scene then
        StartIdle()
    end
end)

-- The companion stands up and roars for two seconds, cutting short any idle scene, but not a rush
-- nor a raid (golden event).
local function Cheer()
    if not companion:IsShown() or companion.dragging or (companion.scene and (companion.scene.rush or companion.scene.raid)) then
        return
    end
    StopIdle()
    local scene = {}
    companion.scene = scene
    Pose(companion, COMPANION.facing, ANIM.roar)
    After(scene, 2, StopIdle)
end

-- A left drag moves the companion anywhere on the screen, falling freely (COMPANION.drag) until it is
-- dropped.
companion:SetMovable(true)
companion:SetClampedToScreen(true)
companion:EnableMouse(true)
companion:RegisterForDrag("LeftButton")
companion:SetScript("OnDragStart", function(self)
    StopIdle()
    self.dragging, self.dragged = true, true
    local set = COMPANION.drag
    Pose(self, COMPANION.facing, PickAnim(self, set.anims))
    self:StartMoving()
    -- Leans with its horizontal speed, eased so it swings like a weight.
    self.dragX, self.roll = self:GetCenter(), 0
    self:SetScript("OnUpdate", function(model, elapsed)
        local x = model:GetCenter()
        if elapsed <= 0 or not x then
            return
        end
        local goal = math.max(-set.maxTilt, math.min(set.maxTilt, (x - model.dragX) / elapsed * set.tilt))
        model.dragX = x
        model.roll = model.roll + (goal - model.roll) * math.min(1, elapsed * set.ease)
        if model.SetRoll then
            pcall(model.SetRoll, model, model.roll)
        end
    end)
end)

-- A left click (a press and release with no drag between) takes the quest it offers (QUESTS), or
-- else makes it talk, from the secret reward: COMPANION.talk's sound, and no other until it is
-- over (self.talking). Without the file PlaySoundFile does not play and nothing is locked.
companion:SetScript("OnMouseDown", function(self)
    self.dragged = false
end)
companion:SetScript("OnMouseUp", function(self, button)
    if button ~= "LeftButton" or self.dragged or QUESTS.Accept() then
        return
    end
    if self.talking or not Unlocked("secret") then
        return
    end
    if PlaySoundFile(SECRET.dir .. COMPANION.talk.file, "SFX") then
        self.talking = true
        C_Timer.After(COMPANION.talk.time, function() self.talking = false end)
    end
end)
companion:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    self.dragging = false
    self:SetScript("OnUpdate", nil)
    self.roll = 0
    if self.SetRoll then
        pcall(self.SetRoll, self, 0)
    end
    db.companionAt = { math.floor(self:GetLeft() + self.margin + 0.5), math.floor(self:GetBottom() + self.margin + 0.5) }
    db.companion = nil
    PlaceCompanion()
    Pose(self, COMPANION.facing, ANIM.sit)
end)

-- Wander (reward at 10000): every COMPANION.wander.delay seconds the companion walks to a new spot,
-- in any direction (diagonals too) but facing left or right only, as in the other scenes, kept on
-- the screen. Its saved place (db.companionAt) follows it step by step, so wherever it stops is its
-- new place, even when the walk is cut short (a roar, a drag). It is a scene, so no idle scene
-- starts meanwhile; a scene already playing delays it by `retry` seconds. In a block: Lua's limit
-- of 200 local variables (see the addon's CLAUDE.md).
do
    local set = COMPANION.wander

    -- A random spot `min` to `distance` pixels from `point` (db.companionAt) whose COMPANION.size
    -- square is on the screen, or nil after 10 misses.
    local function Target(point)
        local width, height = UIParent:GetWidth(), UIParent:GetHeight()
        for _ = 1, 10 do
            local angle = math.random() * 2 * math.pi
            local length = set.min + math.random() * (set.distance - set.min)
            local x, y = point[1] + math.cos(angle) * length, point[2] + math.sin(angle) * length
            if x >= 0 and x + COMPANION.size <= width and y >= 0 and y + COMPANION.size <= height then
                return x, y
            end
        end
    end

    -- Starts the walk now (also the dev command `wander`); false when no spot was found.
    function companion.Wander()
        PlaceCompanion() -- makes db.companionAt if there is none yet
        local start = db.companionAt
        local goalX, goalY
        if start then
            goalX, goalY = Target(start)
        end
        if not goalX then
            return false
        end
        StopIdle()
        companion.scene = {}
        local fromX, fromY = start[1], start[2]
        local dx, dy = goalX - fromX, goalY - fromY
        local length, done = math.sqrt(dx * dx + dy * dy), 0
        local point = { fromX, fromY }
        db.companionAt = point
        Pose(companion, dx > 0 and RUN.facingRight or -RUN.facingRight, PickAnim(companion, set.anims))
        companion:SetScript("OnUpdate", function(self, elapsed)
            done = math.min(done + set.speed * elapsed, length)
            if done >= length then
                point[1], point[2] = math.floor(goalX + 0.5), math.floor(goalY + 0.5)
                StopIdle()
                return
            end
            point[1], point[2] = fromX + dx * done / length, fromY + dy * done / length
            PlaceCompanion()
        end)
        return true
    end

    local function Schedule(seconds)
        C_Timer.After(seconds or math.random(set.delay[1], set.delay[2]), function()
            if not (db and companion:IsVisible() and Unlocked("wander")) then
                Schedule()
            elseif companion.scene or companion.dragging then
                Schedule(set.retry)
            else
                companion.Wander()
                Schedule()
            end
        end)
    end
    Schedule()
end

local function Flash(blinkKills)
    flash.anim:Stop()
    flash.anim:Play()
    if not blinkKills then
        return
    end
    killsText.anim:Stop()
    killsText:SetTextColor(0.4, 1, 0.4)
    killsText.anim:Play()
end

local function ApplyStyle(style)
    if style == currentStyle then
        return
    end
    currentStyle = style
    local i = style.inset
    frame:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = style.edge,
        tile = true, tileSize = 16, edgeSize = style.size,
        insets = { left = i, right = i, top = i, bottom = i },
    })
    frame:SetBackdropBorderColor(unpack(style.border))
    for _, light in ipairs({ flash, glow, themeLight }) do
        light:ClearAllPoints()
        light:SetPoint("TOPLEFT", i, -i)
        light:SetPoint("BOTTOMRIGHT", -i, i)
    end
    topText:ClearAllPoints()
    topText:SetPoint("TOPLEFT", style.pad, -style.pad)
    glow:SetVertexColor(unpack(style.border))
    if style.glow then
        glow.anim:Play()
    else
        glow.anim:Stop()
    end
    dial:SetBackdropColor(style.bg[1], style.bg[2], style.bg[3], 0.95)
    dial:SetBackdropBorderColor(unpack(style.border))
    dial.bar:SetStatusBarColor(unpack(style.accent or style.border))
    sprig:SetShown(style.accent ~= nil)
    for _, laurel in ipairs(laurels) do
        laurel:SetShown(style.laurel == true)
    end
    if style.accent then
        sprig:SetVertexColor(unpack(style.accent))
        for _, laurel in ipairs(laurels) do
            laurel:SetVertexColor(unpack(style.accent))
        end
    end
    if style.dragon then
        local icon = GetIcon(FACTIONS[db.faction].items[1].id)
        if not (icon and pcall(SetPortraitToTexture, badge.portrait, icon)) then
            badge.portrait:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        end
        badge.dragon:SetTexture(DRAGON.texture .. style.dragon)
        badge.dragon:SetTexCoord(unpack(DRAGON.crop))
        badge:Show()
    else
        badge:Hide()
    end
    options.PlaceGear(style)
end

-- A theme (reward) replaces the standing's background only: border and ornaments stay.
-- Runs on every refresh, after ApplyStyle, since a new backdrop resets its color.
local function ApplyTheme(style)
    local theme = db.theme and SHOP.ThemeOwned(db.theme) and THEMES[db.theme]
    local bg = theme and theme.bg or style.bg
    frame:SetBackdropColor(bg[1], bg[2], bg[3], 0.85)
    if theme and theme.light then
        themeLight:SetVertexColor(unpack(theme.light))
        if not themeLight.anim:IsPlaying() then
            themeLight.anim:Play()
        end
    else
        themeLight.anim:Stop()
    end
    SetFall(theme and not db.hidden.fall and theme.fall or nil)
end

-- An animated title (shine, wave) is drawn again every TITLES.tick seconds while it shows; the
-- frame is hidden otherwise, and with the window.
virtualText.fx = CreateFrame("Frame", nil, frame)
virtualText.fx.wait = 0
virtualText.fx:Hide()
virtualText.fx:SetScript("OnUpdate", function(self, elapsed)
    self.wait = self.wait - elapsed
    if self.wait <= 0 then
        self.wait = TITLES.tick
        virtualText:SetText(VirtualLine())
    end
end)

-- Reward visuals on the window that do not depend on a run: statuette, head, line. The companion
-- is not on the window: Refresh shows it even while the window is hidden.
local function ApplyRewards()
    ShowModel(statue, Shows("statue"))
    statue.glow:SetShown(Shows("statue"))
    -- The Hell Bovine takes the head's place, then C'Thun's portrait from the curse's tier (the
    -- head model as his NPC, at the Bovine's size, LayoutText), so hiding the head hides them too.
    local cthun = Shows("head") and Unlocked(EVENTS.curse.from)
    local showBovine = not cthun and bovine.loaded and Unlocked("secret") and not db.hidden.head
    bovine:SetShown(showBovine)
    local npc = cthun and EVENTS.curse.cthun.npc or nil
    if head.npc ~= npc then
        head.npc, head.zoom = npc, cthun and EVENTS.curse.cthun.zoom or 1
        ShowModel(head, false) -- shown again below with the new creature
    end
    ShowModel(head, Shows("head") and not showBovine)
    -- A balance other than the one seen last is a change: the bank line shows it for bank.show
    -- seconds, then is drawn again without it (unless a newer change came meanwhile).
    local bank, balance = SHOP.bank, SHOP.Balance()
    if bank.last and balance ~= bank.last then
        bank.delta, bank.token = balance - bank.last, bank.token + 1
        local token = bank.token
        C_Timer.After(bank.show, function()
            if bank.token == token then
                bank.delta = 0
                virtualText:SetText(VirtualLine())
            end
        end)
    end
    bank.last = balance
    virtualText:SetText(VirtualLine())
    local current = TITLES.Current()
    virtualText.fx:SetShown(current and (current.shine or current.wave) and true or false)
end

-- Lays the text out for a text width: font and head scaled to it, the virtual kills line making
-- room for the head. Returns the extra height that room takes.
local function LayoutText(width)
    local scale = width / LAYOUT.width
    textFont:SetFont(textFont.path, math.floor(textFont.size * scale + 0.5), textFont.flags)
    for _, text in ipairs({ topText, killsText, bottomText }) do
        text:SetWidth(width)
    end
    local headSize = math.floor(LAYOUT.headSize * scale + 0.5)
    local bovineSize = math.floor(headSize * LAYOUT.bovineScale + 0.5)
    if head.npc then -- C'Thun, in the Bovine's frame
        headSize = bovineSize
    end
    head:SetSize(headSize, headSize)
    bovine:SetSize(bovineSize, bovineSize)
    -- The picture before the line (head or bovine) is centered on it: the line gets the room the
    -- picture takes above and below the text.
    local picture = (head:IsShown() and headSize) or (bovine:IsShown() and bovineSize) or 0
    local indent = picture > 0 and picture + 4 or 0
    virtualText:SetWidth(width - indent)
    local margin = 0
    if picture > 0 then
        margin = math.max(0, math.ceil((picture - virtualText:GetStringHeight()) / 2)) + 2
    end
    virtualText:ClearAllPoints()
    virtualText:SetPoint("TOPLEFT", bottomText, "BOTTOMLEFT", indent, -4 - margin)
    return 2 * margin
end

-- Resize grip in the bottom right corner. While it is dragged the text follows the width, and
-- Refresh leaves the size alone.
local grip = CreateFrame("Button", nil, decor)
grip.sizing = false -- true while the grip is dragged
grip:SetSize(16, 16)
grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -3, 3)
grip:SetFrameLevel(decor:GetFrameLevel() + 5)
grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
grip:SetScript("OnMouseDown", function(_, button)
    if button == "LeftButton" and currentStyle then
        grip.sizing = true
        frame:StartSizing("BOTTOMRIGHT")
    end
end)

local Refresh
grip:SetScript("OnMouseUp", function()
    if not grip.sizing then
        return
    end
    frame:StopMovingOrSizing()
    grip.sizing = false
    local width = frame:GetWidth() - 2 * currentStyle.pad
    db.width = math.floor(math.max(LAYOUT.widthBounds[1], math.min(LAYOUT.widthBounds[2], width)) + 0.5)
    SavePoint()
    Refresh()
end)

frame:SetScript("OnSizeChanged", function(self, width)
    if grip.sizing then
        LayoutText(math.max(LAYOUT.widthBounds[1], width - 2 * currentStyle.pad))
    end
end)

-- Faction toggle (2026-12-04, the user's wish: first two tabs, then merged into one toggle): one
-- button under the window, left of the Quartermasters button, naming the faction a click shows
-- next ("Show Barkskin"). The window (text, standing style, ornaments, badge) follows the faction
-- shown (db.faction).
local tabs = {}

-- The FACTION_KEYS entry after the one shown, back to the first after the last.
function tabs.Next()
    for index, key in ipairs(FACTION_KEYS) do
        if key == db.faction then
            return FACTION_KEYS[index % #FACTION_KEYS + 1]
        end
    end
    return FACTION_KEYS[1]
end

function tabs.Sync()
    tabs.button:SetText("Show " .. FACTIONS[tabs.Next()].tab)
end

tabs.button = CreateFrame("Button", nil, decor, "UIPanelButtonTemplate")
tabs.button:SetSize(120, 20)
tabs.button:SetFrameLevel(decor:GetFrameLevel() + 5)
tabs.button:SetPoint("TOPRIGHT", frame, "BOTTOM", -2, -18) -- under the sprig
tabs.button:SetScript("OnClick", function()
    db.faction = tabs.Next()
    currentStyle = nil -- the badge shows the faction's item: ApplyStyle must run again
    Refresh()
end)

Refresh = function()
    if not db then
        return
    end
    -- Every faction is watched, whichever one is shown: gains feed the kill cap watch; only the
    -- shown faction flashes the window and makes the companion roar.
    for _, key in ipairs(FACTION_KEYS) do
        local factionRep, last = GetCurrentRep(FACTIONS[key].id), lastReps[key]
        if factionRep and last and factionRep > last then
            killCap.OnGain(key, last, factionRep)
            if key == db.faction then
                Flash(last < THRESHOLDS[killCap.Id(key)])
                Cheer()
            end
        end
        lastReps[key] = factionRep
    end
    local rep = GetCurrentRep(FACTIONS[db.faction].id)
    tabs.Sync()
    options.Sync() -- a reward may have unlocked while the options window is open
    SHOP.Sync()    -- the shop button, and the balance while the shop is open
    SPELLS.Sync()  -- the spells button, the totem, and the spells window while it is open
    QUESTS.Sync()  -- the quests button, the companion's "!", and the quests window while it is open
    if not db.companionAt then
        PlaceCompanion() -- gives it its own place once the window has one
    end
    SHOP.DressCompanion()
    ShowModel(companion, Shows("companion") and not frame.loading)
    if not frame:IsShown() then
        return
    end

    local style = STYLES[math.max(previewStanding or StandingOf(rep or 0), 4)]
    ApplyStyle(style)
    ApplyTheme(style)
    ApplyRewards()
    local textWidth = db.width or LAYOUT.width
    local headRoom = 0
    if not grip.sizing then
        headRoom = LayoutText(textWidth)
        frame:SetWidth(textWidth + 2 * style.pad)
    end
    dial:SetShown(rep ~= nil)
    dial.rep = rep
    if GameTooltip:IsOwned(dial) then
        dial:GetScript("OnEnter")(dial) -- keeps an open tooltip up to date
    end
    if rep then
        local top, kills, bottom = BuildText(rep, style)
        topText:SetText(top)
        killsText:SetText(kills)
        bottomText:SetText(bottom)
        local standing, earned, size = Progress(rep)
        dial.text:SetText("|cff" .. style.title .. StandingName(previewStanding or standing) .. "|r")
        dial.bar:SetValue(earned / size)
    else
        topText:SetText(FACTIONS[db.faction].title .. " not discovered yet.")
        killsText:SetText("")
        bottomText:SetText("")
    end
    if not grip.sizing then
        frame:SetHeight(topText:GetStringHeight() + killsText:GetStringHeight() + bottomText:GetStringHeight()
            + virtualText:GetStringHeight() + 8 + headRoom + 2 * style.pad)
    end
end

-- Runs: now and then a furbolg pops up somewhere on the screen and runs a stretch. From the swarm
-- reward, about one pop in SWARM.odds is a swarm instead. The next pop is scheduled once no
-- furbolg is left on the screen. `/grume pop off` (db.pop) stops scheduling them. ---------------

local runners = {}    -- runner models; runner.run is its current run, nil when it is free
local swarm, runTimer -- the swarm still popping furbolgs, and the timer of the next pop
local giant = {}      -- giant furbolg (reward): its model, state and functions, filled in below
local events = {}     -- golden events (reward): `active` while one plays; Start, Stop filled in below
local StartPop

-- A pop is pending or in progress.
local function Busy()
    if runTimer or swarm or giant.active or events.active then
        return true
    end
    for _, runner in ipairs(runners) do
        if runner.run then
            return true
        end
    end
    return false
end

local function ScheduleRun()
    if runTimer then
        runTimer:Cancel()
        runTimer = nil
    end
    if not db.pop then
        return
    end
    runTimer = C_Timer.NewTimer(math.random(RUN.delay[1], RUN.delay[2]) * SHOP.Value("bait"), function()
        runTimer = nil
        StartPop()
    end)
end

local function HideRunner(runner)
    runner.run = nil
    runner:Hide()
    SetGoldenRunner(runner, false)
end

local function EndRun(runner)
    HideRunner(runner)
    if frame:IsShown() and not Busy() then
        ScheduleRun()
    end
end

-- The window was hidden or pops were switched off: no furbolg runs.
local function StopRuns()
    if runTimer then
        runTimer:Cancel()
        runTimer = nil
    end
    swarm = nil
    for _, runner in ipairs(runners) do
        HideRunner(runner)
    end
    giant.Stop()
    events.Stop()
end

-- Model facing for a run toward (dx, dy) on the screen: RUN.facingRight to the right, its opposite
-- to the left, toward the player (0) going down and away going up.
local function RunFacing(dx, dy)
    return math.atan2(dx, -dy) * RUN.facingRight / (math.pi / 2)
end

-- run.x and run.y are the runner's bottom left corner, from the bottom left of the screen. The
-- runner stays a child of the window (hidden with it, same scale), only its anchor is UIParent.
local function PlaceRunner(runner)
    runner:ClearAllPoints()
    runner:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", runner.run.x, runner.run.y)
end

local function DropPaw(run)
    paws.index = paws.index % PAW.pool + 1
    local paw = paws[paws.index]
    if not paw then
        paw = decor:CreateTexture(nil, "BACKGROUND")
        paw:SetTexture(PAW.texture)
        paw:SetSize(10, 10)
        paw.fade = paw:CreateAnimationGroup()
        AddFade(paw.fade, 0.8, 0, 2.5, 1)
        paw.fade:SetScript("OnFinished", function() paw:Hide() end)
        paws[paws.index] = paw
    end
    -- The shop's paw colors behind every furbolg, golden ones too (the user's wish, 2026-12-04);
    -- without them, gold behind a golden furbolg and brown behind the others.
    local look = SHOP.Look("paws")
    if look and look.rainbow then
        paw:SetVertexColor(SHOP.Hue(paws.index * 0.06))
    elseif look then
        paw:SetVertexColor(unpack(look.color))
    elseif run.golden then
        paw:SetVertexColor(1, 0.8, 0.2)
    else
        paw:SetVertexColor(0.55, 0.4, 0.25)
    end
    -- Toes point up in the texture: turn them toward the running direction, alternate the feet on
    -- either side of the path.
    local angle = math.atan2(run.vy, run.speed)
    local side = paws.index % 2 == 0 and 3 or -3
    paw:SetRotation(angle - math.pi / 2)
    paw:ClearAllPoints()
    paw:SetPoint("CENTER", UIParent, "BOTTOMLEFT", run.x + RUN.size / 2 - math.sin(angle) * side,
        run.y + 6 + math.cos(angle) * side)
    paw:Show()
    paw.fade:Stop()
    paw.fade:Play()
end

-- Catch burst (shop cosmetic): the bits of the burst in use fly out of a caught furbolg's center
-- (x, y from the screen's bottom left, like the "+1"), turning and fading. A pool of textures on a
-- layer above the runners, reused oldest first. In a block: Lua's limit of 200 local variables.
do
    local layer = CreateFrame("Frame", nil, frame)
    layer:SetAllPoints()
    layer:SetFrameLevel(decor:GetFrameLevel() + 6)
    local pool, index, POOL, TIME = {}, 0, 80, 0.9

    function SHOP.Burst(x, y)
        local look = SHOP.Look("burst")
        if not look then
            return
        end
        for n = 1, look.count do
            index = index % POOL + 1
            local bit = pool[index]
            if not bit then
                bit = layer:CreateTexture(nil, "OVERLAY")
                bit.anim = bit:CreateAnimationGroup()
                bit.move = bit.anim:CreateAnimation("Translation")
                bit.move:SetDuration(TIME)
                bit.move:SetOrder(1)
                bit.move:SetSmoothing("OUT")
                bit.turn = bit.anim:CreateAnimation("Rotation")
                bit.turn:SetDuration(TIME)
                bit.turn:SetOrder(1)
                AddFade(bit.anim, 1, 0, TIME, 1)
                bit.anim:SetScript("OnFinished", function() bit:Hide() end)
                pool[index] = bit
            end
            bit:SetTexture(look.texture)
            bit:SetVertexColor(unpack(look.colors[math.random(#look.colors)]))
            local size = math.random(look.size[1], look.size[2])
            bit:SetSize(size, size)
            -- Spread evenly around the circle, with some randomness, 28 to 54 pixels away.
            local angle, distance = (n + math.random()) / look.count * 2 * math.pi, 28 + math.random() * 26
            bit.move:SetOffset(math.cos(angle) * distance, math.sin(angle) * distance)
            bit.turn:SetDegrees((math.random() - 0.5) * 360)
            bit:ClearAllPoints()
            bit:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
            bit.anim:Stop()
            bit:Show()
            bit.anim:Play()
        end
    end
end

local function RunnerUpdate(runner, elapsed)
    local run = runner.run
    if not run or run.caught then
        return
    end
    run.t = run.t + elapsed
    run.x = run.x + run.speed * elapsed
    run.y = run.y + run.vy * elapsed
    if run.t >= run.duration then
        if not run.event then
            SHOP.Miss()
        end
        if run.onEscape then
            run.onEscape()
        end
        EndRun(runner)
        return
    end
    PlaceRunner(runner)
    if Shows("paws") and (run.x - run.pawX) ^ 2 + (run.y - run.pawY) ^ 2 >= PAW.step ^ 2 then
        run.pawX, run.pawY = run.x, run.y
        DropPaw(run)
    end
end

-- A golden furbolg adds several kills at once, so a milestone counts as reached when crossed.
local function AddVirtualKills(amount)
    local before = db.virtualKills
    db.virtualKills = before + amount
    for _, reward in ipairs(REWARDS) do
        if before < reward.kills and reward.kills <= db.virtualKills then
            Print((reward.secret and "|cffff8000secret|r reward" or "reward") .. " unlocked at "
                .. FormatKills(reward.kills) .. " virtual kills: " .. RewardText(reward) .. "!")
            Flash(false)
            if reward.key == "secret" then
                PlaySoundFile(SECRET.unlock, "SFX")
            elseif reward.key == EVENTS.curse.from then
                PlaySoundFile(EVENTS.curse.cthun.unlock, "SFX")
            end
        end
    end
    QUESTS.Note("earn", amount)
    Refresh()
end

-- Sound of a catch or a hit: a Diablo cow from the secret reward, the furbolg cry from the sounds
-- reward, a coin before. kill: a furbolg killed (not a giant hit nor a silithid): from tier 7
-- every EVENTS.curse.cthun.every-th one plays a C'Thun wound instead.
local function PlayCatchSound(kill)
    local cthun = EVENTS.curse.cthun
    if kill and Unlocked(EVENTS.curse.from) then
        cthun.kills = cthun.kills + 1
        if cthun.kills % cthun.every == 0 and PlaySoundFile(cthun.wounds[math.random(#cthun.wounds)], "SFX") then
            return
        end
    end
    if Unlocked("secret") and PlaySoundFile(SECRET.sounds[math.random(#SECRET.sounds)], "SFX") then
        return
    end
    PlaySound(Unlocked("sounds") and SOUNDS.cry or SOUNDS.catch)
end

-- A click kills the furbolg: it plays its death, the "+1" (or "+10") rises, then it vanishes.
-- The "+1" and the burst are placed on the screen, not on the runner, which may run again soon.
-- run.value, when set (golden chain), is its worth. byCompanion: caught by the companion's rush,
-- which never sets off a golden event but during Companion Frenzy (the spell's "plays on its own");
-- a runner of a swarm or an event never does. The Totem of Greed multiplies a catch within reach.
local function CatchRunner(runner, button, byCompanion)
    local caught = runner.run
    if button ~= "LeftButton" or not caught or caught.caught then
        return
    end
    caught.caught = true
    runner:EnableMouse(false)
    Pose(runner, runner.facing, ANIM.death)
    PlayCatchSound(true)
    local centerX, top = caught.x + RUN.size / 2, caught.y + RUN.size
    local catchText = runner.catchText
    catchText:ClearAllPoints()
    catchText:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", centerX, top - 12)
    local base = caught.value or (caught.golden and SHOP.Value("gold")) or 1
    if caught.swarm then
        -- Swarm Frenzy: the nth catch of the swarm is worth base x factor^n, rounded up (the small
        -- margin keeps 10 x 1.2 = 12.000000000000002 at 12).
        local level = SHOP.Value("frenzy")
        caught.swarm.caught = caught.swarm.caught + 1
        if level > 0 then
            base = math.ceil(base * SWARM.frenzy.factors[level] ^ caught.swarm.caught - 1e-6)
        end
    end
    local amount
    if caught.share then -- a cursed chain's runner: that share of the balance alone, no multiplier
        amount = math.floor(SHOP.Balance() * caught.share)
    else
        amount = SHOP.Gain(base * SPELLS.Greed(centerX, caught.y + RUN.size / 2))
    end
    catchText:SetText("+" .. FormatKills(amount))
    if caught.golden then
        catchText:SetTextColor(1, 0.82, 0)
        runner.burst:ClearAllPoints()
        runner.burst:SetPoint("CENTER", UIParent, "BOTTOMLEFT", centerX, caught.y + RUN.size / 2)
        runner.burstAnim:Stop()
        runner.burstAnim:Play()
    else
        catchText:SetTextColor(0.4, 1, 0.4)
    end
    catchText:Show()
    runner.catchAnim:Stop()
    runner.catchAnim:Play()
    SHOP.Burst(centerX, caught.y + RUN.size / 2)
    AddVirtualKills(amount)
    QUESTS.Note("catch")
    if caught.golden then
        QUESTS.Note("goldcatch")
    end
    if byCompanion then
        QUESTS.Note("companioncatch")
    end
    if caught.swarm then
        QUESTS.Note("swarmcatch", caught.swarm.caught)
    end
    if caught.onCatch then
        caught.onCatch(caught)
    elseif caught.golden and not caught.event and (not byCompanion or SPELLS.Frenzy()) and Unlocked("events") then
        events.Start(caught)
    end
    C_Timer.After(1, function()
        if runner.run == caught then
            EndRun(runner)
        end
    end)
end

-- A free runner, made if they are all running.
local function GetRunner()
    for _, runner in ipairs(runners) do
        if not runner.run then
            return runner
        end
    end
    local runner = NewRunnerModel()
    runner:SetScript("OnUpdate", RunnerUpdate)
    runner:SetScript("OnMouseDown", CatchRunner)
    runners[#runners + 1] = runner
    return runner
end

-- One furbolg runs a stretch that stays on the screen, at a random height, for a random time in
-- `time` ({ min, max } seconds, longer with Heavy Paws). golden: true forces a golden furbolg (dev
-- command), otherwise it is golden 1 in `odds` once golden furbolgs are unlocked. event: part of a
-- swarm or of a golden event, so getting away does not break the combo. anyWay: it runs in any
-- direction, vertically too (golden chain), instead of left or right. Returns the run (nil while
-- the window is hidden): run.x, run.y its bottom left corner, run.speed and run.vy its speed in
-- pixels per second, run.duration its length in seconds. cursed: a cursed chain's runner, with a
-- red aura (SetGoldenRunner).
local function StartRun(time, odds, golden, event, anyWay, cursed)
    if not frame:IsShown() then
        return
    end
    local maxX = math.max(UIParent:GetWidth() - RUN.size, 0)
    local maxY = math.max(UIParent:GetHeight() - RUN.size, 0)
    local fromX, fromY, dx, dy
    -- Any way: a random direction whose whole stretch stays on the screen (10 tries).
    for _ = 1, anyWay and 10 or 0 do
        local angle = math.random() * 2 * math.pi
        local x, y = math.cos(angle) * RUN.distance, math.sin(angle) * RUN.distance
        local lowX, highX = math.max(0, -x), maxX - math.max(0, x)
        local lowY, highY = math.max(0, -y), maxY - math.max(0, y)
        if lowX <= highX and lowY <= highY then
            fromX, fromY = lowX + math.random() * (highX - lowX), lowY + math.random() * (highY - lowY)
            dx, dy = x, y
            break
        end
    end
    if not fromX then
        local distance = math.min(RUN.distance, maxX)
        fromX, fromY = math.random() * (maxX - distance), math.random() * maxY
        dx, dy = distance, 0
        if math.random(2) == 1 then
            fromX, dx = fromX + distance, -distance
        end
    end
    local duration = (time[1] + math.random() * (time[2] - time[1])) * SHOP.Chain(SHOP.heavy)
    local runner = GetRunner()
    local run = {
        x = fromX, y = fromY, pawX = fromX, pawY = fromY, event = event, t = 0, duration = duration,
        speed = dx / duration, vy = dy / duration,
        golden = golden or (Unlocked("golden") and math.random(odds) == 1),
    }
    runner.run = run
    PlaceRunner(runner)
    runner:EnableMouse(true)
    ShowModel(runner, true)
    Pose(runner, RunFacing(dx, dy), ANIM.run)
    SetGoldenRunner(runner, run.golden, cursed)
    if run.golden then
        PlaySound(GOLDEN.sound)
    end
    return run
end

-- Rush (reward at 50000): every COMPANION.rush.tick seconds the companion looks for the nearest
-- furbolg running within `radius` pixels of it, rushes at it (homing on it, facing left or right
-- only, as in the other scenes) and catches it on contact through CatchRunner, as a click would
-- (gain, combo, sound). A furbolg faster than the rush gets away; one caught by the player first is
-- given up. Then it runs back to its place, unless another furbolg comes within reach on the way.
-- It is a scene (scene.rush): it cuts idle scenes and a wander (whose walk stops where it was), a
-- roar does not cut it, a drag does. While it rushes, walkX / walkY are its offset from its place,
-- so db.companionAt never moves. In a block: Lua's limit of 200 local variables.
do
    local set = COMPANION.rush

    -- Center of the companion's box, from the screen's bottom left corner; with home, of its place.
    local function Center(home)
        local at = db.companionAt
        local half = COMPANION.size / 2
        if home then
            return at[1] + half, at[2] + half
        end
        return at[1] + companion.walkX + half, at[2] + companion.walkY + half
    end
    companion.Center = Center -- the golden events' raid aims at it too

    local function Distance(x1, y1, x2, y2)
        return math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
    end

    -- Radius, rush speed and speed back, raised by Furbolg Associate and Best Friend; during
    -- Companion Frenzy, the whole screen at SPELLS.frenzy.speed times the speeds.
    local function Reach()
        local radius, speed, back = SHOP.Rush(SHOP.Chain(SHOP.associate.chain))
        if SPELLS.Frenzy() then
            return math.huge, speed * SPELLS.frenzy.speed, back * SPELLS.frenzy.speed
        end
        return radius, speed, back
    end

    -- The runner nearest to (x, y) within the rush radius, running and not caught, or nil. Golden
    -- runners are left to the player (user's rule, 2026-12-04), but those of a swarm (user's rule,
    -- 2026-12-06) and every one during Companion Frenzy.
    local function Nearest(x, y)
        local best, bestDistance
        local radius = Reach()
        local golden = SPELLS.Frenzy()
        for _, runner in ipairs(runners) do
            local run = runner.run
            if run and not run.caught and (golden or not run.golden or run.swarm) then
                local d = Distance(x, y, run.x + RUN.size / 2, run.y + RUN.size / 2)
                if d <= radius and (not bestDistance or d < bestDistance) then
                    best, bestDistance = runner, d
                end
            end
        end
        return best
    end

    -- Faces the side of x (a few pixels of dead zone, so a furbolg right above or below does not
    -- make it spin) and plays the run; scene.right == nil poses it again.
    local function Face(scene, x)
        local cx = Center()
        local right = x >= cx
        if scene.right == nil or (right ~= scene.right and math.abs(x - cx) > 4) then
            scene.right = right
            Pose(companion, right and RUN.facingRight or -RUN.facingRight, PickAnim(companion, set.anims))
        end
    end

    -- Moves its center toward (x, y) at `speed` pixels per second; true once there.
    local function Step(x, y, speed, elapsed)
        local cx, cy = Center()
        local d, step = Distance(cx, cy, x, y), speed * elapsed
        local part = d <= step and 1 or step / d
        companion.walkX = companion.walkX + (x - cx) * part
        companion.walkY = companion.walkY + (y - cy) * part
        PlaceCompanion()
        return part == 1
    end

    local function Update(self, elapsed)
        local scene = self.scene
        if not scene or scene.striking then
            return
        end
        local run = scene.runner and scene.runner.run
        if run and run == scene.run and not run.caught then
            local x, y = run.x + RUN.size / 2, run.y + RUN.size / 2
            Face(scene, x)
            Step(x, y, select(2, Reach()), elapsed)
            local cx, cy = Center()
            if Distance(cx, cy, x, y) <= set.reach then
                -- Caught: it strikes, the furbolg dies as on a click, then it runs back.
                scene.striking = true
                CatchRunner(scene.runner, "LeftButton", true)
                Pose(companion, companion.facing, PickAnim(companion, set.strike))
                After(scene, set.strikeTime, function()
                    scene.striking, scene.runner, scene.right = false, nil, nil
                end)
            end
        else
            -- The furbolg got away, was caught by the player or is gone: back to its place.
            scene.runner = nil
            local hx, hy = Center(true)
            Face(scene, hx)
            if Step(hx, hy, select(3, Reach()), elapsed) then
                StopIdle()
            end
        end
    end

    -- Rushes at `runner`; during a rush (on its way back) it only changes target, from where it is.
    local function Rush(runner)
        local scene = companion.scene
        if not (scene and scene.rush) then
            -- Starts from where it is: a walk scene's offset is kept, not snapped back.
            local x, y = companion.walkX, companion.walkY
            StopIdle()
            companion.walkX, companion.walkY = x, y
            scene = { rush = true }
            companion.scene = scene
            companion:SetScript("OnUpdate", Update)
        end
        scene.runner, scene.run, scene.right = runner, runner.run, nil
    end

    C_Timer.NewTicker(set.tick, function()
        local scene = companion.scene
        if not (db and db.companionAt and companion:IsVisible() and (Unlocked("rush") or set.forced or SPELLS.Frenzy()))
                or companion.dragging or (scene and scene.raid)
                or (scene and scene.rush and (scene.runner or scene.striking)) then
            return
        end
        local runner = Nearest(Center())
        if runner then
            Rush(runner)
        end
    end)
end

-- Giant furbolg (reward): over the whole window, in front of it, facing the player. The smoke and
-- the "+N" texts are on frames of their own around the model, so fading the model does not fade
-- them. giant.token changes on every start and stop: delayed steps of an older giant do nothing.
-- giant.combo counts the clicks of this giant, giant.hitId the latest hit.
do
    local model = NewModel(frame, 64)
    model:ClearAllPoints()
    model:SetAllPoints(frame)
    model:SetFrameLevel(decor:GetFrameLevel() + 10)
    model:EnableMouse(false)

    -- The shadow it rises from and sinks back into: soft dark smoke puffs swelling, drifting up and
    -- fading, half behind the model, half in front of it (lighter). Smoke.tga, or the sparkle if
    -- the file is missing (SetTexture returning false is unverified). giant.smoke is the burst in
    -- progress ({ t }), played by the OnUpdate of `back`; each puff has its delay, life, place,
    -- size and spin, drawn at random on each burst.
    local back = CreateFrame("Frame", nil, frame)
    back:SetAllPoints(model)
    back:SetFrameLevel(model:GetFrameLevel() - 1)
    local veil = CreateFrame("Frame", nil, frame)
    veil:SetAllPoints(model)
    veil:SetFrameLevel(model:GetFrameLevel() + 1)
    local puffs = {}
    for i = 1, GIANT.smoke.puffs do
        local inFront = i % 2 == 0
        local puff = (inFront and veil or back):CreateTexture(nil, "ARTWORK")
        if not puff:SetTexture(GIANT.smoke.texture) then
            puff:SetTexture(TEXTURES.sparkle)
        end
        puff:SetVertexColor(unpack(GIANT.shade))
        puff.maxAlpha = inFront and GIANT.smoke.frontAlpha or GIANT.smoke.alpha
        puff:Hide()
        puffs[i] = puff
    end

    -- A burst of smoke spread over `duration` seconds (puffs start during its first 60%).
    local function StartSmoke(duration)
        local width, height = model:GetWidth(), model:GetHeight()
        local base = math.max(width, height) * 0.8
        for i, puff in ipairs(puffs) do
            puff.delay = (i - 1) / #puffs * duration * 0.6
            puff.life = duration
            puff.x = (math.random() - 0.5) * width * 0.6
            puff.y = (math.random() - 0.5) * height * 0.5
            puff.size = base * (0.6 + 0.4 * math.random())
            puff.angle = math.random() * 2 * math.pi
            puff.spin = (math.random() - 0.5) * 0.8
            puff:Hide()
        end
        giant.smoke = { t = 0 }
    end

    back:SetScript("OnUpdate", function(_, elapsed)
        local smoke = giant.smoke
        if not smoke then
            return
        end
        smoke.t = smoke.t + elapsed
        local pending = false
        for _, puff in ipairs(puffs) do
            local q = (smoke.t - puff.delay) / puff.life
            if q >= 0 and q < 1 then
                pending = true
                local grow = 1 - (1 - q) * (1 - q) -- fast at first, then slowing down
                local size = puff.size * (0.5 + 0.7 * grow)
                local fade = math.sin(math.pi * q)
                puff.angle = puff.angle + puff.spin * elapsed
                puff:SetSize(size, size)
                puff:SetRotation(puff.angle)
                puff:SetPoint("CENTER", back, "CENTER", puff.x, puff.y + 20 * grow)
                puff:SetAlpha(puff.maxAlpha * fade * fade) -- sin squared: no jump at either end
                puff:Show()
            else
                puff:Hide()
                pending = pending or q < 0
            end
        end
        if not pending then
            giant.smoke = nil
        end
    end)

    -- "+N" rising from the cursor on each hit, reused oldest first, above the smoke.
    local front = CreateFrame("Frame", nil, frame)
    front:SetAllPoints(model)
    front:SetFrameLevel(model:GetFrameLevel() + 2)
    local texts, textIndex = {}, 0
    for i = 1, 8 do
        local text = front:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        local anim = text:CreateAnimationGroup()
        local rise = anim:CreateAnimation("Translation")
        rise:SetOffset(0, 40)
        rise:SetDuration(1)
        rise:SetOrder(1)
        AddFade(anim, 1, 0, 1, 1)
        anim:SetScript("OnFinished", function() text:Hide() end)
        text.anim = anim
        text:Hide()
        texts[i] = text
    end

    -- v: 0 = hidden in the shadow, 1 = clear. The model is opaque from v = 0.5: a dark silhouette
    -- first, then its colors come back. The fog goes from a dark silhouette (far 0.5) to almost
    -- nothing (far 200) on an exponential scale, so it clears evenly and ClearFog at the end
    -- changes nothing visible.
    local function SetShade(v)
        model:SetAlpha(math.min(1, 2 * v))
        if v >= 1 then
            pcall(model.ClearFog, model)
        else
            pcall(model.SetFogColor, model, unpack(GIANT.shade))
            pcall(model.SetFogNear, model, 0)
            pcall(model.SetFogFar, model, 0.5 * 400 ^ v)
        end
    end

    -- giant.fade: the shadow effect in progress ({ t, duration, out, done }), eased in and out.
    model:SetScript("OnUpdate", function(_, elapsed)
        local fade = giant.fade
        if not fade then
            return
        end
        fade.t = fade.t + elapsed
        local p = math.min(fade.t / fade.duration, 1)
        local eased = p * p * (3 - 2 * p)
        SetShade(fade.out and 1 - eased or eased)
        if p >= 1 then
            giant.fade = nil
            if fade.done then
                fade.done()
            end
        end
    end)

    local function Idle(token, hitId)
        if giant.token == token and giant.hitId == hitId and not giant.leaving then
            Pose(model, 0, PickAnim(model, GIANT.anims.idle))
        end
    end

    -- One hit at (x, y), from the screen's bottom left corner: the cursor, or the giant's center
    -- for the companion's hits during Companion Frenzy (nil x). The "+N" rises there, and the Totem
    -- of Greed multiplies it within reach. Only the player's clicks count for the quests
    -- (giant.clicks).
    function giant.Hit(x, y)
        if not giant.active or giant.leaving then
            return
        end
        if x then
            giant.clicks = giant.clicks + 1
            QUESTS.Note("giant", giant.clicks)
        else
            x, y = model:GetCenter()
        end
        giant.combo = giant.combo + 1
        local maxHit = SHOP.Value("giant")
        local hit = math.min(giant.combo, maxHit)
        if SHOP.Value("giantcrush") > 0 then -- Giant Crush: no cap, x factor per click
            hit = math.floor(giant.combo * GIANT.crush.factor ^ giant.combo + 0.5)
        end
        local amount = SHOP.Gain(hit * SPELLS.Greed(x, y))
        -- Through Stand first, so a hit during a hit starts again.
        Pose(model, 0, ANIM.stand)
        Pose(model, 0, PickAnim(model, GIANT.anims.hit))
        giant.hitId = giant.hitId + 1
        local token, hitId = giant.token, giant.hitId
        C_Timer.After(GIANT.hitTime, function() Idle(token, hitId) end)
        PlayCatchSound()

        textIndex = textIndex % #texts + 1
        local text = texts[textIndex]
        text:ClearAllPoints()
        text:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", x, y)
        text:SetText("+" .. FormatKills(amount))
        if hit >= maxHit then
            text:SetTextColor(1, 0.82, 0)
        else
            text:SetTextColor(0.4 + 0.6 * hit / maxHit, 1 - 0.4 * hit / maxHit, 0.4)
        end
        text:Show()
        text.anim:Stop()
        text.anim:Play()
        AddVirtualKills(amount)
    end

    model:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then
            local x, y = GetCursorPosition()
            local scale = UIParent:GetEffectiveScale()
            giant.Hit(x / scale, y / scale)
        end
    end)

    -- The smoke of a leaving giant is left to finish on its own.
    function giant.Stop()
        giant.active, giant.leaving, giant.fade = false, false, nil
        giant.token = (giant.token or 0) + 1
        model:EnableMouse(false)
        model:Hide()
        pcall(model.ClearFog, model)
        model:SetAlpha(1)
    end

    -- It sinks back into the shadow, then the next pop is scheduled.
    local function Leave()
        giant.leaving = true
        model:EnableMouse(false)
        StartSmoke(GIANT.shadeOut)
        giant.fade = { t = 0, duration = GIANT.shadeOut, out = true, done = function()
            giant.Stop()
            if frame:IsShown() and not Busy() then
                ScheduleRun()
            end
        end }
    end

    function giant.Start()
        giant.Stop()
        giant.active, giant.combo, giant.hitId, giant.clicks = true, 0, 0, 0
        local token = giant.token
        QUESTS.Note("giants")
        StartSmoke(GIANT.shadeIn)
        ShowModel(model, true)
        SetShade(0)
        giant.fade = { t = 0, duration = GIANT.shadeIn }
        Pose(model, 0, PickAnim(model, GIANT.anims.come))
        model:EnableMouse(true)
        C_Timer.After(GIANT.shadeIn + 0.5, function() Idle(token, 0) end)
        C_Timer.After(GIANT.time + (SHOP.Value("giantcrush") > 0 and GIANT.crush.time or 0), function()
            if giant.token == token then
                Leave()
            end
        end)
    end
end

-- SWARM.size furbolgs pop up at random moments during SWARM.time. Each pending pop checks that its
-- swarm is still the current one: StopRuns (or a newer swarm) drops the rest. One swarm in
-- SWARM.allGoldenOdds is all golden; golden: true forces it (dev command). Each runner keeps its
-- swarm in run.swarm, whose `caught` counts the catches for Swarm Frenzy (it outlives `swarm`).
local function StartSwarm(golden)
    local this = {
        pending = math.random(SWARM.size[1], SWARM.size[2]) * SHOP.Value("dense"),
        golden = golden or math.random(SWARM.allGoldenOdds) == 1,
        caught = 0,
    }
    swarm = this
    QUESTS.Note("swarm", this.golden)
    if this.golden then
        QUESTS.Note("goldswarm")
    end
    local time = SWARM.time + SWARM.frenzy.extra[SHOP.Value("frenzy")]
    for _ = 1, this.pending do
        C_Timer.After(math.random() * time, function()
            if swarm ~= this then
                return
            end
            this.pending = this.pending - 1
            if this.pending == 0 then
                swarm = nil
            end
            local run = StartRun(SWARM.runTime, SWARM.goldenOdds, this.golden, true)
            if run then
                run.swarm = this
            end
        end)
    end
end

-- kind: nil for a random pop, "golden", "swarm", "goldswarm" or "giant" to force one (dev commands).
StartPop = function(kind)
    if runTimer then
        runTimer:Cancel()
        runTimer = nil
    end
    if not frame:IsShown() then
        return
    end
    if kind == "giant" or (not kind and Shows("giant") and math.random(GIANT.odds) == 1) then
        giant.Start()
    elseif kind == "swarm" or kind == "goldswarm"
            or (not kind and Unlocked("swarm") and math.random(SWARM.odds) == 1) then
        StartSwarm(kind == "goldswarm")
    else
        StartRun(RUN.time, SHOP.Value("eye"), kind == "golden")
    end
end

-- Golden events (reward at 20000, the user's design; see EVENTS): a lone golden furbolg the player
-- clicks sets off one at random: a golden chain, a raid on the companion (only while it shows), a
-- bonus or a boss fight. events.active holds while one plays, so nothing pops meanwhile (Busy);
-- events.token changes on every start, end and stop, so the delayed steps of an older event do
-- nothing. Hiding the window stops them (StopRuns). In a block: Lua's limit of 200 local variables.
do
    -- boost: what the event's gains (not its losses) are multiplied by, 2 when Ancestral Call chose it.
    events.token, events.boost = 0, 1
    local GOLD, GREEN, RED, GREY = { 1, 0.82, 0 }, { 0.4, 1, 0.4 }, { 1, 0.25, 0.2 }, { 0.8, 0.8, 0.8 }

    -- Rising "+N", "-N" and words, from a pool of their own, above the furbolgs and the boss.
    local layer = CreateFrame("Frame", nil, frame)
    layer:SetAllPoints()
    layer:SetFrameLevel(decor:GetFrameLevel() + 30)
    local texts, textIndex = {}, 0
    for i = 1, 16 do
        local text = layer:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        local anim = text:CreateAnimationGroup()
        local rise = anim:CreateAnimation("Translation")
        rise:SetOffset(0, 30)
        rise:SetDuration(1.2)
        rise:SetOrder(1)
        AddFade(anim, 1, 0, 1.2, 1)
        anim:SetScript("OnFinished", function() text:Hide() end)
        text.anim = anim
        text:Hide()
        texts[i] = text
    end

    -- message rising from (x, y), from the screen's bottom left corner; big for the bonus and the boss.
    local function Float(message, x, y, color, big)
        textIndex = textIndex % #texts + 1
        local text = texts[textIndex]
        text:SetFontObject(big and GameFontNormalHuge or GameFontNormalLarge)
        text:SetText(message)
        text:SetTextColor(unpack(color))
        text:ClearAllPoints()
        text:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", x, y)
        text:Show()
        text.anim:Stop()
        text.anim:Play()
    end

    -- Center of a frame, from the screen's bottom left corner, in UIParent's scale.
    local function CenterOf(region)
        local x, y = region:GetCenter()
        local scale = region:GetEffectiveScale() / UIParent:GetEffectiveScale()
        return x * scale, y * scale
    end

    -- Takes `amount` (multipliers already applied) off the shop balance, never below 0, and returns
    -- what was taken: db.spent grows, db.virtualKills (the lifetime total) never goes down.
    local function Lose(amount)
        local lost = math.min(amount, SHOP.Balance())
        if lost > 0 then
            db.spent = db.spent + lost
            Refresh()
        end
        return lost
    end

    -- The event of `token` is over: the next pop is scheduled once nothing is left on the screen.
    local function Finish(token)
        if events.token ~= token then
            return
        end
        events.active, events.boost, events.cursed = false, 1, false
        events.token = events.token + 1
        if frame:IsShown() and not Busy() then
            ScheduleRun()
        end
    end

    local starters = {}

    -- `share` of the balance, with the event's boost and no other multiplier: the bonus and Golden
    -- Tithe, which follow the balance as it grows.
    local function Share(share)
        return math.floor(SHOP.Balance() * share * events.boost)
    end

    -- `share` of the balance as it is now, with no multiplier nor boost: the curse's gains and losses.
    local function CurseShare(share)
        return math.floor(SHOP.Balance() * share)
    end

    -- Golden chain: EVENTS.chain.count golden furbolgs one after another, running any way, each
    -- worth `factor` times the one before (the clicked one being worth SHOP.Value("gold")); the
    -- next pops once one is caught (by the player or the companion), the first one that gets away
    -- ends the chain. Cursed (events.cursed): red runners, the chain goes on to the last one, each
    -- one getting away takes EVENTS.curse.chain.loss of the balance, each caught gives `gain` of
    -- it instead of its value, with no multiplier (the user's, 2026-12-06; Golden Tithe stays).
    function starters.chain(token)
        local set, step, curse, missed = EVENTS.chain, 0, events.cursed and EVENTS.curse.chain, false
        -- Chain of Love (shop): a bigger factor and more runners.
        local love = SHOP.Value("love") > 0
        local count = set.count + (love and set.love.extra or 0)
        local factor = love and set.love.factor or set.factor
        local function Next()
            if events.token ~= token then
                return
            end
            step = step + 1
            local run = step <= count and StartRun(set.time, 1, true, true, true, curse)
            if not run then
                if step > count and not missed then
                    QUESTS.Note("chain") -- every one of them caught
                end
                Finish(token)
                return
            end
            run.value = math.floor(SHOP.Value("gold") * factor ^ step * events.boost + 0.5)
            run.share = curse and curse.gain or nil -- cursed: worth that share alone (CatchRunner)
            run.onCatch = function(caught)
                -- Golden Tithe (shop): each runner also gives `tithe` of the balance.
                local tithe = SHOP.Value("tithe") > 0 and Share(set.tithe) or 0
                if tithe > 0 then
                    Float("Tithe +" .. FormatKills(tithe), caught.x + RUN.size / 2, caught.y + RUN.size + 14, GOLD)
                    AddVirtualKills(tithe)
                end
                C_Timer.After(set.gap, Next)
            end
            run.onEscape = function()
                if not curse then
                    Finish(token)
                    return
                end
                missed = true
                local lost = Lose(CurseShare(curse.loss))
                if lost > 0 then
                    Float("Curse -" .. FormatKills(lost), run.x + RUN.size / 2, run.y + RUN.size + 10, RED, true)
                end
                C_Timer.After(set.gap, Next)
            end
        end
        Next()
    end

    -- Where the bonus and the tribute rise: over the golden furbolg caught, else the screen's center.
    local function CaughtPoint(caught)
        if caught then
            return caught.x + RUN.size / 2, caught.y + RUN.size + 10
        end
        return UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
    end

    -- Bonus: a share of the balance, rising where the golden furbolg was caught. No multiplier
    -- (combo, Well Fed): the share alone (user's rule, 2026-12-04), raised by Lucky Find (shop).
    function starters.bonus(token, caught)
        local x, y = CaughtPoint(caught)
        local amount = math.max(1, Share(SHOP.Value("lucky")))
        Float("Lucky find! +" .. FormatKills(amount), x, y, GOLD, true)
        PlaySound(SOUNDS.catch)
        AddVirtualKills(amount)
        Finish(token)
    end

    -- Tribute: the bonus the other way, EVENTS.tribute.share of the balance taken (never the
    -- lifetime total), with no multiplier and no boost.
    function starters.tribute(token, caught)
        local x, y = CaughtPoint(caught)
        local lost = Lose(math.floor(SHOP.Balance() * EVENTS.tribute.share))
        Float("Tribute! -" .. FormatKills(lost), x, y, RED, true)
        PlaySound(SOUNDS.cry)
        Finish(token)
    end

    -- Raid: furbolgs (`raid.foes`, a pool of models) run at the companion and strike it, each from
    -- its own slot on a ring around it (`raid.slots`, at most EVENTS.raid.max), until the player
    -- kills them; when the time is over, no more come and those left run away. foe.state: "come",
    -- "fight", "dead", "flee", or nil when the model is free. The companion stands guard meanwhile
    -- (a scene, raid.scene, which roars, idle scenes, wanders and rushes leave alone).
    local raid = CreateFrame("Frame", nil, frame)
    raid.foes, raid.slots, raid.kills = {}, {}, 0 -- kills: raiders killed in this raid (AQ20)
    local set = EVENTS.raid

    local function PlaceFoe(foe)
        foe:ClearAllPoints()
        foe:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", foe.x, foe.y)
    end

    -- Center of a slot on the ring around the companion; `outer`: the AQ20 raiders past
    -- EVENTS.raid.max stand on a wider ring, between the slots.
    local function SlotPoint(slot, outer)
        local cx, cy = companion.Center()
        local angle = (slot - (outer and 0.5 or 1)) / set.max * 2 * math.pi
        local ring = set.ring * (outer and 1.8 or 1)
        return cx + math.cos(angle) * ring, cy + math.sin(angle) * ring
    end

    -- What AQ20 and AQ40 (shop) multiply a raider's `worth` or `steal` by.
    local function AQ(field)
        local mult = 1
        for _, key in ipairs({ "aq20", "aq40" }) do
            if SHOP.Value(key) > 0 then
                mult = mult * set[key][field]
            end
        end
        return mult
    end

    -- Frees the slot of a foe (an outer AQ20 raider holds none).
    local function FreeSlot(foe)
        if raid.slots[foe.slot] == foe then
            raid.slots[foe.slot] = nil
        end
    end

    -- Plays `anims` on a foe for `time` seconds, then lets the update pose it again.
    local function Act(foe, anims, time)
        Pose(foe, foe.facing, ANIM.stand) -- through Stand, so the same animation starts again
        Pose(foe, foe.facing, PickAnim(foe, anims))
        foe.pose, foe.busyUntil = nil, GetTime() + time
    end

    local function Alive(foe)
        return foe.state == "come" or foe.state == "fight"
    end

    -- One blow on a foe: a wound, or death on the last one; a dead foe is worth EVENTS.raid.worth
    -- (x2 with Raid Ready, x2 again with Crushing Blow, and x3 more, x10 with AQ40, one time in `crush.odds`), and what it stole
    -- (foe.stolen, taken off db.spent) comes back as it was taken, with no multiplier again.
    local function Damage(foe)
        foe.hp = foe.hp - 1
        if foe.hp > 0 then
            Act(foe, set.anims.wound, 0.4)
            return
        end
        foe.state = "dead"
        FreeSlot(foe)
        foe:EnableMouse(false)
        Pose(foe, foe.facing, ANIM.death)
        PlayCatchSound(not foe.silithid)
        local crush = SHOP.Value("crush") > 0
        local lucky = crush and math.random(set.crush.odds) == 1
            and (SHOP.Value("aq40") > 0 and set.aq40.lucky or set.crush.lucky) -- the crit's factor, or false
        -- AQ20: the nth kill of the raid x ramp^n.
        raid.kills = raid.kills + 1
        local ramp = SHOP.Value("aq20") > 0 and set.aq20.ramp ^ raid.kills or 1
        local amount = SHOP.Gain(set.worth * SHOP.Value("ready") * (crush and set.crush.factor or 1)
            * (lucky or 1) * AQ("worth") * ramp * events.boost
            * SPELLS.Greed(foe.x + RUN.size / 2, foe.y + RUN.size / 2))
        local back = math.min(foe.stolen, db.spent)
        db.spent = db.spent - back
        Float("+" .. FormatKills(amount + back) .. (lucky and " x" .. lucky .. "!" or ""),
            foe.x + RUN.size / 2, foe.y + RUN.size - 12, lucky and GOLD or GREEN)
        AddVirtualKills(amount)
        QUESTS.Note("raider")
        C_Timer.After(1, function()
            if foe.state == "dead" then
                foe.state = nil
                ShowModel(foe, false)
            end
        end)
    end

    -- A click on a foe; with Crushing Blow it also hits every other living foe whose center is
    -- within `crush.radius` of the cursor.
    local function HitFoe(foe, button)
        if button ~= "LeftButton" or not Alive(foe) then
            return
        end
        if SHOP.Value("crush") > 0 then
            local x, y = GetCursorPosition()
            local scale = UIParent:GetEffectiveScale()
            x, y = x / scale, y / scale
            for _, other in ipairs(raid.foes) do
                if other ~= foe and Alive(other) and (other.x + RUN.size / 2 - x) ^ 2
                    + (other.y + RUN.size / 2 - y) ^ 2 <= set.crush.radius ^ 2 then
                    Damage(other)
                end
            end
        end
        Damage(foe)
    end

    -- A new foe in a free slot, `from` pixels away from the companion, kept on the screen.
    local function Spawn()
        local free = {}
        for slot = 1, set.max do
            if not raid.slots[slot] then
                free[#free + 1] = slot
            end
        end
        -- AQ20: past the full ring, raiders keep coming to the outer ring, up to `aq20.max` alive
        -- (the assistant's cap: every raider is a 3D model), times `aq40.crowd` with AQ40.
        local alive = 0
        for _, model in ipairs(raid.foes) do
            alive = alive + (Alive(model) and 1 or 0)
        end
        local outer = #free == 0
        local cap = set.aq20.max * (SHOP.Value("aq40") > 0 and set.aq40.crowd or 1)
        if outer and (SHOP.Value("aq20") == 0 or alive >= cap) then
            return
        end
        local foe
        for _, model in ipairs(raid.foes) do
            if not model.state then
                foe = model
                break
            end
        end
        if not foe then
            foe = NewModel(frame, RUN.size)
            foe:SetFrameLevel(decor:GetFrameLevel() + 2)
            foe:SetScript("OnMouseDown", HitFoe)
            raid.foes[#raid.foes + 1] = foe
        end
        local cx, cy = companion.Center()
        local angle = math.random() * 2 * math.pi
        local length = set.from[1] + math.random() * (set.from[2] - set.from[1])
        foe.x = math.min(math.max(cx + math.cos(angle) * length - RUN.size / 2, 0), UIParent:GetWidth() - RUN.size)
        foe.y = math.min(math.max(cy + math.sin(angle) * length - RUN.size / 2, 0), UIParent:GetHeight() - RUN.size)
        foe.slot, foe.outer = outer and math.random(set.max) or free[math.random(#free)], outer
        foe.state, foe.hp, foe.pose, foe.busyUntil, foe.stolen = "come", set.hits, nil, 0, 0
        -- Cursed raid: one raider in EVENTS.curse.raid.odds is a silithid. A model changing
        -- creature is hidden first, so ShowModel sets the new one.
        local curse = EVENTS.curse.raid
        foe.silithid = events.cursed and math.random(curse.odds) == 1
        local npc = foe.silithid and curse.npc or nil
        if foe.npc ~= npc then
            foe.npc = npc
            ShowModel(foe, false)
        end
        if not outer then
            raid.slots[foe.slot] = foe
        end
        foe:SetAlpha(1)
        PlaceFoe(foe)
        foe:EnableMouse(true)
        ShowModel(foe, true)
    end

    -- A foe in its slot strikes: the companion loses EVENTS.raid.steal off the balance. A
    -- silithid takes EVENTS.curse.raid.steal of the balance instead, never given back.
    local function Strike(foe)
        Act(foe, set.anims.attack, 0.6)
        local lost
        if foe.silithid then
            lost = Lose(CurseShare(EVENTS.curse.raid.steal))
            raid.lost = raid.lost or lost > 0
        else
            lost = Lose(SHOP.Scale(set.steal * AQ("steal")))
            foe.stolen = foe.stolen + lost
        end
        if lost > 0 then
            local cx, cy = companion.Center()
            Float("-" .. FormatKills(lost), cx + (math.random() - 0.5) * 30, cy + COMPANION.size / 2, RED)
        end
    end

    local function EndRaid()
        raid:SetScript("OnUpdate", nil)
        if raid.scene and companion.scene == raid.scene then
            StopIdle()
        end
        raid.scene = nil
        if not raid.lost then
            QUESTS.Note("flawlessraid")
        end
        Finish(raid.token)
    end

    local function RaidUpdate(_, elapsed)
        local now, left = GetTime(), 0
        local speed = set.speed / SHOP.Chain(SHOP.heavy)
        for _, foe in ipairs(raid.foes) do
            local state = foe.state
            if state then
                left = left + 1
            end
            if state == "come" or state == "fight" then
                local tx, ty = SlotPoint(foe.slot, foe.outer)
                local fx, fy = foe.x + RUN.size / 2, foe.y + RUN.size / 2
                local dx, dy = tx - fx, ty - fy
                local d = math.sqrt(dx * dx + dy * dy)
                if state == "fight" and d > 8 then -- the companion moved away: after it
                    state, foe.state, foe.pose = "come", "come", nil
                end
                if state == "come" then
                    local step = speed * elapsed
                    if d <= step then
                        foe.x, foe.y = tx - RUN.size / 2, ty - RUN.size / 2
                        foe.state, foe.pose, foe.clock = "fight", nil, set.every * math.random()
                    else
                        foe.x, foe.y = foe.x + dx / d * step, foe.y + dy / d * step
                        if foe.pose ~= "run" and now >= foe.busyUntil then
                            foe.pose, foe.facing = "run", RunFacing(dx, dy)
                            Pose(foe, foe.facing, PickAnim(foe, set.anims.run))
                        end
                    end
                else
                    foe.x, foe.y = tx - RUN.size / 2, ty - RUN.size / 2
                    if foe.pose ~= "guard" and now >= foe.busyUntil then
                        local cx, cy = companion.Center()
                        foe.pose, foe.facing = "guard", RunFacing(cx - tx, cy - ty)
                        Pose(foe, foe.facing, PickAnim(foe, set.anims.guard))
                    end
                    foe.clock = foe.clock - elapsed
                    if foe.clock <= 0 then
                        foe.clock = set.every
                        Strike(foe)
                    end
                end
                PlaceFoe(foe)
            elseif state == "flee" then
                foe.clock = foe.clock + elapsed
                foe.x, foe.y = foe.x + foe.vx * elapsed, foe.y + foe.vy * elapsed
                foe:SetAlpha(math.max(1 - foe.clock / set.flee, 0))
                PlaceFoe(foe)
                if foe.clock >= set.flee then
                    foe.state = nil
                    ShowModel(foe, false)
                end
            end
        end
        if raid.over and left == 0 then
            EndRaid()
        end
    end

    -- Time is over: those left run away from the companion, with what they stole.
    local function Flee()
        local cx, cy = companion.Center()
        local speed = set.speed * 1.5
        for _, foe in ipairs(raid.foes) do
            if foe.state == "come" or foe.state == "fight" then
                local dx, dy = foe.x + RUN.size / 2 - cx, foe.y + RUN.size / 2 - cy
                local d = math.max(math.sqrt(dx * dx + dy * dy), 1)
                foe.vx, foe.vy = dx / d * speed, dy / d * speed
                foe.state, foe.clock, foe.facing = "flee", 0, RunFacing(dx, dy)
                -- What it stole is lost: no "Beat a raid without losing anything" for this raid.
                raid.lost = raid.lost or foe.stolen > 0
                FreeSlot(foe)
                foe:EnableMouse(false)
                Pose(foe, foe.facing, PickAnim(foe, set.anims.run))
            end
        end
    end

    function starters.raid(token)
        raid.token, raid.over, raid.slots, raid.lost, raid.kills = token, false, {}, false, 0
        PlaceCompanion() -- makes db.companionAt if there is none yet
        StopIdle()
        raid.scene = { raid = true }
        companion.scene = raid.scene
        Pose(companion, COMPANION.facing, PickAnim(companion, set.anims.guard))
        PlaySound(SOUNDS.cry)
        raid:SetScript("OnUpdate", RaidUpdate)
        local function Wave()
            if events.token == token and not raid.over then
                for _ = 1, SHOP.Value("aq40") > 0 and set.aq40.crowd or 1 do -- AQ40: more per wave
                    Spawn()
                end
                C_Timer.After(set.spawn[1] + math.random() * (set.spawn[2] - set.spawn[1]), Wave)
            end
        end
        Wave()
        C_Timer.After(set.time + (SHOP.Value("ready") > 1 and set.readyTime or 0)
                + (SHOP.Value("aq40") > 0 and set.aq40.time or 0), function()
            if events.token == token then
                raid.over = true
                Flee()
            end
        end)
    end

    -- Boss fight: the boss faces the player in the middle of the screen, a red glow pulsing behind
    -- it, while the shield (left) and the sword (right) show now and then. boss.fighting while
    -- buttons may still show; boss.fade: its fade in or out ({ t, duration, out, done }); a
    -- button's `current` is its showing ({ live }), so a late timer of an older one does nothing.
    local fight = EVENTS.boss
    local boss = CreateFrame("Frame", nil, frame)
    boss:SetSize(fight.size, fight.size)
    boss:SetPoint("CENTER", UIParent, "CENTER")
    boss:SetFrameLevel(decor:GetFrameLevel() + 12)
    boss:Hide()
    local model = NewModel(boss, fight.size)
    model:SetPoint("CENTER")
    model:SetFrameLevel(boss:GetFrameLevel() + 2)
    model:EnableMouse(false)
    model.npc = fight.npc
    local glow = boss:CreateTexture(nil, "BACKGROUND")
    glow:SetTexture(TEXTURES.sparkle)
    glow:SetBlendMode("ADD")
    glow:SetVertexColor(1, 0.15, 0.05)
    glow:SetSize(fight.size * 1.2, fight.size * 1.2)
    glow:SetPoint("CENTER")
    glow.anim = glow:CreateAnimationGroup()
    AddFade(glow.anim, 0.2, 0.7, 0.8, 1)
    glow.anim:SetLooping("BOUNCE")
    -- Cursed boss: a larger red aura spinning behind it (and a red fog on its body, HideBoss and
    -- starters.boss), on the glow's frame so it fades with the boss.
    glow.curse = boss:CreateTexture(nil, "BACKGROUND")
    glow.curse:SetTexture(TEXTURES.sparkle)
    glow.curse:SetBlendMode("ADD")
    glow.curse:SetVertexColor(unpack(EVENTS.curse.aura))
    glow.curse:SetSize(fight.size * 1.7, fight.size * 1.7)
    glow.curse:SetPoint("CENTER")
    glow.curse:Hide()
    glow.curse.anim = glow.curse:CreateAnimationGroup()
    glow.curse.spin = glow.curse.anim:CreateAnimation("Rotation")
    glow.curse.spin:SetDegrees(360)
    glow.curse.spin:SetDuration(8)
    glow.curse.anim:SetLooping("REPEAT")

    -- Shield Wall's Divine Shield bubble: a golden glow with the spell's icon, swelling and fading
    -- where the missed shield was (placed by shield.Resolve). Its pieces hang on it: this block's
    -- locals count against the main chunk's limit of 200.
    local bubble = CreateFrame("Frame", nil, boss)
    bubble:SetSize(fight.wall.size, fight.wall.size)
    bubble:SetFrameLevel(model:GetFrameLevel() + 4)
    bubble:Hide()
    bubble.halo = bubble:CreateTexture(nil, "ARTWORK")
    bubble.halo:SetTexture(TEXTURES.sparkle)
    bubble.halo:SetBlendMode("ADD")
    bubble.halo:SetVertexColor(1, 0.85, 0.35)
    bubble.halo:SetAllPoints()
    bubble.icon = bubble:CreateTexture(nil, "OVERLAY")
    bubble.icon:SetTexture(fight.wall.icon)
    bubble.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    bubble.icon:SetSize(fight.wall.size * 0.4, fight.wall.size * 0.4)
    bubble.icon:SetPoint("CENTER")
    bubble.anim = bubble:CreateAnimationGroup()
    AddFade(bubble.anim, 0, 1, 0.15, 1)
    AddFade(bubble.anim, 1, 0, fight.wall.fade, 2)
    bubble.swell = bubble.anim:CreateAnimation("Scale")
    bubble.swell:SetScale(1.3, 1.3)
    bubble.swell:SetDuration(fight.wall.fade)
    bubble.swell:SetOrder(2)
    bubble.anim:SetScript("OnPlay", function() bubble:Show() end)
    bubble.anim:SetScript("OnFinished", function() bubble:Hide() end)

    boss:SetScript("OnUpdate", function(self, elapsed)
        local fade = self.fade
        if not fade then
            return
        end
        fade.t = fade.t + elapsed
        local p = math.min(fade.t / fade.duration, 1)
        self:SetAlpha(fade.out and 1 - p or p)
        if p >= 1 then
            self.fade = nil
            if fade.done then
                fade.done()
            end
        end
    end)

    -- Plays `anims` on the boss for `time` seconds, then its ready stance again.
    local function BossAct(anims, time)
        Pose(model, 0, ANIM.stand)
        Pose(model, 0, PickAnim(model, anims))
        model.act = (model.act or 0) + 1
        local act = model.act
        C_Timer.After(time, function()
            if model.act == act and boss.fighting then
                Pose(model, 0, PickAnim(model, fight.anims.ready))
            end
        end)
    end

    local function BossSound(key)
        local id = fight.sounds[key]
        if id then
            pcall(PlaySound, id)
        end
    end

    local function NewButton(item, side)
        local button = CreateFrame("Button", nil, boss)
        button:SetSize(fight.button, fight.button)
        button:SetFrameLevel(model:GetFrameLevel() + 2)
        button:SetNormalTexture(item.icon)
        button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        button:RegisterForClicks("LeftButtonDown")
        button.item, button.side = item, side
        button:Hide()
        return button
    end
    local shield = NewButton(fight.shield, -1)
    local sword = NewButton(fight.sword, 1)

    -- Shield clicked: blocked, the boss strikes the shield (its attack cry and the shield's clang).
    -- Not clicked: its blow lands (its critical attack cry).
    function shield.Resolve(clicked, x, y)
        BossAct(fight.anims.strike, 0.8)
        if clicked then
            BossSound("attack")
            BossSound("block")
            Float("Blocked!", x, y, GREY, true)
            QUESTS.Note("block")
            return
        end
        -- Shield Wall (shop): once a fight, the blow that would break a World Boss series is blocked.
        if boss.hits > 0 and not boss.walled and SHOP.Value("wall") > 0 and SHOP.Value("worldboss") > 0 then
            boss.walled = true
            BossSound("attack")
            BossSound("block")
            bubble:ClearAllPoints()
            bubble:SetPoint("CENTER", shield, "CENTER")
            bubble.anim:Stop()
            bubble.anim:Play()
            Float("Shield Wall!", x, y, GOLD, true)
            return
        end
        boss.landed = true -- no "Win a boss fight without a blow landing" quest for this fight
        boss.hits = 0 -- World Boss: a blow that lands breaks the x10 series (user, 2026-12-06)
        BossSound("blow")
        -- Cursed: EVENTS.curse.boss.loss of the balance (as it was before the blow) on top.
        local curse = boss.cursed and CurseShare(EVENTS.curse.boss.loss) or 0
        local lost = Lose(SHOP.Scale(fight.shield.loss * (SHOP.Value("megaboss") > 0 and fight.mega.loss or 1)) + curse)
        Float(lost > 0 and "-" .. FormatKills(lost) or "Hit!", x, y, RED, true)
    end

    -- Sword clicked: a bleeding hit (the strike and the boss's wound cry), a hit in the row like a
    -- giant's. Not clicked: the swing misses.
    function sword.Resolve(clicked, x, y)
        if not clicked then
            BossSound("miss")
            Float("Missed", x, y, GREY)
            return
        end
        BossSound("bleed")
        BossSound("wound")
        BossAct(fight.anims.wound, 0.6)
        -- World Boss (shop): the nth hit of the series x world^(n - 1); a missed sword does not reset
        -- it (the assistant's reading), a missed shield does (shield.Resolve, the user's rule).
        boss.hits = boss.hits + 1
        local amount = SHOP.Gain(fight.sword.worth * (SHOP.Value("megaboss") > 0 and fight.mega.gain or 1)
            * (SHOP.Value("worldboss") > 0 and fight.world ^ (boss.hits - 1) or 1)
            * events.boost * SPELLS.Greed(x, y))
        -- Cursed: EVENTS.curse.boss.gain of the balance (as it was before the hit) on top.
        amount = amount + (boss.cursed and CurseShare(EVENTS.curse.boss.gain) or 0)
        Float("+" .. FormatKills(amount), x, y, GOLD, true)
        AddVirtualKills(amount)
        QUESTS.Note("strike")
    end

    local function Settle(button, showing, clicked)
        if not showing.live then
            return
        end
        showing.live = false
        local x, y = CenterOf(button)
        if button.current == showing then
            button:Hide()
        end
        button.Resolve(clicked, x, y)
    end

    for _, button in ipairs({ shield, sword }) do
        button:SetScript("OnClick", function(self)
            if self.current then
                Settle(self, self.current, true)
            end
        end)
    end

    -- Shows a button at a random place on its side for item.show seconds, then the next one after
    -- item.every seconds, as long as it can still be settled before the fight ends.
    local function Cycle(button, token)
        local item = button.item
        if events.token ~= token or not boss.fighting or GetTime() + item.show > boss.endAt then
            return
        end
        local x = button.side * (fight.size / 2 + fight.gap + math.random() * fight.gap)
        local y = (math.random() - 0.5) * (fight.size - fight.button)
        button:ClearAllPoints()
        button:SetPoint("CENTER", boss, "CENTER", x, y)
        local showing = { live = true, at = GetTime() }
        button.current = showing
        button:Show()
        C_Timer.After(item.show, function()
            if events.token == token then
                Settle(button, showing, false)
            end
        end)
        C_Timer.After(item.every[1] + math.random() * (item.every[2] - item.every[1]), function()
            Cycle(button, token)
        end)
    end

    local function HideBoss()
        boss.fighting, boss.fade = false, nil
        for _, button in ipairs({ shield, sword }) do
            button.current = nil
            button:Hide()
        end
        glow.anim:Stop()
        glow.curse.anim:Stop()
        glow.curse:Hide()
        SetGoldFog(model, false)
        ShowModel(model, false)
        boss:Hide()
    end

    function starters.boss(token)
        boss.fighting, boss.endAt, boss.landed, boss.hits, boss.walled = true, GetTime() + fight.time, false, 0, false
        boss.cursed = events.cursed
        boss:SetAlpha(0)
        boss:Show()
        ShowModel(model, true)
        glow.anim:Play()
        if boss.cursed then
            SetGoldFog(model, true, EVENTS.curse.fog)
            glow.curse:Show()
            glow.curse.anim:Play()
        end
        BossAct(fight.anims.come, 1.5)
        BossSound("come")
        boss.fade = { t = 0, duration = 0.8 }
        C_Timer.After(1.5, function()
            Cycle(shield, token)
            Cycle(sword, token)
        end)
        C_Timer.After(fight.time, function()
            if events.token == token then
                boss.fighting = false
                if not boss.landed then
                    QUESTS.Note("flawlessboss")
                end
                boss.fade = { t = 0, duration = 1, out = true, done = function()
                    HideBoss()
                    Finish(token)
                end }
            end
        end)
    end

    -- Everything of the current event goes, at once (window hidden, pops off, a new event).
    function events.Stop()
        events.active, events.boost, events.cursed = false, 1, false
        events.token = events.token + 1
        raid:SetScript("OnUpdate", nil)
        for _, foe in ipairs(raid.foes) do
            foe.state = nil
            foe:EnableMouse(false)
            ShowModel(foe, false)
        end
        raid.slots = {}
        if raid.scene and companion.scene == raid.scene then
            StopIdle()
        end
        raid.scene = nil
        HideBoss()
    end

    -- kind: an EVENTS key (also the dev command `event`); caught: the run of the golden furbolg
    -- that set it off, if any; boost: what its gains are multiplied by (Ancestral Call), 1 if nil;
    -- cursed: C'Thun's curse is on it (events.cursed, EVENTS.curse).
    function events.Play(kind, caught, boost, cursed)
        events.Stop()
        events.active, events.boost, events.cursed = true, boost or 1, cursed or false
        QUESTS.Note("event", kind)
        if kind == "boss" then
            QUESTS.Note("boss")
        end
        starters[kind](events.token, caught)
    end

    -- Companion Frenzy (spell): the companion fights the event in progress for the player, called
    -- every tenth of a second while it is in effect. It hits a raider standing by it every
    -- SPELLS.frenzy.strike seconds, as a click would (no cleave), turning to it with a strike, and
    -- clicks the boss's shield and sword SPELLS.frenzy.reaction seconds after they show.
    function events.CompanionFight(now)
        if not events.active then
            return
        end
        local frenzy = SPELLS.frenzy
        if boss.fighting then
            for _, button in ipairs({ shield, sword }) do
                local showing = button.current
                if showing and showing.live and now - showing.at >= frenzy.reaction then
                    Settle(button, showing, true)
                end
            end
        end
        if not raid.scene or now < (raid.strikeAt or 0) then
            return
        end
        for _, foe in ipairs(raid.foes) do
            if foe.state == "fight" then
                raid.strikeAt = now + frenzy.strike
                local scene = raid.scene
                local right = foe.x + RUN.size / 2 >= companion.Center()
                Pose(companion, right and RUN.facingRight or -RUN.facingRight, PickAnim(companion, COMPANION.rush.strike))
                After(scene, frenzy.strike * 0.8, function()
                    Pose(companion, COMPANION.facing, PickAnim(companion, set.anims.guard))
                end)
                Damage(foe)
                return
            end
        end
    end

    -- A lone golden furbolg was clicked: from its tier the tribute EVENTS.tribute.odds of the
    -- time, else one of the others at random, the raid only while the companion shows. From the
    -- curse's tier a chain, boss or raid is cursed one time in EVENTS.curse.odds[kind].
    function events.Start(caught)
        if events.active or not frame:IsShown() then
            return
        end
        if Unlocked(EVENTS.tribute.from) and math.random() < EVENTS.tribute.odds then
            events.Play("tribute", caught)
            return
        end
        local kinds = { "chain", "bonus", "boss" }
        if Shows("companion") and companion:IsVisible() then
            kinds[#kinds + 1] = "raid"
        end
        local kind = kinds[math.random(#kinds)]
        local odds = EVENTS.curse.odds[kind]
        events.Play(kind, caught, nil, odds and Unlocked(EVENTS.curse.from) and math.random(odds) == 1)
    end
end

local function PlaceFrame()
    frame:ClearAllPoints()
    if db.point then
        frame:SetPoint(db.point[1], UIParent, db.point[2], db.point[3], db.point[4])
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 200)
    end
end

local function SetShown(shown)
    db.shown = shown
    frame:SetShown(shown)
    if not shown then
        StopRuns()
    elseif not Busy() then
        ScheduleRun()
    end
    Refresh()
end

-- Events --------------------------------------------------------------------

-- The combat log is refused on this client, so a kill is a furbolg seen dying (as target, focus
-- or nameplate) while tapped by the player or their group. UNIT_HEALTH does not fire when a
-- corpse is targeted later, so only deaths seen as they happen are counted.
local function OnUnitHealth(unit)
    if not charDb or not UnitIsDead(unit) or UnitIsTapDenied(unit) then
        return
    end
    local guid = UnitGUID(unit)
    -- The client may hand out a GUID as a secret value (12.0 API): it cannot be a table key,
    -- compared or split, so that death cannot be identified and is not counted.
    if not guid or (issecretvalue and issecretvalue(guid)) or countedDeaths[guid] then
        return
    end
    -- Creature GUID: "Creature-0-server-instance-zone-npcId-spawn".
    local unitType, _, _, _, _, npcId = strsplit("-", guid)
    if unitType ~= "Creature" then
        return
    end
    for _, key in ipairs(FACTION_KEYS) do
        local faction = FACTIONS[key]
        if faction.mobs[tonumber(npcId)] then
            countedDeaths[guid] = true
            charDb[faction.killsKey] = (charDb[faction.killsKey] or 0) + 1
            local killedAt = GetTime()
            C_Timer.After(killCap.wait, function()
                killCap.Judge(key, killedAt)
                Refresh()
            end)
            Refresh()
            return
        end
    end
end

frame:SetScript("OnEvent", function(_, event, arg1)
    if event == "UNIT_HEALTH" then
        OnUnitHealth(arg1)
        return
    end
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON_NAME then
            return
        end
        -- TimbermawTrackerDB (TimbermawTrackerDevDB for the development copy), as the .toc says.
        _G[ADDON_NAME .. "DB"] = _G[ADDON_NAME .. "DB"] or {}
        db = _G[ADDON_NAME .. "DB"]
        for key, value in pairs(DEFAULTS) do
            if db[key] == nil then
                db[key] = value
            end
        end
        if not FACTIONS[db.faction] then
            db.faction = DEFAULTS.faction
        end
        -- Items or levels taken out of the shop (SHOP.retired): what was spent on them comes back,
        -- once, and the item keeps the levels it still has.
        for key, prices in pairs(SHOP.retired) do
            local level = db.shop[key]
            local kept = SHOP.items[key] and #SHOP.items[key].prices or 0
            if level and level > kept then
                for n = kept + 1, math.min(level, #prices) do
                    db.spent = db.spent - prices[n]
                end
                db.spent = math.max(db.spent, 0)
                db.shop[key] = kept > 0 and kept or nil
            end
        end
        -- Until 2.6.0, db.cap was the Timbermaw kill cap set with `/grume cap`.
        if db.cap then
            killCap.State("timbermaw").assumed = killCap.State("timbermaw").assumed or db.cap
            db.cap = nil
        end
        -- Until 2.13.0, db.diplo was the Diplomat rank set by hand with `/grume diplo 0-5`.
        db.diplo = nil
        _G[ADDON_NAME .. "CharDB"] = _G[ADDON_NAME .. "CharDB"] or {}
        charDb = _G[ADDON_NAME .. "CharDB"]
        charDb.kills = charDb.kills or 0
        PlaceFrame()
        PlaceCompanion()
        SetShown(db.shown)
        return
    end
    -- From the start of a loading screen to its end, the window and the companion are hidden, so
    -- no 3D model of the addon is drawn, animated or loaded while the game reloads the world, and
    -- every OnUpdate (all on the window or the companion) pauses. Suspected cause, unconfirmed:
    -- players froze on loading screens, the game window flickering (2026-12-05). frame.loading,
    -- not a local: the main chunk is close to Lua's limit of 200 local variables.
    if event == "LOADING_SCREEN_ENABLED" then
        frame.loading = true
        frame:Hide()
        ShowModel(companion, false)
        return
    end
    if event == "LOADING_SCREEN_DISABLED" then
        frame.loading = nil
        if not db then
            return
        end
        frame:SetShown(db.shown)
        Refresh() -- shows the companion again, its creature set anew
        return
    end
    if event == "PLAYER_ENTERING_WORLD" or event:find("^TRAIT_") then
        diplomat.Update()
    end
    Refresh()
end)

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
-- The Legacy Tree loaded or changed (Diplomat rank). In pcall: a client without them refuses them.
for _, event in ipairs({ "TRAIT_CONFIG_LIST_UPDATED", "TRAIT_CONFIG_UPDATED", "TRAIT_NODE_CHANGED" }) do
    pcall(frame.RegisterEvent, frame, event)
end
-- Loading screens (in pcall too: a client without them refuses them, and nothing is hidden).
for _, event in ipairs({ "LOADING_SCREEN_ENABLED", "LOADING_SCREEN_DISABLED" }) do
    pcall(frame.RegisterEvent, frame, event)
end
frame:RegisterEvent("UPDATE_FACTION")
frame:RegisterEvent("BAG_UPDATE")
frame:RegisterEvent("PLAYERBANKSLOTS_CHANGED")
frame:RegisterEvent("UNIT_HEALTH")
frame:RegisterEvent("CVAR_UPDATE") -- enemy nameplates switched on or off

-- Options window ------------------------------------------------------------
-- Opened by /grume options or the gear in the window's top right corner. The slash commands and
-- the window change settings through the same functions, and Sync puts the controls back in line
-- with db whenever it may have changed. Built in a block: the main chunk is close to Lua's limit of
-- 200 local variables.

-- on: furbolgs pop up on the screen (db.pop).
function options.SetPop(on)
    db.pop = on
    if not on then
        StopRuns()
    elseif frame:IsShown() and not Busy() then
        ScheduleRun()
    end
    options.Sync()
end

-- key: a THEMES key, already unlocked, or nil for no theme.
function options.SetTheme(key)
    db.theme = key
    Refresh()
    options.Sync()
end

-- A movable dialog with a gold border, a close button and a heading, closed by Escape; hidden at
-- first. Used by the options window and the shop.
function options.NewWindow(name, width, title)
    local window = CreateFrame("Frame", ADDON_NAME .. name, UIParent, BackdropTemplateMixin and "BackdropTemplate")
    window:SetWidth(width)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    window:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = DIALOG_BORDER,
        tile = true, tileSize = 16, edgeSize = 24,
        insets = { left = 6, right = 6, top = 6, bottom = 6 },
    })
    window:SetBackdropColor(0.05, 0.04, 0.02, 0.95)
    window:SetBackdropBorderColor(1, 0.82, 0)
    window:Hide()
    tinsert(UISpecialFrames, window:GetName()) -- Escape closes it

    local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)

    local heading = window:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    heading:SetPoint("TOP", 0, -16)
    heading:SetText(title)
    return window
end

-- A scrolling list filling a dialog between `top` and `bottom` (pixels from its edges), with the
-- dialog's height already set. Rows go on the returned frame; list.Fit(height) gives it the height
-- of its rows. A scroll frame (it clips its child) moved by the mouse wheel (`step` pixels a
-- notch) and a plain slider on the right, shown only when rows are out of view, so no scroll
-- template of the client is needed. Used by the shop and the quartermasters window.
function options.NewScrollList(window, top, bottom, step)
    local scroll = CreateFrame("ScrollFrame", nil, window)
    scroll:SetPoint("TOPLEFT", 12, -top)
    scroll:SetPoint("BOTTOMRIGHT", -30, bottom)
    local list = CreateFrame("Frame", nil, scroll)
    list:SetSize(window:GetWidth() - 42, 1)
    scroll:SetScrollChild(list)

    local bar = CreateFrame("Slider", nil, window, BackdropTemplateMixin and "BackdropTemplate")
    bar:SetPoint("TOPRIGHT", -12, -top)
    bar:SetPoint("BOTTOMRIGHT", -12, bottom)
    bar:SetWidth(16)
    bar:SetOrientation("VERTICAL")
    bar:SetBackdrop({
        bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
        edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
        tile = true, tileSize = 8, edgeSize = 8,
        insets = { left = 3, right = 3, top = 6, bottom = 6 },
    })
    bar:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
    bar:GetThumbTexture():SetSize(16, 24)
    bar:GetThumbTexture():SetTexCoord(0.2, 0.8, 0.125, 0.875)
    bar:SetMinMaxValues(0, 0)
    bar:SetValueStep(1)
    bar:SetValue(0)
    bar:SetScript("OnValueChanged", function(_, value)
        scroll:SetVerticalScroll(value)
    end)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(_, delta)
        bar:SetValue(bar:GetValue() - delta * step)
    end)

    function list.Fit(height)
        list:SetHeight(height)
        -- Setting the range keeps the position inside it.
        local range = math.max(height - (window:GetHeight() - top - bottom), 0)
        bar:SetMinMaxValues(0, range)
        bar:SetShown(range > 0)
        scroll:SetVerticalScroll(math.min(bar:GetValue(), range))
    end
    return list
end

do
    local window = options.NewWindow("Options", 400, "Timbermaw Tracker")
    options.window = window

    local controls = {} -- each has Sync(), called by options.Sync
    -- Everything in the window, in order: { region, x, dy, height, visible }. Layout (called by
    -- options.Sync) places what is visible one under the other and fits the window's height to it,
    -- so rows that show only once something is bought (shop themes, cosmetics) leave no gap.
    -- visible: nil for always; region: nil for a gap.
    local entries = {}

    local function Add(region, x, dy, height, visible)
        entries[#entries + 1] = { region = region, x = x, dy = dy, height = height, visible = visible }
    end

    local function Layout()
        local y = -44
        for _, entry in ipairs(entries) do
            local shown = not entry.visible or entry.visible()
            if entry.region then
                entry.region:SetShown(shown)
                if shown then
                    entry.region:ClearAllPoints()
                    entry.region:SetPoint("TOPLEFT", entry.x, y + entry.dy)
                end
            end
            if shown then
                y = y - entry.height
            end
        end
        window:SetHeight(-y + 16)
    end

    -- A heading; small: the heading of a group inside a section.
    local function Section(text, visible, small)
        local label = window:CreateFontString(nil, "OVERLAY", small and "GameFontHighlightSmall" or "GameFontNormal")
        label:SetText(text)
        Add(label, small and 26 or 18, 0, small and 18 or 22, visible)
    end

    local function Gap(visible)
        Add(nil, 0, 0, 6, visible)
    end

    -- A check or radio button with its own label (the templates' label key differs between
    -- clients). sync(button) sets its state; locked: the reward key that unlocks it, if any.
    -- visible: shown only while it returns true (nil: always).
    local function Control(template, text, onClick, sync, visible)
        local radio = template == "UIRadioButtonTemplate"
        local button = CreateFrame("CheckButton", nil, window, template)
        button:SetSize(radio and 16 or 24, radio and 16 or 24)
        Add(button, radio and 30 or 26, radio and -2 or 2, radio and 20 or 24, visible)
        button.label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        button.label:SetPoint("LEFT", button, "RIGHT", radio and 6 or 2, 0)
        button:SetScript("OnClick", function(self)
            onClick(self:GetChecked() and true or false)
            options.Sync()
        end)
        button.Sync = function()
            local enabled, lockedBy = sync(button)
            button:SetEnabled(enabled)
            local hint = lockedBy and ("  |cff808080(unlocks at " .. FormatKills(REWARD_AT[lockedBy]) .. " virtual kills)|r") or ""
            button.label:SetText(text .. hint)
            button.label:SetFontObject(enabled and GameFontHighlightSmall or GameFontDisableSmall)
        end
        controls[#controls + 1] = button
    end

    -- A control locked until `reward` is unlocked: returns enabled, lockedBy.
    local function Lock(reward)
        if reward and not Unlocked(reward) then
            return false, reward
        end
        return true
    end

    Section("Furbolgs")
    Control("UICheckButtonTemplate", "Furbolgs pop up on the screen", options.SetPop, function(button)
        button:SetChecked(db.pop)
        return true
    end)

    Gap()
    Section("Window theme")
    -- The shop themes show only once bought (so the 1B one stays the secret's).
    for _, theme in ipairs({ { text = "None" }, { key = "felwood", text = "Felwood" },
                             { key = "winterspring", text = "Winterspring" },
                             { key = "azshara", text = "Azshara", shop = true },
                             { key = "moonglade", text = "Moonglade", shop = true } }) do
        Control("UIRadioButtonTemplate", theme.text, function()
            options.SetTheme(theme.key)
        end, function(button)
            local current = db.theme and SHOP.ThemeOwned(db.theme) and db.theme or nil
            button:SetChecked(current == theme.key)
            return Lock(not theme.shop and theme.key or nil)
        end, theme.shop and function() return SHOP.Owns(theme.key) end or nil)
    end
    Control("UICheckButtonTemplate", "Falling leaves, snow or fireflies", function(on)
        db.hidden.fall = not on or nil
        Refresh()
    end, function(button)
        button:SetChecked(not db.hidden.fall)
        return db.theme ~= nil and SHOP.ThemeOwned(db.theme) -- only with a theme on
    end)

    Gap()
    Section("Rewards shown")
    for _, toggle in ipairs(TOGGLES) do
        Control("UICheckButtonTemplate", toggle.text, function(on)
            db.hidden[toggle.key] = not on or nil
            Refresh()
        end, function(button)
            button:SetChecked(not db.hidden[toggle.key])
            return Lock(toggle.reward)
        end)
    end

    -- Cosmetics bought in the shop (the user's wish, 2026-12-04): per look, "None" and the items
    -- owned; a look shows once one of its items is owned, the section once any is. Themes are in
    -- "Window theme" above. This is the only place to turn them on or off (the shop's Use buttons
    -- were removed at the user's request, 2026-12-04).
    local LOOKS = { { look = "paws", text = "Paw prints" }, { look = "burst", text = "Catch burst" },
                    { look = "combo", text = "Combo counter" }, { look = "fur", text = "Companion fur" } }
    local function AnyCosmetic()
        return SHOP.OwnsLook("paws") or SHOP.OwnsLook("burst") or SHOP.OwnsLook("combo")
            or SHOP.OwnsLook("fur") or SHOP.OwnsLook("golden")
    end
    Gap(AnyCosmetic)
    Section("Cosmetics", AnyCosmetic)
    for _, group in ipairs(LOOKS) do
        local function Owned()
            return SHOP.OwnsLook(group.look)
        end
        Section(group.text, Owned, true)
        local choices = { { text = "None" } }
        for _, item in ipairs(SHOP.items) do
            if item.look == group.look then
                choices[#choices + 1] = { key = item.key, text = item.name }
            end
        end
        for _, choice in ipairs(choices) do
            Control("UIRadioButtonTemplate", choice.text, function()
                SHOP.SetLook(group.look, choice.key)
            end, function(button)
                local inUse = SHOP.Look(group.look)
                button:SetChecked((inUse and inUse.key) == choice.key)
                return true
            end, choice.key and function() return SHOP.Owns(choice.key) end or Owned)
        end
    end
    Control("UICheckButtonTemplate", SHOP.items.goldenCompanion.name, function(on)
        SHOP.SetLook("golden", on and "goldenCompanion" or nil)
    end, function(button)
        button:SetChecked(SHOP.Look("golden") ~= nil)
        return true
    end, function() return SHOP.Owns("goldenCompanion") end)

    options.Sync = function()
        if db and window:IsShown() then
            Layout()
            for _, control in ipairs(controls) do
                control.Sync()
            end
        end
    end
    window:SetScript("OnShow", options.Sync)

    options.Toggle = function()
        window:SetShown(not window:IsShown())
    end

    -- Gear in the main window's top right corner (user's choice). From Revered the dragon badge
    -- covers that corner, so the gear moves left of it (options.PlaceGear, called by ApplyStyle).
    local gear = CreateFrame("Button", nil, decor)
    options.gear = gear -- the shop button sits left of it
    gear:SetSize(16, 16)
    gear:SetFrameLevel(decor:GetFrameLevel() + 5)
    options.PlaceGear = function(style)
        gear:ClearAllPoints()
        gear:SetPoint("TOPRIGHT", frame, "TOPRIGHT", style.dragon and -50 or -6, -6)
    end
    options.PlaceGear(currentStyle or STYLES[4])
    gear:SetNormalTexture("Interface\\Icons\\INV_Misc_Gear_01")
    gear:GetNormalTexture():SetTexCoord(0.08, 0.92, 0.08, 0.92)
    gear:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    gear:SetScript("OnClick", options.Toggle)
    gear:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Options")
        GameTooltip:Show()
    end)
    gear:SetScript("OnLeave", GameTooltip_Hide)
end

-- Quartermasters window -----------------------------------------------------
-- Opened by the "Quartermasters" button centered under the main window (user's request,
-- 2026-12-04): every item of QUARTERMASTERS under its faction, with the standing it needs; the
-- ones the player's standing already unlocks in white, the others greyed (user's choice). Hovering
-- an item shows its tooltip. Rows, sizes and colors are the assistant's choice.
do
    local ROW, HEADER, GAP, SHOWN, TOP, BOTTOM, WIDTH = 18, 22, 10, 16, 44, 14, 400
    local window = options.NewWindow("Quartermasters", WIDTH, "Furbolg Quartermasters")
    window:SetHeight(TOP + SHOWN * ROW + BOTTOM)
    local list = options.NewScrollList(window, TOP, BOTTOM, ROW)
    local GetName = C_Item and C_Item.GetItemNameByID or function(id) return (GetItemInfo(id)) end

    -- Rows are laid out once (the lists do not change); SyncWindow sets their texts and colors.
    local headers, rows, y = {}, {}, 0
    local function NewRow(height)
        local row = CreateFrame("Frame", nil, list)
        row:SetSize(WIDTH - 42, height)
        row:SetPoint("TOPLEFT", 0, -y)
        row.left = row:CreateFontString(nil, "OVERLAY", height == HEADER and "GameFontNormal" or "GameFontHighlightSmall")
        row.left:SetPoint("LEFT", 6, 0)
        row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.right:SetPoint("RIGHT", -4, 0)
        y = y + height
        return row
    end
    for i, quartermaster in ipairs(QUARTERMASTERS) do
        if i > 1 then
            y = y + GAP
        end
        local header = NewRow(HEADER)
        header.quartermaster = quartermaster
        headers[#headers + 1] = header
        for _, item in ipairs(quartermaster.items) do
            local row = NewRow(ROW)
            row.quartermaster, row.item = quartermaster, item
            row:EnableMouse(true)
            row:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                if item.id then
                    GameTooltip:SetItemByID(item.id)
                else
                    GameTooltip:SetText(item.name)
                end
                GameTooltip:AddLine("Sold by " .. quartermaster.vendor .. " from " .. StandingName(item.at) .. ".", 1, 1, 1, true)
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", GameTooltip_Hide)
            rows[#rows + 1] = row
        end
    end

    -- The standing with a quartermaster's faction, nil when unknown.
    local function Standing(quartermaster)
        local rep = GetCurrentRep(quartermaster.faction)
        return rep and StandingOf(rep)
    end

    local function SyncWindow()
        for _, header in ipairs(headers) do
            local standing = Standing(header.quartermaster)
            header.left:SetText(header.quartermaster.name .. "  |cff808080" .. header.quartermaster.vendor .. "|r")
            header.right:SetText(standing and StandingName(standing) or "|cff808080standing unknown|r")
        end
        for _, row in ipairs(rows) do
            local standing = Standing(row.quartermaster)
            local unlocked = standing ~= nil and standing >= row.item.at
            -- The client's (localized) item name once it has it, else the English one.
            local name = row.item.id and GetName(row.item.id) or row.item.name
            row.left:SetText(IconTag(row.item.id) .. " " .. name)
            row.right:SetText(StandingName(row.item.at))
            row.left:SetFontObject(unlocked and GameFontHighlightSmall or GameFontDisableSmall)
            row.right:SetTextColor(unlocked and 0.12 or 0.5, unlocked and 1 or 0.5, unlocked and 0 or 0.5)
        end
        list.Fit(y)
    end
    window:SetScript("OnShow", SyncWindow)
    -- Item names and icons come from the server the first time: show them once they arrive.
    window:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    window:SetScript("OnEvent", function(self)
        if self:IsShown() then
            SyncWindow()
        end
    end)

    local button = CreateFrame("Button", nil, decor, "UIPanelButtonTemplate")
    button:SetSize(120, 20)
    button:SetFrameLevel(decor:GetFrameLevel() + 5)
    button:SetPoint("TOPLEFT", frame, "BOTTOM", 2, -18) -- under the sprig, right of the faction toggle
    button:SetText("Quartermasters")
    button:SetScript("OnClick", function()
        window:SetShown(not window:IsShown())
    end)
end

-- Shop window ---------------------------------------------------------------
-- Opened by /grume shop or the coin button left of the gear, both from the shop reward on. One row
-- per SHOP item: name and level, what it does now and at the next level, and a Buy button with the
-- price, disabled when the balance is short or the item is at its last level. An item bought to
-- its last level leaves the list unless "Show owned items" is checked (user's wish, 2026-12-03);
-- the window keeps its size and the list scrolls (mouse wheel or the bar on the right).

-- An item's next level: its price (nil at the last level the milestones reached open), and whether
-- it can be bought now (shop unlocked, the item it requires bought, the balance covering the price).
function SHOP.Next(item)
    local level = db.shop[item.key] or 0
    local price = level < SHOP.Levels(item) and item.prices[level + 1] or nil
    local ready = not item.requires or (db.shop[item.requires] or 0) > 0
    return price, price ~= nil and ready and Unlocked("shop") and SHOP.Balance() >= price
end

-- An item's tooltip text: what its next level open gives, or its own level once none is left
-- (the user's rule, 2026-12-05: the level after that is described only once it can be bought).
function SHOP.Text(item)
    if type(item.text) ~= "function" then
        return item.text
    end
    local level = db.shop[item.key] or 0
    return item.text(item.values[level + (SHOP.Next(item) and 2 or 1)])
end

-- Buys the next level of an item, if it can be bought now.
function SHOP.Buy(key)
    local item = SHOP.items[key]
    local level = db.shop[key] or 0
    local price, canBuy = SHOP.Next(item)
    if not canBuy then
        return
    end
    db.spent = db.spent + price
    db.shop[key] = level + 1
    PlaySound(SOUNDS.catch)
    if item.look then
        -- A cosmetic is put on as soon as it is bought (the assistant's choice).
        Print(item.name .. " bought for " .. FormatKills(price)
            .. " virtual kills, and in use (" .. SLASH .. " options to change it).")
        if not SHOP.InUse(item) then
            SHOP.Use(key)
            return
        end
    else
        Print(item.name .. " level " .. (level + 1) .. " bought for " .. FormatKills(price) .. " virtual kills: "
            .. item.Describe(SHOP.Value(key)) .. ".")
    end
    Refresh()
end

-- Puts on the cosmetic `key` for its look (not a theme: see options.SetTheme), nil: none.
function SHOP.SetLook(look, key)
    db.looks[look] = key
    Refresh()
end

-- Puts a cosmetic just bought on, in place of the one of its look.
function SHOP.Use(key)
    local item = SHOP.items[key]
    if item.look == "theme" then
        options.SetTheme(key) -- refreshes
        return
    end
    SHOP.SetLook(item.look, key)
end

do
    -- Fixed size: 5 rows in view (the assistant's choice), the list scrolls under the checkbox.
    -- TOP: where the list starts; the bar takes the window's right edge.
    local ROW, SHOWN, TOP, BOTTOM, WIDTH = 46, 5, 88, 14, 440
    local window = options.NewWindow("Shop", WIDTH, "Timbermaw Shop")
    window:SetHeight(TOP + SHOWN * ROW + BOTTOM)

    local balance = window:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    balance:SetPoint("TOP", 0, -40)

    -- db.showOwned: items at their last level stay listed (unchecked by default).
    local owned = CreateFrame("CheckButton", nil, window, "UICheckButtonTemplate")
    owned:SetSize(24, 24)
    owned:SetPoint("TOPLEFT", 14, -58)
    owned.label = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    owned.label:SetPoint("LEFT", owned, "RIGHT", 2, 0)
    owned.label:SetText("Show owned items")

    -- Rows are laid out again on every sync, owned ones left out.
    local list = options.NewScrollList(window, TOP, BOTTOM, ROW)

    local empty = list:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    empty:SetPoint("TOP", 0, -20)
    empty:SetText("Everything is bought.")

    -- Cosmetics come after the upgrades, under their own heading. Owned ones are listed like the
    -- other items bought, with "Show owned items": they are put on and taken off in the options.
    local HEADER = 26
    local header = list:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    header:SetText("Cosmetics")

    -- A row's tooltip waits a second under the mouse, then shows above the row, centered on the
    -- cursor (the user's wish). One timer for all rows, since one row is hovered at a time.
    local TIP_DELAY, tipTimer, tipRow = 1
    local function CancelTip()
        if tipTimer then
            tipTimer:Cancel()
            tipTimer = nil
        end
    end

    local rows = {}
    for i, item in ipairs(SHOP.items) do
        local row = CreateFrame("Frame", nil, list)
        row:SetSize(WIDTH - 42, ROW)
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.name:SetPoint("TOPLEFT", 6, -2)
        row.info = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.info:SetPoint("TOPLEFT", 6, -18)
        row.info:SetWidth(270) -- up to the Buy button
        row.info:SetJustifyH("LEFT")
        row.buy = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        row.buy:SetSize(110, 22)
        row.buy:SetPoint("TOPRIGHT", -4, -6)
        -- The tooltip shows over the whole row, its Buy button included (the user's wish).
        local function ShowTip()
            GameTooltip:SetOwner(row, "ANCHOR_NONE")
            -- Cursor and row in screen pixels; the offset is given in the tooltip's own scale.
            local x = GetCursorPosition() - row:GetLeft() * row:GetEffectiveScale()
            GameTooltip:ClearAllPoints()
            GameTooltip:SetPoint("BOTTOM", row, "TOPLEFT", x / GameTooltip:GetEffectiveScale(), 2)
            GameTooltip:SetText(item.name)
            GameTooltip:AddLine(SHOP.Text(item), 1, 1, 1, true)
            GameTooltip:Show()
        end
        row.buy:SetScript("OnClick", function()
            SHOP.Buy(item.key)
            if GameTooltip:IsOwned(row) then
                ShowTip() -- now about the level after the one just bought
            end
        end)
        -- Going from the row to its Buy button (or back) leaves one and enters the other: the
        -- mouse is still over the row, so the wait goes on and a tooltip shown stays.
        local function Enter()
            if GameTooltip:IsOwned(row) or (tipTimer and tipRow == row) then
                return
            end
            CancelTip()
            tipRow = row
            tipTimer = C_Timer.NewTimer(TIP_DELAY, function()
                tipTimer = nil
                if row:IsVisible() and row:IsMouseOver() then
                    ShowTip()
                end
            end)
        end
        local function Leave()
            if row:IsVisible() and row:IsMouseOver() then
                return
            end
            if tipRow == row then
                CancelTip()
            end
            if GameTooltip:IsOwned(row) then
                GameTooltip:Hide()
            end
        end
        row:EnableMouse(true)
        row:SetScript("OnEnter", Enter)
        row:SetScript("OnLeave", Leave)
        row.buy:SetScript("OnEnter", Enter)
        row.buy:SetScript("OnLeave", Leave)
        row.item = item
        rows[i] = row
    end

    local function SyncWindow()
        balance:SetText("Balance: |cffffd100" .. FormatKills(SHOP.Balance()) .. "|r virtual kills")
        owned:SetChecked(db.showOwned and true or false)
        local shown, top = 0, 0 -- rows listed, and where the next one goes
        header:Hide()
        for _, row in ipairs(rows) do
            local item = row.item
            local level = db.shop[item.key] or 0
            local price, canBuy = SHOP.Next(item)
            local levels = SHOP.Levels(item)
            -- Items of a milestone not reached yet stay out of the list (the 1B ones are the secret's).
            local listed = levels > 0 and (price ~= nil or db.showOwned == true)
            row:SetShown(listed)
            if listed then
                if item.look and not header:IsShown() then
                    header:ClearAllPoints()
                    header:SetPoint("TOPLEFT", 6, -top - 6)
                    header:Show()
                    top = top + HEADER
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -top)
                shown, top = shown + 1, top + ROW
            end
            if not listed then
                -- A hidden row is not filled: an item no milestone opens yet has no price.
            elseif item.look then
                local inUse = level > 0 and SHOP.InUse(item)
                row.name:SetText(item.name .. (inUse and "  |cff1eff00(in use)|r" or ""))
                row.info:SetText(item.text)
                if level > 0 then
                    row.buy:SetText("Owned")
                    row.buy:SetEnabled(false)
                else
                    row.buy:SetText(FormatKills(price))
                    row.buy:SetEnabled(canBuy)
                end
            else
                local needs = item.requires and (db.shop[item.requires] or 0) == 0
                    and ("  |cffff2020(needs " .. SHOP.items[item.requires].name .. ")|r") or ""
                row.name:SetText(item.name .. "  |cff808080level " .. level .. "/" .. levels .. "|r" .. needs)
                local now = item.Describe(SHOP.Value(item.key))
                if price then
                    row.info:SetText(now .. "  |cff808080->|r  |cff1eff00" .. item.Describe(item.values[level + 2]) .. "|r")
                    row.buy:SetText(FormatKills(price))
                    row.buy:SetEnabled(canBuy)
                else
                    row.info:SetText(now)
                    row.buy:SetText("Max")
                    row.buy:SetEnabled(false)
                end
            end
        end
        empty:SetShown(shown == 0)
        list.Fit(math.max(top, ROW))
    end
    window:SetScript("OnShow", SyncWindow)

    owned:SetScript("OnClick", function(self)
        db.showOwned = self:GetChecked() and true or nil
        SyncWindow()
    end)

    -- Coin button left of the gear, shown from the shop reward on (the spells button sits left of it).
    local button = CreateFrame("Button", nil, decor)
    SHOP.button = button
    button:SetSize(16, 16)
    button:SetFrameLevel(decor:GetFrameLevel() + 5)
    button:SetPoint("RIGHT", options.gear, "LEFT", -4, 0)
    button:SetNormalTexture("Interface\\Icons\\INV_Misc_Coin_01")
    button:GetNormalTexture():SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button:Hide()
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Shop")
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)

    SHOP.Toggle = function()
        window:SetShown(Unlocked("shop") and not window:IsShown())
    end
    button:SetScript("OnClick", SHOP.Toggle)

    -- "Combo: xN" centered under the window while a combo multiplier applies (the user's wish,
    -- 2026-12-03), below the Quartermasters button since 2026-12-04, shimmering: its color sways
    -- between gold and pale yellow, its alpha breathes, and a sparkle turns behind it. Placement
    -- and look are the assistant's choice.
    local combo = CreateFrame("Frame", nil, decor)
    combo:SetSize(1, 1)
    combo:SetPoint("TOP", frame, "BOTTOM", 0, -44) -- under the faction toggle and Quartermasters buttons
    combo.text = combo:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    combo.text:SetPoint("TOP")
    combo.glint = combo:CreateTexture(nil, "ARTWORK")
    combo.glint:SetTexture(TEXTURES.sparkle)
    combo.glint:SetBlendMode("ADD")
    combo.glint:SetVertexColor(1, 0.8, 0.2)
    combo.glint:SetSize(48, 48)
    combo.glint:SetPoint("CENTER", combo.text, "CENTER")
    combo.t = 0
    -- Wavy styles (shop cosmetics): one FontString per letter, laid along the text (combo.letters,
    -- each with its x), the text itself kept but transparent so the glint stays centered on it.
    combo.letters = {}
    combo:Hide()

    -- The color `wave` (0 to 1) of the way between the style's two colors, or of the hue `hue`
    -- for a rainbow style.
    local function Color(look, wave, hue)
        if look and look.rainbow then
            return SHOP.Hue(hue)
        end
        local colors = look and look.colors or SHOP.comboColors
        local from, to = colors[1], colors[2]
        return from[1] + (to[1] - from[1]) * wave, from[2] + (to[2] - from[2]) * wave, from[3] + (to[3] - from[3]) * wave
    end

    combo:SetScript("OnUpdate", function(self, elapsed)
        self.t = self.t + elapsed
        local look = SHOP.Look("combo")
        local wave = 0.5 + 0.5 * math.sin(self.t * 6)
        local hue = self.t * 0.25
        self.text:SetTextColor(Color(look, wave, hue))
        self.text:SetAlpha(look and look.wavy and 0 or (0.7 + 0.3 * wave))
        self.glint:SetVertexColor(Color(look, 0, hue))
        self.glint:SetAlpha(0.3 + 0.5 * wave)
        self.glint:SetRotation(self.t * 1.5)
        for i, letter in ipairs(self.letters) do
            letter:SetShown(look and look.wavy and letter.x ~= nil)
            if letter:IsShown() then
                local letterWave = 0.5 + 0.5 * math.sin(self.t * 6 - i * 0.5)
                letter:SetTextColor(Color(look, letterWave, hue + i * 0.07))
                letter:SetPoint("BOTTOMLEFT", self.text, "BOTTOMLEFT", letter.x, 3 * math.sin(self.t * 5 - i * 0.7))
            end
        end
    end)
    function SHOP.ShowCombo()
        local multiplier = SHOP.Combo()
        local text = "Combo: x" .. multiplier
        combo.text:SetText(text)
        combo:SetShown(multiplier > 1)
        -- The letters, for the wavy styles. A space has no width of its own as a FontString: it
        -- gets what the whole text is wider than its letters.
        local x, spaces = 0, 0
        for i = 1, math.max(#text, #combo.letters) do
            local char = text:sub(i, i)
            local letter = combo.letters[i]
            if not letter and char ~= "" then
                letter = combo:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
                combo.letters[i] = letter
            end
            if char == "" or char == " " then
                letter:SetText("")
                letter.x = nil
                spaces = spaces + (char == " " and 1 or 0)
            else
                letter:SetText(char)
                letter.x = x
                x = x + letter:GetStringWidth()
            end
            letter.space = char == " "
        end
        local gap = spaces > 0 and math.max(combo.text:GetStringWidth() - x, 0) / spaces or 0
        x = 0
        for i = 1, #text do
            local letter = combo.letters[i]
            if letter.space then
                x = x + gap
            elseif letter.x then
                letter.x = x
                x = x + letter:GetStringWidth()
            end
        end
    end

    SHOP.Sync = function()
        if not db then
            return
        end
        SHOP.ShowCombo() -- the levels may have changed (dev shop reset)
        local unlocked = Unlocked("shop")
        button:SetShown(unlocked)
        if not unlocked then
            window:Hide()
        elseif window:IsShown() then
            SyncWindow()
        end
    end
end

-- Spells window -------------------------------------------------------------
-- Opened by /grume spells or the lightning shield button left of the shop's coin, from 500M (the
-- user's design, 2026-12-05; see SPELLS). The mana bar on top, then one row per spell: icon, name
-- and cost, what stops it or what is in effect, and a Cast button; hovering a row shows what the
-- spell does. Ancestral Call's Cast shows the four events to pick from; Totem of Greed's waits for
-- a click on the screen (right click or Escape cancels it, and no mana is spent). Layout, colors
-- and the totem's look are the assistant's. In a block: Lua's limit of 200 local variables.
do
    local ROW, TOP, BOTTOM, WIDTH = 50, 96, 14, 420
    local window = options.NewWindow("Spells", WIDTH, "Timbermaw Spells")
    window:SetHeight(TOP + #SPELLS.list * ROW + BOTTOM)

    -- "12:05": minutes and seconds.
    local function Clock(seconds)
        seconds = math.max(math.ceil(seconds), 0)
        return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
    end

    -- The mana bar, with the time to the next point under it.
    local bar = CreateFrame("StatusBar", nil, window)
    bar:SetSize(WIDTH - 60, 18)
    bar:SetPoint("TOP", 0, -46)
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetStatusBarColor(0, 0.44, 0.87)
    bar:SetMinMaxValues(0, SPELLS.max)
    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetAllPoints()
    bar.bg:SetColorTexture(0, 0, 0, 0.6)
    bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bar.text:SetPoint("CENTER")
    bar.next = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    bar.next:SetPoint("TOP", bar, "BOTTOM", 0, -4)

    -- The Totem of Greed where it was planted: its icon over a pulsing golden glow, the time left
    -- under it. A child of the window (hidden with it, like the furbolgs), placed on the screen. It
    -- takes no clicks, so furbolgs running over it can still be caught.
    local size = SPELLS.totem.size
    local totem = CreateFrame("Frame", nil, frame)
    totem:SetSize(size, size)
    totem:SetFrameLevel(decor:GetFrameLevel() + 3)
    totem:Hide()
    totem.glow = totem:CreateTexture(nil, "BACKGROUND")
    totem.glow:SetTexture(TEXTURES.sparkle)
    totem.glow:SetBlendMode("ADD")
    totem.glow:SetVertexColor(1, 0.8, 0.2)
    totem.glow:SetSize(size * 2.5, size * 2.5)
    totem.glow:SetPoint("CENTER")
    totem.glow.anim = totem.glow:CreateAnimationGroup()
    AddFade(totem.glow.anim, 0.3, 0.9, 1, 1)
    totem.glow.anim:SetLooping("BOUNCE")
    totem.icon = totem:CreateTexture(nil, "ARTWORK")
    totem.icon:SetAllPoints()
    totem.icon:SetTexture(SPELLS.list.totem.icon)
    totem.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    totem.left = totem:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    totem.left:SetPoint("TOP", totem, "BOTTOM", 0, -2)

    local function SyncTotem()
        local planted = db.spells.totem
        totem:SetShown(planted ~= nil)
        if not planted then
            totem.glow.anim:Stop()
            return
        end
        totem:ClearAllPoints()
        totem:SetPoint("CENTER", UIParent, "BOTTOMLEFT", planted.x, planted.y)
        totem.left:SetText(Clock(planted.left))
        if not totem.glow.anim:IsPlaying() then
            totem.glow.anim:Play()
        end
    end

    -- Where to plant the totem: a veil over the whole screen catching the next click.
    local placer = CreateFrame("Button", ADDON_NAME .. "TotemPlacer", UIParent)
    placer:SetAllPoints(UIParent)
    placer:SetFrameStrata("FULLSCREEN_DIALOG")
    placer:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    placer:Hide()
    tinsert(UISpecialFrames, placer:GetName()) -- Escape cancels
    placer.shade = placer:CreateTexture(nil, "BACKGROUND")
    placer.shade:SetAllPoints()
    placer.shade:SetColorTexture(0, 0, 0, 0.25)
    placer.hint = placer:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    placer.hint:SetPoint("TOP", 0, -140)
    placer.hint:SetText("Click where to plant the " .. SPELLS.list.totem.name
        .. "\n|cffccccccRight click or Escape to cancel|r")
    placer:SetScript("OnClick", function(self, button)
        self:Hide()
        if button == "LeftButton" then
            local x, y = GetCursorPosition()
            local scale = UIParent:GetEffectiveScale()
            SPELLS.Cast("totem", { x = x / scale, y = y / scale })
        end
    end)

    local POPS = { call = true, giant = true, tribe = true } -- spells that bring something on the screen

    -- What a spell shows under its name; whether it can be cast now; whether it is in effect.
    local function Status(spell)
        local state, key = db.spells, spell.key
        if key == "frenzy" and SPELLS.Frenzy() then
            return "|cff1eff00In effect: " .. Clock(state.frenzy) .. " left.|r", false, true
        elseif key == "focus" and state.focus then
            return "|cff1eff00In effect: your next spell cannot fail.|r", false, true
        elseif key == "frenzy" and not companion:IsVisible() then
            return "Needs your companion on the screen.", false
        elseif POPS[key] and not frame:IsShown() then
            return "Needs the window shown.", false
        elseif POPS[key] and (swarm or giant.active or events.active) then
            return "Wait for the swarm, giant or event on the screen to end.", false
        elseif key == "totem" and state.totem then
            local ready = db.mana >= spell.cost
            return "|cff1eff00Planted: " .. Clock(state.totem.left) .. " left.|r"
                .. (ready and " Casting it again moves it." or ""), ready, true
        elseif db.mana < spell.cost then
            return "|cffff2020Not enough mana.|r", false
        end
        return state.focus and "|cff1eff00Ready, and it cannot fail.|r" or "|cff1eff00Ready.|r", true
    end

    -- Casts a spell if it can be cast now: its mana is spent, then it fizzles SPELLS.fail of the
    -- time unless Inner Focus is in effect (used up either way). choice: the EVENTS key Ancestral
    -- Call starts (the raid only while the companion shows), or where Totem of Greed goes ({ x, y },
    -- from the screen's bottom left corner).
    function SPELLS.Cast(key, choice)
        local spell = SPELLS.list[key]
        local _, ready = Status(spell)
        if not ready or (key == "call" and not (EVENTS[choice] and (choice ~= "raid" or companion:IsVisible())))
                or (key == "totem" and type(choice) ~= "table") then
            return
        end
        db.mana = db.mana - spell.cost
        local sure = db.spells.focus
        db.spells.focus = nil
        if not sure and math.random() < SPELLS.fail then
            UIErrorsFrame:AddMessage(spell.name .. " fizzled!", 1, 0.25, 0.2)
            Print(spell.name .. " fizzled: " .. spell.cost .. " mana lost.")
            SPELLS.Sync()
            return
        end
        if key == "frenzy" then
            db.spells.frenzy = SPELLS.frenzy.time
        elseif key == "call" then
            -- No pop during the event: the next one is scheduled when it ends, as after a golden one.
            if runTimer then
                runTimer:Cancel()
                runTimer = nil
            end
            events.Play(choice, nil, SPELLS.call.factor)
        elseif key == "giant" then
            StartPop("giant")
        elseif key == "focus" then
            db.spells.focus = true
        elseif key == "tribe" then
            StartPop("goldswarm")
        elseif key == "totem" then
            db.spells.totem = { x = choice.x, y = choice.y, left = SPELLS.totem.time }
        end
        UIErrorsFrame:AddMessage(spell.name .. "!", 0.4, 0.7, 1)
        PlaySound(SOUNDS.cry)
        QUESTS.Note("spell")
        SPELLS.Sync()
    end

    local rows = {}
    for i, spell in ipairs(SPELLS.list) do
        local row = CreateFrame("Frame", nil, window)
        row:SetSize(WIDTH - 24, ROW)
        row:SetPoint("TOPLEFT", 12, -TOP - (i - 1) * ROW)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(36, 36)
        row.icon:SetPoint("LEFT", 4, 0)
        row.icon:SetTexture(spell.icon)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 0)
        row.name:SetText(spell.name .. "  |cff3fa0ff" .. spell.cost .. " mana|r")
        row.info = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.info:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
        row.info:SetWidth(WIDTH - 24 - 48 - 92) -- up to the Cast button
        row.info:SetJustifyH("LEFT")
        row.cast = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        row.cast:SetSize(80, 22)
        row.cast:SetPoint("RIGHT", -4, 0)
        row:EnableMouse(true)
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(spell.name)
            GameTooltip:AddLine(spell.cost .. " mana, " .. SPELLS.fail * 100 .. "% chance to fizzle", 0.25, 0.63, 1)
            GameTooltip:AddLine(spell.text, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", GameTooltip_Hide)
        row.cast:SetScript("OnClick", function()
            if spell.key == "call" then
                row.choosing = not row.choosing -- the events show in place of the status
                SPELLS.Sync()
            elseif spell.key == "totem" then
                placer:Show()
            else
                SPELLS.Cast(spell.key)
            end
        end)
        row.spell = spell
        rows[i] = row
    end

    -- Ancestral Call: one button per event, shown while choosing.
    local call = rows[1]
    for _, row in ipairs(rows) do
        if row.spell.key == "call" then
            call = row
        end
    end
    call.choices = {}
    for n, kind in ipairs({ "chain", "raid", "boss", "bonus" }) do
        local choice = CreateFrame("Button", nil, call, "UIPanelButtonTemplate")
        choice:SetSize(58, 20)
        choice:SetPoint("TOPLEFT", call.name, "BOTTOMLEFT", (n - 1) * 62, -2)
        choice:SetText(kind:sub(1, 1):upper() .. kind:sub(2))
        choice:SetScript("OnClick", function()
            call.choosing = false
            SPELLS.Cast("call", kind)
            SPELLS.Sync()
        end)
        choice.kind = kind
        choice:Hide()
        call.choices[n] = choice
    end

    local function SyncWindow()
        bar:SetValue(db.mana)
        bar.text:SetText("Mana: " .. db.mana .. " / " .. SPELLS.max)
        bar.next:SetText(db.mana >= SPELLS.max and "Full."
            or ("+1 every " .. SPELLS.Minutes(SPELLS.Regen()) .. " while you play, next in "
                .. Clock(math.max(SPELLS.Regen() - db.manaTime, 0)) .. "."))
        for _, row in ipairs(rows) do
            local text, ready, active = Status(row.spell)
            if not ready then
                row.choosing = false
            end
            row.info:SetText(text)
            row.info:SetShown(not row.choosing)
            for _, choice in ipairs(row.choices or {}) do
                choice:SetShown(row.choosing == true)
                choice:SetEnabled(choice.kind ~= "raid" or companion:IsVisible())
            end
            row.cast:SetText(row.choosing and "Cancel" or "Cast")
            row.cast:SetEnabled(ready)
            row.icon:SetDesaturated(not ready and not active)
        end
    end
    window:SetScript("OnShow", SyncWindow)
    window:SetScript("OnHide", function()
        call.choosing = false
    end)

    -- Lightning shield button left of the shop's coin (the user's pick of a blue shaman spell),
    -- shown from 500M.
    local button = CreateFrame("Button", nil, decor)
    button:SetSize(16, 16)
    button:SetFrameLevel(decor:GetFrameLevel() + 5)
    button:SetPoint("RIGHT", SHOP.button, "LEFT", -4, 0)
    button:SetNormalTexture(SPELLS.icon)
    button:GetNormalTexture():SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button:Hide()
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Spells")
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)
    SPELLS.button = button -- the quests button sits left of it

    SPELLS.Toggle = function()
        window:SetShown(Unlocked("powers") and not window:IsShown())
    end
    button:SetScript("OnClick", SPELLS.Toggle)

    -- Called by Refresh and every second: the button, the totem, the window while it is open.
    SPELLS.Sync = function()
        if not db then
            return
        end
        local unlocked = Unlocked("powers")
        button:SetShown(unlocked)
        SyncTotem()
        if not unlocked then
            window:Hide()
            placer:Hide()
        elseif window:IsShown() then
            SyncWindow()
        end
    end

    -- Every second, from 500M: a mana point every SPELLS.Regen() seconds of play (up to SPELLS.max;
    -- none gathers while full), and the spells in effect counting down. GetTime gives the seconds
    -- really gone since the last tick, a loading screen included.
    local last = GetTime()
    C_Timer.NewTicker(1, function()
        local now = GetTime()
        local elapsed = now - last
        last = now
        if not db or not Unlocked("powers") then
            return
        end
        if db.mana < SPELLS.max then
            db.manaTime = db.manaTime + elapsed
            local regen = SPELLS.Regen()
            while db.manaTime >= regen and db.mana < SPELLS.max do
                db.mana, db.manaTime = db.mana + 1, db.manaTime - regen
            end
        end
        if db.mana >= SPELLS.max then
            db.mana, db.manaTime = SPELLS.max, 0
        end
        local state = db.spells
        if state.frenzy then
            state.frenzy = state.frenzy - elapsed
            if state.frenzy <= 0 then
                state.frenzy = nil
                Print(SPELLS.list.frenzy.name .. " is over.")
            end
        end
        if state.totem then
            state.totem.left = state.totem.left - elapsed
            if state.totem.left <= 0 then
                state.totem = nil
                Print(SPELLS.list.totem.name .. " is gone.")
            end
        end
        SPELLS.Sync()
    end)

    -- Companion Frenzy: the companion fights the golden events and hits the giant while the window
    -- shows (the rush, in its own block, catches the furbolgs).
    C_Timer.NewTicker(0.1, function()
        if not (SPELLS.Frenzy() and frame:IsShown() and companion:IsVisible()) or companion.dragging then
            return
        end
        local now = GetTime()
        events.CompanionFight(now)
        if giant.active and now >= (giant.companionAt or 0) then
            giant.companionAt = now + SPELLS.frenzy.strike
            giant.Hit()
        end
    end)
end

-- Quests window ---------------------------------------------------------------
-- Opened by /grume quests or the scroll button left of the spells' lightning shield, from 5B (the
-- user's design, 2026-12-06; see QUESTS): what the companion has to give (or when it will), the
-- quest log (up to QUESTS.max quests, each with its progress and an Abandon button; hovering one
-- shows its reward odds), then the items owned and the multiplier they give every gain. The
-- companion shows a bobbing "!" over its head while it has a quest to give. Layout, colors, icon
-- and texts are the assistant's. In a block: Lua's limit of 200 local variables.
do
    local ROW, TOP, LINE, WIDTH = 46, 70, 18, 380
    local REWARDS_TOP = TOP + QUESTS.max * ROW + 10
    local window = options.NewWindow("Quests", WIDTH, "Timbermaw Quests")
    window:SetHeight(REWARDS_TOP + 22 + #QUESTS.items * LINE + 34)

    -- db.quests, with its parts made on first use. A quest of the log that no longer exists (a
    -- quest renamed or removed by an update, e.g. "swarm3" became "swarm4") leaves it.
    local function State()
        local state = db.quests
        state.active = state.active or {}
        state.items = state.items or {}
        state.wait = state.wait or 0
        for i = #state.active, 1, -1 do
            if not QUESTS.list[state.active[i].key] then
                table.remove(state.active, i)
            end
        end
        return state
    end

    local function Goal(entry)
        local quest = QUESTS.list[entry.key]
        return entry.goal or quest.goal or #QUESTS.all
    end

    local function Name(entry)
        local quest = QUESTS.list[entry.key]
        return quest.kind == "earn" and string.format(quest.name, FormatKills(entry.goal)) or quest.name
    end

    -- What a quest in the log shows under its name.
    local function ProgressText(entry)
        local kind = QUESTS.list[entry.key].kind
        if kind == "all" then
            local parts = {}
            for _, key in ipairs(QUESTS.all) do
                parts[#parts + 1] = (entry.seen[key] and "|cff1eff00" or "|cff808080") .. QUESTS.allNames[key] .. "|r"
            end
            return table.concat(parts, ", ")
        elseif kind == "earn" then
            return FormatKills(math.min(entry.progress, entry.goal)) .. " / " .. FormatKills(entry.goal)
        elseif QUESTS.best[kind] then
            return "Best: " .. entry.progress .. " / " .. Goal(entry) .. " " .. QUESTS.best[kind]
        end
        return entry.progress .. " / " .. Goal(entry)
    end

    -- One item drawn by a quest's odds (percents adding up to 100).
    local function Draw(odds)
        local roll, sum = math.random() * 100, 0
        local last
        for _, item in ipairs(QUESTS.items) do
            if odds[item.key] then
                sum, last = sum + odds[item.key], item
                if roll < sum then
                    return item
                end
            end
        end
        return last
    end

    -- Dev command `quest sim <n>`: n quests drawn at random among all of them (log ignored), each
    -- done at once and its item kept; prints what came, by item, and the multiplier reached.
    function QUESTS.Simulate(n)
        local state, got = State(), {}
        for _ = 1, n do
            local item = Draw(QUESTS.list[math.random(#QUESTS.list)].odds)
            got[item.key] = (got[item.key] or 0) + 1
            state.items[item.key] = (state.items[item.key] or 0) + 1
        end
        local parts = {}
        for _, item in ipairs(QUESTS.items) do
            local count = got[item.key] or 0
            parts[#parts + 1] = "|cff" .. item.color .. item.name .. "|r " .. count
                .. " (" .. math.floor(count / n * 1000 + 0.5) / 10 .. "%)"
        end
        Print(n .. " quests done: " .. table.concat(parts, ", ") .. ". Every gain is now x" .. QUESTS.MultText() .. ".")
        QUESTS.Sync()
    end

    -- Dev command `quest reset`: no quest in the log, no item, and an offer at once.
    function QUESTS.Reset()
        db.quests = { wait = 0 }
        Print("quests reset: empty log, no feather nor bead, a new offer within a second.")
        QUESTS.Sync()
    end

    -- The quest at `index` in the log is done: it leaves the log and gives its item.
    function QUESTS.Complete(index)
        local state = State()
        local entry = table.remove(state.active, index)
        if not entry then
            return
        end
        local item = Draw(QUESTS.list[entry.key].odds)
        state.items[item.key] = (state.items[item.key] or 0) + 1
        PlaySound(QUESTS.sounds.done)
        UIErrorsFrame:AddMessage("Quest complete: " .. Name(entry), 1, 0.82, 0)
        Print("quest complete: " .. Name(entry) .. ". Reward: |cff" .. item.color .. item.name
            .. "|r. Every gain is now x" .. QUESTS.MultText() .. ".")
        QUESTS.Sync()
    end

    -- Something a quest may count happened: `what` is a quest kind (see QUESTS), and `value` the
    -- virtual kills for "earn", the best so far for a QUESTS.best kind, the EVENTS key for "event",
    -- true for an all-golden "swarm" (what "Witness every event" checks).
    function QUESTS.Note(what, value)
        if not db or not Unlocked("quests") then
            return
        end
        local state = State()
        local changed = false
        for i = #state.active, 1, -1 do
            local entry = state.active[i]
            local kind = QUESTS.list[entry.key].kind
            local before = entry.progress
            -- Only what the quest asks for counts (not the tribute, for one).
            local function Mark(key)
                if QUESTS.allNames[key] and not entry.seen[key] then
                    entry.seen[key] = true
                    entry.progress = entry.progress + 1
                end
            end
            if kind == "all" then
                if what == "event" then
                    Mark(value)
                elseif what == "giants" then
                    Mark("giant")
                elseif what == "swarm" then
                    Mark("swarm")
                    if value then
                        Mark("goldswarm")
                    end
                end
            elseif kind == what then
                if QUESTS.best[kind] then
                    entry.progress = math.max(entry.progress, value)
                elseif kind == "earn" then
                    entry.progress = entry.progress + value
                else
                    entry.progress = entry.progress + 1
                end
            end
            if entry.progress ~= before then
                changed = true
                if entry.progress >= Goal(entry) then
                    QUESTS.Complete(i)
                end
            end
        end
        if changed then
            QUESTS.Sync()
        end
    end

    -- A click on the companion: takes the quest it offers, drawn among those not in the log.
    -- Returns true when a quest was taken (the click does nothing else then).
    function QUESTS.Accept()
        if not db or not Unlocked("quests") then
            return false
        end
        local state = State()
        if not state.offered or #state.active >= QUESTS.max then
            return false
        end
        local free = {}
        for _, quest in ipairs(QUESTS.list) do
            local taken = false
            for _, entry in ipairs(state.active) do
                taken = taken or entry.key == quest.key
            end
            if not taken then
                free[#free + 1] = quest
            end
        end
        local quest = free[math.random(#free)]
        local entry = { key = quest.key, progress = 0 }
        if quest.kind == "earn" then
            entry.goal = math.max(1, math.floor((quest.total and db.virtualKills or SHOP.Balance()) * quest.goal))
        elseif quest.kind == "all" then
            entry.seen = {}
        end
        state.active[#state.active + 1] = entry
        state.offered, state.wait = false, QUESTS.delay
        PlaySound(QUESTS.sounds.accept)
        Print("new quest: " .. Name(entry) .. ".")
        QUESTS.Sync()
        return true
    end

    local function Abandon(index)
        local entry = table.remove(State().active, index)
        if entry then
            PlaySound(QUESTS.sounds.abandon)
            Print("quest abandoned: " .. Name(entry) .. ".")
            QUESTS.Sync()
        end
    end

    -- "12:05": minutes and seconds.
    local function Clock(seconds)
        seconds = math.max(math.ceil(seconds), 0)
        return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
    end

    -- The "!" over the companion's head, bobbing.
    local marker = companion.box:CreateTexture(nil, "OVERLAY")
    marker:SetTexture(QUESTS.marker)
    marker:SetSize(26, 26)
    marker:SetPoint("BOTTOM", companion.box, "TOP", 0, 2)
    marker:Hide()
    marker.anim = marker:CreateAnimationGroup()
    marker.anim:SetLooping("BOUNCE")
    local bob = marker.anim:CreateAnimation("Translation")
    bob:SetOffset(0, 6)
    bob:SetDuration(0.6)
    bob:SetSmoothing("IN_OUT")

    local status = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("TOP", 0, -44)
    status:SetWidth(WIDTH - 40)

    local rows = {}
    for i = 1, QUESTS.max do
        local row = CreateFrame("Frame", nil, window)
        row:SetSize(WIDTH - 24, ROW)
        row:SetPoint("TOPLEFT", 12, -TOP - (i - 1) * ROW)
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.name:SetPoint("TOPLEFT", 4, -4)
        row.progress = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.progress:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
        row.progress:SetWidth(WIDTH - 24 - 8 - 86) -- up to the Abandon button
        row.progress:SetJustifyH("LEFT")
        row.abandon = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        row.abandon:SetSize(76, 20)
        row.abandon:SetPoint("RIGHT", -4, 0)
        row.abandon:SetText("Abandon")
        row.abandon:SetScript("OnClick", function()
            Abandon(i)
        end)
        row:EnableMouse(true)
        row:SetScript("OnEnter", function(self)
            local entry = State().active[i]
            if not entry then
                return
            end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(Name(entry))
            GameTooltip:AddLine("Reward, one of:", 1, 1, 1)
            local odds = QUESTS.list[entry.key].odds
            for _, item in ipairs(QUESTS.items) do
                if odds[item.key] then
                    GameTooltip:AddLine(odds[item.key] .. "%  |cff" .. item.color .. item.name .. "|r")
                end
            end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", GameTooltip_Hide)
        rows[i] = row
    end

    local heading = window:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    heading:SetPoint("TOPLEFT", 16, -REWARDS_TOP)
    heading:SetText("Rewards")
    local lines = {}
    for n, item in ipairs(QUESTS.items) do
        local line = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        line:SetPoint("TOPLEFT", 40, -REWARDS_TOP - 22 - (n - 1) * LINE)
        line.icon = window:CreateTexture(nil, "ARTWORK")
        line.icon:SetSize(16, 16)
        line.icon:SetPoint("RIGHT", line, "LEFT", -4, 0)
        line.icon:SetTexture(item.texture)
        local r, g, b = tonumber(item.color:sub(1, 2), 16), tonumber(item.color:sub(3, 4), 16), tonumber(item.color:sub(5, 6), 16)
        line.icon:SetVertexColor(r / 255, g / 255, b / 255)
        line.item = item
        lines[n] = line
    end
    local total = window:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    total:SetPoint("TOPLEFT", 16, -REWARDS_TOP - 22 - #QUESTS.items * LINE - 6)

    local function SyncWindow()
        local state = State()
        if #state.active >= QUESTS.max then
            status:SetText("Your quest log is full (" .. QUESTS.max .. "/" .. QUESTS.max .. ").")
        elseif state.offered then
            status:SetText("|cffffd100Your companion has a quest for you: click it.|r")
        else
            status:SetText("Next quest from your companion in " .. Clock(state.wait) .. " of play.")
        end
        for i, row in ipairs(rows) do
            local entry = state.active[i]
            row.abandon:SetShown(entry ~= nil)
            row.progress:SetShown(entry ~= nil)
            if entry then
                row.name:SetText(Name(entry))
                row.progress:SetText(ProgressText(entry))
            else
                row.name:SetText("|cff808080Empty slot|r")
            end
        end
        for _, line in ipairs(lines) do
            local item, count = line.item, state.items[line.item.key] or 0
            line:SetText("|cff" .. item.color .. item.name .. "|r: " .. count
                .. "  |cffaaaaaa(+" .. item.bonus * 100 .. "% gains each)|r")
            line:SetAlpha(count > 0 and 1 or 0.5)
            line.icon:SetAlpha(count > 0 and 1 or 0.5)
        end
        total:SetText("Every gain: x" .. QUESTS.MultText())
    end
    window:SetScript("OnShow", SyncWindow)

    -- Scroll button left of the spells' lightning shield, shown from 5B.
    local button = CreateFrame("Button", nil, decor)
    button:SetSize(16, 16)
    button:SetFrameLevel(decor:GetFrameLevel() + 5)
    button:SetPoint("RIGHT", SPELLS.button, "LEFT", -4, 0)
    button:SetNormalTexture(QUESTS.icon)
    button:GetNormalTexture():SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button:Hide()
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Quests")
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)

    QUESTS.Toggle = function()
        window:SetShown(Unlocked("quests") and not window:IsShown())
    end
    button:SetScript("OnClick", QUESTS.Toggle)

    -- Called by Refresh, every second and on every change: the button, the "!", the open window.
    QUESTS.Sync = function()
        if not db then
            return
        end
        local unlocked = Unlocked("quests")
        local offering = unlocked and State().offered == true
        button:SetShown(unlocked)
        marker:SetShown(offering)
        if offering and not marker.anim:IsPlaying() then
            marker.anim:Play()
        elseif not offering then
            marker.anim:Stop()
        end
        if not unlocked then
            window:Hide()
        elseif window:IsShown() then
            SyncWindow()
        end
    end

    -- Every second, from 5B: the wait for the next offer runs down while the companion has none to
    -- give; once it is over and the log has room, the companion offers one, and keeps it until it
    -- is clicked. GetTime gives the seconds really gone since the last tick.
    local last = GetTime()
    C_Timer.NewTicker(1, function()
        local now = GetTime()
        local elapsed = now - last
        last = now
        if not db or not Unlocked("quests") then
            return
        end
        local state = State()
        if not state.offered then
            state.wait = math.max(0, state.wait - elapsed)
            if state.wait <= 0 and #state.active < QUESTS.max then
                state.offered = true
            end
        end
        QUESTS.Sync()
    end)
end

-- Slash commands ------------------------------------------------------------

local function PrintRewards()
    Print("virtual kills: " .. FormatKills(db.virtualKills) .. ". Rewards:")
    for _, reward in ipairs(REWARDS) do
        local unlocked = reward.kills <= db.virtualKills
        if unlocked or not reward.secret then
            local mark = unlocked and "|cff00ff00[x]|r " or "|cff999999[ ]|r "
            DEFAULT_CHAT_FRAME:AddMessage(mark .. FormatKills(reward.kills) .. ": " .. RewardText(reward))
        end
    end
end

-- /grume and /timbermaw; /grumedev and /timbermawdev for the development copy.
local SLASH_KEY = ADDON_NAME:upper()
_G["SLASH_" .. SLASH_KEY .. "1"] = SLASH
_G["SLASH_" .. SLASH_KEY .. "2"] = "/timbermaw" .. DEV_SUFFIX:lower()
SlashCmdList[SLASH_KEY] = function(input)
    local cmd, arg = strtrim(input or ""):lower():match("^(%S*)%s*(.-)$")
    if cmd == "" then
        SetShown(not frame:IsShown())
    elseif cmd == "cap" and CAPS[arg] then
        -- For the faction shown; what the addon saw is forgotten and its watch starts over.
        local state = killCap.State(db.faction)
        state.assumed, state.seen, state.gain = arg, nil, nil
        Print(FACTIONS[db.faction].title .. ": kills assumed to stop giving rep at " .. StandingName(CAPS[arg])
            .. ", until the addon sees where they stop.")
        Refresh()
    elseif DEV_MODE and cmd == "capseen" and (STANDING_KEYS[arg] or arg == "off") then
        -- Sets the kill cap seen for the faction shown, to test the window.
        killCap.State(db.faction).seen = STANDING_KEYS[arg]
        Refresh()
    elseif cmd == "diplo" then
        -- Not listed by the help: reads the Diplomat rank again and says whether the Legacy Tree
        -- could be read, to check the detection in game.
        diplomat.Update()
        local rank, read = diplomat.Rank()
        if read then
            Print("Diplomat rank " .. rank .. " (+" .. rank * 2 .. "% rep), read from your Legacy Tree.")
        else
            Print("The Legacy Tree cannot be read: no Diplomat bonus counted.")
        end
        Refresh()
    elseif cmd == "reset" then
        db.point, db.width, db.companion, db.companionAt = nil, nil, nil, nil
        PlaceFrame()
        PlaceCompanion()
        SetShown(true)
    elseif cmd == "rewards" then
        PrintRewards()
    elseif cmd == "options" then
        options.Toggle()
    elseif DEV_MODE and cmd == "shop" and arg == "reset" then
        -- Gives back every virtual kill spent and clears the levels bought, to test the shop again.
        db.spent, db.shop = 0, {}
        Print("shop reset: nothing bought, " .. FormatKills(SHOP.Balance()) .. " to spend.")
        Refresh()
    elseif DEV_MODE and cmd == "shop" and arg:match("^set ") then
        -- shop set <key> <level>: sets an item's level for free, ignoring milestones and prices.
        local key, level = arg:match("^set%s+(%S+)%s+(%d+)$")
        local item = key and SHOP.items[key]
        if not item then
            Print("usage: shop set <item key> <level>; keys: bait eye gold heavy thicc frenzy dense combo stack mega ultra giga giant giantcrush megaboss worldboss wall ready crush aq20 aq40 love tithe lucky fed associate best greeeed innervate")
        else
            db.shop[key] = math.min(tonumber(level), #item.prices)
            Print(item.name .. " set to level " .. db.shop[key] .. ": " .. item.Describe(SHOP.Value(key)) .. ".")
            Refresh()
        end
    elseif cmd == "shop" then
        if Unlocked("shop") then
            SHOP.Toggle()
        else
            Print("the shop unlocks at " .. FormatKills(REWARD_AT.shop) .. " virtual kills.")
        end
    elseif cmd == "spells" then
        if Unlocked("powers") then
            SPELLS.Toggle()
        else
            Print("spells unlock at " .. FormatKills(REWARD_AT.powers) .. " virtual kills.")
        end
    elseif cmd == "quests" then
        if Unlocked("quests") then
            QUESTS.Toggle()
        else
            Print("quests unlock at " .. FormatKills(REWARD_AT.quests) .. " virtual kills.")
        end
    elseif DEV_MODE and cmd == "quest" and (arg == "offer" or arg == "finish" or arg == "reset"
            or (arg:match("^sim%s+%d+$") and tonumber(arg:match("%d+")) > 0)) then
        -- offer: the companion offers a quest at the next tick (if the log has room); finish:
        -- every quest in the log is done now, each giving its reward; reset: no quest, no item;
        -- sim <n>: n random quests done at once, rewards kept and counted.
        if arg == "offer" then
            db.quests.wait = 0
            Print("the companion offers a quest within a second, if the log has room.")
        elseif arg == "reset" then
            QUESTS.Reset()
        elseif arg ~= "finish" then
            QUESTS.Simulate(math.min(tonumber(arg:match("%d+")), 100000))
        else
            for i = #(db.quests.active or {}), 1, -1 do
                QUESTS.Complete(i)
            end
        end
    elseif DEV_MODE and cmd == "mana" and tonumber(arg) then
        -- Sets the spells' mana, to test them.
        db.mana, db.manaTime = math.max(0, math.min(math.floor(tonumber(arg)), SPELLS.max)), 0
        Print("mana set to " .. db.mana .. ".")
        Refresh()
    elseif cmd == "pop" and (arg == "" or arg == "on" or arg == "off") then
        if arg == "" then
            options.SetPop(not db.pop)
        else
            options.SetPop(arg == "on")
        end
        Print("furbolgs " .. (db.pop and "pop up on the screen again." or "no longer pop up."))
    elseif cmd == "theme" and (arg == "off"
            or THEMES[arg] and (REWARD_AT[arg] or SHOP.Levels(SHOP.items[arg]) > 0)) then
        -- A shop theme of a milestone not reached yet is not named (the 1B one is the secret's).
        if arg == "off" then
            options.SetTheme(nil)
            Print("theme off.")
        elseif SHOP.ThemeOwned(arg) then
            options.SetTheme(arg)
            Print(arg .. " theme on.")
        elseif REWARD_AT[arg] then
            Print("the " .. arg .. " theme unlocks at " .. FormatKills(REWARD_AT[arg]) .. " virtual kills.")
        else
            Print("the " .. arg .. " theme is in the shop.")
        end
    elseif DEV_MODE and cmd == "fur" and (tonumber(arg) or arg == "off") then
        -- Session only: tries another furbolg NPC on the companion, to pick the shop's furs.
        companion.furTest = tonumber(arg)
        Refresh()
        Print("companion " .. (companion.furTest and ("as NPC " .. companion.furTest) or "fur back to the shop's") .. ".")
    elseif DEV_MODE and cmd == "preview" and (STANDING_KEYS[arg] or arg == "off") then
        previewStanding = STANDING_KEYS[arg]
        SetShown(true)
        Flash(true)
        Cheer()
    elseif DEV_MODE and cmd == "furbolg"
            and (arg == "" or arg == "golden" or arg == "swarm" or arg == "goldswarm" or arg == "giant") then
        SetShown(true)
        StartPop(arg ~= "" and arg or nil)
    elseif DEV_MODE and cmd == "idle" and IDLE_SCENES[arg] then
        SetShown(true)
        if companion:IsShown() then
            StartIdle(arg)
        end
    elseif DEV_MODE and cmd == "wander" then
        -- The companion walks to a new spot now, even before the wander is unlocked.
        SetShown(true)
        if companion:IsShown() and not companion.Wander() then
            Print("no spot on the screen for the companion to wander to.")
        end
    elseif DEV_MODE and cmd == "rush" and (arg == "" or (tonumber(arg) and tonumber(arg) > 0)) then
        -- Session only: the companion rushes from now on, even before the reward, at that speed
        -- (pixels per second); report the speed that feels right so it becomes the default.
        COMPANION.rush.forced = true
        if arg ~= "" then
            COMPANION.rush.speed = tonumber(arg)
        end
        Print("companion rush on, at " .. COMPANION.rush.speed .. " pixels per second.")
        SetShown(true)
    elseif DEV_MODE and cmd == "event" and EVENTS[(arg:match("^(%a+)"))] and not arg:match("^curse") then
        -- A golden event now, even before the reward; "<kind> cursed": with C'Thun's curse.
        local kind, cursed = arg:match("^(%a+)%s*(%a*)$")
        SetShown(true)
        if kind == "raid" and not companion:IsVisible() then
            Print("the raid needs the companion on the screen.")
        elseif kind then
            events.Play(kind, nil, nil, cursed == "cursed")
        end
    elseif DEV_MODE and cmd == "cthun" and arg:match("^%d+%s+[%d%.]+$") then
        -- Session only: C'Thun's portrait as that NPC at that portrait zoom (0 to 1); report the
        -- values that look right so they become the defaults.
        local npc, zoom = arg:match("^(%d+)%s+([%d%.]+)$")
        EVENTS.curse.cthun.npc, EVENTS.curse.cthun.zoom = tonumber(npc), tonumber(zoom)
        head.npc = nil -- ApplyRewards sets it again
        Refresh()
        Print("C'Thun portrait: NPC " .. npc .. ", zoom " .. zoom .. " (shows from tier 7 only).")
    elseif DEV_MODE and cmd == "bosssound" and arg:match("^%a+%s+%d+$") then
        -- Session only: a sound kit of the boss fight (a key of EVENTS.boss.sounds), played once;
        -- report the IDs that sound right so they become the defaults.
        local key, id = arg:match("^(%a+)%s+(%d+)$")
        if EVENTS.boss.sounds[key] then
            EVENTS.boss.sounds[key] = tonumber(id)
            local ok, played = pcall(PlaySound, tonumber(id))
            Print("boss " .. key .. " sound " .. id .. (ok and played and "." or ": nothing played."))
        end
    elseif DEV_MODE and cmd == "questsound" and arg:match("^%a+%s+%d+$") then
        -- Session only: a quest sound kit (accept, done, abandon), played once; report the IDs
        -- that sound right so they become the defaults.
        local key, id = arg:match("^(%a+)%s+(%d+)$")
        if QUESTS.sounds[key] then
            QUESTS.sounds[key] = tonumber(id)
            local ok, played = pcall(PlaySound, tonumber(id))
            Print("quest " .. key .. " sound " .. id .. (ok and played and "." or ": nothing played."))
        end
    elseif DEV_MODE and cmd == "flag" and arg:match("^%S+%s+%S+%s+%S+$") then
        -- Session only: the pole's foot (x, y from the model's center) and when it shows (seconds),
        -- then the flag scene plays; report the values that put it in its hand.
        local x, y, delay = arg:match("^(%S+)%s+(%S+)%s+(%S+)$")
        if tonumber(x) and tonumber(y) and tonumber(delay) then
            local set = COMPANION.flag
            set.x, set.y, set.delay = tonumber(x), tonumber(y), tonumber(delay)
            SetShown(true)
            if companion:IsShown() then
                StartIdle("flag")
                Print("flag at x " .. set.x .. ", y " .. set.y .. ", after " .. set.delay
                    .. " s, on animation " .. tostring(companion.anim) .. ".")
            end
        end
    elseif DEV_MODE and cmd == "tilt" and arg:match("^%S+%s+%S+$") then
        -- Session only: the drag's lean (COMPANION.drag.tilt, negative to lean the other way, and
        -- maxTilt in radians); report the values that feel right so they become the defaults.
        local tilt, max = arg:match("^(%S+)%s+(%S+)$")
        if tonumber(tilt) and tonumber(max) then
            local set = COMPANION.drag
            set.tilt, set.maxTilt = tonumber(tilt), tonumber(max)
            Print("drag tilt " .. set.tilt .. ", at most " .. set.maxTilt .. " radians"
                .. (companion.SetRoll and "." or ": this client has no SetRoll on models, no lean."))
        end
    elseif DEV_MODE and cmd == "anim" and tonumber(arg) then
        -- Plays one AnimationData ID on the companion for 10 seconds, as a scene (no idle scene
        -- cuts it), and says whether the model reports having it.
        SetShown(true)
        if companion:IsShown() then
            local id = math.floor(tonumber(arg))
            StopIdle()
            local scene = {}
            companion.scene = scene
            Pose(companion, COMPANION.facing, id)
            local ok, has = pcall(companion.HasAnimation, companion, id)
            Print("companion animation " .. id .. ": "
                .. (ok and (has and "the model has it" or "the model lacks it") or "the client cannot tell")
                .. ". Seated again in 10 seconds.")
            After(scene, 10, StopIdle)
        end
    elseif DEV_MODE and cmd == "fog"and tonumber(arg:match("^(%S+)%s") or "")
            and tonumber(arg:match("%s(%S+)$") or "") then
        -- Session only: report the values that look right so they become GOLD_FOG's defaults.
        GOLD_FOG.near, GOLD_FOG.far = tonumber(arg:match("^(%S+)%s")), tonumber(arg:match("%s(%S+)$"))
        Print("gold fog near " .. GOLD_FOG.near .. ", far " .. GOLD_FOG.far .. ".")
        SetShown(true)
        StartPop("golden")
    elseif DEV_MODE and cmd == "vkills" and tonumber(arg) and tonumber(arg) >= 0 then
        db.virtualKills = math.floor(tonumber(arg))
        Print("virtual kills set to " .. FormatKills(db.virtualKills) .. ".")
        Refresh()
    else
        -- The dev commands (preview, furbolg, idle, fog, vkills, shop reset, event...) are left out on purpose: the user wants
        -- only the player commands listed, even on the development machine.
        Print(SLASH .. " - show or hide the window")
        Print(SLASH .. " options - theme, furbolgs and which rewards show")
        Print(SLASH .. " cap honored|revered - where kills stop giving rep for the faction shown, until the addon sees it")
        Print(SLASH .. " rewards - your virtual kills and the rewards unlocked")
        Print(SLASH .. " shop - spend virtual kills on upgrades and cosmetics (from " .. FormatKills(REWARD_AT.shop) .. " virtual kills)")
        Print(SLASH .. " spells - cast spells with mana (from " .. FormatKills(REWARD_AT.powers) .. " virtual kills)")
        Print(SLASH .. " quests - your companion's quests and their rewards (from " .. FormatKills(REWARD_AT.quests) .. " virtual kills)")
        Print(SLASH .. " pop [on|off] - furbolgs popping up on the screen (virtual kills)")
        Print(SLASH .. " theme felwood|winterspring|off - window theme, once unlocked (more in the shop)")
        Print(SLASH .. " reset - move the window back to the center, default size, companion in its place")
    end
end
