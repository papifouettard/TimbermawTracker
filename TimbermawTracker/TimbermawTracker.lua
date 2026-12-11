-- Timbermaw Tracker: game events (load, reputation, kills) and the slash commands. Loaded last.

local ADDON_NAME, ns = ...
local DEV_MODE, DEV_SUFFIX, SLASH, FACTIONS = ns.DEV_MODE, ns.DEV_SUFFIX, ns.SLASH, ns.FACTIONS
local FACTION_KEYS, CAPS, STANDING_KEYS = ns.FACTION_KEYS, ns.CAPS, ns.STANDING_KEYS
local COMPANION, EVENTS, SHOP, SPELLS = ns.COMPANION, ns.EVENTS, ns.SHOP, ns.SPELLS
local QUESTS, REWARDS, THEMES, DEFAULTS, db = ns.QUESTS, ns.REWARDS, ns.THEMES, ns.DEFAULTS, ns.db
local charDb, countedDeaths, FormatKills = ns.charDb, ns.countedDeaths, ns.FormatKills
local Print, REWARD_AT, Unlocked, options = ns.Print, ns.REWARD_AT, ns.Unlocked, ns.options
local RewardText, StandingName, diplomat = ns.RewardText, ns.StandingName, ns.diplomat
local killCap, frame, Pose, ShowModel = ns.killCap, ns.frame, ns.Pose, ns.ShowModel
local SetGoldFog = ns.SetGoldFog
local GOLD_FOG, companion, PlaceCompanion = ns.GOLD_FOG, ns.companion, ns.PlaceCompanion
local head, StopIdle, After, IDLE_SCENES = ns.head, ns.StopIdle, ns.After, ns.IDLE_SCENES
local StartIdle, Cheer, Flash, Refresh = ns.StartIdle, ns.Cheer, ns.Flash, ns.Refresh
local events, Busy, ScheduleRun, StopRuns = ns.events, ns.Busy, ns.ScheduleRun, ns.StopRuns

local function PlaceFrame()
    frame:ClearAllPoints()
    if db.point then
        frame:SetPoint(db.point[1], UIParent, db.point[2], db.point[3], db.point[4])
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 200)
    end
end

local function SetShown(shown)
    db.shown = shown
    frame:SetShown(shown)
    if not shown then
        StopRuns()
    elseif not Busy() then
        ScheduleRun()
    end
    Refresh()
end

-- Events --------------------------------------------------------------------

-- The combat log is refused on this client, so a kill is a furbolg seen dying (as target, focus
-- or nameplate) while tapped by the player or their group. UNIT_HEALTH does not fire when a
-- corpse is targeted later, so only deaths seen as they happen are counted.
local function OnUnitHealth(unit)
    if not charDb or not UnitIsDead(unit) or UnitIsTapDenied(unit) then
        return
    end
    local guid = UnitGUID(unit)
    -- The client may hand out a GUID as a secret value (12.0 API): it cannot be a table key,
    -- compared or split, so that death cannot be identified and is not counted.
    if not guid or (issecretvalue and issecretvalue(guid)) or countedDeaths[guid] then
        return
    end
    -- Creature GUID: "Creature-0-server-instance-zone-npcId-spawn".
    local unitType, _, _, _, _, npcId = strsplit("-", guid)
    if unitType ~= "Creature" then
        return
    end
    for _, key in ipairs(FACTION_KEYS) do
        local faction = FACTIONS[key]
        if faction.mobs[tonumber(npcId)] then
            countedDeaths[guid] = true
            charDb[faction.killsKey] = (charDb[faction.killsKey] or 0) + 1
            local killedAt = GetTime()
            C_Timer.After(killCap.wait, function()
                killCap.Judge(key, killedAt)
                Refresh()
            end)
            Refresh()
            return
        end
    end
end

frame:SetScript("OnEvent", function(_, event, arg1)
    if event == "UNIT_HEALTH" then
        OnUnitHealth(arg1)
        return
    end
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON_NAME then
            return
        end
        -- TimbermawTrackerDB (TimbermawTrackerDevDB for the development copy), as the .toc says.
        -- Its fields are copied into db, the table every file holds since its load, and the
        -- global then names db, so the game saves db.
        for key, value in pairs(_G[ADDON_NAME .. "DB"] or {}) do
            db[key] = value
        end
        _G[ADDON_NAME .. "DB"] = db
        ns.loaded = true
        for key, value in pairs(DEFAULTS) do
            if db[key] == nil then
                db[key] = value
            end
        end
        if not FACTIONS[db.faction] then
            db.faction = DEFAULTS.faction
        end
        -- Before raid bosses, unlocks read the lifetime total: the peak starts there.
        db.peakKills = math.max(db.peakKills, db.virtualKills)
        -- Items or levels taken out of the shop (SHOP.retired): what was spent on them comes back,
        -- once, and the item keeps the levels it still has.
        for key, prices in pairs(SHOP.retired) do
            local level = db.shop[key]
            local kept = SHOP.items[key] and #SHOP.items[key].prices or 0
            if level and level > kept then
                -- Never below 0 through the refund, but a raid boss defeat may already have put it
                -- there (docs/raid-bosses.md, F2): that is kept.
                local floor = math.min(db.spent, 0)
                for n = kept + 1, math.min(level, #prices) do
                    db.spent = db.spent - prices[n]
                end
                db.spent = math.max(db.spent, floor)
                db.shop[key] = kept > 0 and kept or nil
            end
        end
        -- Until 2.6.0, db.cap was the Timbermaw kill cap set with `/grume cap`.
        if db.cap then
            killCap.State("timbermaw").assumed = killCap.State("timbermaw").assumed or db.cap
            db.cap = nil
        end
        -- Until 2.13.0, db.diplo was the Diplomat rank set by hand with `/grume diplo 0-5`.
        db.diplo = nil
        for key, value in pairs(_G[ADDON_NAME .. "CharDB"] or {}) do
            charDb[key] = value
        end
        _G[ADDON_NAME .. "CharDB"] = charDb
        charDb.kills = charDb.kills or 0
        PlaceFrame()
        PlaceCompanion()
        ns.raidBoss.OnLoad()
        SetShown(db.shown)
        return
    end
    -- From the start of a loading screen to its end, the window and the companion are hidden, so
    -- no 3D model of the addon is drawn, animated or loaded while the game reloads the world, and
    -- every OnUpdate (all on the window or the companion) pauses. Suspected cause, unconfirmed:
    -- players froze on loading screens, the game window flickering (2026-12-05). frame.loading,
    -- not a local: Refresh (UI/Window.lua) reads it too.
    -- Every model is also emptied (ClearModel), so the game holds none of their resources while it
    -- rebuilds its rendering. Why: on 2026-12-06 the user's game (DX12) failed to create render
    -- targets on a loading screen and looped on restarting its graphics device; whether the
    -- addon's models take part in it is unproven. At the end, the models still shown (in the
    -- window: runners, head, statuette...) get their creature, pose and gold fog again.
    if event == "LOADING_SCREEN_ENABLED" then
        frame.loading = true
        frame:Hide()
        ShowModel(companion, false)
        for _, model in ipairs(frame.models) do
            pcall(model.ClearModel, model)
        end
        return
    end
    if event == "LOADING_SCREEN_DISABLED" then
        frame.loading = nil
        if not ns.loaded then
            return
        end
        for _, model in ipairs(frame.models) do
            if model:IsShown() then
                model:Hide()
                ShowModel(model, true) -- sets its creature again, retrying until it is loaded
                if model.golden then
                    SetGoldFog(model, true)
                end
            end
        end
        frame:SetShown(db.shown)
        Refresh() -- shows the companion again, its creature set anew
        return
    end
    if event == "PLAYER_ENTERING_WORLD" or event:find("^TRAIT_") then
        diplomat.Update()
    end
    Refresh()
end)

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
-- The Legacy Tree loaded or changed (Diplomat rank). In pcall: a client without them refuses them.
for _, event in ipairs({ "TRAIT_CONFIG_LIST_UPDATED", "TRAIT_CONFIG_UPDATED", "TRAIT_NODE_CHANGED" }) do
    pcall(frame.RegisterEvent, frame, event)
end
-- Loading screens (in pcall too: a client without them refuses them, and nothing is hidden).
for _, event in ipairs({ "LOADING_SCREEN_ENABLED", "LOADING_SCREEN_DISABLED" }) do
    pcall(frame.RegisterEvent, frame, event)
end
frame:RegisterEvent("UPDATE_FACTION")
frame:RegisterEvent("BAG_UPDATE")
frame:RegisterEvent("PLAYERBANKSLOTS_CHANGED")
frame:RegisterEvent("UNIT_HEALTH")
frame:RegisterEvent("CVAR_UPDATE") -- enemy nameplates switched on or off

-- Slash commands ------------------------------------------------------------

local function PrintRewards()
    Print("virtual kills: " .. FormatKills(db.virtualKills) .. ". Rewards:")
    for _, reward in ipairs(REWARDS) do
        local unlocked = ns.Reached(reward)
        if unlocked or not reward.secret then
            local mark = unlocked and "|cff00ff00[x]|r " or "|cff999999[ ]|r "
            DEFAULT_CHAT_FRAME:AddMessage(mark .. FormatKills(reward.kills) .. ": " .. RewardText(reward))
        end
    end
end

-- /grume and /timbermaw; /grumedev and /timbermawdev for the development copy.
local SLASH_KEY = ADDON_NAME:upper()
_G["SLASH_" .. SLASH_KEY .. "1"] = SLASH
_G["SLASH_" .. SLASH_KEY .. "2"] = "/timbermaw" .. DEV_SUFFIX:lower()
SlashCmdList[SLASH_KEY] = function(input)
    local cmd, arg = strtrim(input or ""):lower():match("^(%S*)%s*(.-)$")
    if cmd == "" then
        SetShown(not frame:IsShown())
    elseif cmd == "cap" and CAPS[arg] then
        -- For the faction shown; what the addon saw is forgotten and its watch starts over.
        local state = killCap.State(db.faction)
        state.assumed, state.seen, state.gain = arg, nil, nil
        Print(FACTIONS[db.faction].title .. ": kills assumed to stop giving rep at " .. StandingName(CAPS[arg])
            .. ", until the addon sees where they stop.")
        Refresh()
    elseif DEV_MODE and cmd == "capseen" and (STANDING_KEYS[arg] or arg == "off") then
        -- Sets the kill cap seen for the faction shown, to test the window.
        killCap.State(db.faction).seen = STANDING_KEYS[arg]
        Refresh()
    elseif cmd == "diplo" then
        -- Not listed by the help: reads the Diplomat rank again and says whether the Legacy Tree
        -- could be read, to check the detection in game.
        diplomat.Update()
        local rank, read = diplomat.Rank()
        if read then
            Print("Diplomat rank " .. rank .. " (+" .. rank * 2 .. "% rep), read from your Legacy Tree.")
        else
            Print("The Legacy Tree cannot be read: no Diplomat bonus counted.")
        end
        Refresh()
    elseif cmd == "reset" then
        db.point, db.width, db.companion, db.companionAt = nil, nil, nil, nil
        PlaceFrame()
        PlaceCompanion()
        SetShown(true)
    elseif cmd == "rewards" then
        PrintRewards()
    elseif cmd == "options" then
        options.Toggle()
    elseif DEV_MODE and cmd == "shop" and arg == "reset" then
        -- Gives back every virtual kill spent and clears the levels bought, to test the shop again.
        db.spent, db.shop = 0, {}
        Print("shop reset: nothing bought, " .. FormatKills(SHOP.Balance()) .. " to spend.")
        Refresh()
    elseif DEV_MODE and cmd == "bank" and tonumber(arg) and tonumber(arg) >= 0 then
        -- Sets the bank balance by moving db.spent, keeping the levels bought. A balance above the
        -- lifetime total raises it first, crossing the milestones as the vkills command does, and
        -- stopping at a raid boss's threshold as in play (that boss then comes). The balance is set
        -- even so: db.spent then goes below 0, as after a raid boss defeat.
        local target = math.floor(tonumber(arg))
        if target > db.virtualKills then
            local wanted = target - db.virtualKills
            if ns.AddVirtualKills(wanted, true) == wanted then
                db.virtualKills = target -- exact, whatever the float sum gave
                db.peakKills = math.max(db.peakKills, target)
            end
        end
        db.spent = db.virtualKills - target
        Print("bank set to " .. FormatKills(SHOP.Balance()) .. " (virtual kills "
            .. FormatKills(db.virtualKills) .. ").")
        Refresh()
    elseif DEV_MODE and cmd == "shop" and arg:match("^set ") then
        -- shop set <key> <level>: sets an item's level for free, ignoring milestones and prices.
        local key, level = arg:match("^set%s+(%S+)%s+(%d+)$")
        local item = key and SHOP.items[key]
        if not item then
            Print("usage: shop set <item key> <level>; keys: bait eye gold heavy thicc frenzy dense aggedon combo stack mega ultra giga ultimate giant giantcrush giantburst megaboss worldboss wall ready crush t25 aq20 aq40 beefy love tithe lucky fed associate best greeeed innervate shamelem elder decursive scribble questie")
        else
            db.shop[key] = math.min(tonumber(level), #item.prices)
            Print(item.name .. " set to level " .. db.shop[key] .. ": " .. item.Describe(SHOP.Value(key)) .. ".")
            Refresh()
        end
    elseif cmd == "shop" then
        if Unlocked("shop") then
            SHOP.Toggle()
        else
            Print("the shop unlocks at " .. FormatKills(REWARD_AT.shop) .. " virtual kills.")
        end
    elseif cmd == "spells" then
        if Unlocked("powers") then
            SPELLS.Toggle()
        else
            Print("spells unlock at " .. FormatKills(REWARD_AT.powers) .. " virtual kills.")
        end
    elseif cmd == "quests" then
        if Unlocked("quests") then
            QUESTS.Toggle()
        else
            Print("quests unlock at " .. FormatKills(REWARD_AT.quests) .. " virtual kills.")
        end
    elseif DEV_MODE and cmd == "quest" and (arg == "offer" or arg == "finish" or arg == "reset"
            or (arg:match("^sim%s+%d+$") and tonumber(arg:match("%d+")) > 0)) then
        -- offer: the companion offers a quest at the next tick (if the log has room); finish:
        -- every quest in the log is done now, each giving its reward; reset: no quest, no item;
        -- sim <n>: n random quests done at once, rewards kept and counted.
        if arg == "offer" then
            db.quests.wait = 0
            Print("the companion offers a quest within a second, if the log has room.")
        elseif arg == "reset" then
            QUESTS.Reset()
        elseif arg ~= "finish" then
            QUESTS.Simulate(math.min(tonumber(arg:match("%d+")), 100000))
        else
            for i = #(db.quests.active or {}), 1, -1 do
                QUESTS.Complete(i)
            end
        end
    elseif DEV_MODE and cmd == "mana" and tonumber(arg) then
        -- Sets the spells' mana, to test them.
        db.mana, db.manaTime = math.max(0, math.min(math.floor(tonumber(arg)), SPELLS.Max())), 0
        Print("mana set to " .. db.mana .. ".")
        Refresh()
    elseif cmd == "pop" and (arg == "" or arg == "on" or arg == "off") then
        if arg == "" then
            options.SetPop(not db.pop)
        else
            options.SetPop(arg == "on")
        end
        Print("furbolgs " .. (db.pop and "pop up on the screen again." or "no longer pop up."))
    elseif cmd == "theme" and (arg == "off"
            or THEMES[arg] and (REWARD_AT[arg] or SHOP.Levels(SHOP.items[arg]) > 0)) then
        -- A shop theme of a milestone not reached yet is not named (the 1B one is the secret's).
        if arg == "off" then
            options.SetTheme(nil)
            Print("theme off.")
        elseif SHOP.ThemeOwned(arg) then
            options.SetTheme(arg)
            Print(arg .. " theme on.")
        elseif REWARD_AT[arg] then
            Print("the " .. arg .. " theme unlocks at " .. FormatKills(REWARD_AT[arg]) .. " virtual kills.")
        else
            Print("the " .. arg .. " theme is in the shop.")
        end
    elseif DEV_MODE and cmd == "fur" and (tonumber(arg) or arg == "off") then
        -- Session only: tries another furbolg NPC on the companion, to pick the shop's furs.
        companion.furTest = tonumber(arg)
        Refresh()
        Print("companion " .. (companion.furTest and ("as NPC " .. companion.furTest) or "fur back to the shop's") .. ".")
    elseif DEV_MODE and cmd == "preview" and (STANDING_KEYS[arg] or arg == "off") then
        frame.preview = STANDING_KEYS[arg]
        SetShown(true)
        Flash(true)
        Cheer()
    elseif DEV_MODE and cmd == "furbolg"
            and (arg == "" or arg == "golden" or arg == "swarm" or arg == "goldswarm" or arg == "giant") then
        SetShown(true)
        ns.StartPop(arg ~= "" and arg or nil)
    elseif DEV_MODE and cmd == "idle" and IDLE_SCENES[arg] then
        SetShown(true)
        if companion:IsShown() then
            StartIdle(arg)
        end
    elseif DEV_MODE and cmd == "wander" then
        -- The companion walks to a new spot now, even before the wander is unlocked.
        SetShown(true)
        if companion:IsShown() and not companion.Wander() then
            Print("no spot on the screen for the companion to wander to.")
        end
    elseif DEV_MODE and cmd == "rush" and (arg == "" or (tonumber(arg) and tonumber(arg) > 0)) then
        -- Session only: the companion rushes from now on, even before the reward, at that speed
        -- (pixels per second); report the speed that feels right so it becomes the default.
        COMPANION.rush.forced = true
        if arg ~= "" then
            COMPANION.rush.speed = tonumber(arg)
        end
        Print("companion rush on, at " .. COMPANION.rush.speed .. " pixels per second.")
        SetShown(true)
    elseif DEV_MODE and cmd == "event" and EVENTS[(arg:match("^(%a+)"))] and not arg:match("^curse") then
        -- A golden event now, even before the reward; "<kind> cursed": with C'Thun's curse.
        local kind, cursed = arg:match("^(%a+)%s*(%a*)$")
        SetShown(true)
        if kind == "raid" and not companion:IsVisible() then
            Print("the raid needs the companion on the screen.")
        elseif kind then
            events.Play(kind, nil, nil, cursed == "cursed")
        end
    elseif DEV_MODE and cmd == "cthun" and arg:match("^%d+%s+[%d%.]+$") then
        -- Session only: C'Thun's portrait as that NPC at that portrait zoom (0 to 1); report the
        -- values that look right so they become the defaults.
        local npc, zoom = arg:match("^(%d+)%s+([%d%.]+)$")
        EVENTS.curse.cthun.npc, EVENTS.curse.cthun.zoom = tonumber(npc), tonumber(zoom)
        head.npc = nil -- ApplyRewards sets it again
        Refresh()
        Print("C'Thun portrait: NPC " .. npc .. ", zoom " .. zoom .. " (shows from tier 7 only).")
    elseif DEV_MODE and cmd == "bosssound" and arg:match("^%a+%s+%d+$") then
        -- Session only: a sound kit of the boss fight (a key of EVENTS.boss.sounds), played once;
        -- report the IDs that sound right so they become the defaults.
        local key, id = arg:match("^(%a+)%s+(%d+)$")
        if EVENTS.boss.sounds[key] then
            EVENTS.boss.sounds[key] = tonumber(id)
            local ok, played = pcall(PlaySound, tonumber(id))
            Print("boss " .. key .. " sound " .. id .. (ok and played and "." or ": nothing played."))
        end
    elseif DEV_MODE and cmd == "questsound" and arg:match("^%a+%s+%d+$") then
        -- Session only: a quest sound kit (accept, done, abandon), played once; report the IDs
        -- that sound right so they become the defaults.
        local key, id = arg:match("^(%a+)%s+(%d+)$")
        if QUESTS.sounds[key] then
            QUESTS.sounds[key] = tonumber(id)
            local ok, played = pcall(PlaySound, tonumber(id))
            Print("quest " .. key .. " sound " .. id .. (ok and played and "." or ": nothing played."))
        end
    elseif DEV_MODE and cmd == "flag" and arg:match("^%S+%s+%S+%s+%S+$") then
        -- Session only: the pole's foot (x, y from the model's center) and when it shows (seconds),
        -- then the flag scene plays; report the values that put it in its hand.
        local x, y, delay = arg:match("^(%S+)%s+(%S+)%s+(%S+)$")
        if tonumber(x) and tonumber(y) and tonumber(delay) then
            local set = COMPANION.flag
            set.x, set.y, set.delay = tonumber(x), tonumber(y), tonumber(delay)
            SetShown(true)
            if companion:IsShown() then
                StartIdle("flag")
                Print("flag at x " .. set.x .. ", y " .. set.y .. ", after " .. set.delay
                    .. " s, on animation " .. tostring(companion.anim) .. ".")
            end
        end
    elseif DEV_MODE and cmd == "tilt" and arg:match("^%S+%s+%S+$") then
        -- Session only: the drag's lean (COMPANION.drag.tilt, negative to lean the other way, and
        -- maxTilt in radians); report the values that feel right so they become the defaults.
        local tilt, max = arg:match("^(%S+)%s+(%S+)$")
        if tonumber(tilt) and tonumber(max) then
            local set = COMPANION.drag
            set.tilt, set.maxTilt = tonumber(tilt), tonumber(max)
            Print("drag tilt " .. set.tilt .. ", at most " .. set.maxTilt .. " radians"
                .. (companion.SetRoll and "." or ": this client has no SetRoll on models, no lean."))
        end
    elseif DEV_MODE and cmd == "anim" and tonumber(arg) then
        -- Plays one AnimationData ID on the companion for 10 seconds, as a scene (no idle scene
        -- cuts it), and says whether the model reports having it.
        SetShown(true)
        if companion:IsShown() then
            local id = math.floor(tonumber(arg))
            StopIdle()
            local scene = {}
            companion.scene = scene
            Pose(companion, COMPANION.facing, id)
            local ok, has = pcall(companion.HasAnimation, companion, id)
            Print("companion animation " .. id .. ": "
                .. (ok and (has and "the model has it" or "the model lacks it") or "the client cannot tell")
                .. ". Seated again in 10 seconds.")
            After(scene, 10, StopIdle)
        end
    elseif DEV_MODE and cmd == "fog"and tonumber(arg:match("^(%S+)%s") or "")
            and tonumber(arg:match("%s(%S+)$") or "") then
        -- Session only: report the values that look right so they become GOLD_FOG's defaults.
        GOLD_FOG.near, GOLD_FOG.far = tonumber(arg:match("^(%S+)%s")), tonumber(arg:match("%s(%S+)$"))
        Print("gold fog near " .. GOLD_FOG.near .. ", far " .. GOLD_FOG.far .. ".")
        SetShown(true)
        ns.StartPop("golden")
    elseif DEV_MODE and cmd == "vkills" and tonumber(arg) and tonumber(arg) >= 0 then
        -- Going up crosses the milestones as in play, so their message and sound come too, and
        -- stops at a raid boss's threshold as in play (that boss then comes). Going down sets the
        -- lifetime total and the peak there, so the rewards above it lock again, as before the peak.
        local target = math.floor(tonumber(arg))
        if target > db.virtualKills then
            local wanted = target - db.virtualKills
            if ns.AddVirtualKills(wanted, true) == wanted then
                db.virtualKills = target -- exact, whatever the float sum gave
                db.peakKills = math.max(db.peakKills, target)
            end
        else
            db.virtualKills, db.peakKills = target, target
        end
        Print("virtual kills set to " .. FormatKills(db.virtualKills) .. ".")
        Refresh()
    elseif DEV_MODE and cmd == "raidboss" then
        -- start [key]: that raid boss now (C'Thun by default), even before his tier; win / lose:
        -- the fight under way ends so; badge [key] on|off: his badge given or taken; size <px>
        -- <facing> <cam>: C'Thun's model for the session (cam: camera distance, larger = smaller).
        local raidBoss, RAIDBOSS = ns.raidBoss, ns.RAIDBOSS
        local sub, rest = arg:match("^(%a+)%s*(.*)$")
        if sub == "start" then
            local boss = RAIDBOSS.bosses[rest ~= "" and rest or "cthun"]
            if boss then
                raidBoss.DevStart(boss)
            end
        elseif sub == "win" then
            raidBoss.DevWin()
        elseif sub == "lose" then
            raidBoss.DevLose()
        elseif sub == "badge" then
            local first, second = rest:match("^(%a+)%s*(%a*)$")
            local key, state = second ~= "" and first or "cthun", second ~= "" and second or first
            local boss = RAIDBOSS.bosses[key]
            if boss and (state == "on" or state == "off") then
                db.badges[boss.key] = state == "on" or nil
                Print(boss.badge.name .. (state == "on" and " given." or " taken."))
                Refresh()
            end
        elseif sub == "size" then
            local size, facing, cam = rest:match("^(%S+)%s*(%S*)%s*(%S*)$")
            raidBoss.DevSize(tonumber(size), tonumber(facing), tonumber(cam))
        else
            Print("raidboss start|win|lose|badge on|off|size <px> <facing> <cam>")
        end
    else
        -- The dev commands (preview, furbolg, idle, fog, vkills, bank, shop reset, event...) are left out on purpose: the user wants
        -- only the player commands listed, even on the development machine.
        Print(SLASH .. " - show or hide the window")
        Print(SLASH .. " options - theme, furbolgs and which rewards show")
        Print(SLASH .. " cap honored|revered - where kills stop giving rep for the faction shown, until the addon sees it")
        Print(SLASH .. " rewards - your virtual kills and the rewards unlocked")
        Print(SLASH .. " shop - spend virtual kills on upgrades and cosmetics (from " .. FormatKills(REWARD_AT.shop) .. " virtual kills)")
        Print(SLASH .. " spells - cast spells with mana (from " .. FormatKills(REWARD_AT.powers) .. " virtual kills)")
        Print(SLASH .. " quests - your companion's quests and their rewards (from " .. FormatKills(REWARD_AT.quests) .. " virtual kills)")
        Print(SLASH .. " pop [on|off] - furbolgs popping up on the screen (virtual kills)")
        Print(SLASH .. " theme felwood|winterspring|off - window theme, once unlocked (more in the shop)")
        Print(SLASH .. " reset - move the window back to the center, default size, companion in its place")
    end
end
