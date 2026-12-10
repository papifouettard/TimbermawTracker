-- Companion quests (5B): the quests, their rewards (QUESTS) and the multiplier they give.

local ADDON_NAME, ns = ...
local TEXTURES, db, FormatKills = ns.TEXTURES, ns.db, ns.FormatKills
local EVENTS, SHOP, SPELLS = ns.EVENTS, ns.SHOP, ns.SPELLS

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
    -- Shop (the user's, 2026-12-08): Scribble (tier 5) adds `scribble` places to the log, Questie
    -- Installed (tier 6) makes the next offer come `questie` seconds sooner (QUESTS.Max, QUESTS.Delay).
    scribble = 2, questie = 60,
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
-- Quests the log holds, and seconds between two offers: Scribble and Questie Installed (shop).
function QUESTS.Max()
    return QUESTS.max + (SHOP.Value("scribble") > 0 and QUESTS.scribble or 0)
end
function QUESTS.Delay()
    return QUESTS.delay - (SHOP.Value("questie") > 0 and QUESTS.questie or 0)
end
do
    local items = SHOP.items
    items.scribble.text = "Your quest log holds " .. QUESTS.max + QUESTS.scribble .. " quests."
    items.scribble.Describe = function(v)
        return "quest log of " .. QUESTS.max + (v > 0 and QUESTS.scribble or 0)
    end
    items.questie.text = "Your companion offers a quest every " .. SPELLS.Minutes(QUESTS.delay - QUESTS.questie) .. "."
    items.questie.Describe = function(v)
        return "a quest every " .. SPELLS.Minutes(QUESTS.delay - (v > 0 and QUESTS.questie or 0))
    end
    local beefy = EVENTS.raid.beefy
    items.beefy.text = "Raiders take " .. beefy.hits .. " more clicks to kill; each one killed has "
        .. beefy.drop * 100 .. "% chance to drop a feather (odds of an " .. beefy.odds .. " quest)."
    items.beefy.Describe = function(v)
        return v == 0 and "raiders as they are"
            or ("raiders +" .. beefy.hits .. " clicks, " .. beefy.drop * 100 .. "% drop a feather")
    end
end

-- What the quest items owned multiply every gain by: the product of (1 + bonus) ^ count.
function QUESTS.Mult()
    local owned = ns.loaded and db.quests and db.quests.items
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

-- Shared with the other files of the addon.
ns.QUESTS = QUESTS
