-- Spells (500M): their values (SPELLS) and the rules other files read.

local ADDON_NAME, ns = ...
local SHOP, db = ns.SHOP, ns.db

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
    -- Shop items of tiers 5 to 7 (the user's, 2026-12-08). Shamelem: mana up to `max`, spells
    -- fizzle `fail` of the time. Decursive: up to `max` mana, and `mana` points for every cursed
    -- event (SPELLS.Max takes the higher of the two). Call of the Elder: each Ancestral Call cast
    -- plants one more Totem of Greed at a random spot `totem` of the time (several totems may stand
    -- at once and it never moves one already planted, the user's rule, 2026-12-08; see
    -- SPELLS.Totems), and gives back `refund` of its cost
    -- `refundOdds` of the time, fizzled or not (the user's 50%).
    shamelem = { max = 250, fail = 0.15 },
    decursive = { max = 300, mana = 15 },
    elder = { totem = 0.1, refund = 0.5, refundOdds = 0.5 },
    -- Icons are the assistant's picks among the game's own, unverified on this client.
    -- Costs of Ancestral Call and Wake the Giant swapped at the user's request, 2026-12-08 (30 / 60 before).
    list = {
        { key = "frenzy", name = "Companion Frenzy", cost = 120, icon = "Interface\\Icons\\Spell_Nature_SpiritWolf",
          text = "For 1 hour, your companion plays on its own: it catches every furbolg, golden ones too, anywhere on screen, twice as fast, and fights off raids and bosses." },
        { key = "call", name = "Ancestral Call", cost = 60, icon = "Interface\\Icons\\Spell_Nature_Reincarnation",
          text = "Choose the next golden event. Its rewards are doubled." },
        { key = "giant", name = "Wake the Giant", cost = 30, icon = "Interface\\Icons\\Spell_Nature_Earthquake",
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
-- The most mana the bar holds, and the odds a spell fizzles: Shamelem and Decursive (shop).
function SPELLS.Max()
    local max = SHOP.Value("shamelem") > 0 and SPELLS.shamelem.max or SPELLS.max
    return SHOP.Value("decursive") > 0 and math.max(max, SPELLS.decursive.max) or max
end
function SPELLS.Fail()
    return SHOP.Value("shamelem") > 0 and SPELLS.shamelem.fail or SPELLS.fail
end
do
    local items, set = SHOP.items, SPELLS
    items.shamelem.text = "Mana goes up to " .. set.shamelem.max .. "; spells fizzle " .. set.shamelem.fail * 100
        .. "% of the time instead of " .. set.fail * 100 .. "%."
    items.shamelem.Describe = function(v)
        return v == 0 and ("mana " .. set.max .. ", " .. set.fail * 100 .. "% fizzles")
            or ("mana " .. set.shamelem.max .. ", " .. set.shamelem.fail * 100 .. "% fizzles")
    end
    items.decursive.text = "Each cursed event gives you " .. set.decursive.mana .. " mana; mana goes up to "
        .. set.decursive.max .. "."
    items.decursive.Describe = function(v)
        return v == 0 and "no mana from curses"
            or ("+" .. set.decursive.mana .. " mana a cursed event, mana " .. set.decursive.max)
    end
    local call = set.list.call
    items.elder.text = "Each " .. call.name .. ": " .. set.elder.totem * 100 .. "% chance to plant one more Totem of Greed at a random spot, "
        .. set.elder.refundOdds * 100 .. "% chance to get " .. call.cost * set.elder.refund .. " mana back."
    items.elder.Describe = function(v)
        return v == 0 and (call.name .. " as it is")
            or (call.name .. ": " .. set.elder.totem * 100 .. "% free totem, " .. set.elder.refundOdds * 100 .. "% half refund")
    end
end

-- Companion Frenzy is in effect (see SPELLS).
function SPELLS.Frenzy()
    return ns.loaded and (db.spells.frenzy or 0) > 0
end

-- Every Totem of Greed standing ({ x, y, left } each): the player's own first (db.spells.totem, a
-- new cast moves it), then those Call of the Elder planted (db.spells.elder, never moved). Several
-- may stand at once since the shop's Call of the Elder (the user's rule, 2026-12-08).
function SPELLS.Totems()
    local state = ns.loaded and db.spells
    local list = {}
    if state and state.totem then
        list[1] = state.totem
    end
    for _, planted in ipairs(state and state.elder or {}) do
        list[#list + 1] = planted
    end
    return list
end

-- The Totem of Greed's multiplier for a gain at (x, y), from the screen's bottom left corner:
-- SPELLS.totem.factor for each totem standing within its radius, else 1. Totems stack: a gain
-- within reach of two is multiplied by the factor twice (the user's rule, 2026-12-08). The shop's
-- Totem of Greeeed raises both (SPELLS.totem.greeeed).
function SPELLS.Greed(x, y)
    local totems = SPELLS.Totems()
    if #totems == 0 then
        return 1
    end
    local set = SHOP.Value("greeeed") > 0 and SPELLS.totem.greeeed or SPELLS.totem
    local mult = 1
    for _, planted in ipairs(totems) do
        if (x - planted.x) ^ 2 + (y - planted.y) ^ 2 <= set.radius ^ 2 then
            mult = mult * set.factor
        end
    end
    return mult
end

-- Shared with the other files of the addon.
ns.SPELLS = SPELLS
