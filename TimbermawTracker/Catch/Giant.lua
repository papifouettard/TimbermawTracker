-- Giant furbolgs (1000).

local ADDON_NAME, ns = ...
local TEXTURES, ANIM, GIANT, SHOP, SPELLS = ns.TEXTURES, ns.ANIM, ns.GIANT, ns.SHOP, ns.SPELLS
local QUESTS, FormatKills, frame, AddFade = ns.QUESTS, ns.FormatKills, ns.frame, ns.AddFade
local decor, NewModel, Pose, ShowModel = ns.decor, ns.NewModel, ns.Pose, ns.ShowModel
local PickAnim, giant, Busy, ScheduleRun = ns.PickAnim, ns.giant, ns.Busy, ns.ScheduleRun
local AddVirtualKills, PlayCatchSound, GainText = ns.AddVirtualKills, ns.PlayCatchSound, ns.GainText

-- Giant furbolg (reward): over the whole window, in front of it, facing the player. The smoke and
-- the "+N" texts are on frames of their own around the model, so fading the model does not fade
-- them. giant.token changes on every start and stop: delayed steps of an older giant do nothing.
-- giant.combo counts the clicks of this giant, giant.hitId the latest hit.
do
    local model = NewModel(frame, 64)
    model:ClearAllPoints()
    model:SetAllPoints(frame)
    model:SetFrameLevel(decor:GetFrameLevel() + 10)
    model:EnableMouse(false)

    -- The shadow it rises from and sinks back into: soft dark smoke puffs swelling, drifting up and
    -- fading, half behind the model, half in front of it (lighter). Smoke.tga, or the sparkle if
    -- the file is missing (SetTexture returning false is unverified). giant.smoke is the burst in
    -- progress ({ t }), played by the OnUpdate of `back`; each puff has its delay, life, place,
    -- size and spin, drawn at random on each burst.
    local back = CreateFrame("Frame", nil, frame)
    back:SetAllPoints(model)
    back:SetFrameLevel(model:GetFrameLevel() - 1)
    local veil = CreateFrame("Frame", nil, frame)
    veil:SetAllPoints(model)
    veil:SetFrameLevel(model:GetFrameLevel() + 1)
    local puffs = {}
    for i = 1, GIANT.smoke.puffs do
        local inFront = i % 2 == 0
        local puff = (inFront and veil or back):CreateTexture(nil, "ARTWORK")
        if not puff:SetTexture(GIANT.smoke.texture) then
            puff:SetTexture(TEXTURES.sparkle)
        end
        puff:SetVertexColor(unpack(GIANT.shade))
        puff.maxAlpha = inFront and GIANT.smoke.frontAlpha or GIANT.smoke.alpha
        puff:Hide()
        puffs[i] = puff
    end

    -- A burst of smoke spread over `duration` seconds (puffs start during its first 60%).
    local function StartSmoke(duration)
        local width, height = model:GetWidth(), model:GetHeight()
        local base = math.max(width, height) * 0.8
        for i, puff in ipairs(puffs) do
            puff.delay = (i - 1) / #puffs * duration * 0.6
            puff.life = duration
            puff.x = (math.random() - 0.5) * width * 0.6
            puff.y = (math.random() - 0.5) * height * 0.5
            puff.size = base * (0.6 + 0.4 * math.random())
            puff.angle = math.random() * 2 * math.pi
            puff.spin = (math.random() - 0.5) * 0.8
            puff:Hide()
        end
        giant.smoke = { t = 0 }
    end

    back:SetScript("OnUpdate", function(_, elapsed)
        local smoke = giant.smoke
        if not smoke then
            return
        end
        smoke.t = smoke.t + elapsed
        local pending = false
        for _, puff in ipairs(puffs) do
            local q = (smoke.t - puff.delay) / puff.life
            if q >= 0 and q < 1 then
                pending = true
                local grow = 1 - (1 - q) * (1 - q) -- fast at first, then slowing down
                local size = puff.size * (0.5 + 0.7 * grow)
                local fade = math.sin(math.pi * q)
                puff.angle = puff.angle + puff.spin * elapsed
                puff:SetSize(size, size)
                puff:SetRotation(puff.angle)
                puff:SetPoint("CENTER", back, "CENTER", puff.x, puff.y + 20 * grow)
                puff:SetAlpha(puff.maxAlpha * fade * fade) -- sin squared: no jump at either end
                puff:Show()
            else
                puff:Hide()
                pending = pending or q < 0
            end
        end
        if not pending then
            giant.smoke = nil
        end
    end)

    -- "+N" rising from the cursor on each hit, reused oldest first, above the smoke.
    local front = CreateFrame("Frame", nil, frame)
    front:SetAllPoints(model)
    front:SetFrameLevel(model:GetFrameLevel() + 2)
    local texts, textIndex = {}, 0
    for i = 1, 8 do
        local text = front:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        local anim = text:CreateAnimationGroup()
        local rise = anim:CreateAnimation("Translation")
        rise:SetOffset(0, 40)
        rise:SetDuration(1)
        rise:SetOrder(1)
        AddFade(anim, 1, 0, 1, 1)
        anim:SetScript("OnFinished", function() text:Hide() end)
        text.anim = anim
        text:Hide()
        texts[i] = text
    end

    -- v: 0 = hidden in the shadow, 1 = clear. The model is opaque from v = 0.5: a dark silhouette
    -- first, then its colors come back. The fog goes from a dark silhouette (far 0.5) to almost
    -- nothing (far 200) on an exponential scale, so it clears evenly and ClearFog at the end
    -- changes nothing visible.
    local function SetShade(v)
        model:SetAlpha(math.min(1, 2 * v))
        if v >= 1 then
            pcall(model.ClearFog, model)
        else
            pcall(model.SetFogColor, model, unpack(GIANT.shade))
            pcall(model.SetFogNear, model, 0)
            pcall(model.SetFogFar, model, 0.5 * 400 ^ v)
        end
    end

    -- giant.fade: the shadow effect in progress ({ t, duration, out, done }), eased in and out.
    model:SetScript("OnUpdate", function(_, elapsed)
        local fade = giant.fade
        if not fade then
            return
        end
        fade.t = fade.t + elapsed
        local p = math.min(fade.t / fade.duration, 1)
        local eased = p * p * (3 - 2 * p)
        SetShade(fade.out and 1 - eased or eased)
        if p >= 1 then
            giant.fade = nil
            if fade.done then
                fade.done()
            end
        end
    end)

    local function Idle(token, hitId)
        if giant.token == token and giant.hitId == hitId and not giant.leaving then
            Pose(model, 0, PickAnim(model, GIANT.anims.idle))
        end
    end

    -- One hit at (x, y), from the screen's bottom left corner: the cursor, or the giant's center
    -- for the companion's hits during Companion Frenzy (nil x). The "+N" rises there, and the Totem
    -- of Greed multiplies it within reach. Only the player's clicks count for the quests
    -- (giant.clicks).
    function giant.Hit(x, y)
        if not giant.active or giant.leaving then
            return
        end
        if x then
            giant.clicks = giant.clicks + 1
            QUESTS.Note("giant", giant.clicks)
        else
            x, y = model:GetCenter()
        end
        giant.combo = giant.combo + 1
        local maxHit = SHOP.Value("giant")
        local hit = math.min(giant.combo, maxHit)
        local crush = SHOP.Value("giantcrush")
        if crush > 0 then -- Giant Crush: no cap, x factor per click
            hit = math.floor(giant.combo * GIANT.crush.factors[crush] ^ giant.combo + 0.5)
        end
        local amount = SHOP.Gain(hit * SPELLS.Greed(x, y))
        -- Through Stand first, so a hit during a hit starts again.
        Pose(model, 0, ANIM.stand)
        Pose(model, 0, PickAnim(model, GIANT.anims.hit))
        giant.hitId = giant.hitId + 1
        local token, hitId = giant.token, giant.hitId
        C_Timer.After(GIANT.hitTime, function() Idle(token, hitId) end)
        PlayCatchSound()

        textIndex = textIndex % #texts + 1
        local text = texts[textIndex]
        text:ClearAllPoints()
        text:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", x, y)
        text:SetText(GainText(AddVirtualKills(amount), amount))
        if hit >= maxHit then
            text:SetTextColor(1, 0.82, 0)
        else
            text:SetTextColor(0.4 + 0.6 * hit / maxHit, 1 - 0.4 * hit / maxHit, 0.4)
        end
        text:Show()
        text.anim:Stop()
        text.anim:Play()
    end

    model:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then
            local x, y = GetCursorPosition()
            local scale = UIParent:GetEffectiveScale()
            giant.Hit(x / scale, y / scale)
        end
    end)

    -- The smoke of a leaving giant is left to finish on its own.
    function giant.Stop()
        giant.active, giant.leaving, giant.fade = false, false, nil
        giant.token = (giant.token or 0) + 1
        model:EnableMouse(false)
        model:Hide()
        pcall(model.ClearFog, model)
        model:SetAlpha(1)
    end

    -- It sinks back into the shadow, then the next pop is scheduled.
    local function Leave()
        giant.leaving = true
        model:EnableMouse(false)
        StartSmoke(GIANT.shadeOut)
        giant.fade = { t = 0, duration = GIANT.shadeOut, out = true, done = function()
            giant.Stop()
            if frame:IsShown() and not Busy() then
                ScheduleRun()
            end
        end }
    end

    function giant.Start()
        giant.Stop()
        giant.active, giant.combo, giant.hitId, giant.clicks = true, 0, 0, 0
        local token = giant.token
        QUESTS.Note("giants")
        StartSmoke(GIANT.shadeIn)
        ShowModel(model, true)
        SetShade(0)
        giant.fade = { t = 0, duration = GIANT.shadeIn }
        Pose(model, 0, PickAnim(model, GIANT.anims.come))
        model:EnableMouse(true)
        C_Timer.After(GIANT.shadeIn + 0.5, function() Idle(token, 0) end)
        C_Timer.After(GIANT.time + (SHOP.Value("giantcrush") > 0 and GIANT.crush.time or 0)
                + (SHOP.Value("giantburst") > 0 and GIANT.burst or 0), function()
            if giant.token == token then
                Leave()
            end
        end)
    end
end
