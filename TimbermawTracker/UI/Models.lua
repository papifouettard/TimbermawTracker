-- 3D models: poses, runner models, gold fog.

local ADDON_NAME, ns = ...
local TEXTURES, RUN, EVENTS, frame, AddFade = ns.TEXTURES, ns.RUN, ns.EVENTS, ns.frame, ns.AddFade
local decor = ns.decor

-- Furbolg models (virtual kills) ----------------------------------------------

-- Facing, animation and zoom are applied again once the model has loaded, since a model that is
-- still loading ignores them.
local function ApplyPose(model)
    if model.facing then
        model:SetFacing(model.facing)
    end
    if model.anim then
        model:SetAnimation(model.anim)
    end
    if model.zoom then
        model:SetPortraitZoom(model.zoom)
    end
    if model.camScale then
        model:SetCamDistanceScale(model.camScale)
    end
end

-- Every 3D model of the addon, so loading screens can empty them all (see the loading screen
-- events in TimbermawTracker.lua).
frame.models = {}

local function NewModel(parent, size)
    local model = CreateFrame("PlayerModel", nil, parent)
    frame.models[#frame.models + 1] = model
    model:SetSize(size, size)
    if model:HasScript("OnModelLoaded") then
        model:SetScript("OnModelLoaded", function(self)
            self.loaded = true
            ApplyPose(self)
        end)
    end
    model:Hide()
    return model
end

local function Pose(model, facing, anim)
    model.facing, model.anim = facing, anim
    ApplyPose(model)
end

-- The creature is set when the model is shown: it may be missing from the client cache before.
-- At login it often still is (the companion, head and statuette are shown on ADDON_LOADED), and
-- SetCreature then leaves the model empty for good: a /reload was needed to see them. So while the
-- model is shown and has no model file yet, SetCreature is tried again every second, 30 times at
-- most. GetModelFileID tells whether it has one; on a client without it, OnModelLoaded (`loaded`)
-- does. model.retry tells the current chain of tries, so showing it again starts a single new one.
-- model.display (a creature display id), when set, is used instead of the NPC: SetDisplayInfo
-- needs no creature cache, which a creature the player never met may not get after a game start
-- (the raid boss's eye showed nothing after one, the user, 2026-12-12). Even so, the first time
-- after a game start (and after a /reload) the eye stayed empty, and showing it a second time
-- worked: probably the client reports the model file at once (it is in the display data) before reading
-- it. So a display model is set again 3 times, a second apart, whatever it
-- reports. Only display models: setting a runner again would restart its animation.
local function ShowModel(model, shown)
    if shown and not model:IsShown() then
        model:Show()
        model.retry = (model.retry or 0) + 1
        local chain, tries = model.retry, 0
        local function Load()
            if model.display and model.SetDisplayInfo then
                model:SetDisplayInfo(model.display)
            else
                model:SetCreature(model.npc or RUN.npc)
            end
            ApplyPose(model)
            tries = tries + 1
            C_Timer.After(1, function()
                local ok, fileId = pcall(model.GetModelFileID, model)
                local loaded = (ok and fileId ~= nil and fileId ~= 0) or (not ok and model.loaded)
                if model.display and tries <= 3 then
                    loaded = false
                end
                if model.retry == chain and model:IsShown() and not loaded and tries < 30 then
                    Load()
                end
            end)
        end
        Load()
    elseif not shown then
        model:Hide()
    end
end

-- Gold body of the golden runner: gold fog over the model (the user wants the furbolg itself
-- golden; a gold light was tried first and was not it). Fog goes from none at `near` to full
-- gold at `far`, in model space distances from the camera, so a small `far` gives a flat gold
-- silhouette and a large one only a tint. Near 0, far 8 was approved by the user in game; tune
-- with the dev command `/grume fog <near> <far>`. Calls in pcall in case a client lacks them.
local GOLD_FOG = { r = 1, g = 0.78, b = 0.2, near = 0, far = 8 }
-- `fog`: another fog of the same shape (the cursed boss's red one), GOLD_FOG if nil.
local function SetGoldFog(model, gold, fog)
    if gold then
        fog = fog or GOLD_FOG
        pcall(model.SetFogColor, model, fog.r, fog.g, fog.b)
        pcall(model.SetFogNear, model, fog.near)
        pcall(model.SetFogFar, model, fog.far)
    else
        pcall(model.ClearFog, model)
    end
end

-- A runner: a furbolg model above the laurels, with its golden effects (a spinning sparkle on a
-- child frame drawn above the model, a larger pulsing glow on a child frame of a lower level, drawn
-- under it), and the "+1" rising when it is caught, with a sparkle burst for a golden one. Runners are made when needed and reused, so a swarm can show many at once.
local function NewRunnerModel()
    local model = NewModel(frame, RUN.size)
    model:SetFrameLevel(decor:GetFrameLevel() + 2)
    model:EnableMouse(true)
    local front = CreateFrame("Frame", nil, model)
    front:SetAllPoints()
    front:SetFrameLevel(model:GetFrameLevel() + 1)
    local aura = front:CreateTexture(nil, "ARTWORK")
    aura:SetTexture(TEXTURES.sparkle)
    aura:SetBlendMode("ADD")
    aura:SetVertexColor(1, 0.8, 0.2)
    aura:SetAlpha(0.6)
    aura:SetSize(RUN.size * 1.2, RUN.size * 1.2)
    aura:SetPoint("CENTER")
    local auraAnim = aura:CreateAnimationGroup()
    local auraSpin = auraAnim:CreateAnimation("Rotation")
    auraSpin:SetDegrees(-360)
    auraSpin:SetDuration(4)
    auraAnim:SetLooping("REPEAT")
    local back = CreateFrame("Frame", nil, model)
    back:SetAllPoints()
    back:SetFrameLevel(math.max(model:GetFrameLevel() - 1, 0))
    local backGlow = back:CreateTexture(nil, "BACKGROUND")
    backGlow:SetTexture(TEXTURES.sparkle)
    backGlow:SetBlendMode("ADD")
    backGlow:SetVertexColor(1, 0.65, 0.1)
    backGlow:SetSize(RUN.size * 2, RUN.size * 2)
    backGlow:SetPoint("CENTER")
    local backSpinAnim = backGlow:CreateAnimationGroup()
    local backSpin = backSpinAnim:CreateAnimation("Rotation")
    backSpin:SetDegrees(360)
    backSpin:SetDuration(6)
    backSpinAnim:SetLooping("REPEAT")
    local backPulseAnim = backGlow:CreateAnimationGroup()
    AddFade(backPulseAnim, 1, 0.4, 0.8, 1)
    backPulseAnim:SetLooping("BOUNCE")
    aura.gold, backGlow.gold = { 1, 0.8, 0.2 }, { 1, 0.65, 0.1 } -- their colors, red when cursed
    model.goldTextures = { aura, backGlow }
    model.goldAnims = { auraAnim, backSpinAnim, backPulseAnim }

    local catchText = decor:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    local catchAnim = catchText:CreateAnimationGroup()
    local rise = catchAnim:CreateAnimation("Translation")
    rise:SetOffset(0, 24)
    rise:SetDuration(1.2)
    rise:SetOrder(1)
    AddFade(catchAnim, 1, 0, 1.2, 1)
    catchAnim:SetScript("OnFinished", function() catchText:Hide() end)
    local burst = decor:CreateTexture(nil, "OVERLAY")
    burst:SetTexture(TEXTURES.sparkle)
    burst:SetBlendMode("ADD")
    burst:SetVertexColor(1, 0.85, 0.3)
    burst:SetSize(80, 80)
    burst:SetAlpha(0)
    local burstAnim = burst:CreateAnimationGroup()
    local spin = burstAnim:CreateAnimation("Rotation")
    spin:SetDegrees(180)
    spin:SetDuration(0.8)
    spin:SetOrder(1)
    AddFade(burstAnim, 1, 0, 0.8, 1)
    model.catchText, model.catchAnim, model.burst, model.burstAnim = catchText, catchAnim, burst, burstAnim
    return model
end

-- Golden look of a runner: gold body, sparkles in front, a glow behind; `cursed` (a cursed
-- chain's runner): the sparkles and the glow are red, the body stays gold.
local function SetGoldenRunner(model, golden, cursed)
    model.golden = golden -- read again when a loading screen reloads the model
    SetGoldFog(model, golden)
    for _, texture in ipairs(model.goldTextures) do
        texture:SetVertexColor(unpack(cursed and EVENTS.curse.aura or texture.gold))
        texture:SetShown(golden)
    end
    for _, anim in ipairs(model.goldAnims) do
        if golden then
            anim:Play()
        else
            anim:Stop()
        end
    end
end

-- Paw prints left behind the runner (reward), reused from a pool.
local paws = { index = 0 } -- the pool, and the last print placed

-- Shared with the other files of the addon.
ns.ApplyPose, ns.NewModel, ns.Pose, ns.ShowModel = ApplyPose, NewModel, Pose, ShowModel
ns.GOLD_FOG, ns.SetGoldFog, ns.NewRunnerModel = GOLD_FOG, SetGoldFog, NewRunnerModel
ns.SetGoldenRunner, ns.paws = SetGoldenRunner, paws
