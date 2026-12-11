-- Raid bosses: their values (RAIDBOSS), read at load by the rewards (a boss's tier waits for its
-- badge). The rules are in docs/raid-bosses.md at the repository root (the user's, 2026-12-10).

local ADDON_NAME, ns = ...

-- A raid boss is a fight a shop tier sets off (`tier`, a REWARDS key): gains stop at that tier's
-- threshold until the boss is beaten, "Raid Boss Approaching" shows, and `approach` seconds later
-- the boss appears. Victory gives its badge, which the tier also needs to be unlocked; defeat sets
-- the lifetime total back to the threshold of `defeat` (another REWARDS key), the bank untouched.
-- The player has `player.life` life points; every damage flashes the screen red (`flash`). Their
-- life bar sits centered at the bottom of the screen, `bar.y` pixels up, above the action bar of a
-- player with no UI addon (the user's, 2026-12-10; the height is the assistant's guess, unverified).
-- Numbers marked "user" are the user's, the rest the assistant's.
local RAIDBOSS = {
    approach = 2, -- user
    player = { life = 25 }, -- user
    flash = { alpha = 0.35, time = 0.5 },
    bar = { width = 320, height = 20, y = 112 },
    -- A boss's beam on the player: while not blocked, `damage` every `tick` seconds (user). The
    -- companion blocks it when it stands on the ray, but not within `safe` pixels of the player's
    -- life bar (user's yes, 2026-12-10), so it cannot block every beam at once there.
    -- Its look (smoother, user, 2026-12-11): a `width` core in a `halo` wide glow of `haloAlpha`,
    -- both breathing slowly (`pulse` per second) instead of flickering. Smoother again (user, same day):
    -- a wider fainter halo, a slower breath (was 18, 0.3, 2.5).
    beam = { tick = 3, damage = 1, safe = 100, width = 6, halo = 24, haloAlpha = 0.25, pulse = 0.8 },
    -- In order of tier. C'Thun (the user's, 2026-12-10): see the sheet in docs/raid-bosses.md.
    bosses = {
        {
            key = "cthun", name = "C'Thun", tier = "tier9", defeat = "tier7", -- user
            -- Model: NPC 15589, Eye of C'Thun (2026-12-11). NPC 15727 (C'Thun, the user's first pick)
            -- is his holed shell, cut by its frame, which the user found "holed"; it has only Birth,
            -- DressingRoom and Stand, while the eye has CombatWound, CombatCritical and Death too
            -- (Wowhead Forever's model viewer). Life: user.
            -- facing: at 0 the eye looked to the left of the screen (the user, 2026-12-11), so a quarter
            -- turn toward the player (radians, counterclockwise seen from above; if it now looks right,
            -- -1.57 is the other way; `raidboss size <px> <facing> <cam>` to tune).
            -- display: its creature display id (Wowhead Forever), loaded instead of the NPC: needs no
            -- creature cache, which left the eye empty after a game start (2026-12-12).
            npc = 15589, display = 15556, size = 340, facing = 1.57, life = 5000,
            -- Camera distance (SetCamDistanceScale), larger = smaller in the same frame: 1.8 for the
            -- shell (at 2.6 it did not show at all); 1.5 for the eye, its size in a 340 px frame kept by
            -- the user in game (2026-12-12). `raidboss size <px> <facing> <cam>` tries others.
            cam = 1.5,
            badge = { name = "Eye of C'Thun", icon = "Interface\\Icons\\Spell_Shadow_EvilEye" }, -- user's green eye
            -- The three Ahn'Qiraj interior tracks by FileDataID (sound kit 361513 on Wowhead
            -- Forever), in order then again from the first, whatever the phase (user). The game
            -- tells nothing when a music ends: `lengths` (seconds, measured on the user's copies)
            -- start the next one.
            music = { files = { 53265, 53266, 53267 }, lengths = { 52.0, 81.4, 67.3 } },
            -- Each `every` life points lost (user): a wound sound (files set below) and a hit
            -- animation (`anims` by preference: CombatWound 9, StandWound 8), or, if the model has
            -- none, a red tint for `tint` seconds (user's fallback).
            wound = { every = 50, anims = { 9, 8 }, tint = 0.2 },
            -- Death: AnimationData 1 if the model has it, held `hold` seconds, then a fade of `fade`
            -- seconds; with no death animation, the fade alone (user's fallback).
            death = { anim = 1, hold = 2.5, fade = 3 },
            -- Eye beam (user): starts `delay` seconds after he shows; in phase 1 ends once the
            -- companion has blocked it `block` seconds in a row, and the events start `events`
            -- seconds after it started if it still runs then; in phase 2 it never ends (both the
            -- user's, 2026-12-11; until then a new one came 25 s after each one ended).
            -- The beam bends and hits the player's life bar at changing places (user, 2026-12-11), so
            -- the companion cannot stay put: every `shift` seconds it glides in `glide` seconds to a
            -- new path, ending `along` (a share of the bar's half width, at random either side) from
            -- the bar's center and bowed `bend` pixels (at random either side) at its middle; it is
            -- drawn as `segments` lines. Shift, glide and the ranges are the assistant's.
            -- Smoother (user, 2026-12-11, asked twice): 48 segments (16, then 32) and a glide as long as
            -- the shift (1.5 s, then 2.5 s), so the path never stops moving.
            eye = { delay = 2, block = 10, events = 20, color = { 0.55, 1, 0.3 },
                    shift = 5, glide = 5, along = 0.9, bend = { 60, 260 }, segments = 48 },
            phase2 = 2000, -- user: phase 2 at this much life left
            gap = 10,      -- user: seconds between the end of an event and the next one
            -- Event 1 (user): `count` claw tentacles, one every `every` seconds, each setting off
            -- `shields` shields one at a time (4 each since 2026-12-11, was 2 to 4), each at a random
            -- place all around it (user, 2026-12-11; was above it), shown `show` seconds, `next`
            -- seconds apart start to start; a missed shield hurts the player for `damage`. Then
            -- C'Thun loses `worth`. Size 156 since 2026-12-11 (130 + 20%, the user: hard to see).
            -- Each shield sits in a bright, pulsing yellow `frame` (the user, 2026-12-11), `scale`
            -- times the button's size.
            -- `reach`: each shows with its center within that many pixels of the boss's center, never on
            -- him (the user, 2026-12-12; until then anywhere on the screen).
            claws = { npc = 15725, display = 15789, size = 156, reach = 600, count = 3, every = 5, shields = { 4, 4 }, show = 1, next = { 1, 2 },
                      damage = 1, worth = 200, button = 44,
                      frame = { scale = 1.7, color = { 1, 0.9, 0.15 }, pulse = 3 } },
            -- Event 2 (user): `count` eye tentacles, one every `every` seconds, each channeling a beam
            -- of `damage` (every RAIDBOSS.beam.tick seconds) `channel` seconds after it shows and dying
            -- after `hits` clicks. Once all are dead, C'Thun loses `worth`. The user's changes of
            -- 2026-12-11: hits 5, then 8, then 10; worth 400 then 300; damage 1 then 2.
            eyes = { npc = 15726, display = 15788, size = 110, count = 5, every = 2, channel = 1, hits = 10, worth = 300,
                     damage = 2, color = { 0.75, 0.35, 1 } },
        },
    },
}
-- Sound files, in the addon folder (outside the table, which the economy simulation reads: it
-- cannot evaluate ADDON_NAME). C'Thun's are the user's files.
do
    local dir = "Interface\\AddOns\\" .. ADDON_NAME .. "\\"
    local cthun = RAIDBOSS.bosses[1]
    cthun.sounds = {
        come = dir .. "CThunDeathIsClose.ogg", death = dir .. "CThunDeath.ogg",
        wounds = { dir .. "CThunWoundA.ogg", dir .. "CThunWoundB.ogg", dir .. "CThunWoundC.ogg" },
        -- A tentacle showing (the user, 2026-12-11): the claw tentacle's own wet sounds in the game
        -- (mSlimeWoundA, B, C by FileDataID, its sound kit 274169 on Wowhead Forever), one at random.
        spawn = { 560703, 560698, 560701 },
    }
    -- The assistant's texts: the victory at the user's request, the defeat approved by the user
    -- (2026-12-10), the two hints the assistant's own.
    cthun.texts = {
        victory = "C'Thun is slain! The Old God's eye closes at last, and the sands of Ahn'Qiraj fall silent. "
            .. "Your furbolgs will sing of this for ages.",
        defeat = "C'Thun's gaze consumes you. Death is close... and he will be waiting.",
        eye = "C'Thun's eye fixes on you! Drag your companion into the beam.",
        phase2 = "C'Thun weakens... and his eye opens again!",
    }
end
-- Also indexed by key and by tier.
RAIDBOSS.byTier = {}
for _, boss in ipairs(RAIDBOSS.bosses) do
    RAIDBOSS.bosses[boss.key] = boss
    RAIDBOSS.byTier[boss.tier] = boss
end

-- Shared with the other files of the addon.
ns.RAIDBOSS = RAIDBOSS
