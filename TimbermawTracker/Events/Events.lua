-- Golden events (20000): what they share, the bonus and the tribute, and how one starts.

local ADDON_NAME, ns = ...
local RUN, EVENTS, SHOP, QUESTS, SOUNDS = ns.RUN, ns.EVENTS, ns.SHOP, ns.QUESTS, ns.SOUNDS
local db, FormatKills, Unlocked, Shows = ns.db, ns.FormatKills, ns.Unlocked, ns.Shows
local frame, AddFade, decor, companion, Refresh = ns.frame, ns.AddFade, ns.decor, ns.companion, ns.Refresh
local events, Busy, ScheduleRun = ns.events, ns.Busy, ns.ScheduleRun
local AddVirtualKills, SPELLS, GainText = ns.AddVirtualKills, ns.SPELLS, ns.GainText

-- Golden events (reward at 20000, the user's design; see EVENTS): a lone golden furbolg the player
-- clicks sets off one at random: a golden chain, a raid on the companion (only while it shows), a
-- bonus or a boss fight. events.active holds while one plays, so nothing pops meanwhile (Busy);
-- events.token changes on every start, end and stop, so the delayed steps of an older event do
-- nothing. Hiding the window stops them (StopRuns).

-- boost: what the event's gains (not its losses) are multiplied by, 2 when Ancestral Call chose it.
events.token, events.boost = 0, 1
local GOLD, GREEN, RED, GREY = { 1, 0.82, 0 }, { 0.4, 1, 0.4 }, { 1, 0.25, 0.2 }, { 0.8, 0.8, 0.8 }

-- Rising "+N", "-N" and words, from a pool of their own, above the furbolgs and the boss.
local layer = CreateFrame("Frame", nil, frame)
layer:SetAllPoints()
layer:SetFrameLevel(decor:GetFrameLevel() + 30)
local texts, textIndex = {}, 0
for i = 1, 16 do
    local text = layer:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    local anim = text:CreateAnimationGroup()
    local rise = anim:CreateAnimation("Translation")
    rise:SetOffset(0, 30)
    rise:SetDuration(1.2)
    rise:SetOrder(1)
    AddFade(anim, 1, 0, 1.2, 1)
    anim:SetScript("OnFinished", function() text:Hide() end)
    text.anim = anim
    text:Hide()
    texts[i] = text
end

-- message rising from (x, y), from the screen's bottom left corner; big for the bonus and the boss.
local function Float(message, x, y, color, big)
    textIndex = textIndex % #texts + 1
    local text = texts[textIndex]
    text:SetFontObject(big and GameFontNormalHuge or GameFontNormalLarge)
    text:SetText(message)
    text:SetTextColor(unpack(color))
    text:ClearAllPoints()
    text:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", x, y)
    text:Show()
    text.anim:Stop()
    text.anim:Play()
end

-- Center of a frame, from the screen's bottom left corner, in UIParent's scale.
local function CenterOf(region)
    local x, y = region:GetCenter()
    local scale = region:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return x * scale, y * scale
end

-- Takes `amount` (multipliers already applied) off the shop balance, never below 0, and returns
-- what was taken: db.spent grows, db.virtualKills (the lifetime total) never goes down.
local function Lose(amount)
    local lost = math.min(amount, SHOP.Balance())
    if lost > 0 then
        db.spent = db.spent + lost
        Refresh()
    end
    return lost
end

-- The event of `token` is over: the next pop is scheduled once nothing is left on the screen.
local function Finish(token)
    if events.token ~= token then
        return
    end
    events.active, events.boost, events.cursed = false, 1, false
    events.token = events.token + 1
    if frame:IsShown() and not Busy() then
        ScheduleRun()
    end
end

-- Each kind of event is a file of its own (Chain.lua, Raid.lua, Boss.lua...) that registers in
-- these: starters[kind](token, caught) plays it; a function in stops clears what it shows
-- (called by events.Stop); one in fights lets Companion Frenzy fight it (events.CompanionFight).
local starters, stops, fights = {}, {}, {}

-- `share` of the balance, with the event's boost and no other multiplier: the bonus and Golden
-- Tithe, which follow the balance as it grows.
local function Share(share)
    return math.floor(SHOP.Balance() * share * events.boost)
end

-- `share` of the balance as it is now, with no multiplier nor boost: the curse's gains and losses.
local function CurseShare(share)
    return math.floor(SHOP.Balance() * share)
end

-- Where the bonus and the tribute rise: over the golden furbolg caught, else the screen's center.
local function CaughtPoint(caught)
    if caught then
        return caught.x + RUN.size / 2, caught.y + RUN.size + 10
    end
    return UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
end

-- Bonus: a share of the balance, rising where the golden furbolg was caught. No multiplier
-- (combo, Well Fed): the share alone (user's rule, 2026-12-04), raised by Lucky Find (shop).
function starters.bonus(token, caught)
    local x, y = CaughtPoint(caught)
    local amount = math.max(1, Share(SHOP.Value("lucky")))
    Float("Lucky find! " .. GainText(AddVirtualKills(amount), amount), x, y, GOLD, true)
    PlaySound(SOUNDS.catch)
    Finish(token)
end

-- Tribute: the bonus the other way, EVENTS.tribute.share of the balance taken (never the
-- lifetime total), with no multiplier and no boost.
function starters.tribute(token, caught)
    local x, y = CaughtPoint(caught)
    local lost = Lose(math.floor(SHOP.Balance() * EVENTS.tribute.share))
    Float("Tribute! -" .. FormatKills(lost), x, y, RED, true)
    PlaySound(SOUNDS.cry)
    Finish(token)
end

-- Everything of the current event goes, at once (window hidden, pops off, a new event).
function events.Stop()
    events.active, events.boost, events.cursed = false, 1, false
    events.token = events.token + 1
    for _, stop in ipairs(stops) do
        stop()
    end
end

-- kind: an EVENTS key (also the dev command `event`); caught: the run of the golden furbolg
-- that set it off, if any; boost: what its gains are multiplied by (Ancestral Call), 1 if nil;
-- cursed: C'Thun's curse is on it (events.cursed, EVENTS.curse).
function events.Play(kind, caught, boost, cursed)
    events.Stop()
    events.active, events.boost, events.cursed = true, boost or 1, cursed or false
    if events.cursed then
        SPELLS.Decurse()
    end
    QUESTS.Note("event", kind)
    if kind == "boss" then
        QUESTS.Note("boss")
    end
    starters[kind](events.token, caught)
end

-- Companion Frenzy (spell): the companion fights the event in progress for the player, called
-- every tenth of a second while it is in effect, through the fights of the event files (it hits
-- raiders, clicks the boss's shield and sword).
function events.CompanionFight(now)
    if not events.active then
        return
    end
    for _, fight in ipairs(fights) do
        fight(now)
    end
end

-- A lone golden furbolg was clicked: from its tier the tribute EVENTS.tribute.odds of the
-- time, else one of the others at random, the raid only while the companion shows. From the
-- curse's tier a chain, boss or raid is cursed one time in EVENTS.curse.odds[kind].
function events.Start(caught)
    if events.active or not frame:IsShown() or ns.raidBoss.Blocks() then
        return
    end
    if Unlocked(EVENTS.tribute.from) and math.random() < EVENTS.tribute.odds then
        events.Play("tribute", caught)
        return
    end
    local kinds = { "chain", "bonus", "boss" }
    if Shows("companion") and companion:IsVisible() then
        kinds[#kinds + 1] = "raid"
    end
    local kind = kinds[math.random(#kinds)]
    local odds = EVENTS.curse.odds[kind]
    events.Play(kind, caught, nil, odds and Unlocked(EVENTS.curse.from) and math.random(odds) == 1)
end

-- Shared with the other files of the addon.
events.GOLD, events.GREEN, events.RED, events.GREY, events.Float = GOLD, GREEN, RED, GREY, Float
events.CenterOf, events.Lose, events.Finish, events.starters = CenterOf, Lose, Finish, starters
events.stops, events.fights = stops, fights
events.Share, events.CurseShare = Share, CurseShare
