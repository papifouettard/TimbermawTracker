-- Golden events: their values (EVENTS), read by the shop's items at load.

local ADDON_NAME, ns = ...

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
    -- Golden Tithe (10q): each runner caught also gives `tithe` of the balance (the user's 0.5%,
    -- 2026-12-08; 1% from 2026-12-06, the nth gave n x 0.2% until then). Chain of
    -- Love (10T tier, the user's, 2026-12-06): each runner x`love.factor` the one before, and
    -- `love.extra` more runners (x2.1 and 2 more at first, then x2.2 and 12 in all, then x2.4, x2.5, x3).
    chain = { count = 9, factor = 1.9, time = { 2, 5 }, gap = 0.6, tithe = 0.005, love = { factor = 3, extra = 3 } },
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
             -- Beefy Raiders (tier 6, the user's, 2026-12-08): raiders take `hits` more clicks, and
             -- each one killed drops a quest item `drop` of the time (2%, the user's after 1%),
             -- drawn by the `odds` of QUESTS.tiers (the user's pick).
             beefy = { hits = 2, drop = 0.02, odds = "easy" },
             -- T2.5 (tier 7, needs Crushing Blow, the user's, same day): Crushing Blow's radius x`radius`,
             -- and each raider a click touches (cleave included) dies at once `oneShot` of the time.
             t25 = { radius = 2, oneShot = 0.05 },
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
    -- back (the user's rule); killed, it is worth a raider and plays its own death, `raid.death`
    -- (sound kit 718, mSilithidWaspDeathA, the Vekniss Soldier's on Wowhead Forever), whatever
    -- the catch sound is (the Hell Bovine's covered it, the user's report of 2026-12-07).
    -- C'Thun (same date): from tier 7 his portrait (`npc`, `zoom`: 0 shows the whole model, the
    -- user found 1 too close on 2026-12-07; dev command `cthun <npc> <zoom>`) takes the Hell Bovine's place before the virtual kills line, `unlock`
    -- plays when the tier is reached, and every `every`th furbolg killed (catches, the companion's
    -- too, and raiders; not giant hits nor silithids) plays one of `wounds` instead of the usual
    -- sound. `kills` counts them, session only. `aura` and `fog`: the red of the cursed look.
    curse = {
        from = "tier7",
        odds = { boss = 3, chain = 4, raid = 5 },
        chain = { loss = 0.01, gain = 0.005 },
        boss = { loss = 0.02, gain = 0.005 },
        raid = { odds = 4, steal = 0.01, npc = 15229, death = 718 },
        aura = { 1, 0.1, 0.05 },
        fog = { r = 0.85, g = 0.05, b = 0.05, near = 0, far = 20 },
        -- cam: the window portrait's camera distance, a little farther than the client's 1 (the
        -- user, 2026-12-11: "zoom out a little"; the shell stays, unlike the raid boss's eye).
        cthun = { npc = 15727, zoom = 0, cam = 1.3, every = 20, kills = 0, wounds = {} }, -- files set below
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

-- Shared with the other files of the addon.
ns.EVENTS = EVENTS
