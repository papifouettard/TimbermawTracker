-- Raid bosses: what every raid boss shares (docs/raid-bosses.md, the user's rules of 2026-12-10):
-- gains capped at a boss's tier, "Raid Boss Approaching", the clicker paused, the fight's layer,
-- the player's life and its red flash, beams, music, the waiting button, victory and defeat.
-- Each boss is a file of its own (RaidBoss/CThun.lua) registering in raidBoss.fights[key]:
-- Start(boss) shows and runs the fight, Stop() clears it at once, Hurt(amount) wounds the boss.

local ADDON_NAME, ns = ...
local RAIDBOSS, COMPANION, TEXTURES, REWARDS = ns.RAIDBOSS, ns.COMPANION, ns.TEXTURES, ns.REWARDS
local REWARD_AT, db, Print, FormatKills = ns.REWARD_AT, ns.db, ns.Print, ns.FormatKills
local RewardText, Reached, frame, decor = ns.RewardText, ns.Reached, ns.frame, ns.decor
local AddFade, companion, StopIdle = ns.AddFade, ns.companion, ns.StopIdle
local raidBoss, events, StopRuns, Busy = ns.raidBoss, ns.events, ns.StopRuns, ns.Busy
local ScheduleRun, Refresh, Flash = ns.ScheduleRun, ns.Refresh, ns.Flash
local CenterOf = events.CenterOf

local GOLD, RED, GREY = { 1, 0.82, 0 }, { 1, 0.2, 0.15 }, { 0.8, 0.8, 0.8 }
local PURPLE = { 0.8, 0.45, 1 }

-- raidBoss.boss: the boss coming (approaching) or fought (fighting), nil otherwise; next: the boss
-- whose threshold the last capped gain reached; token: changes on every approach, start and end, so
-- a late timer of an older one does nothing; fights: by boss key, filled by the boss files.
raidBoss.boss, raidBoss.approaching, raidBoss.fighting, raidBoss.token = nil, false, false, 0
raidBoss.fights = {}
raidBoss.GOLD, raidBoss.RED, raidBoss.GREY, raidBoss.PURPLE = GOLD, RED, GREY, PURPLE

-- The lowest boss not beaten yet whose tier the lifetime total has reached: he waits for the
-- player (a player already past his tier when he was released, or a fight cut by a reload or a
-- logout, R3). Only one waits at a time; none while a boss comes or is fought.
function raidBoss.Waiting()
    if not ns.loaded or raidBoss.boss then
        return nil
    end
    for _, boss in ipairs(RAIDBOSS.bosses) do
        if not db.badges[boss.key] and db.virtualKills >= REWARD_AT[boss.tier] then
            return boss
        end
    end
    return nil
end

-- The clicker is paused (R4, R6): a boss comes, is fought, or waits.
function raidBoss.Blocks()
    return ns.loaded and (raidBoss.boss ~= nil or raidBoss.Waiting() ~= nil) or false
end

-- What a gain of `amount` keeps (R1, R2): nothing while the clicker is paused; up to the threshold
-- of the next boss not beaten yet, the rest lost. Returns the amount kept, and the threshold when
-- the gain reaches it (AddVirtualKills then sets the total to it exactly and calls Approach).
function raidBoss.Cap(amount)
    if raidBoss.Blocks() then
        return 0
    end
    local total = db.virtualKills
    for _, boss in ipairs(RAIDBOSS.bosses) do
        local at = REWARD_AT[boss.tier]
        if not db.badges[boss.key] and at > total then
            if total + amount >= at then
                raidBoss.next = boss
                return at - total, at
            end
            return amount
        end
    end
    return amount
end

-- The fight's layer: over the whole screen, in the window's strata above its furbolgs, taking no
-- clicks itself. The bosses, their adds, beams and bars live on it; the companion is raised above
-- it during a fight, so it covers the beams it blocks.
local layer = CreateFrame("Frame", nil, UIParent)
layer:SetAllPoints(UIParent)
layer:SetFrameStrata(frame:GetFrameStrata())
layer:SetFrameLevel(decor:GetFrameLevel() + 40)
raidBoss.layer = layer

-- Rising words and numbers on the layer ("Blocked!", "-200"), from a pool, as the golden events'.
do
    local texts, index = {}, 0
    for i = 1, 16 do
        local text = layer:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        text.anim = text:CreateAnimationGroup()
        local rise = text.anim:CreateAnimation("Translation")
        rise:SetOffset(0, 30)
        rise:SetDuration(1.2)
        rise:SetOrder(1)
        AddFade(text.anim, 1, 0, 1.2, 1)
        text.anim:SetScript("OnFinished", function() text:Hide() end)
        text:Hide()
        texts[i] = text
    end

    -- message rising from (x, y), from the screen's bottom left corner.
    function raidBoss.Float(message, x, y, color, big)
        index = index % #texts + 1
        local text = texts[index]
        text:SetFontObject(big and GameFontNormalHuge or GameFontNormalLarge)
        text:SetText(message)
        text:SetTextColor(unpack(color))
        text:ClearAllPoints()
        text:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", x, y)
        text:Show()
        text.anim:Stop()
        text.anim:Play()
    end
end

-- Big announcements in the upper middle of the screen ("Raid Boss Approaching", victory, defeat):
-- shown `seconds`, the last one fading.
do
    local board = CreateFrame("Frame", nil, UIParent)
    board:SetFrameStrata("HIGH")
    board:SetSize(760, 120)
    board:SetPoint("CENTER", UIParent, "CENTER", 0, 260)
    board:Hide()
    local text = board:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    local path, size = GameFontNormalHuge:GetFont()
    text:SetFont(path, math.floor(size * 1.4 + 0.5), "OUTLINE")
    text:SetAllPoints()
    text:SetJustifyH("CENTER")
    text:SetJustifyV("MIDDLE")
    board:SetScript("OnUpdate", function(self, elapsed)
        self.left = self.left - elapsed
        self:SetAlpha(math.max(0, math.min(1, self.left)))
        if self.left <= 0 then
            self:Hide()
        end
    end)

    function raidBoss.Announce(message, color, seconds)
        text:SetText(message)
        text:SetTextColor(unpack(color))
        board.left = seconds
        board:SetAlpha(1)
        board:Show()
    end
end

-- Red flash over the whole screen each time the player takes damage (R14). No sound (the user's).
local redFlash = CreateFrame("Frame", nil, UIParent)
redFlash:SetAllPoints(UIParent)
redFlash:SetFrameStrata("FULLSCREEN_DIALOG")
redFlash.texture = redFlash:CreateTexture(nil, "BACKGROUND")
redFlash.texture:SetAllPoints()
redFlash.texture:SetColorTexture(1, 0, 0, 1)
redFlash:SetAlpha(0)
redFlash.anim = redFlash:CreateAnimationGroup()
AddFade(redFlash.anim, RAIDBOSS.flash.alpha, 0, RAIDBOSS.flash.time, 1)
redFlash.anim:SetScript("OnFinished", function() redFlash:SetAlpha(0) end)

-- The player's life bar, centered at the bottom of the screen above the default action bar (R15).
local bar = CreateFrame("StatusBar", nil, layer)
bar:SetSize(RAIDBOSS.bar.width, RAIDBOSS.bar.height)
bar:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, RAIDBOSS.bar.y)
bar:SetFrameLevel(layer:GetFrameLevel() + 6)
bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
bar:SetStatusBarColor(0.1, 0.85, 0.2)
bar.bg = bar:CreateTexture(nil, "BACKGROUND")
bar.bg:SetAllPoints()
bar.bg:SetColorTexture(0, 0, 0, 0.7)
bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
bar.text:SetPoint("CENTER")
bar:Hide()
bar.life, bar.max = 0, 1

local function SyncPlayer()
    bar:SetMinMaxValues(0, bar.max)
    bar:SetValue(bar.life)
    bar.text:SetText("You: " .. bar.life .. " / " .. bar.max)
end

-- The player loses `amount` life points; at none the fight is lost.
function raidBoss.HurtPlayer(amount)
    -- No damage during a loading screen: the companion is hidden then and could block nothing.
    if not raidBoss.fighting or (frame.loading and amount ~= math.huge) then
        return
    end
    bar.life = math.max(0, bar.life - amount)
    SyncPlayer()
    redFlash.anim:Stop()
    redFlash:SetAlpha(RAIDBOSS.flash.alpha)
    redFlash.anim:Play()
    if bar.life <= 0 then
        raidBoss.Lose()
    end
end

-- How far (x, y) is from the player's life bar (from its rectangle, 0 inside it).
local function BarDistance(x, y)
    local cx, cy = CenterOf(bar)
    local dx = math.max(0, math.abs(x - cx) - bar:GetWidth() / 2)
    local dy = math.max(0, math.abs(y - cy) - bar:GetHeight() / 2)
    return math.sqrt(dx * dx + dy * dy)
end

-- The point of the segment (x1, y1)-(x2, y2) nearest to (cx, cy), if within the companion's box
-- radius of it, else nil.
local function Covers(x1, y1, x2, y2, cx, cy)
    local dx, dy = x2 - x1, y2 - y1
    local length = dx * dx + dy * dy
    local t = length > 0 and math.max(0, math.min(1, ((cx - x1) * dx + (cy - y1) * dy) / length)) or 0
    local px, py = x1 + dx * t, y1 + dy * t
    if (cx - px) ^ 2 + (cy - py) ^ 2 <= (COMPANION.size / 2) ^ 2 then
        return px, py
    end
    return nil
end

-- A beam: lines from its caster to the player's life bar (`segments` of them: more for a bent
-- beam, 1 by default) and a glow where it ends (on the bar, or on the companion blocking it).
-- beam.held: seconds blocked in a row; beam.hurt: seconds not blocked toward the next damage;
-- beam.damage: life points each `tick` seconds not blocked (`damage`, else RAIDBOSS.beam.damage).
-- Each segment is a thin core line (`lines`) over a wide, faint, additive one (`halos`), which
-- softens the edges and hides the joints between segments.
function raidBoss.NewBeam(color, segments, damage)
    local set = RAIDBOSS.beam
    local beam = { hurt = 0, held = 0, lines = {}, halos = {}, damage = damage or RAIDBOSS.beam.damage }
    for i = 1, segments or 1 do
        local halo = layer:CreateLine(nil, "BORDER")
        halo:SetThickness(set.halo)
        halo:SetColorTexture(color[1], color[2], color[3], set.haloAlpha)
        pcall(halo.SetBlendMode, halo, "ADD")
        halo:Hide()
        beam.halos[i] = halo
        local line = layer:CreateLine(nil, "ARTWORK")
        line:SetThickness(set.width)
        line:SetColorTexture(color[1] * 0.4 + 0.6, color[2] * 0.4 + 0.6, color[3] * 0.4 + 0.6, 1) -- whiter core
        line:Hide()
        beam.lines[i] = line
    end
    beam.glow = layer:CreateTexture(nil, "OVERLAY")
    beam.glow:SetTexture(TEXTURES.sparkle)
    beam.glow:SetBlendMode("ADD")
    beam.glow:SetVertexColor(color[1], color[2], color[3])
    beam.glow:SetSize(48, 48)
    beam.glow:Hide()
    return beam
end

function raidBoss.ShowBeam(beam, shown)
    beam.on, beam.hurt, beam.held = shown, 0, 0
    for i, line in ipairs(beam.lines) do
        line:SetShown(shown)
        beam.halos[i]:SetShown(shown)
    end
    beam.glow:SetShown(shown)
end

-- Draws a beam from (x, y), its caster, and runs it for `elapsed` seconds: while the companion does
-- not block it, beam.damage every `tick` seconds. Returns whether it is blocked.
-- path (optional): `along`, pixels from the bar's center where it ends; `bend`, pixels its middle
-- bows across the ray (a quadratic curve); `guard`, pixels around the caster where it cannot be
-- blocked (C'Thun's: else the companion parked at his eye would stop every path at once).
-- The companion blocks it where it covers the ray, but never within RAIDBOSS.beam.safe pixels of
-- the life bar (the user's yes): parked there it would stop every beam at once.
function raidBoss.RunBeam(beam, x, y, elapsed, path)
    local tx, ty = CenterOf(bar)
    tx = tx + (path and path.along or 0)
    local bend, guard = path and path.bend or 0, path and path.guard or 0
    local dx, dy = tx - x, ty - y
    local length = math.max(math.sqrt(dx * dx + dy * dy), 1)
    local qx, qy = (x + tx) / 2 - dy / length * bend, (y + ty) / 2 + dx / length * bend
    local cx, cy
    if companion:IsVisible() then
        cx, cy = CenterOf(companion.box)
        if BarDistance(cx, cy) <= RAIDBOSS.beam.safe or (cx - x) ^ 2 + (cy - y) ^ 2 <= guard ^ 2 then
            cx = nil
        end
    end
    local n, alpha = #beam.lines, 0.8 + 0.2 * math.sin(GetTime() * RAIDBOSS.beam.pulse * 2 * math.pi)
    local px, py, bx, by = x, y, nil, nil
    for i = 1, n do
        local line, halo = beam.lines[i], beam.halos[i]
        if bx then
            line:Hide()
            halo:Hide()
        else
            local t = i / n
            local u = 1 - t
            local nx, ny = u * u * x + 2 * u * t * qx + t * t * tx, u * u * y + 2 * u * t * qy + t * t * ty
            if cx then
                bx, by = Covers(px, py, nx, ny, cx, cy)
                if bx then
                    nx, ny = bx, by
                end
            end
            line:SetStartPoint("BOTTOMLEFT", UIParent, px, py)
            line:SetEndPoint("BOTTOMLEFT", UIParent, nx, ny)
            line:SetAlpha(alpha)
            line:Show()
            halo:SetStartPoint("BOTTOMLEFT", UIParent, px, py)
            halo:SetEndPoint("BOTTOMLEFT", UIParent, nx, ny)
            halo:SetAlpha(alpha)
            halo:Show()
            px, py = nx, ny
        end
    end
    beam.glow:ClearAllPoints()
    beam.glow:SetPoint("CENTER", UIParent, "BOTTOMLEFT", px, py)
    if bx then
        beam.held = beam.held + elapsed
        return true
    end
    beam.held = 0
    beam.hurt = beam.hurt + elapsed
    if beam.hurt >= RAIDBOSS.beam.tick then
        beam.hurt = beam.hurt - RAIDBOSS.beam.tick
        raidBoss.HurtPlayer(beam.damage)
    end
    return false
end

-- A random point (x, y, from the screen's bottom left) for something `size` pixels wide, on the
-- screen, above the player's life bar, and farther than `room` + size / 2 from each { x, y, room }
-- of `avoid` (the boss, other adds); with `near` ({ x, y, room }), its center within `room` of that
-- point too. 30 tries, then the last one.
function raidBoss.RandomSpot(size, avoid, near)
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    local half, low = size / 2, RAIDBOSS.bar.y + RAIDBOSS.bar.height + 40
    local left, right, bottom, top = half, width - half, low + half, height - half
    if near then -- draw within the square around `near` only, so most tries land in its circle
        left, right = math.max(left, near.x - near.room), math.min(right, near.x + near.room)
        bottom, top = math.max(bottom, near.y - near.room), math.min(top, near.y + near.room)
    end
    local x, y
    for _ = 1, 30 do
        x = left + math.random() * math.max(right - left, 0)
        y = bottom + math.random() * math.max(top - bottom, 0)
        local clear = not near or (x - near.x) ^ 2 + (y - near.y) ^ 2 <= near.room ^ 2
        for _, spot in ipairs(clear and avoid or {}) do
            if (x - spot.x) ^ 2 + (y - spot.y) ^ 2 < (spot.room + half) ^ 2 then
                clear = false
                break
            end
        end
        if clear then
            break
        end
    end
    return x, y
end

-- Music: the boss's tracks one after another, then again from the first (`lengths` start the next
-- one, the game telling nothing when a music ends). PlayMusic plays nothing while the game's music
-- is off (accepted by the user); StopMusic gives the zone music back.
local music = { token = 0 }

function music.Play(set)
    music.token = music.token + 1
    local token, index = music.token, 0
    local function Next()
        if music.token ~= token then
            return
        end
        index = index % #set.files + 1
        pcall(PlayMusic, set.files[index])
        C_Timer.After(set.lengths[index], Next)
    end
    Next()
end

function music.Stop()
    music.token = music.token + 1
    pcall(StopMusic)
end

-- The fight starts: whatever plays stops (R2), nothing pops until the end (R6, through Busy), the
-- companion stands still above the fight's layer and shows even when hidden in the options (R7),
-- the player's life is full.
local function StartFight(boss)
    raidBoss.token = raidBoss.token + 1
    raidBoss.boss, raidBoss.approaching, raidBoss.fighting = boss, false, true
    StopRuns()
    StopIdle()
    companion.frozen = true
    raidBoss.companionLevel = raidBoss.companionLevel or companion:GetFrameLevel()
    companion:SetFrameLevel(layer:GetFrameLevel() + 30)
    bar.max = RAIDBOSS.player.life
    bar.life = bar.max
    SyncPlayer()
    bar:Show()
    music.Play(boss.music)
    Refresh()
    raidBoss.fights[boss.key].Start(boss)
end

-- The boss comes (R2): "Raid Boss Approaching", and RAIDBOSS.approach seconds later the fight. The
-- event under way goes on meanwhile, every gain in it denied (Blocks, Cap). boss: raidBoss.next
-- if nil (the boss whose threshold a gain reached).
function raidBoss.Approach(boss)
    boss = boss or raidBoss.next
    if not boss or raidBoss.boss then
        return
    end
    raidBoss.token = raidBoss.token + 1
    raidBoss.boss, raidBoss.approaching = boss, true
    local token = raidBoss.token
    raidBoss.Announce("Raid Boss Approaching", RED, RAIDBOSS.approach + 1.5)
    pcall(PlaySound, SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959)
    raidBoss.Sync()
    C_Timer.After(RAIDBOSS.approach, function()
        if raidBoss.token == token then
            StartFight(boss)
        end
    end)
end

-- After a victory or a defeat: the music stops, the clicker comes back (unless another boss waits).
local function EndFight()
    raidBoss.token = raidBoss.token + 1
    raidBoss.boss, raidBoss.approaching, raidBoss.fighting = nil, false, false
    music.Stop()
    bar:Hide()
    companion.frozen = false
    if raidBoss.companionLevel then
        companion:SetFrameLevel(raidBoss.companionLevel)
        raidBoss.companionLevel = nil
    end
    Refresh()
    if frame:IsShown() and not Busy() then
        ScheduleRun()
    end
end

-- Victory (R11), called by the boss's file once his life is gone: his badge, the texts, his tier
-- announced as any milestone (if the peak has reached it: a dev fight may come earlier).
function raidBoss.Win()
    local boss = raidBoss.boss
    if not raidBoss.fighting then
        return
    end
    db.badges[boss.key] = true
    raidBoss.Announce(boss.texts.victory, GOLD, 9)
    Print("|cffffd100" .. boss.texts.victory .. "|r")
    Print("raid boss beaten: you earned the " .. boss.badge.name .. ".")
    for _, reward in ipairs(REWARDS) do
        if reward.key == boss.tier and Reached(reward) then
            Print("reward unlocked at " .. FormatKills(reward.kills) .. " virtual kills: " .. RewardText(reward) .. "!")
            Flash(false)
        end
    end
    EndFight()
end

-- Defeat (R12, R13): the fight is cleared, the lifetime total goes back to the threshold of the
-- boss's `defeat` tier, and db.spent goes down as much, so the bank (the balance) is untouched (it
-- may go below 0, F2); nothing unlocked or bought is taken back (unlocks read db.peakKills).
function raidBoss.Lose()
    local boss = raidBoss.boss
    if not raidBoss.fighting then
        return
    end
    raidBoss.fights[boss.key].Stop()
    local floor = REWARD_AT[boss.defeat]
    local lost = db.virtualKills - floor
    if lost > 0 then
        db.virtualKills = floor
        db.spent = db.spent - lost
    end
    raidBoss.Announce(boss.texts.defeat, RED, 9)
    Print("|cffff4030" .. boss.texts.defeat .. "|r Your virtual kills fall back to " .. FormatKills(floor)
        .. ", your bank is untouched.")
    EndFight()
end

-- The waiting button (R3, R4): under the window while a boss waits; a click brings him.
local wait = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
wait:SetSize(220, 30)
wait:SetPoint("TOP", frame, "BOTTOM", 0, -72)
wait:SetFrameLevel(decor:GetFrameLevel() + 5)
wait:Hide()
wait.glow = wait:CreateTexture(nil, "BACKGROUND")
wait.glow:SetTexture(TEXTURES.sparkle)
wait.glow:SetBlendMode("ADD")
wait.glow:SetVertexColor(1, 0.2, 0.1)
wait.glow:SetPoint("CENTER")
wait.glow:SetSize(300, 90)
wait.glow.anim = wait.glow:CreateAnimationGroup()
AddFade(wait.glow.anim, 0.2, 0.8, 0.9, 1)
wait.glow.anim:SetLooping("BOUNCE")
wait:SetScript("OnClick", function()
    local boss = raidBoss.Waiting()
    if boss then
        raidBoss.Approach(boss)
    end
end)
wait:SetScript("OnEnter", function(self)
    local boss = raidBoss.Waiting()
    if not boss then
        return
    end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(boss.name .. " awaits you")
    GameTooltip:AddLine("No furbolg pops up until you fight him. The shop stays open: buy what you need first.", 1, 1, 1, true)
    GameTooltip:Show()
end)
wait:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- Called by Refresh: the waiting button follows the boss waiting, if any.
function raidBoss.Sync()
    local boss = raidBoss.Waiting()
    wait:SetShown(boss ~= nil)
    if boss then
        wait:SetText("Fight " .. boss.name)
        if not wait.glow.anim:IsPlaying() then
            wait.glow.anim:Play()
        end
    else
        wait.glow.anim:Stop()
    end
end

-- A fight cut by a reload or a logout leaves the boss waiting; his music may still play.
function raidBoss.OnLoad()
    if raidBoss.Waiting() then
        pcall(StopMusic)
    end
end

-- Dev commands (TimbermawTracker.lua): a fight now, even before the tier; won or lost now.
function raidBoss.DevStart(boss)
    if not raidBoss.boss then
        raidBoss.Approach(boss)
    end
end

function raidBoss.DevWin()
    if raidBoss.fighting then
        raidBoss.fights[raidBoss.boss.key].Hurt(math.huge)
    end
end

function raidBoss.DevLose()
    if raidBoss.fighting then
        raidBoss.HurtPlayer(math.huge)
    end
end
