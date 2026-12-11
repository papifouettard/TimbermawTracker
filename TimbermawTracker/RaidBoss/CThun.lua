-- C'Thun, the raid boss of tier 9 (docs/raid-bosses.md, "C'Thun"; the user's fight, 2026-12-10).
-- He never strikes by himself: his eye beam and his tentacles' do, which the companion blocks when
-- dragged into them. Phase 1: the eye beam (bent, its path moving every few seconds) from 2 s after
-- he shows until the companion has blocked it 10 s in a row; the events start 10 s after it ends,
-- or 20 s after it started if it still runs then. Events: one at a time, 10 s apart, drawn at
-- random: claw tentacles (4 shields each, all around them, to click; each missed one costs a life
-- point; C'Thun then loses 200) or eye tentacles (10 clicks each, each channeling a beam of 2
-- damage; once all dead C'Thun loses 300). Phase 2 from 2000 life: the eye beam again, never
-- ending; the events go on meanwhile.

local ADDON_NAME, ns = ...
local RAIDBOSS, EVENTS, ANIM, TEXTURES = ns.RAIDBOSS, ns.EVENTS, ns.ANIM, ns.TEXTURES
local NewModel, Pose, ShowModel, SetGoldFog = ns.NewModel, ns.Pose, ns.ShowModel, ns.SetGoldFog
local raidBoss = ns.raidBoss
local layer, Float, Announce = raidBoss.layer, raidBoss.Float, raidBoss.Announce
local NewBeam, ShowBeam, RunBeam, RandomSpot = raidBoss.NewBeam, raidBoss.ShowBeam, raidBoss.RunBeam, raidBoss.RandomSpot
local CenterOf = ns.events.CenterOf
local GOLD, RED, PURPLE = raidBoss.GOLD, raidBoss.RED, raidBoss.PURPLE

local set = RAIDBOSS.bosses.cthun
local WOUND_FOG = { r = 1, g = 0.15, b = 0.1, near = 0, far = 6 }

-- Whether the model surely has that animation (HasAnimation, in pcall): nil when it cannot tell.
local function Has(model, anim)
    if not model.HasAnimation then
        return nil
    end
    local ok, has = pcall(model.HasAnimation, model, anim)
    return ok and has or false
end

-- The boss: his model centered on the screen, his life bar above it (R9 and the user's layout).
-- cthun.life, .phase (1 or 2), .alive (clicks count), .token (voids late timers of an older
-- fight), .eye (the eye beam: `beam` and its moving path), .eventsOn (the events have started),
-- .event (the event under way, nil between two), .fade (death fade).
local cthun = CreateFrame("Frame", nil, layer)
cthun:SetSize(set.size, set.size)
cthun:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
cthun:SetFrameLevel(layer:GetFrameLevel() + 2)
cthun:Hide()
cthun.token = 0

local model = NewModel(cthun, set.size)
model:SetAllPoints()
model.npc, model.display = set.npc, set.display
model:EnableMouse(true)
-- His model is larger than its frame and was cut at its edges (the user, 2026-12-11): the camera
-- stands `cam` times farther, so he shows whole and smaller (ApplyPose applies it).
if model.SetCamDistanceScale then
    model.camScale = set.cam
end

local bar = CreateFrame("StatusBar", nil, cthun)
bar:SetSize(set.size, 18)
bar:SetPoint("BOTTOM", cthun, "TOP", 0, 6)
bar:SetFrameLevel(model:GetFrameLevel() + 3)
bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
bar:SetStatusBarColor(0.75, 0.1, 0.1)
bar.bg = bar:CreateTexture(nil, "BACKGROUND")
bar.bg:SetAllPoints()
bar.bg:SetColorTexture(0, 0, 0, 0.7)
bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
bar.text:SetPoint("CENTER")

local function SyncLife()
    bar:SetMinMaxValues(0, set.life)
    bar:SetValue(cthun.life)
    bar.text:SetText(set.name .. ": " .. cthun.life .. " / " .. set.life)
end

-- fn after `delay` seconds, unless the fight ended or the boss died meanwhile.
local function Later(delay, fn)
    local token = cthun.token
    C_Timer.After(delay, function()
        if cthun.token == token and cthun.alive then
            fn()
        end
    end)
end

-- Where a beam leaves a model: its center.
local function Eye(region)
    return CenterOf(region)
end

-- Eye beam ---------------------------------------------------------------------------------------

-- eye.path: the beam's path now (`along`, `bend`, `guard`, see raidBoss.RunBeam); every `shift`
-- seconds (eye.clock) it glides to a new one (eye.from to eye.to, eye.t from 0 to 1), so the
-- companion has to follow it (the user's, 2026-12-11).
cthun.eye = { beam = NewBeam(set.eye.color, set.eye.segments) }

-- A random path: ending anywhere along the bar, bowed either way.
local function NewPath()
    local bend = set.eye.bend
    return { along = (math.random() * 2 - 1) * set.eye.along * RAIDBOSS.bar.width / 2,
             bend = (math.random(2) == 1 and 1 or -1) * (bend[1] + math.random() * (bend[2] - bend[1])) }
end

local StartEvent -- below

-- The events begin, once per fight.
local function EventsOn(delay)
    if not cthun.event and not cthun.eventsOn then
        cthun.eventsOn = true
        Later(delay, StartEvent)
    end
end

-- In phase 1, the events start `eye.events` seconds after the beam did if it still runs then
-- (the user, 2026-12-11), so a beam the player cannot hold does not stall the fight.
local function StartEye()
    local eye = cthun.eye
    eye.to, eye.clock = nil, set.eye.shift
    eye.path = NewPath()
    eye.path.guard = set.size / 2 -- no block on his own model
    ShowBeam(eye.beam, true)
    Announce(set.texts.eye, GOLD, 3)
    if cthun.phase == 1 then
        Later(set.eye.events, function() EventsOn(0) end)
    end
end

-- The eye beam's path moves on: a new one every `shift` seconds, reached in `glide` seconds.
local function MovePath(eye, elapsed)
    eye.clock = eye.clock - elapsed
    if eye.clock <= 0 then
        eye.clock = set.eye.shift
        eye.from, eye.to, eye.t = { along = eye.path.along, bend = eye.path.bend }, NewPath(), 0
    end
    if eye.to then
        eye.t = math.min(1, eye.t + elapsed / set.eye.glide)
        local s = eye.t * eye.t * (3 - 2 * eye.t) -- smoothstep
        eye.path.along = eye.from.along + (eye.to.along - eye.from.along) * s
        eye.path.bend = eye.from.bend + (eye.to.bend - eye.from.bend) * s
        if eye.t >= 1 then
            eye.to = nil
        end
    end
end

-- The companion held the eye beam long enough (phase 1 only: in phase 2 it never ends, the user,
-- 2026-12-11): it closes, and the events start `gap` seconds later if they have not yet.
local function CloseEye()
    ShowBeam(cthun.eye.beam, false)
    local x, y = Eye(cthun)
    Float("The eye closes!", x, y + 60, GOLD, true)
    EventsOn(set.gap)
end

-- Damage and wounds ------------------------------------------------------------------------------

local Die -- below

-- A hit animation, or a quick red tint when the model surely has none (the user's rule).
local function Wound()
    local sounds = set.sounds.wounds
    PlaySoundFile(sounds[math.random(#sounds)], "SFX")
    local anim
    for _, id in ipairs(set.wound.anims) do
        if Has(model, id) then
            anim = id
            break
        end
    end
    if anim then
        Pose(model, set.facing, ANIM.stand)
        Pose(model, set.facing, anim)
        Later(0.8, function() Pose(model, set.facing, ANIM.stand) end)
    else
        SetGoldFog(model, true, WOUND_FOG)
        local token = cthun.token
        C_Timer.After(set.wound.tint, function()
            if cthun.token == token then
                SetGoldFog(model, false)
            end
        end)
    end
end

-- C'Thun loses `amount` life points: one wound (sound and animation) when a multiple of
-- `wound.every` is crossed, phase 2 at `phase2`, death at none.
local function Hurt(amount)
    if not cthun.alive then
        return
    end
    local before = cthun.life
    cthun.life = math.max(0, before - amount)
    SyncLife()
    if cthun.life <= 0 then
        Die()
        return
    end
    if math.floor(before / set.wound.every) ~= math.floor(cthun.life / set.wound.every) then
        Wound()
    end
    if cthun.phase == 1 and cthun.life <= set.phase2 then
        cthun.phase = 2
        Announce(set.texts.phase2, RED, 3)
        if not cthun.eye.beam.on then
            StartEye()
        end
        EventsOn(set.gap)
    end
end

model:SetScript("OnMouseDown", function(_, button)
    if button == "LeftButton" then
        Hurt(1) -- one click, one life point, no multiplier (R8)
    end
end)

-- Adds: claw and eye tentacles -------------------------------------------------------------------

-- A tentacle model on the layer, from a pool per kind.
local function NewAdd(kind)
    local size = kind.size
    local add = CreateFrame("Frame", nil, layer)
    add:SetSize(size, size)
    add:SetFrameLevel(cthun:GetFrameLevel() + 6)
    add.model = NewModel(add, size)
    add.model:SetAllPoints()
    add.model.npc, add.model.display = kind.npc, kind.display
    add.size, add.kind = size, kind
    add:Hide()
    return add
end

local claws, eyes = {}, {}

-- Places `add` at a random spot clear of the boss and of the adds shown.
local function Place(add)
    local cx, cy = CenterOf(cthun)
    local avoid = { { x = cx, y = cy, room = set.size / 2 } }
    for _, list in ipairs({ claws, eyes }) do
        for _, other in ipairs(list) do
            if other:IsShown() and other ~= add then
                local ox, oy = CenterOf(other)
                avoid[#avoid + 1] = { x = ox, y = oy, room = other.size / 2 }
            end
        end
    end
    local reach = add.kind.reach -- claw tentacles: near the boss (the user, 2026-12-12)
    local x, y = RandomSpot(add.size, avoid, reach and { x = cx, y = cy, room = reach })
    add:ClearAllPoints()
    add:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
    add:Show()
    local spawn = set.sounds.spawn -- a short sound as it shows (the user, 2026-12-11)
    pcall(PlaySoundFile, spawn[math.random(#spawn)], "SFX")
    ShowModel(add.model, true)
    Pose(add.model, 0, ANIM.stand)
end

local function HideAdd(add)
    ShowModel(add.model, false)
    add:Hide()
    if add.beam then
        ShowBeam(add.beam, false)
    end
    if add.shield then
        add.shield:Hide()
    end
end

-- The event under way is over: C'Thun loses its worth, the next event comes `gap` seconds later.
local function EndEvent(worth)
    cthun.event = nil
    local x, y = Eye(cthun)
    Float("-" .. worth, x, y + 40, PURPLE, true)
    Hurt(worth)
    Later(set.gap, StartEvent)
end

-- Claw tentacles: `count` of them, one every `every` seconds; each shows `shields` (4) shields, around it,
-- one at a time, `show` seconds each, the next `next` (1-2) seconds after the start of the last.
-- A shield clicked is blocked; missed, the player loses `damage`. Over after the last shield.
local function NewClaw()
    local claw = NewAdd(set.claws)
    local shield = CreateFrame("Button", nil, claw)
    shield:SetSize(set.claws.button, set.claws.button)
    shield:SetClampedToScreen(true)
    shield:SetFrameLevel(claw.model:GetFrameLevel() + 3)
    shield:SetNormalTexture(EVENTS.boss.shield.icon)
    shield:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    shield:RegisterForClicks("LeftButtonDown")
    -- A bright yellow frame around it, pulsing, so it is seen at once (the user, 2026-12-11): the
    -- action buttons' glowing border, tinted, additive.
    local look = set.claws.frame
    local glow = shield:CreateTexture(nil, "OVERLAY")
    glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    glow:SetBlendMode("ADD")
    glow:SetVertexColor(look.color[1], look.color[2], look.color[3])
    glow:SetSize(set.claws.button * look.scale, set.claws.button * look.scale)
    glow:SetPoint("CENTER")
    shield:SetScript("OnUpdate", function()
        glow:SetAlpha(0.75 + 0.25 * math.sin(GetTime() * look.pulse * 2 * math.pi))
    end)
    shield:Hide()
    shield:SetScript("OnClick", function(self)
        if self.live then
            self.live = false
            self:Hide()
            PlaySound(EVENTS.boss.sounds.block, "SFX")
            local x, y = CenterOf(self)
            Float("Blocked!", x, y + 20, GOLD)
        end
    end)
    claw.shield = shield
    return claw
end

local function RunClaws()
    local event = { left = 0 } -- shields still to come or showing, all claws together
    cthun.event = event
    local function Done()
        event.left = event.left - 1
        if event.left <= 0 then
            for _, claw in ipairs(claws) do
                HideAdd(claw)
            end
            EndEvent(set.claws.worth)
        end
    end
    local function Shields(claw, count)
        if count <= 0 then
            HideAdd(claw)
            return
        end
        -- Each shield at a random place all around the tentacle, on a ring just outside its
        -- model (the user's, 2026-12-11), so the player has to look for it.
        local shield = claw.shield
        local angle, ring = math.random() * 2 * math.pi, (claw.size + set.claws.button) / 2
        shield:ClearAllPoints()
        shield:SetPoint("CENTER", claw, "CENTER", ring * math.cos(angle), ring * math.sin(angle))
        shield.live = true
        shield:Show()
        Later(set.claws.show, function()
            if shield.live then
                shield.live = false
                shield:Hide()
                local x, y = CenterOf(claw)
                Float("Missed!", x, y + 40, RED)
                raidBoss.HurtPlayer(set.claws.damage)
            end
            if not cthun.alive then
                return
            end
            Done()
        end)
        local low, high = set.claws.next[1], set.claws.next[2]
        Later(math.max(set.claws.show + 0.05, low + math.random() * (high - low)), function()
            Shields(claw, count - 1)
        end)
    end
    for i = 1, set.claws.count do
        local count = math.random(set.claws.shields[1], set.claws.shields[2])
        event.left = event.left + count
        Later((i - 1) * set.claws.every, function()
            claws[i] = claws[i] or NewClaw()
            Place(claws[i])
            Shields(claws[i], count)
        end)
    end
end

-- Eye tentacles: `count` of them, one every `every` seconds, each channeling a beam `channel`
-- seconds after it shows and dying after `hits` clicks. Over once all are dead.
local function NewEyeTentacle()
    local add = NewAdd(set.eyes)
    add.beam = NewBeam(set.eyes.color, nil, set.eyes.damage)
    add.model:EnableMouse(true)
    add.model:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" or not add.alive or not cthun.alive then
            return
        end
        add.hits = add.hits + 1
        local x, y = CenterOf(add)
        if add.hits < set.eyes.hits then
            Float(tostring(set.eyes.hits - add.hits), x, y + 30, GOLD)
            return
        end
        add.alive = false
        ShowBeam(add.beam, false)
        Float("Slain!", x, y + 30, GOLD, true)
        if Has(add.model, ANIM.death or 1) ~= false then
            Pose(add.model, 0, ANIM.death or 1)
        end
        Later(1.2, function() HideAdd(add) end)
        local event = cthun.event
        event.dead = event.dead + 1
        if event.dead >= set.eyes.count then
            EndEvent(set.eyes.worth)
        end
    end)
    return add
end

local function RunEyes()
    local event = { dead = 0 }
    cthun.event = event
    for i = 1, set.eyes.count do
        Later((i - 1) * set.eyes.every, function()
            local add = eyes[i] or NewEyeTentacle()
            eyes[i] = add
            add.alive, add.hits = true, 0
            Place(add)
            Later(set.eyes.channel, function()
                if add.alive then
                    ShowBeam(add.beam, true)
                end
            end)
        end)
    end
end

-- The next event, drawn at random (the user's "alternate at random").
function StartEvent()
    if cthun.event then
        return
    end
    if math.random(2) == 1 then
        RunClaws()
    else
        RunEyes()
    end
end

-- Every frame: the beams shown run (damage, blocks), the eye beam's wait goes down, the fade.
cthun:SetScript("OnUpdate", function(self, elapsed)
    if self.fade then
        local fade = self.fade
        fade.t = fade.t + elapsed
        model:SetAlpha(math.max(0, 1 - fade.t / set.death.fade))
        return
    end
    if not self.alive then
        return
    end
    local eye = self.eye
    if eye.beam.on then
        local x, y = Eye(self)
        MovePath(eye, elapsed)
        RunBeam(eye.beam, x, y, elapsed, eye.path)
        if self.phase == 1 and eye.beam.held >= set.eye.block then
            CloseEye()
        end
    end
    for _, add in ipairs(eyes) do
        if add.alive and add.beam.on then
            local x, y = Eye(add)
            RunBeam(add.beam, x, y, elapsed)
        end
    end
end)

-- Clears everything the fight shows, at once.
local function Clear()
    cthun.token = cthun.token + 1
    cthun.alive, cthun.event, cthun.eventsOn, cthun.fade = false, nil, false, nil
    ShowBeam(cthun.eye.beam, false)
    for _, list in ipairs({ claws, eyes }) do
        for _, add in ipairs(list) do
            add.alive = false
            HideAdd(add)
        end
    end
    SetGoldFog(model, false)
    ShowModel(model, false)
    cthun:Hide()
end

-- Death: his death sound, the death animation if the model has one then a slow fade, else the slow
-- fade alone (the user's rule); the victory once he is gone.
function Die()
    cthun.alive = false
    ShowBeam(cthun.eye.beam, false)
    for _, list in ipairs({ claws, eyes }) do
        for _, add in ipairs(list) do
            add.alive = false
            HideAdd(add)
        end
    end
    PlaySoundFile(set.sounds.death, "SFX")
    local token = cthun.token
    local hold = 0
    if Has(model, set.death.anim) then
        Pose(model, set.facing, set.death.anim)
        hold = set.death.hold
    end
    C_Timer.After(hold, function()
        if cthun.token == token then
            cthun.fade = { t = 0 }
        end
    end)
    C_Timer.After(hold + set.death.fade, function()
        if cthun.token == token then
            Clear()
            raidBoss.Win()
        end
    end)
end

-- The fight starts (raidBoss.StartFight): full life, phase 1, his voice, the eye beam 2 s later.
local function Start()
    Clear()
    cthun.token = cthun.token + 1
    cthun.life, cthun.phase, cthun.alive = set.life, 1, true
    SyncLife()
    model:SetAlpha(1)
    cthun:Show()
    ShowModel(model, true)
    Pose(model, set.facing, ANIM.stand)
    PlaySoundFile(set.sounds.come, "SFX")
    Later(set.eye.delay, StartEye)
end

raidBoss.fights.cthun = { Start = Start, Stop = Clear, Hurt = Hurt }

-- Dev command `raidboss size <px> <facing> <cam>`: his model's size, facing and camera distance
-- for the session; report the values that look right so they become the defaults.
function raidBoss.DevSize(size, facing, cam)
    set.size, set.facing, set.cam = size or set.size, facing or set.facing, cam or set.cam
    cthun:SetSize(set.size, set.size)
    bar:SetWidth(set.size)
    if model.SetCamDistanceScale then
        model.camScale = set.cam
    end
    Pose(model, set.facing, model.anim)
end
