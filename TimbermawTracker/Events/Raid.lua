-- Golden event: the raid on the companion.

local ADDON_NAME, ns = ...
local RUN, ANIM, COMPANION, EVENTS, SHOP = ns.RUN, ns.ANIM, ns.COMPANION, ns.EVENTS, ns.SHOP
local SPELLS, QUESTS, SOUNDS, db = ns.SPELLS, ns.QUESTS, ns.SOUNDS, ns.db
local FormatKills, frame, decor, NewModel = ns.FormatKills, ns.frame, ns.decor, ns.NewModel
local Pose, ShowModel, companion = ns.Pose, ns.ShowModel, ns.companion
local PlaceCompanion, PickAnim, StopIdle = ns.PlaceCompanion, ns.PickAnim, ns.StopIdle
local events, RunFacing, AddVirtualKills = ns.events, ns.RunFacing, ns.AddVirtualKills
local PlayCatchSound, After = ns.PlayCatchSound, ns.After
local GOLD, GREEN, RED, Float = events.GOLD, events.GREEN, events.RED, events.Float
local Lose, Finish, starters = events.Lose, events.Finish, events.starters
local CurseShare, GainText = events.CurseShare, ns.GainText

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
-- T2.5 (shop): every blow kills at once EVENTS.raid.t25.oneShot of the time. Beefy Raiders
-- (shop): a raider killed drops a quest item EVENTS.raid.beefy.drop of the time.
local function Damage(foe)
    foe.hp = foe.hp - 1
    if SHOP.Value("t25") > 0 and math.random() < set.t25.oneShot then
        foe.hp = 0
    end
    if foe.hp > 0 then
        Act(foe, set.anims.wound, 0.4)
        return
    end
    foe.state = "dead"
    FreeSlot(foe)
    foe:EnableMouse(false)
    Pose(foe, foe.facing, ANIM.death)
    if foe.silithid then
        PlaySound(EVENTS.curse.raid.death, "SFX")
    else
        PlayCatchSound(true)
    end
    local crush = SHOP.Value("crush") > 0
    local lucky = crush and math.random(set.crush.odds) == 1
        and (SHOP.Value("aq40") > 0 and set.aq40.lucky or set.crush.lucky) -- the crit's factor, or false
    -- AQ20: the nth kill of the raid x ramp^n.
    raid.kills = raid.kills + 1
    local ramp = SHOP.Value("aq20") > 0 and set.aq20.ramp ^ raid.kills or 1
    local amount = SHOP.Gain(set.worth * SHOP.Value("ready") * (crush and set.crush.factor or 1)
        * (lucky or 1) * AQ("worth") * ramp * events.boost
        * SPELLS.Greed(foe.x + RUN.size / 2, foe.y + RUN.size / 2))
    -- What it stole comes back as it was taken (Lose never took more than the balance). Not
    -- clamped to db.spent: a raid boss defeat may leave it below 0 (docs/raid-bosses.md, F2).
    local back = foe.stolen
    db.spent = db.spent - back
    -- A raid boss denying the gain shows "Denied"; what the raider stole still comes back, and
    -- says so.
    local kept = AddVirtualKills(amount)
    local text = kept > 0 and GainText(kept + back, amount)
        or back > 0 and "Denied, +" .. FormatKills(back) .. " back" or GainText(kept, amount)
    Float(text .. (lucky and " x" .. lucky .. "!" or ""),
        foe.x + RUN.size / 2, foe.y + RUN.size - 12, lucky and GOLD or GREEN)
    QUESTS.Note("raider")
    if SHOP.Value("beefy") > 0 and math.random() < set.beefy.drop then
        QUESTS.Drop(set.beefy.odds, "a raider")
    end
    C_Timer.After(1, function()
        if foe.state == "dead" then
            foe.state = nil
            ShowModel(foe, false)
        end
    end)
end

-- A click on a foe; with Crushing Blow it also hits every other living foe whose center is
-- within `crush.radius` of the cursor (x `t25.radius` with T2.5).
local function HitFoe(foe, button)
    if button ~= "LeftButton" or not Alive(foe) then
        return
    end
    if SHOP.Value("crush") > 0 then
        local x, y = GetCursorPosition()
        local scale = UIParent:GetEffectiveScale()
        x, y = x / scale, y / scale
        local radius = set.crush.radius * (SHOP.Value("t25") > 0 and set.t25.radius or 1)
        for _, other in ipairs(raid.foes) do
            if other ~= foe and Alive(other) and (other.x + RUN.size / 2 - x) ^ 2
                + (other.y + RUN.size / 2 - y) ^ 2 <= radius ^ 2 then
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
    foe.state, foe.pose, foe.busyUntil, foe.stolen = "come", nil, 0, 0
    foe.hp = set.hits + (SHOP.Value("beefy") > 0 and set.beefy.hits or 0)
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

-- events.Stop: the raid goes at once.
events.stops[#events.stops + 1] = function()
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
end

-- Companion Frenzy: the companion hits a raider standing by it every SPELLS.frenzy.strike seconds,
-- as a click would (no cleave), turning to it with a strike.
events.fights[#events.fights + 1] = function(now)
    if not raid.scene or now < (raid.strikeAt or 0) then
        return
    end
    local frenzy = SPELLS.frenzy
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
