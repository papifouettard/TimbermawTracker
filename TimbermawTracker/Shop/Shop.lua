-- Upgrade shop: items, levels and prices (SHOP), and the rules that turn them into gains.

local ADDON_NAME, ns = ...
local TEXTURES, COMPANION, GOLDEN, SWARM = ns.TEXTURES, ns.COMPANION, ns.GOLDEN, ns.SWARM
local GIANT, EVENTS, db, FormatKills = ns.GIANT, ns.EVENTS, ns.db, ns.FormatKills

-- Shop (reward at 5000; items, levels and prices are the user's, 2026-12-03): virtual kills are
-- spent on upgrades with levels. db.virtualKills stays the lifetime total that unlocks rewards and
-- db.spent what was spent, so spending never locks a reward; the balance is their difference.
-- db.shop[key] is an item's level (nil = 0); values[1] is the value without it, values[n + 1] at
-- level n, prices[n] the price of level n. Describe(value) says what a value does. `text`, the
-- tooltip, is a string or a function(value) given the next level's value (SHOP.Text). The rules
-- follow this table (Value, Balance, Combo, Gain, Miss); Shop/ShopWindow.lua has the window (Next,
-- Buy, ShowCombo, Sync, Toggle). Unlocked, QUESTS, THEMES and REWARD_AT come from files loaded
-- after this one: the rules read them through ns when called.
-- Combo: from the `combo.from`th catch in a row, gains are multiplied; a normal furbolg getting
-- away breaks the row, a swarm runner getting away does not ("events do not break the combo").
-- unlocks[n]: the REWARDS key that must be reached before level n can be bought or is shown (an
-- item whose first level is locked is not listed at all). Levels past the shop's own come with
-- the 1M milestone (`upgrades`) and the 1B one (`secret`, so they stay hidden until then).
-- A chain (`combo.stacks`, `associate.chain`) is items each needing the one before: the value of
-- the last one bought holds (SHOP.Chain), so each item's values[1] is the one before's top value.
local SHOP = {
    combo = { from = 5, stacks = { "stack", "mega", "ultra", "giga", "ultimate" } },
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
          -- Level 3: 1T since 2026-12-06 (200B before, the user's). Level 4: 100s, tier 7 (the user's, 2026-12-08).
          prices = { 3000, 150000000, 1000000000000, 1e23 }, values = { 0, 1, 2, 3, 4 },
          unlocks = { nil, "upgrades", "secret", "tier7" },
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
        -- Swarmageddon (tier 7, 5S, the user's, 2026-12-08): SWARM.aggedon.
        { key = "aggedon", name = "Swarmageddon", text = "Each furbolg caught in a golden swarm is worth "
              .. SWARM.aggedon.share * 100 .. "% of your balance instead; golden swarms come "
              .. SWARM.aggedon.odds .. " times as rarely.",
          prices = { 5e24 }, values = { 0, 1 }, unlocks = { "tier7" },
          Describe = function(v) return v == 0 and "golden swarms as they are"
              or ("golden swarm catches " .. SWARM.aggedon.share * 100 .. "% of the balance, x"
                  .. SWARM.aggedon.odds .. " rarer") end },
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
        -- Ultimate Combo (tier 7, 200s, the user's "UltraCombo", 2026-12-08; named apart from Ultra).
        { key = "ultimate", name = "Ultimate Combo",
          prices = { 2e23 }, values = { 5, 6 }, requires = "giga", unlocks = { "tier7" },
          Describe = function(v) return "combo stacks up to " .. v .. " times" end },
        { key = "giant", name = "Giant Blow", text = function(v) return "Hits on a giant can reach " .. v .. "." end,
          prices = { 1500, 3000 }, values = { GIANT.maxHit, 15, 20 },
          Describe = function(v) return "up to " .. v .. " per hit" end },
        -- Giant Crush (1B tier, the user's): see GIANT.crush. Value: the level (0-2), the factor
        -- GIANT.crush.factors[level]. Level 2 (tier 6, 20Q): the user's "Giant Blow x1.15", 2026-12-08.
        { key = "giantcrush", name = "Giant Crush", text = function(v)
              return v == 1 and ("Giants stay " .. GIANT.crush.time .. " s longer; hits have no cap and grow x"
                  .. GIANT.crush.factors[1] .. " per click.")
                  or ("Giant hits grow x" .. GIANT.crush.factors[v] .. " per click.")
          end,
          prices = { 150000000000, 2e19 }, values = { 0, 1, 2 }, unlocks = { "secret", "tier6" }, -- 150B (500B at first, the user lowered it)
          Describe = function(v) return v == 0 and "giant hits capped"
              or ("giant hits uncapped, x" .. GIANT.crush.factors[v] .. " per click") end },
        -- Giant Burst (tier 7, 100s, the user's, 2026-12-08): GIANT.burst seconds more.
        { key = "giantburst", name = "Giant Burst", text = "Giants stay " .. GIANT.burst .. " s longer.",
          prices = { 1e23 }, values = { 0, 1 }, unlocks = { "tier7" },
          Describe = function(v) return v == 0 and "giants as they are" or ("giants +" .. GIANT.burst .. " s") end },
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
        -- Value: the blows blocked per fight. Level 2 (tier 6, 100Q): the user's "Improved Shield
        -- Wall", 2026-12-08.
        { key = "wall", name = "Shield Wall", text = function(v)
              return (v == 1 and "Once" or "Twice") .. " a boss fight, a blow that would break your World Boss series is blocked."
          end,
          prices = { 1e17, 1e20 }, values = { 0, 1, 2 }, requires = "worldboss", unlocks = { "tier5", "tier6" },
          Describe = function(v) return v == 0 and "no shield wall"
              or (v .. " missed shield" .. (v > 1 and "s" or "") .. " blocked per fight during a series") end },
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
        -- T2.5 (tier 7, 50s, needs Crushing Blow, the user's, 2026-12-08): EVENTS.raid.t25.
        { key = "t25", name = "T2.5", text = "Crushing Blow cleaves within "
              .. EVENTS.raid.crush.radius * EVENTS.raid.t25.radius .. " px; each raider a click touches dies at once "
              .. EVENTS.raid.t25.oneShot * 100 .. "% of the time.",
          prices = { 5e22 }, values = { 0, 1 }, requires = "crush", unlocks = { "tier7" },
          Describe = function(v)
              local set = EVENTS.raid
              return v == 0 and "no T2.5" or ("cleave " .. set.crush.radius * set.t25.radius .. " px, "
                  .. set.t25.oneShot * 100 .. "% one-shots")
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
        -- Beefy Raiders (tier 6, 5s, the user's, 2026-12-08): EVENTS.raid.beefy. Its drops are
        -- quest items, so its text is set after QUESTS.
        { key = "beefy", name = "Beefy Raiders",
          prices = { 5e21 }, values = { 0, 1 }, unlocks = { "tier6" } },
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
        -- Spell and quest items of tiers 5 to 7 (the user's, 2026-12-08); their texts are set after
        -- QUESTS, from SPELLS.shamelem / elder / decursive and QUESTS.scribble / questie.
        -- Shamelem (tier 5, 5Q): mana up to SPELLS.shamelem.max, spells fizzle SPELLS.shamelem.fail.
        { key = "shamelem", name = "Shamelem",
          prices = { 5e18 }, values = { 0, 1 }, unlocks = { "tier5" } },
        -- Call of the Elder (tier 6, 1s): on Ancestral Call, see SPELLS.elder.
        { key = "elder", name = "Call of the Elder",
          prices = { 1e21 }, values = { 0, 1 }, unlocks = { "tier6" } },
        -- Decursive (tier 7, 1S): mana from cursed events, and up to SPELLS.decursive.max.
        { key = "decursive", name = "Decursive",
          prices = { 1e24 }, values = { 0, 1 }, unlocks = { "tier7" } },
        -- Scribble (tier 5, 1Q): QUESTS.scribble more quests in the log.
        { key = "scribble", name = "Scribble",
          prices = { 1e18 }, values = { 0, 1 }, unlocks = { "tier5" } },
        -- Questie Installed (tier 6, 50Q): quests come QUESTS.questie seconds sooner.
        { key = "questie", name = "Questie Installed",
          prices = { 5e19 }, values = { 0, 1 }, unlocks = { "tier6" } },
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
        if key and not ns.Unlocked(key) then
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
    ns.QUESTS.Note("combo", SHOP.streak)
    local gain, mult = SHOP.Scale(base), ns.QUESTS.Mult()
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
    if not ns.THEMES[key] then
        return false
    end
    if ns.REWARD_AT[key] then
        return ns.Unlocked(key)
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

-- "Bank: 10T +1B", once the shop is unlocked; "" before.
function SHOP.BankLine()
    if not ns.Unlocked("shop") then
        return ""
    end
    local bank, change = SHOP.bank, ""
    if bank.delta ~= 0 then
        change = bank.delta > 0 and ("  |cff66ff66+" .. FormatKills(bank.delta) .. "|r")
            or ("  |cffff4033-" .. FormatKills(-bank.delta) .. "|r")
    end
    return "\nBank: |cffffd100" .. FormatKills(SHOP.Balance()) .. "|r" .. change
end

-- Shared with the other files of the addon.
ns.SHOP = SHOP
