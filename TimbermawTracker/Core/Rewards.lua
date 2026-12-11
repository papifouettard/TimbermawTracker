-- Milestones: titles (TITLES), rewards (REWARDS), themes, the shop tiers built at load, and what
-- is unlocked or shown.

local ADDON_NAME, ns = ...
local SLASH, TEXTURES, COMPANION, GOLDEN = ns.SLASH, ns.TEXTURES, ns.COMPANION, ns.GOLDEN
local SWARM, GIANT, EVENTS, SHOP, QUESTS = ns.SWARM, ns.GIANT, ns.EVENTS, ns.SHOP, ns.QUESTS
local db, FormatKills, RAIDBOSS = ns.db, ns.FormatKills, ns.RAIDBOSS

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
    { kills = 1e16, key = "tier5", text = "new shop upgrades: Pure Gold 1000, Combo x8, three more Well Fed levels, Dense Swarm, Shield Wall, Scribble, Shamelem, and for the golden events Golden Tithe and Lucky Find" },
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
        -- The tier's own items and levels (tiers 6 and 7 since 2026-12-08), in shop order.
        for _, item in ipairs(items) do
            if item ~= gold and item ~= fed and item ~= combo and not item.look then
                for level, unlock in pairs(item.unlocks or {}) do
                    if unlock == key then
                        text = text .. ", " .. item.name .. (level > 1 and " " .. level or "")
                        break
                    end
                end
            end
        end
        if key == EVENTS.tribute.from then
            text = text .. "; beware, a golden furbolg may now take a tribute of "
                .. EVENTS.tribute.share * 100 .. "% of your balance"
        end
        if key == EVENTS.curse.from then
            text = text .. ". C'Thun awakens: death is close, and golden events may be cursed"
        end
        table.insert(REWARDS, { kills = 10 * unit, key = key, text = text })
    end

    -- A tier with a raid boss warns of the fight (its threshold read once every tier is listed).
    for _, reward in ipairs(REWARDS) do
        local boss = reward.key and RAIDBOSS.byTier[reward.key]
        if boss then
            for _, fallback in ipairs(REWARDS) do
                if fallback.key == boss.defeat then
                    reward.text = reward.text .. ". RAID BOSS: " .. boss.name .. " guards this tier, beat him to open it"
                        .. " (lose, and your virtual kills fall back to " .. FormatKills(fallback.kills) .. ")"
                end
            end
        end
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

local REWARD_AT = {}
for _, reward in ipairs(REWARDS) do
    if reward.key then
        REWARD_AT[reward.key] = reward.kills
    end
end

-- A raid boss holds its tier back until its badge is won (docs/raid-bosses.md, R11), and every
-- milestone above it too: a player already past his tier when he came (R3) keeps none of them.
local function Holds(key)
    local at = key and REWARD_AT[key]
    if not at then
        return false
    end
    for _, boss in ipairs(RAIDBOSS.bosses) do
        if not db.badges[boss.key] and at >= REWARD_AT[boss.tier] then
            return true
        end
    end
    return false
end

-- Unlocks read the highest total ever reached, db.peakKills, not the lifetime total: a raid boss
-- defeat lowers the total, and nothing unlocked or bought is taken back (R13).
local function Unlocked(key)
    return db.peakKills >= REWARD_AT[key] and not Holds(key)
end

-- A milestone, titled or not, is reached (the same rule as Unlocked).
local function Reached(reward)
    return db.peakKills >= reward.kills and not Holds(reward.key)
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

-- Portrait themes, one at a time, picked in the options (db.portrait; the user's, 2026-12-10, a
-- dropdown replacing the Hell Bovine checkbox). The Hell Bovine (the secret's Diablo theme): cow
-- cries on catches, its portrait, the companion's voice. C'Thun (from the curse's tier): his
-- portrait, CThunDeathIsClose on reaching that tier and a wound every 20th furbolg. A theme not
-- picked plays nothing of its own. The curse itself and the raid boss fight do not depend on it.
-- db.portrait: nil follows the default, "none", or a key; the reward each key needs:
local PORTRAITS = { bovine = "secret", cthun = EVENTS.curse.from }

-- The portrait theme in use, or nil. Default (nothing picked yet): what showed before the
-- dropdown, C'Thun from his tier, else the Hell Bovine unless its old checkbox was unchecked.
local function PortraitTheme()
    local picked = db.portrait
    if picked == "none" then
        return nil
    elseif picked and PORTRAITS[picked] and Unlocked(PORTRAITS[picked]) then
        return picked
    elseif Unlocked(PORTRAITS.cthun) then
        return "cthun"
    elseif Unlocked(PORTRAITS.bovine) and not db.hidden.bovine then
        return "bovine"
    end
    return nil
end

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
        if reward.title and Reached(reward) and not db.hidden.title then
            current = reward
        end
    end
    return current
end

-- "Timbermaw WoodBender  Virtual kills: 37 (next reward at 50)", then the bank line.
local function VirtualLine()
    -- The first milestone not reached; a raid boss's tier already at hand waits for the fight.
    local nextReward
    for _, reward in ipairs(REWARDS) do
        if not Reached(reward) and not reward.secret then
            nextReward = reward
            break
        end
    end
    local current = TITLES.Current()
    local title = current and (TITLES.Text(current, GetTime()) .. "  ") or ""
    local goal = "all rewards unlocked"
    if nextReward and Holds(nextReward.key) and db.virtualKills >= nextReward.kills then
        goal = "beat " .. RAIDBOSS.byTier[nextReward.key].name .. " for the next reward"
    elseif nextReward then
        goal = "next reward at " .. FormatKills(nextReward.kills)
    end
    return string.format("%sVirtual kills: %s (%s)", title, FormatKills(db.virtualKills), goal) .. SHOP.BankLine()
end

-- Shared with the other files of the addon.
ns.TITLES, ns.REWARDS, ns.THEMES, ns.REWARD_AT = TITLES, REWARDS, THEMES, REWARD_AT
ns.Unlocked, ns.TOGGLES, ns.Shows, ns.RewardText = Unlocked, TOGGLES, Shows, RewardText
ns.VirtualLine, ns.Holds, ns.Reached, ns.PortraitTheme = VirtualLine, Holds, Reached, PortraitTheme
