-- Golden event: the boss fight.

local ADDON_NAME, ns = ...
local TEXTURES, ANIM, EVENTS, SHOP, SPELLS = ns.TEXTURES, ns.ANIM, ns.EVENTS, ns.SHOP, ns.SPELLS
local QUESTS, FormatKills, frame, AddFade = ns.QUESTS, ns.FormatKills, ns.frame, ns.AddFade
local decor, NewModel, Pose, ShowModel = ns.decor, ns.NewModel, ns.Pose, ns.ShowModel
local SetGoldFog, PickAnim, events = ns.SetGoldFog, ns.PickAnim, ns.events
local AddVirtualKills, GainText = ns.AddVirtualKills, ns.GainText
local GOLD, RED, GREY, Float = events.GOLD, events.RED, events.GREY, events.Float
local CenterOf, Lose, Finish = events.CenterOf, events.Lose, events.Finish
local starters, CurseShare = events.starters, events.CurseShare

-- Boss fight: the boss faces the player in the middle of the screen, a red glow pulsing behind
-- it, while the shield (left) and the sword (right) show now and then. boss.fighting while
-- buttons may still show; boss.fade: its fade in or out ({ t, duration, out, done }); a
-- button's `current` is its showing ({ live }), so a late timer of an older one does nothing.
local fight = EVENTS.boss
local boss = CreateFrame("Frame", nil, frame)
boss:SetSize(fight.size, fight.size)
boss:SetPoint("CENTER", UIParent, "CENTER")
boss:SetFrameLevel(decor:GetFrameLevel() + 12)
boss:Hide()
local model = NewModel(boss, fight.size)
model:SetPoint("CENTER")
model:SetFrameLevel(boss:GetFrameLevel() + 2)
model:EnableMouse(false)
model.npc = fight.npc
local glow = boss:CreateTexture(nil, "BACKGROUND")
glow:SetTexture(TEXTURES.sparkle)
glow:SetBlendMode("ADD")
glow:SetVertexColor(1, 0.15, 0.05)
glow:SetSize(fight.size * 1.2, fight.size * 1.2)
glow:SetPoint("CENTER")
glow.anim = glow:CreateAnimationGroup()
AddFade(glow.anim, 0.2, 0.7, 0.8, 1)
glow.anim:SetLooping("BOUNCE")
-- Cursed boss: a larger red aura spinning behind it (and a red fog on its body, HideBoss and
-- starters.boss), on the glow's frame so it fades with the boss.
glow.curse = boss:CreateTexture(nil, "BACKGROUND")
glow.curse:SetTexture(TEXTURES.sparkle)
glow.curse:SetBlendMode("ADD")
glow.curse:SetVertexColor(unpack(EVENTS.curse.aura))
glow.curse:SetSize(fight.size * 1.7, fight.size * 1.7)
glow.curse:SetPoint("CENTER")
glow.curse:Hide()
glow.curse.anim = glow.curse:CreateAnimationGroup()
glow.curse.spin = glow.curse.anim:CreateAnimation("Rotation")
glow.curse.spin:SetDegrees(360)
glow.curse.spin:SetDuration(8)
glow.curse.anim:SetLooping("REPEAT")

-- Shield Wall's Divine Shield bubble: a golden glow with the spell's icon, swelling and fading
-- where the missed shield was (placed by shield.Resolve). Its pieces hang on it.
local bubble = CreateFrame("Frame", nil, boss)
bubble:SetSize(fight.wall.size, fight.wall.size)
bubble:SetFrameLevel(model:GetFrameLevel() + 4)
bubble:Hide()
bubble.halo = bubble:CreateTexture(nil, "ARTWORK")
bubble.halo:SetTexture(TEXTURES.sparkle)
bubble.halo:SetBlendMode("ADD")
bubble.halo:SetVertexColor(1, 0.85, 0.35)
bubble.halo:SetAllPoints()
bubble.icon = bubble:CreateTexture(nil, "OVERLAY")
bubble.icon:SetTexture(fight.wall.icon)
bubble.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
bubble.icon:SetSize(fight.wall.size * 0.4, fight.wall.size * 0.4)
bubble.icon:SetPoint("CENTER")
bubble.anim = bubble:CreateAnimationGroup()
AddFade(bubble.anim, 0, 1, 0.15, 1)
AddFade(bubble.anim, 1, 0, fight.wall.fade, 2)
bubble.swell = bubble.anim:CreateAnimation("Scale")
bubble.swell:SetScale(1.3, 1.3)
bubble.swell:SetDuration(fight.wall.fade)
bubble.swell:SetOrder(2)
bubble.anim:SetScript("OnPlay", function() bubble:Show() end)
bubble.anim:SetScript("OnFinished", function() bubble:Hide() end)

boss:SetScript("OnUpdate", function(self, elapsed)
    local fade = self.fade
    if not fade then
        return
    end
    fade.t = fade.t + elapsed
    local p = math.min(fade.t / fade.duration, 1)
    self:SetAlpha(fade.out and 1 - p or p)
    if p >= 1 then
        self.fade = nil
        if fade.done then
            fade.done()
        end
    end
end)

-- Plays `anims` on the boss for `time` seconds, then its ready stance again.
local function BossAct(anims, time)
    Pose(model, 0, ANIM.stand)
    Pose(model, 0, PickAnim(model, anims))
    model.act = (model.act or 0) + 1
    local act = model.act
    C_Timer.After(time, function()
        if model.act == act and boss.fighting then
            Pose(model, 0, PickAnim(model, fight.anims.ready))
        end
    end)
end

local function BossSound(key)
    local id = fight.sounds[key]
    if id then
        pcall(PlaySound, id)
    end
end

local function NewButton(item, side)
    local button = CreateFrame("Button", nil, boss)
    button:SetSize(fight.button, fight.button)
    button:SetFrameLevel(model:GetFrameLevel() + 2)
    button:SetNormalTexture(item.icon)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button:RegisterForClicks("LeftButtonDown")
    button.item, button.side = item, side
    button:Hide()
    return button
end
local shield = NewButton(fight.shield, -1)
local sword = NewButton(fight.sword, 1)

-- Shield clicked: blocked, the boss strikes the shield (its attack cry and the shield's clang).
-- Not clicked: its blow lands (its critical attack cry).
function shield.Resolve(clicked, x, y)
    BossAct(fight.anims.strike, 0.8)
    if clicked then
        BossSound("attack")
        BossSound("block")
        Float("Blocked!", x, y, GREY, true)
        QUESTS.Note("block")
        return
    end
    -- Shield Wall (shop): once a fight (twice at level 2), the blow that would break a World
    -- Boss series is blocked. boss.walled counts the blows blocked so.
    if boss.hits > 0 and boss.walled < SHOP.Value("wall") and SHOP.Value("worldboss") > 0 then
        boss.walled = boss.walled + 1
        BossSound("attack")
        BossSound("block")
        bubble:ClearAllPoints()
        bubble:SetPoint("CENTER", shield, "CENTER")
        bubble.anim:Stop()
        bubble.anim:Play()
        Float("Shield Wall!", x, y, GOLD, true)
        return
    end
    boss.landed = true -- no "Win a boss fight without a blow landing" quest for this fight
    boss.hits = 0 -- World Boss: a blow that lands breaks the x10 series (user, 2026-12-06)
    BossSound("blow")
    -- Cursed: EVENTS.curse.boss.loss of the balance (as it was before the blow) on top.
    local curse = boss.cursed and CurseShare(EVENTS.curse.boss.loss) or 0
    local lost = Lose(SHOP.Scale(fight.shield.loss * (SHOP.Value("megaboss") > 0 and fight.mega.loss or 1)) + curse)
    Float(lost > 0 and "-" .. FormatKills(lost) or "Hit!", x, y, RED, true)
end

-- Sword clicked: a bleeding hit (the strike and the boss's wound cry), a hit in the row like a
-- giant's. Not clicked: the swing misses.
function sword.Resolve(clicked, x, y)
    if not clicked then
        BossSound("miss")
        Float("Missed", x, y, GREY)
        return
    end
    BossSound("bleed")
    BossSound("wound")
    BossAct(fight.anims.wound, 0.6)
    -- World Boss (shop): the nth hit of the series x world^(n - 1); a missed sword does not reset
    -- it (the assistant's reading), a missed shield does (shield.Resolve, the user's rule).
    boss.hits = boss.hits + 1
    local amount = SHOP.Gain(fight.sword.worth * (SHOP.Value("megaboss") > 0 and fight.mega.gain or 1)
        * (SHOP.Value("worldboss") > 0 and fight.world ^ (boss.hits - 1) or 1)
        * events.boost * SPELLS.Greed(x, y))
    -- Cursed: EVENTS.curse.boss.gain of the balance (as it was before the hit) on top.
    amount = amount + (boss.cursed and CurseShare(EVENTS.curse.boss.gain) or 0)
    Float(GainText(AddVirtualKills(amount), amount), x, y, GOLD, true)
    QUESTS.Note("strike")
end

local function Settle(button, showing, clicked)
    if not showing.live then
        return
    end
    showing.live = false
    local x, y = CenterOf(button)
    if button.current == showing then
        button:Hide()
    end
    button.Resolve(clicked, x, y)
end

for _, button in ipairs({ shield, sword }) do
    button:SetScript("OnClick", function(self)
        if self.current then
            Settle(self, self.current, true)
        end
    end)
end

-- Shows a button at a random place on its side for item.show seconds, then the next one after
-- item.every seconds, as long as it can still be settled before the fight ends.
local function Cycle(button, token)
    local item = button.item
    if events.token ~= token or not boss.fighting or GetTime() + item.show > boss.endAt then
        return
    end
    local x = button.side * (fight.size / 2 + fight.gap + math.random() * fight.gap)
    local y = (math.random() - 0.5) * (fight.size - fight.button)
    button:ClearAllPoints()
    button:SetPoint("CENTER", boss, "CENTER", x, y)
    local showing = { live = true, at = GetTime() }
    button.current = showing
    button:Show()
    C_Timer.After(item.show, function()
        if events.token == token then
            Settle(button, showing, false)
        end
    end)
    C_Timer.After(item.every[1] + math.random() * (item.every[2] - item.every[1]), function()
        Cycle(button, token)
    end)
end

local function HideBoss()
    boss.fighting, boss.fade = false, nil
    for _, button in ipairs({ shield, sword }) do
        button.current = nil
        button:Hide()
    end
    glow.anim:Stop()
    glow.curse.anim:Stop()
    glow.curse:Hide()
    SetGoldFog(model, false)
    ShowModel(model, false)
    boss:Hide()
end

function starters.boss(token)
    boss.fighting, boss.endAt, boss.landed, boss.hits, boss.walled = true, GetTime() + fight.time, false, 0, 0
    boss.cursed = events.cursed
    boss:SetAlpha(0)
    boss:Show()
    ShowModel(model, true)
    glow.anim:Play()
    if boss.cursed then
        SetGoldFog(model, true, EVENTS.curse.fog)
        glow.curse:Show()
        glow.curse.anim:Play()
    end
    BossAct(fight.anims.come, 1.5)
    BossSound("come")
    boss.fade = { t = 0, duration = 0.8 }
    C_Timer.After(1.5, function()
        Cycle(shield, token)
        Cycle(sword, token)
    end)
    C_Timer.After(fight.time, function()
        if events.token == token then
            boss.fighting = false
            if not boss.landed then
                QUESTS.Note("flawlessboss")
            end
            boss.fade = { t = 0, duration = 1, out = true, done = function()
                HideBoss()
                Finish(token)
            end }
        end
    end)
end

-- events.Stop: the boss goes at once.
events.stops[#events.stops + 1] = HideBoss

-- Companion Frenzy: the companion clicks the boss's shield and sword SPELLS.frenzy.reaction
-- seconds after they show.
events.fights[#events.fights + 1] = function(now)
    if not boss.fighting then
        return
    end
    for _, button in ipairs({ shield, sword }) do
        local showing = button.current
        if showing and showing.live and now - showing.at >= SPELLS.frenzy.reaction then
            Settle(button, showing, true)
        end
    end
end
