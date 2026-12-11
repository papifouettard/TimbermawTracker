-- Spells window, mana and casting.

local ADDON_NAME, ns = ...
local TEXTURES, EVENTS, SHOP, SPELLS, QUESTS = ns.TEXTURES, ns.EVENTS, ns.SHOP, ns.SPELLS, ns.QUESTS
local SOUNDS, db, Print, Unlocked, options = ns.SOUNDS, ns.db, ns.Print, ns.Unlocked, ns.options
local frame, AddFade, decor, companion = ns.frame, ns.AddFade, ns.decor, ns.companion
local runners, giant, events = ns.runners, ns.giant, ns.events

-- Spells window -------------------------------------------------------------
-- Opened by /grume spells or the lightning shield button left of the shop's coin, from 500M (the
-- user's design, 2026-12-05; see SPELLS). The mana bar on top, then one row per spell: icon, name
-- and cost, what stops it or what is in effect, and a Cast button; hovering a row shows what the
-- spell does. Ancestral Call's Cast shows the four events to pick from; Totem of Greed's waits for
-- a click on the screen (right click or Escape cancels it, and no mana is spent). Layout, colors
-- and the totem's look are the assistant's.
do
    local ROW, TOP, BOTTOM, WIDTH = 50, 96, 14, 420
    local window = options.NewWindow("Spells", WIDTH, "Timbermaw Spells")
    window:SetHeight(TOP + #SPELLS.list * ROW + BOTTOM)

    -- "12:05": minutes and seconds.
    local function Clock(seconds)
        seconds = math.max(math.ceil(seconds), 0)
        return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
    end

    -- The mana bar, with the time to the next point under it.
    local bar = CreateFrame("StatusBar", nil, window)
    bar:SetSize(WIDTH - 60, 18)
    bar:SetPoint("TOP", 0, -46)
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetStatusBarColor(0, 0.44, 0.87)
    bar:SetMinMaxValues(0, SPELLS.max)
    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetAllPoints()
    bar.bg:SetColorTexture(0, 0, 0, 0.6)
    bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bar.text:SetPoint("CENTER")
    bar.next = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    bar.next:SetPoint("TOP", bar, "BOTTOM", 0, -4)

    -- Each Totem of Greed where it was planted: its icon over a pulsing golden glow, the time left
    -- under it. Children of the window (hidden with it, like the furbolgs), placed on the screen,
    -- one frame per totem standing (SPELLS.Totems), made when first needed. They take no clicks, so
    -- furbolgs running over them can still be caught.
    local size = SPELLS.totem.size
    local totems = {}

    local function TotemFrame(i)
        if totems[i] then
            return totems[i]
        end
        local totem = CreateFrame("Frame", nil, frame)
        totem:SetSize(size, size)
        totem:SetFrameLevel(decor:GetFrameLevel() + 3)
        totem:Hide()
        totem.glow = totem:CreateTexture(nil, "BACKGROUND")
        totem.glow:SetTexture(TEXTURES.sparkle)
        totem.glow:SetBlendMode("ADD")
        totem.glow:SetVertexColor(1, 0.8, 0.2)
        totem.glow:SetSize(size * 2.5, size * 2.5)
        totem.glow:SetPoint("CENTER")
        totem.glow.anim = totem.glow:CreateAnimationGroup()
        AddFade(totem.glow.anim, 0.3, 0.9, 1, 1)
        totem.glow.anim:SetLooping("BOUNCE")
        totem.icon = totem:CreateTexture(nil, "ARTWORK")
        totem.icon:SetAllPoints()
        totem.icon:SetTexture(SPELLS.list.totem.icon)
        totem.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        totem.left = totem:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        totem.left:SetPoint("TOP", totem, "BOTTOM", 0, -2)
        totems[i] = totem
        return totem
    end

    local function SyncTotem()
        local planted = SPELLS.Totems()
        for i = 1, math.max(#planted, #totems) do
            local spot = planted[i]
            local totem = spot and TotemFrame(i) or totems[i]
            totem:SetShown(spot ~= nil)
            if not spot then
                totem.glow.anim:Stop()
            else
                totem:ClearAllPoints()
                totem:SetPoint("CENTER", UIParent, "BOTTOMLEFT", spot.x, spot.y)
                totem.left:SetText(Clock(spot.left))
                if not totem.glow.anim:IsPlaying() then
                    totem.glow.anim:Play()
                end
            end
        end
    end

    -- Where to plant the totem: a veil over the whole screen catching the next click.
    local placer = CreateFrame("Button", ADDON_NAME .. "TotemPlacer", UIParent)
    placer:SetAllPoints(UIParent)
    placer:SetFrameStrata("FULLSCREEN_DIALOG")
    placer:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    placer:Hide()
    tinsert(UISpecialFrames, placer:GetName()) -- Escape cancels
    placer.shade = placer:CreateTexture(nil, "BACKGROUND")
    placer.shade:SetAllPoints()
    placer.shade:SetColorTexture(0, 0, 0, 0.25)
    placer.hint = placer:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    placer.hint:SetPoint("TOP", 0, -140)
    placer.hint:SetText("Click where to plant the " .. SPELLS.list.totem.name
        .. "\n|cffccccccRight click or Escape to cancel|r")
    placer:SetScript("OnClick", function(self, button)
        self:Hide()
        if button == "LeftButton" then
            local x, y = GetCursorPosition()
            local scale = UIParent:GetEffectiveScale()
            SPELLS.Cast("totem", { x = x / scale, y = y / scale })
        end
    end)

    local POPS = { call = true, giant = true, tribe = true } -- spells that bring something on the screen

    -- What a spell shows under its name; whether it can be cast now; whether it is in effect.
    local function Status(spell)
        local state, key = db.spells, spell.key
        if key == "frenzy" and SPELLS.Frenzy() then
            return "|cff1eff00In effect: " .. Clock(state.frenzy) .. " left.|r", false, true
        elseif key == "focus" and state.focus then
            return "|cff1eff00In effect: your next spell cannot fail.|r", false, true
        elseif ns.raidBoss.Blocks() then -- the clicker is paused by a raid boss (R6)
            return "|cffff2020Not while a raid boss is here.|r", false
        elseif key == "frenzy" and not companion:IsVisible() then
            return "Needs your companion on the screen.", false
        elseif POPS[key] and not frame:IsShown() then
            return "Needs the window shown.", false
        elseif POPS[key] and (runners.swarm or giant.active or events.active) then
            return "Wait for the swarm, giant or event on the screen to end.", false
        elseif key == "totem" and state.totem then
            local ready = db.mana >= spell.cost
            return "|cff1eff00Planted: " .. Clock(state.totem.left) .. " left.|r"
                .. (ready and (state.elder and " Casting it again moves it, not the Elder's."
                    or " Casting it again moves it.") or ""), ready, true
        elseif db.mana < spell.cost then
            return "|cffff2020Not enough mana.|r", false
        end
        return state.focus and "|cff1eff00Ready, and it cannot fail.|r" or "|cff1eff00Ready.|r", true
    end

    -- Decursive (shop): a cursed event gives SPELLS.decursive.mana, up to the bar's top.
    function SPELLS.Decurse()
        if SHOP.Value("decursive") == 0 or not Unlocked("powers") then
            return
        end
        db.mana = math.min(db.mana + SPELLS.decursive.mana, SPELLS.Max())
        Print("Decursive: +" .. SPELLS.decursive.mana .. " mana.")
        SPELLS.Sync()
    end

    -- Call of the Elder (shop), on an Ancestral Call: half its mana back SPELLS.elder.refundOdds of
    -- the time (fizzled or not); once it did not fizzle, one more Totem of Greed at a random spot on
    -- the screen SPELLS.elder.totem of the time (db.spells.elder), whatever totems already stand:
    -- it never moves one (the user's rule, 2026-12-08).
    local function Elder(spell, fizzled)
        local set = SPELLS.elder
        if math.random() < set.refundOdds then
            local back = math.floor(spell.cost * set.refund)
            db.mana = math.min(db.mana + back, SPELLS.Max())
            Print("Call of the Elder: " .. back .. " mana back.")
        end
        if not fizzled and math.random() < set.totem then
            local margin = SPELLS.totem.size
            db.spells.elder = db.spells.elder or {}
            tinsert(db.spells.elder, { x = margin + math.random() * (UIParent:GetWidth() - 2 * margin),
                                       y = margin + math.random() * (UIParent:GetHeight() - 2 * margin),
                                       left = SPELLS.totem.time })
            UIErrorsFrame:AddMessage("Call of the Elder: a Totem of Greed rises!", 0.4, 0.7, 1)
            Print("Call of the Elder planted a Totem of Greed.")
        end
    end

    -- Casts a spell if it can be cast now: its mana is spent, then it fizzles SPELLS.Fail() of the
    -- time unless Inner Focus is in effect (used up either way). choice: the EVENTS key Ancestral
    -- Call starts (the raid only while the companion shows), or where Totem of Greed goes ({ x, y },
    -- from the screen's bottom left corner).
    function SPELLS.Cast(key, choice)
        local spell = SPELLS.list[key]
        local _, ready = Status(spell)
        if not ready or (key == "call" and not (EVENTS[choice] and (choice ~= "raid" or companion:IsVisible())))
                or (key == "totem" and type(choice) ~= "table") then
            return
        end
        db.mana = db.mana - spell.cost
        local sure = db.spells.focus
        db.spells.focus = nil
        local fizzled = not sure and math.random() < SPELLS.Fail()
        if key == "call" and SHOP.Value("elder") > 0 then
            Elder(spell, fizzled)
        end
        if fizzled then
            UIErrorsFrame:AddMessage(spell.name .. " fizzled!", 1, 0.25, 0.2)
            Print(spell.name .. " fizzled: " .. spell.cost .. " mana lost.")
            SPELLS.Sync()
            return
        end
        if key == "frenzy" then
            db.spells.frenzy = SPELLS.frenzy.time
        elseif key == "call" then
            -- No pop during the event: the next one is scheduled when it ends, as after a golden one.
            if runners.timer then
                runners.timer:Cancel()
                runners.timer = nil
            end
            events.Play(choice, nil, SPELLS.call.factor)
        elseif key == "giant" then
            ns.StartPop("giant")
        elseif key == "focus" then
            db.spells.focus = true
        elseif key == "tribe" then
            ns.StartPop("goldswarm")
        elseif key == "totem" then
            db.spells.totem = { x = choice.x, y = choice.y, left = SPELLS.totem.time }
        end
        UIErrorsFrame:AddMessage(spell.name .. "!", 0.4, 0.7, 1)
        PlaySound(SOUNDS.cry)
        QUESTS.Note("spell")
        SPELLS.Sync()
    end

    local rows = {}
    for i, spell in ipairs(SPELLS.list) do
        local row = CreateFrame("Frame", nil, window)
        row:SetSize(WIDTH - 24, ROW)
        row:SetPoint("TOPLEFT", 12, -TOP - (i - 1) * ROW)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(36, 36)
        row.icon:SetPoint("LEFT", 4, 0)
        row.icon:SetTexture(spell.icon)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 0)
        row.name:SetText(spell.name .. "  |cff3fa0ff" .. spell.cost .. " mana|r")
        row.info = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.info:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
        row.info:SetWidth(WIDTH - 24 - 48 - 92) -- up to the Cast button
        row.info:SetJustifyH("LEFT")
        row.cast = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        row.cast:SetSize(80, 22)
        row.cast:SetPoint("RIGHT", -4, 0)
        row:EnableMouse(true)
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(spell.name)
            GameTooltip:AddLine(spell.cost .. " mana, " .. SPELLS.Fail() * 100 .. "% chance to fizzle", 0.25, 0.63, 1)
            GameTooltip:AddLine(spell.text, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", GameTooltip_Hide)
        row.cast:SetScript("OnClick", function()
            if spell.key == "call" then
                row.choosing = not row.choosing -- the events show in place of the status
                SPELLS.Sync()
            elseif spell.key == "totem" then
                placer:Show()
            else
                SPELLS.Cast(spell.key)
            end
        end)
        row.spell = spell
        rows[i] = row
    end

    -- Ancestral Call: one button per event, shown while choosing.
    local call = rows[1]
    for _, row in ipairs(rows) do
        if row.spell.key == "call" then
            call = row
        end
    end
    call.choices = {}
    for n, kind in ipairs({ "chain", "raid", "boss", "bonus" }) do
        local choice = CreateFrame("Button", nil, call, "UIPanelButtonTemplate")
        choice:SetSize(58, 20)
        choice:SetPoint("TOPLEFT", call.name, "BOTTOMLEFT", (n - 1) * 62, -2)
        choice:SetText(kind:sub(1, 1):upper() .. kind:sub(2))
        choice:SetScript("OnClick", function()
            call.choosing = false
            SPELLS.Cast("call", kind)
            SPELLS.Sync()
        end)
        choice.kind = kind
        choice:Hide()
        call.choices[n] = choice
    end

    local function SyncWindow()
        local max = SPELLS.Max()
        bar:SetMinMaxValues(0, max)
        bar:SetValue(db.mana)
        bar.text:SetText("Mana: " .. db.mana .. " / " .. max)
        bar.next:SetText(db.mana >= max and "Full."
            or ("+1 every " .. SPELLS.Minutes(SPELLS.Regen()) .. " while you play, next in "
                .. Clock(math.max(SPELLS.Regen() - db.manaTime, 0)) .. "."))
        for _, row in ipairs(rows) do
            local text, ready, active = Status(row.spell)
            if not ready then
                row.choosing = false
            end
            row.info:SetText(text)
            row.info:SetShown(not row.choosing)
            for _, choice in ipairs(row.choices or {}) do
                choice:SetShown(row.choosing == true)
                choice:SetEnabled(choice.kind ~= "raid" or companion:IsVisible())
            end
            row.cast:SetText(row.choosing and "Cancel" or "Cast")
            row.cast:SetEnabled(ready)
            row.icon:SetDesaturated(not ready and not active)
        end
    end
    window:SetScript("OnShow", SyncWindow)
    window:SetScript("OnHide", function()
        call.choosing = false
    end)

    -- Lightning shield button left of the shop's coin (the user's pick of a blue shaman spell),
    -- shown from 500M.
    local button = CreateFrame("Button", nil, decor)
    button:SetSize(16, 16)
    button:SetFrameLevel(decor:GetFrameLevel() + 5)
    button:SetPoint("RIGHT", SHOP.button, "LEFT", -4, 0)
    button:SetNormalTexture(SPELLS.icon)
    button:GetNormalTexture():SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button:Hide()
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Spells")
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)
    SPELLS.button = button -- the quests button sits left of it

    SPELLS.Toggle = function()
        window:SetShown(Unlocked("powers") and not window:IsShown())
    end
    button:SetScript("OnClick", SPELLS.Toggle)

    -- Called by Refresh and every second: the button, the totem, the window while it is open.
    SPELLS.Sync = function()
        if not ns.loaded then
            return
        end
        local unlocked = Unlocked("powers")
        button:SetShown(unlocked)
        SyncTotem()
        if not unlocked then
            window:Hide()
            placer:Hide()
        elseif window:IsShown() then
            SyncWindow()
        end
    end

    -- Every second, from 500M: a mana point every SPELLS.Regen() seconds of play (up to SPELLS.max;
    -- none gathers while full), and the spells in effect counting down. GetTime gives the seconds
    -- really gone since the last tick, a loading screen included.
    local last = GetTime()
    C_Timer.NewTicker(1, function()
        local now = GetTime()
        local elapsed = now - last
        last = now
        if not ns.loaded or not Unlocked("powers") then
            return
        end
        local max = SPELLS.Max()
        if db.mana < max and not ns.raidBoss.Blocks() then -- a raid boss pauses the regeneration (R6)
            db.manaTime = db.manaTime + elapsed
            local regen = SPELLS.Regen()
            while db.manaTime >= regen and db.mana < max do
                db.mana, db.manaTime = db.mana + 1, db.manaTime - regen
            end
        end
        if db.mana >= max then
            db.mana, db.manaTime = max, 0
        end
        local state = db.spells
        if state.frenzy then
            state.frenzy = state.frenzy - elapsed
            if state.frenzy <= 0 then
                state.frenzy = nil
                Print(SPELLS.list.frenzy.name .. " is over.")
            end
        end
        if state.totem then
            state.totem.left = state.totem.left - elapsed
            if state.totem.left <= 0 then
                state.totem = nil
                Print(SPELLS.list.totem.name .. " is gone.")
            end
        end
        for i = #(state.elder or {}), 1, -1 do
            local planted = state.elder[i]
            planted.left = planted.left - elapsed
            if planted.left <= 0 then
                table.remove(state.elder, i)
                Print("A " .. SPELLS.list.totem.name .. " of the Elder is gone.")
            end
        end
        if state.elder and #state.elder == 0 then
            state.elder = nil
        end
        SPELLS.Sync()
    end)

    -- Companion Frenzy: the companion fights the golden events and hits the giant while the window
    -- shows (the rush, in its own block, catches the furbolgs).
    C_Timer.NewTicker(0.1, function()
        if not (SPELLS.Frenzy() and frame:IsShown() and companion:IsVisible()) or companion.dragging then
            return
        end
        local now = GetTime()
        events.CompanionFight(now)
        if giant.active and now >= (giant.companionAt or 0) then
            giant.companionAt = now + SPELLS.frenzy.strike
            giant.Hit()
        end
    end)
end
