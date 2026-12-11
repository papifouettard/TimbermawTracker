-- What the window shows: statuette, head, falling particles, styles, themes, layout, faction
-- toggle and Refresh.

local ADDON_NAME, ns = ...
local FACTIONS, FACTION_KEYS, THRESHOLDS = ns.FACTIONS, ns.FACTION_KEYS, ns.THRESHOLDS
local STYLES, TEXTURES, DRAGON, RUN, ANIM = ns.STYLES, ns.TEXTURES, ns.DRAGON, ns.RUN, ns.ANIM
local EVENTS, SHOP, SPELLS, QUESTS, BOVINE = ns.EVENTS, ns.SHOP, ns.SPELLS, ns.QUESTS, ns.BOVINE
local TITLES, THEMES, PARTICLES, GetIcon, db = ns.TITLES, ns.THEMES, ns.PARTICLES, ns.GetIcon, ns.db
local lastReps, Unlocked, Shows, options = ns.lastReps, ns.Unlocked, ns.Shows, ns.options
local VirtualLine, StandingName, StandingOf = ns.VirtualLine, ns.StandingName, ns.StandingOf
local Progress, GetCurrentRep, killCap = ns.Progress, ns.GetCurrentRep, ns.killCap
local BuildText, LAYOUT, textFont, frame = ns.BuildText, ns.LAYOUT, ns.textFont, ns.frame
local SavePoint, topText, killsText = ns.SavePoint, ns.topText, ns.killsText
local bottomText, virtualText, flash, glow = ns.bottomText, ns.virtualText, ns.flash, ns.glow
local themeLight, decor, dial, sprig = ns.themeLight, ns.decor, ns.dial, ns.sprig
local laurels, badge, NewModel, Pose = ns.laurels, ns.badge, ns.NewModel, ns.Pose
local ShowModel, companion, PlaceCompanion = ns.ShowModel, ns.companion, ns.PlaceCompanion
local Cheer, PortraitTheme, RAIDBOSS = ns.Cheer, ns.PortraitTheme, ns.RAIDBOSS

local statue = NewModel(decor, 40)
statue:SetPoint("BOTTOMLEFT", dial, "BOTTOMRIGHT", 0, -6)
Pose(statue, RUN.facingRight * 0.3, ANIM.stand)
statue.glow = decor:CreateTexture(nil, "ARTWORK")
statue.glow:SetTexture(TEXTURES.sparkle)
statue.glow:SetBlendMode("ADD")
statue.glow:SetVertexColor(1, 0.75, 0.15)
statue.glow:SetSize(56, 56)
statue.glow:SetPoint("CENTER", statue)
-- Gold light on the statuette; the light table form is unverified on this client, so it may fail.
if CreateColor then
    pcall(statue.SetLight, statue, true, {
        omnidirectional = true,
        ambientIntensity = 1, ambientColor = CreateColor(1, 0.75, 0.2),
        diffuseIntensity = 1, diffuseColor = CreateColor(1, 0.85, 0.35),
    })
end

-- Furbolg head left of the virtual kills line (reward), centered on that line. At 16 pixels it
-- could hardly be seen in game.
local head = NewModel(frame, LAYOUT.headSize)
head.zoom = 1
head:SetPoint("RIGHT", virtualText, "LEFT", -4, 0)

-- From the secret reward on, an animated Hell Bovine takes the head's place, a little larger since
-- it is a whole body. SetTexture is expected to return false when the file is missing (a release
-- or a clone without Secret\), in which case the head stays; that return value is unverified.
local bovine = CreateFrame("Frame", nil, frame)
bovine:SetPoint("RIGHT", virtualText, "LEFT", -4, 0)
bovine:Hide()
-- The flipbook's locals live in a block, so they do not count toward this file's limit;
-- only bovine.loaded is read elsewhere.
do
    local texture = bovine:CreateTexture(nil, "ARTWORK")
    texture:SetAllPoints()
    bovine.loaded = texture:SetTexture(BOVINE.texture)
    local index, elapsedTotal = 0, 0
    local function ShowFrame()
        local col, row = index % BOVINE.perRow, math.floor(index / BOVINE.perRow)
        texture:SetTexCoord(col * BOVINE.cell, (col + 1) * BOVINE.cell, row * BOVINE.cell, (row + 1) * BOVINE.cell)
    end
    ShowFrame()
    bovine:SetScript("OnUpdate", function(_, elapsed)
        elapsedTotal = elapsedTotal + elapsed
        if elapsedTotal >= BOVINE.frameTime then
            elapsedTotal = elapsedTotal % BOVINE.frameTime
            index = (index + 1) % BOVINE.frames
            ShowFrame()
        end
    end)
end

-- Raid boss badges (docs/raid-bosses.md R11): one icon per boss beaten, in a row above the
-- portrait at the bottom left of the window, the badge's name in a tooltip. badges.count: how many
-- show (Sync), read by LayoutText to make room for them.
local badges = CreateFrame("Frame", nil, frame)
badges:SetSize(1, 1)
badges.icons, badges.count = {}, 0

function badges.Sync()
    local count = 0
    for _, boss in ipairs(RAIDBOSS.bosses) do
        if db.badges[boss.key] then
            count = count + 1
            local icon = badges.icons[count]
            if not icon then
                icon = CreateFrame("Frame", nil, badges)
                icon.texture = icon:CreateTexture(nil, "ARTWORK")
                icon.texture:SetAllPoints()
                icon.texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                icon:EnableMouse(true)
                icon:SetScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_TOP")
                    GameTooltip:AddLine(self.boss.badge.name)
                    GameTooltip:AddLine(self.boss.name .. " slain.", 1, 1, 1)
                    GameTooltip:Show()
                end)
                icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
                badges.icons[count] = icon
            end
            icon.boss = boss
            icon.texture:SetTexture(boss.badge.icon)
            icon:Show()
        end
    end
    for i = count + 1, #badges.icons do
        badges.icons[i]:Hide()
    end
    badges.count = count
    badges:SetShown(count > 0)
end

-- Particles of a theme (leaves, snowflakes) drifting down over the window.
local fall = CreateFrame("Frame", nil, frame)
fall:SetAllPoints()
fall:SetFrameLevel(frame:GetFrameLevel() + 1)
fall:Hide()
fall.particles = {}
for i = 1, PARTICLES do
    local particle = fall:CreateTexture(nil, "ARTWORK")
    -- Position as a fraction of the window, fall speed in window heights per second.
    particle.x, particle.y, particle.speed, particle.phase = math.random(), math.random(), 0.04 + math.random() * 0.06, math.random() * 6
    particle.angle = 0
    fall.particles[i] = particle
end
fall.style = nil -- the theme's fall table the particles are set up for

local function SetFall(style)
    fall:SetShown(style ~= nil)
    if not style or style == fall.style then
        return
    end
    fall.style = style
    for _, particle in ipairs(fall.particles) do
        particle:SetTexture(style.texture)
        particle:SetBlendMode(style.blend)
        particle:SetAlpha(style.alpha)
        particle:SetVertexColor(unpack(style.colors[math.random(#style.colors)]))
        local size = math.random(style.size[1], style.size[2])
        particle:SetSize(size, size)
        particle.spin = style.spin * (math.random() + 0.5) * (math.random(2) == 1 and 1 or -1)
        particle:SetRotation(0)
    end
end

fall:SetScript("OnUpdate", function(self, elapsed)
    local width, height = self:GetWidth(), self:GetHeight()
    local style = fall.style
    local speed = (style.speed or 1) * (style.rise and -1 or 1)
    for _, particle in ipairs(fall.particles) do
        particle.y = particle.y + particle.speed * speed * elapsed
        if particle.y > 1 then
            particle.x, particle.y = math.random(), 0
        elseif particle.y < 0 then
            particle.x, particle.y = math.random(), 1
        end
        particle.phase = particle.phase + elapsed
        if style.blink then
            particle:SetAlpha(style.alpha * (0.55 + 0.45 * math.sin(particle.phase * 2.5)))
        end
        if particle.spin ~= 0 then
            particle.angle = particle.angle + particle.spin * elapsed
            particle:SetRotation(particle.angle)
        end
        particle:SetPoint("CENTER", self, "TOPLEFT",
            10 + particle.x * (width - 20) + math.sin(particle.phase) * fall.style.sway,
            -(8 + particle.y * (height - 16)))
    end
end)

local function Flash(blinkKills)
    flash.anim:Stop()
    flash.anim:Play()
    if not blinkKills then
        return
    end
    killsText.anim:Stop()
    killsText:SetTextColor(0.4, 1, 0.4)
    killsText.anim:Play()
end

local function ApplyStyle(style)
    if style == frame.style then
        return
    end
    frame.style = style
    local i = style.inset
    frame:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = style.edge,
        tile = true, tileSize = 16, edgeSize = style.size,
        insets = { left = i, right = i, top = i, bottom = i },
    })
    frame:SetBackdropBorderColor(unpack(style.border))
    for _, light in ipairs({ flash, glow, themeLight }) do
        light:ClearAllPoints()
        light:SetPoint("TOPLEFT", i, -i)
        light:SetPoint("BOTTOMRIGHT", -i, i)
    end
    topText:ClearAllPoints()
    topText:SetPoint("TOPLEFT", style.pad, -style.pad)
    glow:SetVertexColor(unpack(style.border))
    if style.glow then
        glow.anim:Play()
    else
        glow.anim:Stop()
    end
    dial:SetBackdropColor(style.bg[1], style.bg[2], style.bg[3], 0.95)
    dial:SetBackdropBorderColor(unpack(style.border))
    dial.bar:SetStatusBarColor(unpack(style.accent or style.border))
    sprig:SetShown(style.accent ~= nil)
    for _, laurel in ipairs(laurels) do
        laurel:SetShown(style.laurel == true)
    end
    if style.accent then
        sprig:SetVertexColor(unpack(style.accent))
        for _, laurel in ipairs(laurels) do
            laurel:SetVertexColor(unpack(style.accent))
        end
    end
    if style.dragon then
        local icon = GetIcon(FACTIONS[db.faction].items[1].id)
        if not (icon and pcall(SetPortraitToTexture, badge.portrait, icon)) then
            badge.portrait:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        end
        badge.dragon:SetTexture(DRAGON.texture .. style.dragon)
        badge.dragon:SetTexCoord(unpack(DRAGON.crop))
        badge:Show()
    else
        badge:Hide()
    end
    options.PlaceGear(style)
end

-- A theme (reward) replaces the standing's background only: border and ornaments stay.
-- Runs on every refresh, after ApplyStyle, since a new backdrop resets its color.
local function ApplyTheme(style)
    local theme = db.theme and SHOP.ThemeOwned(db.theme) and THEMES[db.theme]
    local bg = theme and theme.bg or style.bg
    frame:SetBackdropColor(bg[1], bg[2], bg[3], 0.85)
    if theme and theme.light then
        themeLight:SetVertexColor(unpack(theme.light))
        if not themeLight.anim:IsPlaying() then
            themeLight.anim:Play()
        end
    else
        themeLight.anim:Stop()
    end
    SetFall(theme and not db.hidden.fall and theme.fall or nil)
end

-- An animated title (shine, wave) is drawn again every TITLES.tick seconds while it shows; the
-- frame is hidden otherwise, and with the window.
virtualText.fx = CreateFrame("Frame", nil, frame)
virtualText.fx.wait = 0
virtualText.fx:Hide()
virtualText.fx:SetScript("OnUpdate", function(self, elapsed)
    self.wait = self.wait - elapsed
    if self.wait <= 0 then
        self.wait = TITLES.tick
        virtualText:SetText(VirtualLine())
    end
end)

-- Reward visuals on the window that do not depend on a run: statuette, head, line. The companion
-- is not on the window: Refresh shows it even while the window is hidden.
local function ApplyRewards()
    ShowModel(statue, Shows("statue"))
    statue.glow:SetShown(Shows("statue"))
    -- The portrait theme picked (PortraitTheme) takes the head's place: the Hell Bovine, or
    -- C'Thun's portrait (the head model as his NPC, at the Bovine's size, LayoutText). Hiding the
    -- head hides them too.
    local theme = PortraitTheme()
    local cthun = Shows("head") and theme == "cthun"
    local showBovine = bovine.loaded and Shows("head") and theme == "bovine"
    bovine:SetShown(showBovine)
    local npc = cthun and EVENTS.curse.cthun.npc or nil
    if head.npc ~= npc then
        head.npc, head.zoom = npc, cthun and EVENTS.curse.cthun.zoom or 1
        if head.SetCamDistanceScale then -- 1 is the client's default camera
            head.camScale = cthun and EVENTS.curse.cthun.cam or 1
        end
        ShowModel(head, false) -- shown again below with the new creature
    end
    ShowModel(head, Shows("head") and not showBovine)
    badges.Sync()
    -- A balance other than the one seen last is a change: the bank line shows it for bank.show
    -- seconds, then is drawn again without it (unless a newer change came meanwhile).
    local bank, balance = SHOP.bank, SHOP.Balance()
    if bank.last and balance ~= bank.last then
        bank.delta, bank.token = balance - bank.last, bank.token + 1
        local token = bank.token
        C_Timer.After(bank.show, function()
            if bank.token == token then
                bank.delta = 0
                virtualText:SetText(VirtualLine())
            end
        end)
    end
    bank.last = balance
    virtualText:SetText(VirtualLine())
    local current = TITLES.Current()
    virtualText.fx:SetShown(current and (current.shine or current.wave) and true or false)
end

-- Lays the text out for a text width: font and head scaled to it, the virtual kills line making
-- room for the head. Returns the extra height that room takes.
local function LayoutText(width)
    local scale = width / LAYOUT.width
    textFont:SetFont(textFont.path, math.floor(textFont.size * scale + 0.5), textFont.flags)
    for _, text in ipairs({ topText, killsText, bottomText }) do
        text:SetWidth(width)
    end
    local headSize = math.floor(LAYOUT.headSize * scale + 0.5)
    local bovineSize = math.floor(headSize * LAYOUT.bovineScale + 0.5)
    if head.npc then -- C'Thun, in the Bovine's frame
        headSize = bovineSize
    end
    head:SetSize(headSize, headSize)
    bovine:SetSize(bovineSize, bovineSize)
    -- The picture before the line (head or bovine) is centered on it: the line gets the room the
    -- picture takes above and below the text.
    local picture = (head:IsShown() and headSize) or (bovine:IsShown() and bovineSize) or 0
    local indent = picture > 0 and picture + 4 or 0
    virtualText:SetWidth(width - indent)
    local margin = 0
    if picture > 0 then
        margin = math.max(0, math.ceil((picture - virtualText:GetStringHeight()) / 2)) + 2
    end
    -- The badges' row, if any, above the portrait and the line.
    local row = 0
    if badges.count > 0 then
        local size = math.floor(LAYOUT.badgeSize * scale + 0.5)
        for i, icon in ipairs(badges.icons) do
            icon:SetSize(size, size)
            icon:ClearAllPoints()
            icon:SetPoint("TOPLEFT", badges, "TOPLEFT", (i - 1) * (size + 3), 0)
        end
        badges:ClearAllPoints()
        badges:SetPoint("TOPLEFT", bottomText, "BOTTOMLEFT", 0, -4)
        row = size + 2
    end
    virtualText:ClearAllPoints()
    virtualText:SetPoint("TOPLEFT", bottomText, "BOTTOMLEFT", indent, -4 - row - margin)
    return 2 * margin + row
end

-- Resize grip in the bottom right corner. While it is dragged the text follows the width, and
-- Refresh leaves the size alone.
local grip = CreateFrame("Button", nil, decor)
grip.sizing = false -- true while the grip is dragged
grip:SetSize(16, 16)
grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -3, 3)
grip:SetFrameLevel(decor:GetFrameLevel() + 5)
grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
grip:SetScript("OnMouseDown", function(_, button)
    if button == "LeftButton" and frame.style then
        grip.sizing = true
        frame:StartSizing("BOTTOMRIGHT")
    end
end)

local Refresh
grip:SetScript("OnMouseUp", function()
    if not grip.sizing then
        return
    end
    frame:StopMovingOrSizing()
    grip.sizing = false
    local width = frame:GetWidth() - 2 * frame.style.pad
    db.width = math.floor(math.max(LAYOUT.widthBounds[1], math.min(LAYOUT.widthBounds[2], width)) + 0.5)
    SavePoint()
    Refresh()
end)

frame:SetScript("OnSizeChanged", function(self, width)
    if grip.sizing then
        LayoutText(math.max(LAYOUT.widthBounds[1], width - 2 * frame.style.pad))
    end
end)

-- Faction toggle (2026-12-04, the user's wish: first two tabs, then merged into one toggle): one
-- button under the window, left of the Quartermasters button, naming the faction a click shows
-- next ("Show Barkskin"). The window (text, standing style, ornaments, badge) follows the faction
-- shown (db.faction).
local tabs = {}

-- The FACTION_KEYS entry after the one shown, back to the first after the last.
function tabs.Next()
    for index, key in ipairs(FACTION_KEYS) do
        if key == db.faction then
            return FACTION_KEYS[index % #FACTION_KEYS + 1]
        end
    end
    return FACTION_KEYS[1]
end

function tabs.Sync()
    tabs.button:SetText("Show " .. FACTIONS[tabs.Next()].tab)
end

tabs.button = CreateFrame("Button", nil, decor, "UIPanelButtonTemplate")
tabs.button:SetSize(120, 20)
tabs.button:SetFrameLevel(decor:GetFrameLevel() + 5)
tabs.button:SetPoint("TOPRIGHT", frame, "BOTTOM", -2, -18) -- under the sprig
tabs.button:SetScript("OnClick", function()
    db.faction = tabs.Next()
    frame.style = nil -- the badge shows the faction's item: ApplyStyle must run again
    Refresh()
end)

Refresh = function()
    if not ns.loaded then
        return
    end
    -- Every faction is watched, whichever one is shown: gains feed the kill cap watch; only the
    -- shown faction flashes the window and makes the companion roar.
    for _, key in ipairs(FACTION_KEYS) do
        local factionRep, last = GetCurrentRep(FACTIONS[key].id), lastReps[key]
        if factionRep and last and factionRep > last then
            killCap.OnGain(key, last, factionRep)
            if key == db.faction then
                Flash(last < THRESHOLDS[killCap.Id(key)])
                Cheer()
            end
        end
        lastReps[key] = factionRep
    end
    local rep = GetCurrentRep(FACTIONS[db.faction].id)
    tabs.Sync()
    options.Sync() -- a reward may have unlocked while the options window is open
    SHOP.Sync()    -- the shop button, and the balance while the shop is open
    SPELLS.Sync()  -- the spells button, the totem, and the spells window while it is open
    QUESTS.Sync()  -- the quests button, the companion's "!", and the quests window while it is open
    if not db.companionAt then
        PlaceCompanion() -- gives it its own place once the window has one
    end
    SHOP.DressCompanion()
    -- During a raid boss fight the companion shows even when hidden in the options: it blocks the
    -- beams (the user's yes, 2026-12-10).
    ShowModel(companion, (Shows("companion") or ns.raidBoss.fighting) and not frame.loading)
    ns.raidBoss.Sync() -- the waiting button
    if not frame:IsShown() then
        return
    end

    local style = STYLES[math.max(frame.preview or StandingOf(rep or 0), 4)]
    ApplyStyle(style)
    ApplyTheme(style)
    ApplyRewards()
    local textWidth = db.width or LAYOUT.width
    local headRoom = 0
    if not grip.sizing then
        headRoom = LayoutText(textWidth)
        frame:SetWidth(textWidth + 2 * style.pad)
    end
    dial:SetShown(rep ~= nil)
    dial.rep = rep
    if GameTooltip:IsOwned(dial) then
        dial:GetScript("OnEnter")(dial) -- keeps an open tooltip up to date
    end
    if rep then
        local top, kills, bottom = BuildText(rep, style)
        topText:SetText(top)
        killsText:SetText(kills)
        bottomText:SetText(bottom)
        local standing, earned, size = Progress(rep)
        dial.text:SetText("|cff" .. style.title .. StandingName(frame.preview or standing) .. "|r")
        dial.bar:SetValue(earned / size)
    else
        topText:SetText(FACTIONS[db.faction].title .. " not discovered yet.")
        killsText:SetText("")
        bottomText:SetText("")
    end
    if not grip.sizing then
        frame:SetHeight(topText:GetStringHeight() + killsText:GetStringHeight() + bottomText:GetStringHeight()
            + virtualText:GetStringHeight() + 8 + headRoom + 2 * style.pad)
    end
end

-- Shared with the other files of the addon.
ns.head, ns.Flash, ns.Refresh = head, Flash, Refresh
