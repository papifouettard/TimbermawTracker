-- Golden event: the golden chain.

local ADDON_NAME, ns = ...
local RUN, EVENTS, SHOP, QUESTS, FormatKills = ns.RUN, ns.EVENTS, ns.SHOP, ns.QUESTS, ns.FormatKills
local events, AddVirtualKills, StartRun = ns.events, ns.AddVirtualKills, ns.StartRun
local GOLD, RED, Float, Lose = events.GOLD, events.RED, events.Float, events.Lose
local Finish, starters, Share = events.Finish, events.starters, events.Share
local CurseShare, GainText = events.CurseShare, ns.GainText

-- Golden chain: EVENTS.chain.count golden furbolgs one after another, running any way, each
-- worth `factor` times the one before (the clicked one being worth SHOP.Value("gold")); the
-- next pops once one is caught (by the player or the companion), the first one that gets away
-- ends the chain. Cursed (events.cursed): red runners, the chain goes on to the last one, each
-- one getting away takes EVENTS.curse.chain.loss of the balance, each caught gives `gain` of
-- it instead of its value, with no multiplier (the user's, 2026-12-06; Golden Tithe stays).
function starters.chain(token)
    local set, step, curse, missed = EVENTS.chain, 0, events.cursed and EVENTS.curse.chain, false
    -- Chain of Love (shop): a bigger factor and more runners.
    local love = SHOP.Value("love") > 0
    local count = set.count + (love and set.love.extra or 0)
    local factor = love and set.love.factor or set.factor
    local function Next()
        if events.token ~= token then
            return
        end
        step = step + 1
        local run = step <= count and StartRun(set.time, 1, true, true, true, curse)
        if not run then
            if step > count and not missed then
                QUESTS.Note("chain") -- every one of them caught
            end
            Finish(token)
            return
        end
        run.value = math.floor(SHOP.Value("gold") * factor ^ step * events.boost + 0.5)
        run.share = curse and curse.gain or nil -- cursed: worth that share alone (CatchRunner)
        run.onCatch = function(caught)
            -- Golden Tithe (shop): each runner also gives `tithe` of the balance.
            local tithe = SHOP.Value("tithe") > 0 and Share(set.tithe) or 0
            if tithe > 0 then
                Float("Tithe " .. GainText(AddVirtualKills(tithe), tithe), caught.x + RUN.size / 2,
                    caught.y + RUN.size + 14, GOLD)
            end
            C_Timer.After(set.gap, Next)
        end
        run.onEscape = function()
            if not curse then
                Finish(token)
                return
            end
            missed = true
            local lost = Lose(CurseShare(curse.loss))
            if lost > 0 then
                Float("Curse -" .. FormatKills(lost), run.x + RUN.size / 2, run.y + RUN.size + 10, RED, true)
            end
            C_Timer.After(set.gap, Next)
        end
    end
    Next()
end
