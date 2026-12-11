-- Quests window, offers and progress.

local ADDON_NAME, ns = ...
local SHOP, SPELLS, QUESTS, db, FormatKills = ns.SHOP, ns.SPELLS, ns.QUESTS, ns.db, ns.FormatKills
local Print, Unlocked, options, decor = ns.Print, ns.Unlocked, ns.options, ns.decor
local companion = ns.companion

-- Quests window ---------------------------------------------------------------
-- Opened by /grume quests or the scroll button left of the spells' lightning shield, from 5B (the
-- user's design, 2026-12-06; see QUESTS): what the companion has to give (or when it will), the
-- quest log (up to QUESTS.Max() quests, each with its progress and an Abandon button; hovering one
-- shows its reward odds), then the items owned and the multiplier they give every gain. The
-- companion shows a bobbing "!" over its head while it has a quest to give. Layout, colors, icon
-- and texts are the assistant's. The rows are made for the largest log (with Scribble); what is
-- under them moves with the log's size (Layout).
do
    local ROW, TOP, LINE, WIDTH = 46, 70, 18, 380
    local window = options.NewWindow("Quests", WIDTH, "Timbermaw Quests")

    -- db.quests, with its parts made on first use. A quest of the log that no longer exists (a
    -- quest renamed or removed by an update, e.g. "swarm3" became "swarm4") leaves it.
    local function State()
        local state = db.quests
        state.active = state.active or {}
        state.items = state.items or {}
        state.wait = state.wait or 0
        for i = #state.active, 1, -1 do
            if not QUESTS.list[state.active[i].key] then
                table.remove(state.active, i)
            end
        end
        return state
    end

    local function Goal(entry)
        local quest = QUESTS.list[entry.key]
        return entry.goal or quest.goal or #QUESTS.all
    end

    local function Name(entry)
        local quest = QUESTS.list[entry.key]
        return quest.kind == "earn" and string.format(quest.name, FormatKills(entry.goal)) or quest.name
    end

    -- What a quest in the log shows under its name.
    local function ProgressText(entry)
        local kind = QUESTS.list[entry.key].kind
        if kind == "all" then
            local parts = {}
            for _, key in ipairs(QUESTS.all) do
                parts[#parts + 1] = (entry.seen[key] and "|cff1eff00" or "|cff808080") .. QUESTS.allNames[key] .. "|r"
            end
            return table.concat(parts, ", ")
        elseif kind == "earn" then
            return FormatKills(math.min(entry.progress, entry.goal)) .. " / " .. FormatKills(entry.goal)
        elseif QUESTS.best[kind] then
            return "Best: " .. entry.progress .. " / " .. Goal(entry) .. " " .. QUESTS.best[kind]
        end
        return entry.progress .. " / " .. Goal(entry)
    end

    -- One item drawn by a quest's odds (percents adding up to 100).
    local function Draw(odds)
        local roll, sum = math.random() * 100, 0
        local last
        for _, item in ipairs(QUESTS.items) do
            if odds[item.key] then
                sum, last = sum + odds[item.key], item
                if roll < sum then
                    return item
                end
            end
        end
        return last
    end

    -- Dev command `quest sim <n>`: n quests drawn at random among all of them (log ignored), each
    -- done at once and its item kept; prints what came, by item, and the multiplier reached.
    function QUESTS.Simulate(n)
        local state, got = State(), {}
        for _ = 1, n do
            local item = Draw(QUESTS.list[math.random(#QUESTS.list)].odds)
            got[item.key] = (got[item.key] or 0) + 1
            state.items[item.key] = (state.items[item.key] or 0) + 1
        end
        local parts = {}
        for _, item in ipairs(QUESTS.items) do
            local count = got[item.key] or 0
            parts[#parts + 1] = "|cff" .. item.color .. item.name .. "|r " .. count
                .. " (" .. math.floor(count / n * 1000 + 0.5) / 10 .. "%)"
        end
        Print(n .. " quests done: " .. table.concat(parts, ", ") .. ". Every gain is now x" .. QUESTS.MultText() .. ".")
        QUESTS.Sync()
    end

    -- Dev command `quest reset`: no quest in the log, no item, and an offer at once.
    function QUESTS.Reset()
        db.quests = { wait = 0 }
        Print("quests reset: empty log, no feather nor bead, a new offer within a second.")
        QUESTS.Sync()
    end

    -- The quest at `index` in the log is done: it leaves the log and gives its item.
    function QUESTS.Complete(index)
        local state = State()
        local entry = table.remove(state.active, index)
        if not entry then
            return
        end
        local item = Draw(QUESTS.list[entry.key].odds)
        state.items[item.key] = (state.items[item.key] or 0) + 1
        PlaySound(QUESTS.sounds.done)
        UIErrorsFrame:AddMessage("Quest complete: " .. Name(entry), 1, 0.82, 0)
        Print("quest complete: " .. Name(entry) .. ". Reward: |cff" .. item.color .. item.name
            .. "|r. Every gain is now x" .. QUESTS.MultText() .. ".")
        QUESTS.Sync()
    end

    -- An item found outside a quest (Beefy Raiders): drawn by the odds of QUESTS.tiers[tier];
    -- `from` says where, in the chat line.
    function QUESTS.Drop(tier, from)
        if not ns.loaded or not Unlocked("quests") then
            return
        end
        local state = State()
        local item = Draw(QUESTS.tiers[tier])
        state.items[item.key] = (state.items[item.key] or 0) + 1
        PlaySound(QUESTS.sounds.done)
        UIErrorsFrame:AddMessage("Loot: " .. item.name, 1, 0.82, 0)
        Print(from .. " dropped |cff" .. item.color .. item.name .. "|r. Every gain is now x"
            .. QUESTS.MultText() .. ".")
        QUESTS.Sync()
    end

    -- Something a quest may count happened: `what` is a quest kind (see QUESTS), and `value` the
    -- virtual kills for "earn", the best so far for a QUESTS.best kind, the EVENTS key for "event",
    -- true for an all-golden "swarm" (what "Witness every event" checks).
    function QUESTS.Note(what, value)
        if not ns.loaded or not Unlocked("quests") then
            return
        end
        local state = State()
        local changed = false
        for i = #state.active, 1, -1 do
            local entry = state.active[i]
            local kind = QUESTS.list[entry.key].kind
            local before = entry.progress
            -- Only what the quest asks for counts (not the tribute, for one).
            local function Mark(key)
                if QUESTS.allNames[key] and not entry.seen[key] then
                    entry.seen[key] = true
                    entry.progress = entry.progress + 1
                end
            end
            if kind == "all" then
                if what == "event" then
                    Mark(value)
                elseif what == "giants" then
                    Mark("giant")
                elseif what == "swarm" then
                    Mark("swarm")
                    if value then
                        Mark("goldswarm")
                    end
                end
            elseif kind == what then
                if QUESTS.best[kind] then
                    entry.progress = math.max(entry.progress, value)
                elseif kind == "earn" then
                    entry.progress = entry.progress + value
                else
                    entry.progress = entry.progress + 1
                end
            end
            if entry.progress ~= before then
                changed = true
                if entry.progress >= Goal(entry) then
                    QUESTS.Complete(i)
                end
            end
        end
        if changed then
            QUESTS.Sync()
        end
    end

    -- A click on the companion: takes the quest it offers, drawn among those not in the log.
    -- Returns true when a quest was taken (the click does nothing else then).
    function QUESTS.Accept()
        if not ns.loaded or not Unlocked("quests") then
            return false
        end
        local state = State()
        if not state.offered or #state.active >= QUESTS.Max() then
            return false
        end
        local free = {}
        for _, quest in ipairs(QUESTS.list) do
            local taken = false
            for _, entry in ipairs(state.active) do
                taken = taken or entry.key == quest.key
            end
            if not taken then
                free[#free + 1] = quest
            end
        end
        local quest = free[math.random(#free)]
        local entry = { key = quest.key, progress = 0 }
        if quest.kind == "earn" then
            entry.goal = math.max(1, math.floor((quest.total and db.virtualKills or SHOP.Balance()) * quest.goal))
        elseif quest.kind == "all" then
            entry.seen = {}
        end
        state.active[#state.active + 1] = entry
        state.offered, state.wait = false, QUESTS.Delay()
        PlaySound(QUESTS.sounds.accept)
        Print("new quest: " .. Name(entry) .. ".")
        QUESTS.Sync()
        return true
    end

    local function Abandon(index)
        local entry = table.remove(State().active, index)
        if entry then
            PlaySound(QUESTS.sounds.abandon)
            Print("quest abandoned: " .. Name(entry) .. ".")
            QUESTS.Sync()
        end
    end

    -- "12:05": minutes and seconds.
    local function Clock(seconds)
        seconds = math.max(math.ceil(seconds), 0)
        return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
    end

    -- The "!" over the companion's head, bobbing.
    local marker = companion.box:CreateTexture(nil, "OVERLAY")
    marker:SetTexture(QUESTS.marker)
    marker:SetSize(26, 26)
    marker:SetPoint("BOTTOM", companion.box, "TOP", 0, 2)
    marker:Hide()
    marker.anim = marker:CreateAnimationGroup()
    marker.anim:SetLooping("BOUNCE")
    local bob = marker.anim:CreateAnimation("Translation")
    bob:SetOffset(0, 6)
    bob:SetDuration(0.6)
    bob:SetSmoothing("IN_OUT")

    local status = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("TOP", 0, -44)
    status:SetWidth(WIDTH - 40)

    local rows = {}
    for i = 1, QUESTS.max + QUESTS.scribble do
        local row = CreateFrame("Frame", nil, window)
        row:SetSize(WIDTH - 24, ROW)
        row:SetPoint("TOPLEFT", 12, -TOP - (i - 1) * ROW)
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.name:SetPoint("TOPLEFT", 4, -4)
        row.progress = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.progress:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
        row.progress:SetWidth(WIDTH - 24 - 8 - 86) -- up to the Abandon button
        row.progress:SetJustifyH("LEFT")
        row.abandon = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        row.abandon:SetSize(76, 20)
        row.abandon:SetPoint("RIGHT", -4, 0)
        row.abandon:SetText("Abandon")
        row.abandon:SetScript("OnClick", function()
            Abandon(i)
        end)
        row:EnableMouse(true)
        row:SetScript("OnEnter", function(self)
            local entry = State().active[i]
            if not entry then
                return
            end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(Name(entry))
            GameTooltip:AddLine("Reward, one of:", 1, 1, 1)
            local odds = QUESTS.list[entry.key].odds
            for _, item in ipairs(QUESTS.items) do
                if odds[item.key] then
                    GameTooltip:AddLine(odds[item.key] .. "%  |cff" .. item.color .. item.name .. "|r")
                end
            end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", GameTooltip_Hide)
        rows[i] = row
    end

    local heading = window:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    heading:SetText("Rewards")
    local lines = {}
    for n, item in ipairs(QUESTS.items) do
        local line = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        line.icon = window:CreateTexture(nil, "ARTWORK")
        line.icon:SetSize(16, 16)
        line.icon:SetPoint("RIGHT", line, "LEFT", -4, 0)
        line.icon:SetTexture(item.texture)
        local r, g, b = tonumber(item.color:sub(1, 2), 16), tonumber(item.color:sub(3, 4), 16), tonumber(item.color:sub(5, 6), 16)
        line.icon:SetVertexColor(r / 255, g / 255, b / 255)
        line.item = item
        lines[n] = line
    end
    local total = window:CreateFontString(nil, "OVERLAY", "GameFontNormal")

    -- The log's rows (QUESTS.Max() of them shown), then the rewards under them, and the height.
    local function Layout(max)
        local top = TOP + max * ROW + 10
        for i, row in ipairs(rows) do
            row:SetShown(i <= max)
        end
        heading:SetPoint("TOPLEFT", 16, -top)
        for n, line in ipairs(lines) do
            line:SetPoint("TOPLEFT", 40, -top - 22 - (n - 1) * LINE)
        end
        total:SetPoint("TOPLEFT", 16, -top - 22 - #QUESTS.items * LINE - 6)
        window:SetHeight(top + 22 + #QUESTS.items * LINE + 34)
    end
    Layout(QUESTS.max)

    local function SyncWindow()
        local state, max = State(), QUESTS.Max()
        Layout(max)
        if #state.active >= max then
            status:SetText("Your quest log is full (" .. max .. "/" .. max .. ").")
        elseif state.offered then
            status:SetText("|cffffd100Your companion has a quest for you: click it.|r")
        else
            status:SetText("Next quest from your companion in " .. Clock(state.wait) .. " of play.")
        end
        for i, row in ipairs(rows) do
            local entry = state.active[i]
            row.abandon:SetShown(entry ~= nil)
            row.progress:SetShown(entry ~= nil)
            if entry then
                row.name:SetText(Name(entry))
                row.progress:SetText(ProgressText(entry))
            else
                row.name:SetText("|cff808080Empty slot|r")
            end
        end
        for _, line in ipairs(lines) do
            local item, count = line.item, state.items[line.item.key] or 0
            line:SetText("|cff" .. item.color .. item.name .. "|r: " .. count
                .. "  |cffaaaaaa(+" .. item.bonus * 100 .. "% gains each)|r")
            line:SetAlpha(count > 0 and 1 or 0.5)
            line.icon:SetAlpha(count > 0 and 1 or 0.5)
        end
        total:SetText("Every gain: x" .. QUESTS.MultText())
    end
    window:SetScript("OnShow", SyncWindow)

    -- Scroll button left of the spells' lightning shield, shown from 5B.
    local button = CreateFrame("Button", nil, decor)
    button:SetSize(16, 16)
    button:SetFrameLevel(decor:GetFrameLevel() + 5)
    button:SetPoint("RIGHT", SPELLS.button, "LEFT", -4, 0)
    button:SetNormalTexture(QUESTS.icon)
    button:GetNormalTexture():SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button:Hide()
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Quests")
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)

    QUESTS.Toggle = function()
        window:SetShown(Unlocked("quests") and not window:IsShown())
    end
    button:SetScript("OnClick", QUESTS.Toggle)

    -- Called by Refresh, every second and on every change: the button, the "!", the open window.
    QUESTS.Sync = function()
        if not ns.loaded then
            return
        end
        local unlocked = Unlocked("quests")
        local offering = unlocked and State().offered == true
        button:SetShown(unlocked)
        marker:SetShown(offering)
        if offering and not marker.anim:IsPlaying() then
            marker.anim:Play()
        elseif not offering then
            marker.anim:Stop()
        end
        if not unlocked then
            window:Hide()
        elseif window:IsShown() then
            SyncWindow()
        end
    end

    -- Every second, from 5B: the wait for the next offer runs down while the companion has none to
    -- give; once it is over and the log has room, the companion offers one, and keeps it until it
    -- is clicked. GetTime gives the seconds really gone since the last tick.
    local last = GetTime()
    C_Timer.NewTicker(1, function()
        local now = GetTime()
        local elapsed = now - last
        last = now
        if not ns.loaded or not Unlocked("quests") then
            return
        end
        local state = State()
        if not state.offered and not ns.raidBoss.Blocks() then -- paused by a raid boss (R6)
            state.wait = math.max(0, state.wait - elapsed)
            if state.wait <= 0 and #state.active < QUESTS.Max() then
                state.offered = true
            end
        end
        QUESTS.Sync()
    end)
end
