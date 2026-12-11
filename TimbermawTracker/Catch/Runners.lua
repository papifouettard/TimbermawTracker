-- Runs: furbolgs popping up and running across the screen, and catching them.

local ADDON_NAME, ns = ...
local RUN, ANIM, GOLDEN, PAW, SWARM = ns.RUN, ns.ANIM, ns.GOLDEN, ns.PAW, ns.SWARM
local EVENTS, SHOP, SPELLS, QUESTS, SOUNDS = ns.EVENTS, ns.SHOP, ns.SPELLS, ns.QUESTS, ns.SOUNDS
local SECRET, REWARDS, db, FormatKills = ns.SECRET, ns.REWARDS, ns.db, ns.FormatKills
local Print, Unlocked, Shows, RewardText = ns.Print, ns.Unlocked, ns.Shows, ns.RewardText
local Holds, PortraitTheme = ns.Holds, ns.PortraitTheme
local frame, AddFade, decor, Pose, ShowModel = ns.frame, ns.AddFade, ns.decor, ns.Pose, ns.ShowModel
local NewRunnerModel, SetGoldenRunner, paws = ns.NewRunnerModel, ns.SetGoldenRunner, ns.paws
local Flash, Refresh = ns.Flash, ns.Refresh

-- Runs: now and then a furbolg pops up somewhere on the screen and runs a stretch. From the swarm
-- reward, about one pop in SWARM.odds is a swarm instead. The next pop is scheduled once no
-- furbolg is left on the screen. `/grume pop off` (db.pop) stops scheduling them. ---------------

-- runner models; runner.run is its current run, nil when it is free. runners.swarm: the swarm
-- still popping furbolgs; runners.timer: the timer of the next pop.
local runners = {}
local giant = {}      -- giant furbolg (reward): its model, state and functions, filled in Giant.lua
local events = {}     -- golden events (reward): `active` while one plays; Events/Events.lua
-- Raid bosses: filled in RaidBoss/RaidBoss.lua. Until then (at load) nothing blocks the clicker.
local raidBoss = { Blocks = function() return false end, Cap = function(amount) return amount end,
                   Sync = function() end }

-- A pop is pending or in progress, or a raid boss pauses the clicker (approaching, fighting or
-- waiting for the player, docs/raid-bosses.md R4 and R6).
local function Busy()
    if runners.timer or runners.swarm or giant.active or events.active or raidBoss.Blocks() then
        return true
    end
    for _, runner in ipairs(runners) do
        if runner.run then
            return true
        end
    end
    return false
end

local function ScheduleRun()
    if runners.timer then
        runners.timer:Cancel()
        runners.timer = nil
    end
    if not db.pop or raidBoss.Blocks() then
        return
    end
    local delay = math.random(RUN.delay[1], RUN.delay[2]) * SHOP.Value("bait")
    runners.timer = C_Timer.NewTimer(delay, function()
        runners.timer = nil
        ns.StartPop() -- in Swarm.lua, loaded after this file
    end)
end

local function HideRunner(runner)
    runner.run = nil
    runner:Hide()
    SetGoldenRunner(runner, false)
end

local function EndRun(runner)
    HideRunner(runner)
    if frame:IsShown() and not Busy() then
        ScheduleRun()
    end
end

-- The window was hidden or pops were switched off: no furbolg runs.
local function StopRuns()
    if runners.timer then
        runners.timer:Cancel()
        runners.timer = nil
    end
    runners.swarm = nil
    for _, runner in ipairs(runners) do
        HideRunner(runner)
    end
    giant.Stop()
    events.Stop()
end

-- Model facing for a run toward (dx, dy) on the screen: RUN.facingRight to the right, its opposite
-- to the left, toward the player (0) going down and away going up.
local function RunFacing(dx, dy)
    return math.atan2(dx, -dy) * RUN.facingRight / (math.pi / 2)
end

-- run.x and run.y are the runner's bottom left corner, from the bottom left of the screen. The
-- runner stays a child of the window (hidden with it, same scale), only its anchor is UIParent.
local function PlaceRunner(runner)
    runner:ClearAllPoints()
    runner:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", runner.run.x, runner.run.y)
end

local function DropPaw(run)
    paws.index = paws.index % PAW.pool + 1
    local paw = paws[paws.index]
    if not paw then
        paw = decor:CreateTexture(nil, "BACKGROUND")
        paw:SetTexture(PAW.texture)
        paw:SetSize(10, 10)
        paw.fade = paw:CreateAnimationGroup()
        AddFade(paw.fade, 0.8, 0, 2.5, 1)
        paw.fade:SetScript("OnFinished", function() paw:Hide() end)
        paws[paws.index] = paw
    end
    -- The shop's paw colors behind every furbolg, golden ones too (the user's wish, 2026-12-04);
    -- without them, gold behind a golden furbolg and brown behind the others.
    local look = SHOP.Look("paws")
    if look and look.rainbow then
        paw:SetVertexColor(SHOP.Hue(paws.index * 0.06))
    elseif look then
        paw:SetVertexColor(unpack(look.color))
    elseif run.golden then
        paw:SetVertexColor(1, 0.8, 0.2)
    else
        paw:SetVertexColor(0.55, 0.4, 0.25)
    end
    -- Toes point up in the texture: turn them toward the running direction, alternate the feet on
    -- either side of the path.
    local angle = math.atan2(run.vy, run.speed)
    local side = paws.index % 2 == 0 and 3 or -3
    paw:SetRotation(angle - math.pi / 2)
    paw:ClearAllPoints()
    paw:SetPoint("CENTER", UIParent, "BOTTOMLEFT", run.x + RUN.size / 2 - math.sin(angle) * side,
        run.y + 6 + math.cos(angle) * side)
    paw:Show()
    paw.fade:Stop()
    paw.fade:Play()
end

-- Catch burst (shop cosmetic): the bits of the burst in use fly out of a caught furbolg's center
-- (x, y from the screen's bottom left, like the "+1"), turning and fading. A pool of textures on a
-- layer above the runners, reused oldest first.
do
    local layer = CreateFrame("Frame", nil, frame)
    layer:SetAllPoints()
    layer:SetFrameLevel(decor:GetFrameLevel() + 6)
    local pool, index, POOL, TIME = {}, 0, 80, 0.9

    function SHOP.Burst(x, y)
        local look = SHOP.Look("burst")
        if not look then
            return
        end
        for n = 1, look.count do
            index = index % POOL + 1
            local bit = pool[index]
            if not bit then
                bit = layer:CreateTexture(nil, "OVERLAY")
                bit.anim = bit:CreateAnimationGroup()
                bit.move = bit.anim:CreateAnimation("Translation")
                bit.move:SetDuration(TIME)
                bit.move:SetOrder(1)
                bit.move:SetSmoothing("OUT")
                bit.turn = bit.anim:CreateAnimation("Rotation")
                bit.turn:SetDuration(TIME)
                bit.turn:SetOrder(1)
                AddFade(bit.anim, 1, 0, TIME, 1)
                bit.anim:SetScript("OnFinished", function() bit:Hide() end)
                pool[index] = bit
            end
            bit:SetTexture(look.texture)
            bit:SetVertexColor(unpack(look.colors[math.random(#look.colors)]))
            local size = math.random(look.size[1], look.size[2])
            bit:SetSize(size, size)
            -- Spread evenly around the circle, with some randomness, 28 to 54 pixels away.
            local angle, distance = (n + math.random()) / look.count * 2 * math.pi, 28 + math.random() * 26
            bit.move:SetOffset(math.cos(angle) * distance, math.sin(angle) * distance)
            bit.turn:SetDegrees((math.random() - 0.5) * 360)
            bit:ClearAllPoints()
            bit:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
            bit.anim:Stop()
            bit:Show()
            bit.anim:Play()
        end
    end
end

local function RunnerUpdate(runner, elapsed)
    local run = runner.run
    if not run or run.caught then
        return
    end
    run.t = run.t + elapsed
    run.x = run.x + run.speed * elapsed
    run.y = run.y + run.vy * elapsed
    if run.t >= run.duration then
        -- Gone first, so an error in what follows cannot leave it frozen on the screen.
        EndRun(runner)
        if not run.event then
            SHOP.Miss()
        end
        if run.onEscape then
            run.onEscape()
        end
        return
    end
    PlaceRunner(runner)
    if Shows("paws") and (run.x - run.pawX) ^ 2 + (run.y - run.pawY) ^ 2 >= PAW.step ^ 2 then
        run.pawX, run.pawY = run.x, run.y
        DropPaw(run)
    end
end

-- A golden furbolg adds several kills at once, so a milestone counts as reached when crossed.
-- dev: the dev command `vkills`, whose kills are not earned, so no quest counts them.
-- A raid boss caps the gain at its tier's threshold, the rest lost, and denies every gain while it
-- comes, fights or waits (raidBoss.Cap, docs/raid-bosses.md R1 and R2). Milestones are announced
-- when the peak (db.peakKills) crosses them, so after a raid boss defeat they are not announced
-- again; a raid boss's tier is announced when he is beaten. Returns what was added.
local function AddVirtualKills(amount, dev)
    local kept, capAt = raidBoss.Cap(amount)
    if kept <= 0 then
        return 0
    end
    local before = db.peakKills
    db.virtualKills = capAt or db.virtualKills + kept -- exactly the threshold when capped
    db.peakKills = math.max(before, db.virtualKills)
    for _, reward in ipairs(REWARDS) do
        if before < reward.kills and reward.kills <= db.peakKills and not Holds(reward.key) then
            Print((reward.secret and "|cffff8000secret|r reward" or "reward") .. " unlocked at "
                .. FormatKills(reward.kills) .. " virtual kills: " .. RewardText(reward) .. "!")
            Flash(false)
            if reward.key == "secret" then
                PlaySoundFile(SECRET.unlock, "SFX")
            elseif reward.key == EVENTS.curse.from and PortraitTheme() == "cthun" then
                PlaySoundFile(EVENTS.curse.cthun.unlock, "SFX")
            end
        end
    end
    if not dev then
        QUESTS.Note("earn", kept)
    end
    Refresh()
    if capAt then
        raidBoss.Approach()
    end
    return kept
end

-- The rising text of a gain: "+N", or "Denied" when a raid boss let none of it through.
local function GainText(kept, amount, prefix)
    if kept <= 0 and amount > 0 then
        return "Denied"
    end
    return (prefix or "+") .. FormatKills(kept)
end

-- Sound of a catch or a hit: a Diablo cow with the Hell Bovine portrait theme, the furbolg cry
-- from the sounds reward, a coin before. kill: a furbolg killed (not a giant hit nor a silithid):
-- with the C'Thun portrait theme every EVENTS.curse.cthun.every-th one plays a C'Thun wound instead.
local function PlayCatchSound(kill)
    local cthun, theme = EVENTS.curse.cthun, PortraitTheme()
    if kill and theme == "cthun" then
        cthun.kills = cthun.kills + 1
        if cthun.kills % cthun.every == 0 and PlaySoundFile(cthun.wounds[math.random(#cthun.wounds)], "SFX") then
            return
        end
    end
    if theme == "bovine" and PlaySoundFile(SECRET.sounds[math.random(#SECRET.sounds)], "SFX") then
        return
    end
    PlaySound(Unlocked("sounds") and SOUNDS.cry or SOUNDS.catch)
end

-- A click kills the furbolg: it plays its death, the "+1" (or "+10") rises, then it vanishes.
-- The "+1" and the burst are placed on the screen, not on the runner, which may run again soon.
-- run.value, when set (golden chain), is its worth. byCompanion: caught by the companion's rush,
-- which never sets off a golden event but during Companion Frenzy (the spell's "plays on its own");
-- a runner of a swarm or an event never does. The Totem of Greed multiplies a catch within reach.
local function CatchRunner(runner, button, byCompanion)
    local caught = runner.run
    if button ~= "LeftButton" or not caught or caught.caught then
        return
    end
    caught.caught = true
    runner:EnableMouse(false)
    -- Its end is scheduled first: an error in the gain or the golden event below must not leave
    -- the caught furbolg (and its golden glow) on the screen for good.
    C_Timer.After(1, function()
        if runner.run == caught then
            EndRun(runner)
        end
    end)
    Pose(runner, runner.facing, ANIM.death)
    PlayCatchSound(true)
    local centerX, top = caught.x + RUN.size / 2, caught.y + RUN.size
    local catchText = runner.catchText
    catchText:ClearAllPoints()
    catchText:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", centerX, top - 12)
    local base = caught.value or (caught.golden and SHOP.Value("gold")) or 1
    if caught.swarm then
        -- Swarm Frenzy: the nth catch of the swarm is worth base x factor^n, rounded up (the small
        -- margin keeps 10 x 1.2 = 12.000000000000002 at 12).
        local level = SHOP.Value("frenzy")
        caught.swarm.caught = caught.swarm.caught + 1
        if level > 0 then
            base = math.ceil(base * SWARM.frenzy.factors[level] ^ caught.swarm.caught - 1e-6)
        end
    end
    local amount
    -- A cursed chain's runner, or a golden swarm's with Swarmageddon: that share of the balance
    -- alone, no multiplier.
    if caught.share then
        amount = math.floor(SHOP.Balance() * caught.share)
    else
        amount = SHOP.Gain(base * SPELLS.Greed(centerX, caught.y + RUN.size / 2))
    end
    local kept = AddVirtualKills(amount)
    catchText:SetText(GainText(kept, amount))
    if caught.golden then
        catchText:SetTextColor(1, 0.82, 0)
        runner.burst:ClearAllPoints()
        runner.burst:SetPoint("CENTER", UIParent, "BOTTOMLEFT", centerX, caught.y + RUN.size / 2)
        runner.burstAnim:Stop()
        runner.burstAnim:Play()
    else
        catchText:SetTextColor(0.4, 1, 0.4)
    end
    catchText:Show()
    runner.catchAnim:Stop()
    runner.catchAnim:Play()
    SHOP.Burst(centerX, caught.y + RUN.size / 2)
    QUESTS.Note("catch")
    if caught.golden then
        QUESTS.Note("goldcatch")
    end
    if byCompanion then
        QUESTS.Note("companioncatch")
    end
    if caught.swarm then
        QUESTS.Note("swarmcatch", caught.swarm.caught)
    end
    if caught.onCatch then
        caught.onCatch(caught)
    elseif caught.golden and not caught.event and (not byCompanion or SPELLS.Frenzy()) and Unlocked("events") then
        events.Start(caught)
    end
end

-- A free runner, made if they are all running.
local function GetRunner()
    for _, runner in ipairs(runners) do
        if not runner.run then
            return runner
        end
    end
    local runner = NewRunnerModel()
    runner:SetScript("OnUpdate", RunnerUpdate)
    runner:SetScript("OnMouseDown", CatchRunner)
    runners[#runners + 1] = runner
    return runner
end

-- One furbolg runs a stretch that stays on the screen, at a random height, for a random time in
-- `time` ({ min, max } seconds, longer with Heavy Paws). golden: true forces a golden furbolg (dev
-- command), otherwise it is golden 1 in `odds` once golden furbolgs are unlocked. event: part of a
-- swarm or of a golden event, so getting away does not break the combo. anyWay: it runs in any
-- direction, vertically too (golden chain), instead of left or right. Returns the run (nil while
-- the window is hidden): run.x, run.y its bottom left corner, run.speed and run.vy its speed in
-- pixels per second, run.duration its length in seconds. cursed: a cursed chain's runner, with a
-- red aura (SetGoldenRunner).
local function StartRun(time, odds, golden, event, anyWay, cursed)
    if not frame:IsShown() then
        return
    end
    local maxX = math.max(UIParent:GetWidth() - RUN.size, 0)
    local maxY = math.max(UIParent:GetHeight() - RUN.size, 0)
    local fromX, fromY, dx, dy
    -- Any way: a random direction whose whole stretch stays on the screen (10 tries).
    for _ = 1, anyWay and 10 or 0 do
        local angle = math.random() * 2 * math.pi
        local x, y = math.cos(angle) * RUN.distance, math.sin(angle) * RUN.distance
        local lowX, highX = math.max(0, -x), maxX - math.max(0, x)
        local lowY, highY = math.max(0, -y), maxY - math.max(0, y)
        if lowX <= highX and lowY <= highY then
            fromX, fromY = lowX + math.random() * (highX - lowX), lowY + math.random() * (highY - lowY)
            dx, dy = x, y
            break
        end
    end
    if not fromX then
        local distance = math.min(RUN.distance, maxX)
        fromX, fromY = math.random() * (maxX - distance), math.random() * maxY
        dx, dy = distance, 0
        if math.random(2) == 1 then
            fromX, dx = fromX + distance, -distance
        end
    end
    local duration = (time[1] + math.random() * (time[2] - time[1])) * SHOP.Chain(SHOP.heavy)
    local runner = GetRunner()
    local run = {
        x = fromX, y = fromY, pawX = fromX, pawY = fromY, event = event, t = 0, duration = duration,
        speed = dx / duration, vy = dy / duration,
        golden = golden or (Unlocked("golden") and math.random(odds) == 1),
    }
    runner.run = run
    PlaceRunner(runner)
    runner:EnableMouse(true)
    ShowModel(runner, true)
    Pose(runner, RunFacing(dx, dy), ANIM.run)
    SetGoldenRunner(runner, run.golden, cursed)
    if run.golden then
        PlaySound(GOLDEN.sound)
    end
    return run
end

-- Shared with the other files of the addon.
ns.runners, ns.giant, ns.events, ns.Busy, ns.ScheduleRun = runners, giant, events, Busy, ScheduleRun
ns.raidBoss, ns.GainText = raidBoss, GainText
ns.StopRuns, ns.RunFacing, ns.AddVirtualKills = StopRuns, RunFacing, AddVirtualKills
ns.PlayCatchSound, ns.CatchRunner, ns.StartRun = PlayCatchSound, CatchRunner, StartRun
