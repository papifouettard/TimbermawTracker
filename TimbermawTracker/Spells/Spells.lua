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

-- Companion Frenzy is in effect (see SPELLS).
function SPELLS.Frenzy()
    return ns.loaded and (db.spells.frenzy or 0) > 0
end

-- The Totem of Greed's multiplier for a gain at (x, y), from the screen's bottom left corner:
-- SPELLS.totem.factor within its radius while it stands, else 1. The shop's Totem of Greeeed
-- raises both (SPELLS.totem.greeeed).
function SPELLS.Greed(x, y)
    local planted = ns.loaded and db.spells.totem
    local set = SPELLS.totem
    if planted and SHOP.Value("greeeed") > 0 then
        set = set.greeeed
    end
    if planted and (x - planted.x) ^ 2 + (y - planted.y) ^ 2 <= set.radius ^ 2 then
        return set.factor
    end
    return 1
end

-- Shared with the other files of the addon.
ns.SPELLS = SPELLS
