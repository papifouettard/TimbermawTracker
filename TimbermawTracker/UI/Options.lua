-- Options window.

local ADDON_NAME, ns = ...
local DIALOG_BORDER, STYLES, SHOP, db = ns.DIALOG_BORDER, ns.STYLES, ns.SHOP, ns.db
local FormatKills, REWARD_AT, Unlocked = ns.FormatKills, ns.REWARD_AT, ns.Unlocked
local TOGGLES, options, frame, decor = ns.TOGGLES, ns.options, ns.frame, ns.decor
local Refresh, Busy, ScheduleRun, StopRuns = ns.Refresh, ns.Busy, ns.ScheduleRun, ns.StopRuns

-- Options window ------------------------------------------------------------
-- Opened by /grume options or the gear in the window's top right corner. The slash commands and
-- the window change settings through the same functions, and Sync puts the controls back in line
-- with db whenever it may have changed.

-- on: furbolgs pop up on the screen (db.pop).
function options.SetPop(on)
    db.pop = on
    if not on then
        StopRuns()
    elseif frame:IsShown() and not Busy() then
        ScheduleRun()
    end
    options.Sync()
end

-- key: a THEMES key, already unlocked, or nil for no theme.
function options.SetTheme(key)
    db.theme = key
    Refresh()
    options.Sync()
end

-- A movable dialog with a gold border, a close button and a heading, closed by Escape; hidden at
-- first. Used by the options window and the shop.
function options.NewWindow(name, width, title)
    local window = CreateFrame("Frame", ADDON_NAME .. name, UIParent, BackdropTemplateMixin and "BackdropTemplate")
    window:SetWidth(width)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    window:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = DIALOG_BORDER,
        tile = true, tileSize = 16, edgeSize = 24,
        insets = { left = 6, right = 6, top = 6, bottom = 6 },
    })
    window:SetBackdropColor(0.05, 0.04, 0.02, 0.95)
    window:SetBackdropBorderColor(1, 0.82, 0)
    window:Hide()
    tinsert(UISpecialFrames, window:GetName()) -- Escape closes it

    local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)

    local heading = window:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    heading:SetPoint("TOP", 0, -16)
    heading:SetText(title)
    return window
end

-- A scrolling list filling a dialog between `top` and `bottom` (pixels from its edges), with the
-- dialog's height already set. Rows go on the returned frame; list.Fit(height) gives it the height
-- of its rows. A scroll frame (it clips its child) moved by the mouse wheel (`step` pixels a
-- notch) and a plain slider on the right, shown only when rows are out of view, so no scroll
-- template of the client is needed. Used by the shop and the quartermasters window.
function options.NewScrollList(window, top, bottom, step)
    local scroll = CreateFrame("ScrollFrame", nil, window)
    scroll:SetPoint("TOPLEFT", 12, -top)
    scroll:SetPoint("BOTTOMRIGHT", -30, bottom)
    local list = CreateFrame("Frame", nil, scroll)
    list:SetSize(window:GetWidth() - 42, 1)
    scroll:SetScrollChild(list)

    local bar = CreateFrame("Slider", nil, window, BackdropTemplateMixin and "BackdropTemplate")
    bar:SetPoint("TOPRIGHT", -12, -top)
    bar:SetPoint("BOTTOMRIGHT", -12, bottom)
    bar:SetWidth(16)
    bar:SetOrientation("VERTICAL")
    bar:SetBackdrop({
        bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
        edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
        tile = true, tileSize = 8, edgeSize = 8,
        insets = { left = 3, right = 3, top = 6, bottom = 6 },
    })
    bar:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
    bar:GetThumbTexture():SetSize(16, 24)
    bar:GetThumbTexture():SetTexCoord(0.2, 0.8, 0.125, 0.875)
    bar:SetMinMaxValues(0, 0)
    bar:SetValueStep(1)
    bar:SetValue(0)
    bar:SetScript("OnValueChanged", function(_, value)
        scroll:SetVerticalScroll(value)
    end)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(_, delta)
        bar:SetValue(bar:GetValue() - delta * step)
    end)

    function list.Fit(height)
        list:SetHeight(height)
        -- Setting the range keeps the position inside it.
        local range = math.max(height - (window:GetHeight() - top - bottom), 0)
        bar:SetMinMaxValues(0, range)
        bar:SetShown(range > 0)
        scroll:SetVerticalScroll(math.min(bar:GetValue(), range))
    end
    return list
end

do
    local window = options.NewWindow("Options", 400, "Timbermaw Tracker")
    options.window = window

    local controls = {} -- each has Sync(), called by options.Sync
    -- Everything in the window, in order: { region, x, dy, height, visible }. Layout (called by
    -- options.Sync) places what is visible one under the other and fits the window's height to it,
    -- so rows that show only once something is bought (shop themes, cosmetics) leave no gap.
    -- visible: nil for always; region: nil for a gap.
    local entries = {}

    local function Add(region, x, dy, height, visible)
        entries[#entries + 1] = { region = region, x = x, dy = dy, height = height, visible = visible }
    end

    local function Layout()
        local y = -44
        for _, entry in ipairs(entries) do
            local shown = not entry.visible or entry.visible()
            if entry.region then
                entry.region:SetShown(shown)
                if shown then
                    entry.region:ClearAllPoints()
                    entry.region:SetPoint("TOPLEFT", entry.x, y + entry.dy)
                end
            end
            if shown then
                y = y - entry.height
            end
        end
        window:SetHeight(-y + 16)
    end

    -- A heading; small: the heading of a group inside a section.
    local function Section(text, visible, small)
        local label = window:CreateFontString(nil, "OVERLAY", small and "GameFontHighlightSmall" or "GameFontNormal")
        label:SetText(text)
        Add(label, small and 26 or 18, 0, small and 18 or 22, visible)
    end

    local function Gap(visible)
        Add(nil, 0, 0, 6, visible)
    end

    -- A check button with its own label (the template's label key differs between clients).
    -- sync(button) sets its state and returns enabled, lockedBy (the reward key that unlocks it).
    -- visible: shown only while it returns true (nil: always).
    local function Control(template, text, onClick, sync, visible)
        local button = CreateFrame("CheckButton", nil, window, template)
        button:SetSize(24, 24)
        Add(button, 26, 2, 24, visible)
        button.label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        button.label:SetPoint("LEFT", button, "RIGHT", 2, 0)
        button:SetScript("OnClick", function(self)
            onClick(self:GetChecked() and true or false)
            options.Sync()
        end)
        button.Sync = function()
            local enabled, lockedBy = sync(button)
            button:SetEnabled(enabled)
            local hint = lockedBy and ("  |cff808080(unlocks at " .. FormatKills(REWARD_AT[lockedBy]) .. " virtual kills)|r") or ""
            button.label:SetText(text .. hint)
            button.label:SetFontObject(enabled and GameFontHighlightSmall or GameFontDisableSmall)
        end
        controls[#controls + 1] = button
    end

    -- A control locked until `reward` is unlocked: returns enabled, lockedBy.
    local function Lock(reward)
        if reward and not Unlocked(reward) then
            return false, reward
        end
        return true
    end

    -- A dropdown instead of radio buttons (the user's wish, 2026-12-07), the client's menu API
    -- (DropdownButton, WowStyle1DropdownTemplate; 11.0 and later, unverified on this client).
    -- choices: { key, text, locked = the reward key that unlocks it, owned = listed only while it
    -- returns true }; get() returns the key in use (nil: "None"), set(key) picks one.
    local function Choice(choices, get, set, visible)
        local dropdown = CreateFrame("DropdownButton", nil, window, "WowStyle1DropdownTemplate")
        dropdown:SetWidth(220)
        Add(dropdown, 30, 0, 30, visible)
        dropdown:SetupMenu(function(_, root)
            if not ns.loaded then -- SetupMenu builds it at once, at load, before the saved variables
                return
            end
            for _, choice in ipairs(choices) do
                if not choice.owned or choice.owned() then
                    local enabled, lockedBy = Lock(choice.locked)
                    local hint = lockedBy and ("  |cff808080(unlocks at " .. FormatKills(REWARD_AT[lockedBy]) .. ")|r") or ""
                    local radio = root:CreateRadio(choice.text .. hint, function()
                        return get() == choice.key
                    end, function()
                        set(choice.key)
                        options.Sync()
                    end)
                    radio:SetEnabled(enabled)
                end
            end
        end)
        dropdown.Sync = function()
            dropdown:GenerateMenu() -- the text shown follows the choice in use
        end
        controls[#controls + 1] = dropdown
    end

    Section("Furbolgs")
    Control("UICheckButtonTemplate", "Furbolgs pop up on the screen", options.SetPop, function(button)
        button:SetChecked(db.pop)
        return true
    end)

    Gap()
    Section("Window theme")
    -- The shop themes show only once bought (so the 1B one stays the secret's).
    local function Bought(key)
        return function() return SHOP.Owns(key) end
    end
    Choice({ { text = "None" }, { key = "felwood", text = "Felwood", locked = "felwood" },
             { key = "winterspring", text = "Winterspring", locked = "winterspring" },
             { key = "azshara", text = "Azshara", owned = Bought("azshara") },
             { key = "moonglade", text = "Moonglade", owned = Bought("moonglade") } },
        function() return db.theme and SHOP.ThemeOwned(db.theme) and db.theme or nil end,
        options.SetTheme)
    Control("UICheckButtonTemplate", "Falling leaves, snow or fireflies", function(on)
        db.hidden.fall = not on or nil
        Refresh()
    end, function(button)
        button:SetChecked(not db.hidden.fall)
        return db.theme ~= nil and SHOP.ThemeOwned(db.theme) -- only with a theme on
    end)

    Gap()
    Section("Rewards shown")
    for _, toggle in ipairs(TOGGLES) do
        Control("UICheckButtonTemplate", toggle.text, function(on)
            db.hidden[toggle.key] = not on or nil
            Refresh()
        end, function(button)
            button:SetChecked(not db.hidden[toggle.key])
            return Lock(toggle.reward)
        end, toggle.secret and function() return Unlocked(toggle.reward) end or nil)
    end

    -- Portrait theme (the user's, 2026-12-10, replacing the Hell Bovine checkbox): one at a time.
    -- The Hell Bovine is listed only once the secret is reached (it stays a secret); C'Thun shows
    -- locked until his tier. See PortraitTheme (Core/Rewards.lua).
    local function AnyPortrait()
        return Unlocked("secret") or Unlocked(ns.EVENTS.curse.from)
    end
    Gap(AnyPortrait)
    Section("Portrait theme (portrait and sounds)", AnyPortrait)
    Choice({ { text = "None" },
             { key = "bovine", text = "Hell Bovine", owned = function() return Unlocked("secret") end },
             { key = "cthun", text = "C'Thun", locked = ns.EVENTS.curse.from } },
        ns.PortraitTheme, function(key)
            db.portrait = key or "none"
            Refresh()
        end, AnyPortrait)

    -- Cosmetics bought in the shop (the user's wish, 2026-12-04): per look, "None" and the items
    -- owned; a look shows once one of its items is owned, the section once any is. Themes are in
    -- "Window theme" above. This is the only place to turn them on or off (the shop's Use buttons
    -- were removed at the user's request, 2026-12-04).
    local LOOKS = { { look = "paws", text = "Paw prints" }, { look = "burst", text = "Catch burst" },
                    { look = "combo", text = "Combo counter" }, { look = "fur", text = "Companion fur" } }
    local function AnyCosmetic()
        return SHOP.OwnsLook("paws") or SHOP.OwnsLook("burst") or SHOP.OwnsLook("combo")
            or SHOP.OwnsLook("fur") or SHOP.OwnsLook("golden")
    end
    Gap(AnyCosmetic)
    Section("Cosmetics", AnyCosmetic)
    for _, group in ipairs(LOOKS) do
        local function Owned()
            return SHOP.OwnsLook(group.look)
        end
        Section(group.text, Owned, true)
        local choices = { { text = "None" } }
        for _, item in ipairs(SHOP.items) do
            if item.look == group.look then
                choices[#choices + 1] = { key = item.key, text = item.name, owned = Bought(item.key) }
            end
        end
        Choice(choices, function()
            local inUse = SHOP.Look(group.look)
            return inUse and inUse.key
        end, function(key)
            SHOP.SetLook(group.look, key)
        end, Owned)
    end
    Control("UICheckButtonTemplate", SHOP.items.goldenCompanion.name, function(on)
        SHOP.SetLook("golden", on and "goldenCompanion" or nil)
    end, function(button)
        button:SetChecked(SHOP.Look("golden") ~= nil)
        return true
    end, function() return SHOP.Owns("goldenCompanion") end)

    options.Sync = function()
        if ns.loaded and window:IsShown() then
            Layout()
            for _, control in ipairs(controls) do
                control.Sync()
            end
        end
    end
    window:SetScript("OnShow", options.Sync)

    options.Toggle = function()
        window:SetShown(not window:IsShown())
    end

    -- Gear in the main window's top right corner (user's choice). From Revered the dragon badge
    -- covers that corner, so the gear moves left of it (options.PlaceGear, called by ApplyStyle).
    local gear = CreateFrame("Button", nil, decor)
    options.gear = gear -- the shop button sits left of it
    gear:SetSize(16, 16)
    gear:SetFrameLevel(decor:GetFrameLevel() + 5)
    options.PlaceGear = function(style)
        gear:ClearAllPoints()
        gear:SetPoint("TOPRIGHT", frame, "TOPRIGHT", style.dragon and -50 or -6, -6)
    end
    options.PlaceGear(frame.style or STYLES[4])
    gear:SetNormalTexture("Interface\\Icons\\INV_Misc_Gear_01")
    gear:GetNormalTexture():SetTexCoord(0.08, 0.92, 0.08, 0.92)
    gear:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    gear:SetScript("OnClick", options.Toggle)
    gear:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Options")
        GameTooltip:Show()
    end)
    gear:SetScript("OnLeave", GameTooltip_Hide)
end
