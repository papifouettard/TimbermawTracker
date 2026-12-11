-- Furbolg swarms (200) and the choice of the next pop.

local ADDON_NAME, ns = ...
local RUN, SWARM, GIANT, SHOP, QUESTS = ns.RUN, ns.SWARM, ns.GIANT, ns.SHOP, ns.QUESTS
local Unlocked, Shows, frame, runners = ns.Unlocked, ns.Shows, ns.frame, ns.runners
local giant = ns.giant
local StartRun = ns.StartRun

-- SWARM.size furbolgs pop up at random moments during SWARM.time. Each pending pop checks that its
-- swarm is still the current one: StopRuns (or a newer swarm) drops the rest. One swarm in
-- SWARM.allGoldenOdds is all golden; golden: true forces it (dev command). Each runner keeps its
-- swarm in run.swarm, whose `caught` counts the catches for Swarm Frenzy (it outlives `swarm`).
local function StartSwarm(golden)
    local this = {
        pending = math.random(SWARM.size[1], SWARM.size[2]) * SHOP.Value("dense"),
        golden = golden or math.random(SWARM.allGoldenOdds * (SHOP.Value("aggedon") > 0 and SWARM.aggedon.odds or 1)) == 1,
        caught = 0,
    }
    runners.swarm = this
    QUESTS.Note("swarm", this.golden)
    if this.golden then
        QUESTS.Note("goldswarm")
    end
    local time = SWARM.time + SWARM.frenzy.extra[SHOP.Value("frenzy")]
    for _ = 1, this.pending do
        C_Timer.After(math.random() * time, function()
            if runners.swarm ~= this then
                return
            end
            this.pending = this.pending - 1
            if this.pending == 0 then
                runners.swarm = nil
            end
            local run = StartRun(SWARM.runTime, SWARM.goldenOdds, this.golden, true)
            if run then
                run.swarm = this
                -- Swarmageddon: a golden swarm's catches are worth a share of the balance instead.
                run.share = this.golden and SHOP.Value("aggedon") > 0 and SWARM.aggedon.share or nil
            end
        end)
    end
end

-- kind: nil for a random pop, "golden", "swarm", "goldswarm" or "giant" to force one (dev commands).
local function StartPop(kind)
    if runners.timer then
        runners.timer:Cancel()
        runners.timer = nil
    end
    if not frame:IsShown() or ns.raidBoss.Blocks() then
        return
    end
    if kind == "giant" or (not kind and Shows("giant") and math.random(GIANT.odds) == 1) then
        giant.Start()
    elseif kind == "swarm" or kind == "goldswarm"
            or (not kind and Unlocked("swarm") and math.random(SWARM.odds) == 1) then
        StartSwarm(kind == "goldswarm")
    else
        StartRun(RUN.time, SHOP.Value("eye"), kind == "golden")
    end
end

-- Shared with the other files of the addon.
ns.StartPop = StartPop
