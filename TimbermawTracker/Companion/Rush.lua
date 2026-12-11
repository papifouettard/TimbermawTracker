-- The companion's rush at furbolgs (50000).

local ADDON_NAME, ns = ...
local RUN, COMPANION, SHOP, SPELLS, db = ns.RUN, ns.COMPANION, ns.SHOP, ns.SPELLS, ns.db
local Unlocked, Pose, companion = ns.Unlocked, ns.Pose, ns.companion
local PlaceCompanion, PickAnim, StopIdle = ns.PlaceCompanion, ns.PickAnim, ns.StopIdle
local After, runners, CatchRunner = ns.After, ns.runners, ns.CatchRunner

-- Rush (reward at 50000): every COMPANION.rush.tick seconds the companion looks for the nearest
-- furbolg running within `radius` pixels of it, rushes at it (homing on it, facing left or right
-- only, as in the other scenes) and catches it on contact through CatchRunner, as a click would
-- (gain, combo, sound). A furbolg faster than the rush gets away; one caught by the player first is
-- given up. Then it runs back to its place, unless another furbolg comes within reach on the way.
-- It is a scene (scene.rush): it cuts idle scenes and a wander (whose walk stops where it was), a
-- roar does not cut it, a drag does. While it rushes, walkX / walkY are its offset from its place,
-- so db.companionAt never moves.
do
    local set = COMPANION.rush

    -- Center of the companion's box, from the screen's bottom left corner; with home, of its place.
    local function Center(home)
        local at = db.companionAt
        local half = COMPANION.size / 2
        if home then
            return at[1] + half, at[2] + half
        end
        return at[1] + companion.walkX + half, at[2] + companion.walkY + half
    end
    companion.Center = Center -- the golden events' raid aims at it too

    local function Distance(x1, y1, x2, y2)
        return math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
    end

    -- Radius, rush speed and speed back, raised by Furbolg Associate and Best Friend; during
    -- Companion Frenzy, the whole screen at SPELLS.frenzy.speed times the speeds.
    local function Reach()
        local radius, speed, back = SHOP.Rush(SHOP.Chain(SHOP.associate.chain))
        if SPELLS.Frenzy() then
            return math.huge, speed * SPELLS.frenzy.speed, back * SPELLS.frenzy.speed
        end
        return radius, speed, back
    end

    -- The runner nearest to (x, y) within the rush radius, running and not caught, or nil. Golden
    -- runners are left to the player (user's rule, 2026-12-04), but those of a swarm (user's rule,
    -- 2026-12-06) and every one during Companion Frenzy.
    local function Nearest(x, y)
        local best, bestDistance
        local radius = Reach()
        local golden = SPELLS.Frenzy()
        for _, runner in ipairs(runners) do
            local run = runner.run
            if run and not run.caught and (golden or not run.golden or run.swarm) then
                local d = Distance(x, y, run.x + RUN.size / 2, run.y + RUN.size / 2)
                if d <= radius and (not bestDistance or d < bestDistance) then
                    best, bestDistance = runner, d
                end
            end
        end
        return best
    end

    -- Faces the side of x (a few pixels of dead zone, so a furbolg right above or below does not
    -- make it spin) and plays the run; scene.right == nil poses it again.
    local function Face(scene, x)
        local cx = Center()
        local right = x >= cx
        if scene.right == nil or (right ~= scene.right and math.abs(x - cx) > 4) then
            scene.right = right
            Pose(companion, right and RUN.facingRight or -RUN.facingRight, PickAnim(companion, set.anims))
        end
    end

    -- Moves its center toward (x, y) at `speed` pixels per second; true once there.
    local function Step(x, y, speed, elapsed)
        local cx, cy = Center()
        local d, step = Distance(cx, cy, x, y), speed * elapsed
        local part = d <= step and 1 or step / d
        companion.walkX = companion.walkX + (x - cx) * part
        companion.walkY = companion.walkY + (y - cy) * part
        PlaceCompanion()
        return part == 1
    end

    local function Update(self, elapsed)
        local scene = self.scene
        if not scene or scene.striking then
            return
        end
        local run = scene.runner and scene.runner.run
        if run and run == scene.run and not run.caught then
            local x, y = run.x + RUN.size / 2, run.y + RUN.size / 2
            Face(scene, x)
            Step(x, y, select(2, Reach()), elapsed)
            local cx, cy = Center()
            if Distance(cx, cy, x, y) <= set.reach then
                -- Caught: it strikes, the furbolg dies as on a click, then it runs back.
                scene.striking = true
                CatchRunner(scene.runner, "LeftButton", true)
                Pose(companion, companion.facing, PickAnim(companion, set.strike))
                After(scene, set.strikeTime, function()
                    scene.striking, scene.runner, scene.right = false, nil, nil
                end)
            end
        else
            -- The furbolg got away, was caught by the player or is gone: back to its place.
            scene.runner = nil
            local hx, hy = Center(true)
            Face(scene, hx)
            if Step(hx, hy, select(3, Reach()), elapsed) then
                StopIdle()
            end
        end
    end

    -- Rushes at `runner`; during a rush (on its way back) it only changes target, from where it is.
    local function Rush(runner)
        local scene = companion.scene
        if not (scene and scene.rush) then
            -- Starts from where it is: a walk scene's offset is kept, not snapped back.
            local x, y = companion.walkX, companion.walkY
            StopIdle()
            companion.walkX, companion.walkY = x, y
            scene = { rush = true }
            companion.scene = scene
            companion:SetScript("OnUpdate", Update)
        end
        scene.runner, scene.run, scene.right = runner, runner.run, nil
    end

    C_Timer.NewTicker(set.tick, function()
        local scene = companion.scene
        if not (ns.loaded and db.companionAt and companion:IsVisible()
                and (Unlocked("rush") or set.forced or SPELLS.Frenzy()))
                or companion.dragging or companion.frozen or (scene and scene.raid)
                or (scene and scene.rush and (scene.runner or scene.striking)) then
            return
        end
        local runner = Nearest(Center())
        if runner then
            Rush(runner)
        end
    end)
end
