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

-- Constants are grouped in tables by theme: a table is one local variable, and each file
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
    -- Level 4 (tier 7, the user's, 2026-12-08): x1.30 still, swarms 3 s longer.
    frenzy = { factors = { 1.2, 1.25, 1.3, 1.3 }, extra = { [0] = 0, 3, 6, 6, 9 } },
    dense = 2,          -- Dense Swarm (10q tier, 10Q): that many times SWARM.size furbolgs
    runTime = { 1, 3 },
    goldenOdds = 10,
    allGoldenOdds = 6,
    -- Swarmageddon (tier 7, the user's, 2026-12-08): all-golden swarms come `odds` times as rarely
    -- (the giant keeps its own odds) and each of their furbolgs caught is worth `share` of the
    -- balance INSTEAD of its value, with no multiplier, as a cursed chain's runner.
    aggedon = { odds = 2, share = 0.01 },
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
    -- after their test, 2026-12-06). `factors[level]`: level 2 (tier 6, the user's, 2026-12-08) x1.15.
    crush = { time = 5, factors = { 1.1, 1.15 } },
    burst = 5,                              -- Giant Burst (tier 7): seconds more, on top of Crush's
    hitTime = 0.5,                          -- seconds of a hit animation
    shadeIn = 2, shadeOut = 1.6,            -- seconds of the shadow effect when it comes and goes
    shade = { 0.22, 0.05, 0.32 },           -- fog and smoke color
    -- Smoke puffs (Smoke.tga, tools/make-sprites.ps1): how many, peak alpha behind and in front.
    smoke = { texture = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Smoke", puffs = 8, alpha = 0.85, frontAlpha = 0.5 },
    anims = { idle = { 25, 0 }, hit = { 9, 8, 10 }, come = { 55, 0 } },
}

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

local PARTICLES = 12

-- hidden: reward visuals (TOGGLES keys) and "fall" (theme particles) turned off in the options.
-- spent, shop: virtual kills spent and item levels bought in the shop (see SHOP).
-- looks: the cosmetic in use per `look` (an item key), but for themes, which use `theme`.
-- faction: the FACTIONS key shown; killCaps: per faction, the kill cap seen or assumed (killCap).
-- mana, manaTime, spells: the spells' mana, the seconds toward its next point, and the spells in
-- effect (frenzy: seconds left; totem: { x, y, left }, the player's own; elder: a list of
-- { x, y, left }, those Call of the Elder planted; focus: true), see SPELLS.
-- quests: active (the quest log: { key, progress, goal (earn only), seen (all only) }), items
-- (count owned by QUESTS.items key), wait (seconds of play before the next offer), offered (the
-- companion has a quest to give), see QUESTS.
-- peakKills: the highest lifetime total ever reached, which unlocks read (a raid boss defeat lowers
-- the total, never what is unlocked); badges: the raid bosses beaten, by RAIDBOSS key; portrait:
-- the portrait theme picked in the options (nil: the default, "none", or a key, PortraitTheme).
local DEFAULTS = { shown = true, virtualKills = 0, pop = true, hidden = {},
                   spent = 0, shop = {}, looks = {}, faction = "timbermaw", killCaps = {},
                   mana = 0, manaTime = 0, spells = {}, quests = {}, peakKills = 0, badges = {} }

local GetCount = (C_Item and C_Item.GetItemCount) or GetItemCount
local GetIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
local GetCVarBool = (C_CVar and C_CVar.GetCVarBool) or GetCVarBool
-- Saved variables: the tables the game saves are copied into these at ADDON_LOADED (see
-- TimbermawTracker.lua), so every file holds the same two tables from its load on.
local db, charDb = {}, {} -- account-wide settings, per-character kill total
ns.loaded = false -- true once the saved variables are in db and charDb (ADDON_LOADED)
local countedDeaths = {} -- GUIDs already counted this session: a death is seen by several units
local lastReps = {} -- last reputation seen, by FACTIONS key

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


local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffd100Timbermaw Tracker" .. (DEV_SUFFIX ~= "" and " " .. DEV_SUFFIX or "") .. ":|r " .. msg)
end


-- Options window, filled in by UI/Options.lua (window, Toggle, Sync, SetPop, SetTheme).
local options = {}

-- Shared with the other files of the addon.
ns.DEV_MODE, ns.DEV_SUFFIX, ns.SLASH, ns.FACTIONS = DEV_MODE, DEV_SUFFIX, SLASH, FACTIONS
ns.FACTION_KEYS, ns.THRESHOLDS, ns.EXALTED_MAX = FACTION_KEYS, THRESHOLDS, EXALTED_MAX
ns.CAPS, ns.STANDING_KEYS, ns.STANDING_FALLBACK = CAPS, STANDING_KEYS, STANDING_FALLBACK
ns.QUARTERMASTERS, ns.TOOLTIP_BORDER = QUARTERMASTERS, TOOLTIP_BORDER
ns.DIALOG_BORDER, ns.STYLES, ns.TEXTURES, ns.DRAGON = DIALOG_BORDER, STYLES, TEXTURES, DRAGON
ns.RUN, ns.ANIM, ns.COMPANION, ns.GOLDEN, ns.PAW = RUN, ANIM, COMPANION, GOLDEN, PAW
ns.SWARM, ns.GIANT, ns.SOUNDS, ns.SECRET, ns.BOVINE = SWARM, GIANT, SOUNDS, SECRET, BOVINE
ns.PARTICLES, ns.DEFAULTS, ns.GetCount, ns.GetIcon = PARTICLES, DEFAULTS, GetCount, GetIcon
ns.GetCVarBool, ns.db, ns.charDb, ns.countedDeaths = GetCVarBool, db, charDb, countedDeaths
ns.lastReps, ns.Format, ns.FormatKills, ns.Print = lastReps, Format, FormatKills, Print
ns.options = options
