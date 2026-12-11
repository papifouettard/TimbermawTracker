-- The furbolg companion: its model, place, drag, idle scenes and roar.

local ADDON_NAME, ns = ...
local RUN, ANIM, COMPANION, PAW, SHOP = ns.RUN, ns.ANIM, ns.COMPANION, ns.PAW, ns.SHOP
local QUESTS, SECRET, db, Unlocked, frame = ns.QUESTS, ns.SECRET, ns.db, ns.Unlocked, ns.frame
local AddFade, decor, ApplyPose, NewModel = ns.AddFade, ns.decor, ns.ApplyPose, ns.NewModel
local Pose, SetGoldFog, Shows = ns.Pose, ns.SetGoldFog, ns.Shows

-- Companion sitting on the top left edge (reward), golden statuette right of the dial (reward).
-- The companion is not tied to the window (user, 2026-12-03): a child of UIParent, with its own
-- place on the screen and shown even while the window is hidden. Drawn in the window's strata,
-- above its decorations, as when it sat on it.
local companion = NewModel(UIParent, COMPANION.size)
companion:SetFrameStrata(frame:GetFrameStrata())
companion:SetFrameLevel(decor:GetFrameLevel() + 1)
companion.walkX, companion.walkY = 0, 0 -- offset of the walk and rush scenes, added to the saved position
-- Room for its animations: in a COMPANION.size square, an arm, the flag or a swim was cut off
-- (user, 2026-11-28). The model frame is COMPANION.room times larger and the camera pulled back as
-- much, so the furbolg keeps its size with room around it. companion.box is the old square,
-- centered: the props hang on it, clicks and screen clamping keep to it, and db.companionAt
-- is its corner (companion.margin apart from the frame's). Only where the client can move the
-- camera; otherwise the frame stays the square.
companion.box = CreateFrame("Frame", nil, companion)
companion.box:SetSize(COMPANION.size, COMPANION.size)
companion.box:SetPoint("CENTER")
companion.margin = 0
if companion.SetCamDistanceScale then
    local size = COMPANION.size * COMPANION.room
    local margin = (size - COMPANION.size) / 2
    companion:SetSize(size, size)
    companion.camScale, companion.margin = COMPANION.room, margin
    companion:SetHitRectInsets(margin, margin, margin, margin)
    companion:SetClampRectInsets(margin, -margin, -margin, margin)
end
Pose(companion, COMPANION.facing, ANIM.sit)

-- Its place on the screen: db.companionAt, the box's bottom left corner from the screen's bottom
-- left corner (set by a drag or a wander). With none yet (first time, after a reset, or saved
-- variables from before 2026-12-03 holding db.companion, an offset from the window's top left
-- corner), it is computed once from the window: the old offset or COMPANION.point. Until the window
-- has a place on the screen (before ADDON_LOADED), it waits anchored to the window.
local function PlaceCompanion()
    companion:ClearAllPoints()
    local offset = ns.loaded and db.companion or COMPANION.point
    if ns.loaded and not db.companionAt and frame:GetLeft() and frame:GetTop() then
        db.companionAt = { math.floor(frame:GetLeft() + offset[1] + 0.5), math.floor(frame:GetTop() + offset[2] + 0.5) }
        db.companion = nil
    end
    if ns.loaded and db.companionAt then
        companion:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", db.companionAt[1] + companion.walkX - companion.margin,
            db.companionAt[2] + companion.walkY - companion.margin)
    else
        companion:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", offset[1] + companion.walkX - companion.margin,
            offset[2] + companion.walkY - companion.margin)
    end
end
PlaceCompanion()

-- Shop cosmetics on the companion, called by Refresh before it is shown: the fur in use (another
-- furbolg NPC; companion.furTest, set by the dev command `fur`, wins for the session) and the gold
-- body over it (SetGoldFog, as on golden runners).
function SHOP.DressCompanion()
    local fur = SHOP.Look("fur")
    local npc = companion.furTest or (fur and fur.npc) or nil
    if npc ~= companion.npc then
        companion.npc = npc
        if companion:IsShown() then
            companion:SetCreature(npc or RUN.npc)
            ApplyPose(companion)
        end
    end
    local gold = SHOP.Look("golden") ~= nil
    if gold or companion.gold then
        SetGoldFog(companion, gold)
    end
    companion.gold = gold
end

-- Idle scene props, on a child frame drawn above the model: "z" letters drifting up from its head
-- while it sleeps (three staggered loops, companion.snores), and a small Timbermaw flag held out on
-- its right (companion.flag, waved by companion.flagWave). Kept in a block, stored on the model.
do
    local front = CreateFrame("Frame", nil, companion)
    front:SetAllPoints(companion.box)
    front:SetFrameLevel(companion:GetFrameLevel() + 2)
    companion.snores = {}
    for i, letter in ipairs({ "z", "z", "Z" }) do
        local snore = front:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        snore:SetText(letter)
        snore:SetTextColor(0.75, 0.85, 1)
        snore:SetPoint("CENTER", front, "TOP", 8, -18)
        snore:SetAlpha(0)
        local anim = snore:CreateAnimationGroup()
        for order, alpha in ipairs({ { 0, 1 }, { 1, 0 } }) do
            local drift = anim:CreateAnimation("Translation")
            drift:SetOffset(7, 11)
            drift:SetDuration(1.2)
            drift:SetOrder(order)
            AddFade(anim, alpha[1], alpha[2], 1.2, order)
        end
        anim:SetLooping("REPEAT")
        companion.snores[i] = anim
    end

    local flag = CreateFrame("Frame", nil, front)
    flag:SetSize(26, 40)
    flag:Hide()
    local pole = flag:CreateTexture(nil, "ARTWORK")
    pole:SetColorTexture(0.45, 0.3, 0.15)
    pole:SetSize(2, 40)
    pole:SetPoint("BOTTOMLEFT")
    local banner = CreateFrame("Frame", nil, flag)
    banner:SetSize(24, 15)
    banner:SetPoint("TOPLEFT", pole, "TOPRIGHT", 0, -1)
    local cloth = banner:CreateTexture(nil, "ARTWORK")
    cloth:SetAllPoints()
    cloth:SetColorTexture(0.15, 0.45, 0.15)
    local emblem = banner:CreateTexture(nil, "OVERLAY")
    emblem:SetTexture(PAW.texture)
    emblem:SetSize(11, 11)
    emblem:SetPoint("CENTER")
    emblem:SetVertexColor(1, 0.85, 0.4)
    local wave = banner:CreateAnimationGroup()
    local flutter = wave:CreateAnimation("Scale")
    flutter:SetScale(0.8, 1)
    flutter:SetOrigin("LEFT", 0, 0)
    flutter:SetDuration(0.4)
    wave:SetLooping("BOUNCE")
    companion.flag, companion.flagWave = flag, wave
end

-- Companion scenes: an idle scene every COMPANION.idleDelay seconds, the roar on a Timbermaw gain.
-- One scene plays at a time; companion.scene is the playing one (compared by identity), so the delayed
-- steps of a scene that was stopped do nothing.
-- companion.scene, companion.lastIdle: the scene playing, the kind of the last idle scene

-- The first of `anims` the model has, or the first one if the client cannot tell.
local function PickAnim(model, anims)
    if model.HasAnimation then
        for _, anim in ipairs(anims) do
            local ok, has = pcall(model.HasAnimation, model, anim)
            if ok and has then
                return anim
            end
        end
    end
    return anims[1]
end

local function StopIdle()
    companion.scene = nil
    companion:SetScript("OnUpdate", nil)
    companion.walkX, companion.walkY = 0, 0
    for _, snore in ipairs(companion.snores) do
        snore:Stop()
    end
    companion.flagWave:Stop()
    companion.flag:Hide()
    PlaceCompanion()
    Pose(companion, COMPANION.facing, ANIM.sit)
end

local function After(scene, seconds, step)
    C_Timer.After(seconds, function()
        if companion.scene == scene then
            step()
        end
    end)
end

-- Goes COMPANION.walk.distance to one side with the first of `anims` the model has, turns around,
-- comes back and sits down again.
local function GoAndBack(anims)
    local anim = PickAnim(companion, anims)
    local goal = (math.random(2) == 1 and 1 or -1) * COMPANION.walk.distance
    Pose(companion, goal > 0 and RUN.facingRight or -RUN.facingRight, anim)
    companion:SetScript("OnUpdate", function(self, elapsed)
        local step = COMPANION.walk.speed * elapsed
        if math.abs(goal - self.walkX) <= step then
            self.walkX = goal
            if goal == 0 then
                StopIdle()
                return
            end
            goal = 0
            Pose(self, -self.facing, anim)
        else
            self.walkX = self.walkX + (goal > self.walkX and step or -step)
        end
        PlaceCompanion()
    end)
end

local IDLE_SCENES = {
    walk = function() GoAndBack(COMPANION.walk.anims) end,
    float = function() GoAndBack(COMPANION.float.anims) end,
    swim = function() GoAndBack(COMPANION.swim.anims) end,
    -- Lies down to sleep, "z" letters drifting up from its head.
    sleep = function(scene)
        Pose(companion, COMPANION.facing, COMPANION.sleep.anim)
        for i, snore in ipairs(companion.snores) do
            After(scene, (i - 1) * 0.8, function() snore:Play() end)
        end
        After(scene, COMPANION.sleep.time, StopIdle)
    end,
    -- Plays COMPANION.emote's animation where it is.
    emote = function(scene)
        Pose(companion, COMPANION.facing, COMPANION.emote.anim)
        After(scene, COMPANION.emote.time, StopIdle)
    end,
    -- Holds its arm out; a waving Timbermaw flag shows in its hand while the arm is out.
    flag = function(scene)
        local set = COMPANION.flag
        Pose(companion, COMPANION.facing, PickAnim(companion, set.anims))
        companion.flag:ClearAllPoints()
        companion.flag:SetPoint("BOTTOMLEFT", companion, "CENTER", set.x, set.y)
        After(scene, set.delay, function()
            companion.flag:Show()
            companion.flagWave:Play()
        end)
        After(scene, set.delay + set.hold, function()
            companion.flagWave:Stop()
            companion.flag:Hide()
        end)
        After(scene, set.delay + set.hold + 0.3, StopIdle)
    end,
}
local idleKinds = {}
for kind in pairs(IDLE_SCENES) do
    idleKinds[#idleKinds + 1] = kind
end

-- kind: nil for a random scene other than the last one, or an IDLE_SCENES key (dev command).
local function StartIdle(kind)
    if not kind then
        repeat
            kind = idleKinds[math.random(#idleKinds)]
        until kind ~= companion.lastIdle
    end
    StopIdle()
    companion.lastIdle = kind
    local scene = {}
    companion.scene = scene
    IDLE_SCENES[kind](scene)
end

-- companion.frozen: a raid boss fight, where it does nothing by itself (no scene, roar, wander nor
-- rush) but can still be dragged (docs/raid-bosses.md R7).
C_Timer.NewTicker(COMPANION.idleDelay, function()
    if companion:IsVisible() and Unlocked("scenes") and not companion.dragging and not companion.scene
            and not companion.frozen then
        StartIdle()
    end
end)

-- The companion stands up and roars for two seconds, cutting short any idle scene, but not a rush
-- nor a raid (golden event).
local function Cheer()
    if not companion:IsShown() or companion.dragging or companion.frozen
            or (companion.scene and (companion.scene.rush or companion.scene.raid)) then
        return
    end
    StopIdle()
    local scene = {}
    companion.scene = scene
    Pose(companion, COMPANION.facing, ANIM.roar)
    After(scene, 2, StopIdle)
end

-- A left drag moves the companion anywhere on the screen, falling freely (COMPANION.drag) until it is
-- dropped.
companion:SetMovable(true)
companion:SetClampedToScreen(true)
companion:EnableMouse(true)
companion:RegisterForDrag("LeftButton")
companion:SetScript("OnDragStart", function(self)
    StopIdle()
    self.dragging, self.dragged = true, true
    local set = COMPANION.drag
    Pose(self, COMPANION.facing, PickAnim(self, set.anims))
    self:StartMoving()
    -- Leans with its horizontal speed, eased so it swings like a weight.
    self.dragX, self.roll = self:GetCenter(), 0
    self:SetScript("OnUpdate", function(model, elapsed)
        local x = model:GetCenter()
        if elapsed <= 0 or not x then
            return
        end
        local goal = math.max(-set.maxTilt, math.min(set.maxTilt, (x - model.dragX) / elapsed * set.tilt))
        model.dragX = x
        model.roll = model.roll + (goal - model.roll) * math.min(1, elapsed * set.ease)
        if model.SetRoll then
            pcall(model.SetRoll, model, model.roll)
        end
    end)
end)

-- A left click (a press and release with no drag between) takes the quest it offers (QUESTS), or
-- else makes it talk, from the secret reward: COMPANION.talk's sound, and no other until it is
-- over (self.talking). Without the file PlaySoundFile does not play and nothing is locked.
companion:SetScript("OnMouseDown", function(self)
    self.dragged = false
end)
companion:SetScript("OnMouseUp", function(self, button)
    if button ~= "LeftButton" or self.dragged or QUESTS.Accept() then
        return
    end
    if self.talking or ns.PortraitTheme() ~= "bovine" then
        return
    end
    if PlaySoundFile(SECRET.dir .. COMPANION.talk.file, "SFX") then
        self.talking = true
        C_Timer.After(COMPANION.talk.time, function() self.talking = false end)
    end
end)
companion:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    self.dragging = false
    self:SetScript("OnUpdate", nil)
    self.roll = 0
    if self.SetRoll then
        pcall(self.SetRoll, self, 0)
    end
    db.companionAt = { math.floor(self:GetLeft() + self.margin + 0.5), math.floor(self:GetBottom() + self.margin + 0.5) }
    db.companion = nil
    PlaceCompanion()
    Pose(self, COMPANION.facing, ANIM.sit)
end)

-- Wander (reward at 10000): every COMPANION.wander.delay seconds the companion walks to a new spot,
-- in any direction (diagonals too) but facing left or right only, as in the other scenes, kept on
-- the screen. Its saved place (db.companionAt) follows it step by step, so wherever it stops is its
-- new place, even when the walk is cut short (a roar, a drag). It is a scene, so no idle scene
-- starts meanwhile; a scene already playing delays it by `retry` seconds.
do
    local set = COMPANION.wander

    -- A random spot `min` to `distance` pixels from `point` (db.companionAt) whose COMPANION.size
    -- square is on the screen, or nil after 10 misses.
    local function Target(point)
        local width, height = UIParent:GetWidth(), UIParent:GetHeight()
        for _ = 1, 10 do
            local angle = math.random() * 2 * math.pi
            local length = set.min + math.random() * (set.distance - set.min)
            local x, y = point[1] + math.cos(angle) * length, point[2] + math.sin(angle) * length
            if x >= 0 and x + COMPANION.size <= width and y >= 0 and y + COMPANION.size <= height then
                return x, y
            end
        end
    end

    -- Starts the walk now (also the dev command `wander`); false when no spot was found.
    function companion.Wander()
        PlaceCompanion() -- makes db.companionAt if there is none yet
        local start = db.companionAt
        local goalX, goalY
        if start then
            goalX, goalY = Target(start)
        end
        if not goalX then
            return false
        end
        StopIdle()
        companion.scene = {}
        local fromX, fromY = start[1], start[2]
        local dx, dy = goalX - fromX, goalY - fromY
        local length, done = math.sqrt(dx * dx + dy * dy), 0
        local point = { fromX, fromY }
        db.companionAt = point
        Pose(companion, dx > 0 and RUN.facingRight or -RUN.facingRight, PickAnim(companion, set.anims))
        companion:SetScript("OnUpdate", function(self, elapsed)
            done = math.min(done + set.speed * elapsed, length)
            if done >= length then
                point[1], point[2] = math.floor(goalX + 0.5), math.floor(goalY + 0.5)
                StopIdle()
                return
            end
            point[1], point[2] = fromX + dx * done / length, fromY + dy * done / length
            PlaceCompanion()
        end)
        return true
    end

    local function Schedule(seconds)
        C_Timer.After(seconds or math.random(set.delay[1], set.delay[2]), function()
            if not (ns.loaded and companion:IsVisible() and Unlocked("wander")) then
                Schedule()
            elseif companion.scene or companion.dragging or companion.frozen then
                Schedule(set.retry)
            else
                companion.Wander()
                Schedule()
            end
        end)
    end
    Schedule()
end

-- Shared with the other files of the addon.
ns.companion, ns.PlaceCompanion, ns.PickAnim = companion, PlaceCompanion, PickAnim
ns.StopIdle, ns.After, ns.IDLE_SCENES, ns.StartIdle = StopIdle, After, IDLE_SCENES, StartIdle
ns.Cheer = Cheer
