-- Shop window, and buying.

local ADDON_NAME, ns = ...
local SLASH, TEXTURES, SHOP, SOUNDS, db = ns.SLASH, ns.TEXTURES, ns.SHOP, ns.SOUNDS, ns.db
local FormatKills, Print, Unlocked, options = ns.FormatKills, ns.Print, ns.Unlocked, ns.options
local frame, decor, Refresh = ns.frame, ns.decor, ns.Refresh

-- Shop window ---------------------------------------------------------------
-- Opened by /grume shop or the coin button left of the gear, both from the shop reward on. One row
-- per SHOP item: name and level, what it does now and at the next level, and a Buy button with the
-- price, disabled when the balance is short or the item is at its last level. An item bought to
-- its last level leaves the list unless "Show owned items" is checked (user's wish, 2026-12-03);
-- the window keeps its size and the list scrolls (mouse wheel or the bar on the right).

-- An item's next level: its price (nil at the last level the milestones reached open), and whether
-- it can be bought now (shop unlocked, the item it requires bought, the balance covering the price).
function SHOP.Next(item)
    local level = db.shop[item.key] or 0
    local price = level < SHOP.Levels(item) and item.prices[level + 1] or nil
    local ready = not item.requires or (db.shop[item.requires] or 0) > 0
    return price, price ~= nil and ready and Unlocked("shop") and SHOP.Balance() >= price
end

-- An item's tooltip text: what its next level open gives, or its own level once none is left
-- (the user's rule, 2026-12-05: the level after that is described only once it can be bought).
function SHOP.Text(item)
    if type(item.text) ~= "function" then
        return item.text
    end
    local level = db.shop[item.key] or 0
    return item.text(item.values[level + (SHOP.Next(item) and 2 or 1)])
end

-- Buys the next level of an item, if it can be bought now.
function SHOP.Buy(key)
    local item = SHOP.items[key]
    local level = db.shop[key] or 0
    local price, canBuy = SHOP.Next(item)
    if not canBuy then
        return
    end
    db.spent = db.spent + price
    db.shop[key] = level + 1
    PlaySound(SOUNDS.catch)
    if item.look then
        -- A cosmetic is put on as soon as it is bought (the assistant's choice).
        Print(item.name .. " bought for " .. FormatKills(price)
            .. " virtual kills, and in use (" .. SLASH .. " options to change it).")
        if not SHOP.InUse(item) then
            SHOP.Use(key)
            return
        end
    else
        Print(item.name .. " level " .. (level + 1) .. " bought for " .. FormatKills(price) .. " virtual kills: "
            .. item.Describe(SHOP.Value(key)) .. ".")
    end
    Refresh()
end

-- Puts on the cosmetic `key` for its look (not a theme: see options.SetTheme), nil: none.
function SHOP.SetLook(look, key)
    db.looks[look] = key
    Refresh()
end

-- Puts a cosmetic just bought on, in place of the one of its look.
function SHOP.Use(key)
    local item = SHOP.items[key]
    if item.look == "theme" then
        options.SetTheme(key) -- refreshes
        return
    end
    SHOP.SetLook(item.look, key)
end

do
    -- Fixed size: 5 rows in view (the assistant's choice), the list scrolls under the checkbox.
    -- TOP: where the list starts; the bar takes the window's right edge.
    local ROW, SHOWN, TOP, BOTTOM, WIDTH = 46, 5, 88, 14, 440
    local window = options.NewWindow("Shop", WIDTH, "Timbermaw Shop")
    window:SetHeight(TOP + SHOWN * ROW + BOTTOM)

    local balance = window:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    balance:SetPoint("TOP", 0, -40)

    -- db.showOwned: items at their last level stay listed (unchecked by default).
    local owned = CreateFrame("CheckButton", nil, window, "UICheckButtonTemplate")
    owned:SetSize(24, 24)
    owned:SetPoint("TOPLEFT", 14, -58)
    owned.label = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    owned.label:SetPoint("LEFT", owned, "RIGHT", 2, 0)
    owned.label:SetText("Show owned items")

    -- Rows are laid out again on every sync, owned ones left out.
    local list = options.NewScrollList(window, TOP, BOTTOM, ROW)

    local empty = list:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    empty:SetPoint("TOP", 0, -20)
    empty:SetText("Everything is bought.")

    -- Cosmetics come after the upgrades, under their own heading. Owned ones are listed like the
    -- other items bought, with "Show owned items": they are put on and taken off in the options.
    local HEADER = 26
    local header = list:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    header:SetText("Cosmetics")

    -- A row's tooltip waits a second under the mouse, then shows above the row, centered on the
    -- cursor (the user's wish). One timer for all rows, since one row is hovered at a time.
    local TIP_DELAY, tipTimer, tipRow = 1
    local function CancelTip()
        if tipTimer then
            tipTimer:Cancel()
            tipTimer = nil
        end
    end

    local rows = {}
    for i, item in ipairs(SHOP.items) do
        local row = CreateFrame("Frame", nil, list)
        row:SetSize(WIDTH - 42, ROW)
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.name:SetPoint("TOPLEFT", 6, -2)
        row.info = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.info:SetPoint("TOPLEFT", 6, -18)
        row.info:SetWidth(270) -- up to the Buy button
        row.info:SetJustifyH("LEFT")
        row.buy = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        row.buy:SetSize(110, 22)
        row.buy:SetPoint("TOPRIGHT", -4, -6)
        -- The tooltip shows over the whole row, its Buy button included (the user's wish).
        local function ShowTip()
            GameTooltip:SetOwner(row, "ANCHOR_NONE")
            -- Cursor and row in screen pixels; the offset is given in the tooltip's own scale.
            local x = GetCursorPosition() - row:GetLeft() * row:GetEffectiveScale()
            GameTooltip:ClearAllPoints()
            GameTooltip:SetPoint("BOTTOM", row, "TOPLEFT", x / GameTooltip:GetEffectiveScale(), 2)
            GameTooltip:SetText(item.name)
            GameTooltip:AddLine(SHOP.Text(item), 1, 1, 1, true)
            GameTooltip:Show()
        end
        row.buy:SetScript("OnClick", function()
            SHOP.Buy(item.key)
            if GameTooltip:IsOwned(row) then
                ShowTip() -- now about the level after the one just bought
            end
        end)
        -- Going from the row to its Buy button (or back) leaves one and enters the other: the
        -- mouse is still over the row, so the wait goes on and a tooltip shown stays.
        local function Enter()
            if GameTooltip:IsOwned(row) or (tipTimer and tipRow == row) then
                return
            end
            CancelTip()
            tipRow = row
            tipTimer = C_Timer.NewTimer(TIP_DELAY, function()
                tipTimer = nil
                if row:IsVisible() and row:IsMouseOver() then
                    ShowTip()
                end
            end)
        end
        local function Leave()
            if row:IsVisible() and row:IsMouseOver() then
                return
            end
            if tipRow == row then
                CancelTip()
            end
            if GameTooltip:IsOwned(row) then
                GameTooltip:Hide()
            end
        end
        row:EnableMouse(true)
        row:SetScript("OnEnter", Enter)
        row:SetScript("OnLeave", Leave)
        row.buy:SetScript("OnEnter", Enter)
        row.buy:SetScript("OnLeave", Leave)
        row.item = item
        rows[i] = row
    end

    local function SyncWindow()
        balance:SetText("Balance: |cffffd100" .. FormatKills(SHOP.Balance()) .. "|r virtual kills")
        owned:SetChecked(db.showOwned and true or false)
        local shown, top = 0, 0 -- rows listed, and where the next one goes
        header:Hide()
        for _, row in ipairs(rows) do
            local item = row.item
            local level = db.shop[item.key] or 0
            local price, canBuy = SHOP.Next(item)
            local levels = SHOP.Levels(item)
            -- Items of a milestone not reached yet stay out of the list (the 1B ones are the secret's).
            local listed = levels > 0 and (price ~= nil or db.showOwned == true)
            row:SetShown(listed)
            if listed then
                if item.look and not header:IsShown() then
                    header:ClearAllPoints()
                    header:SetPoint("TOPLEFT", 6, -top - 6)
                    header:Show()
                    top = top + HEADER
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -top)
                shown, top = shown + 1, top + ROW
            end
            if not listed then
                -- A hidden row is not filled: an item no milestone opens yet has no price.
            elseif item.look then
                local inUse = level > 0 and SHOP.InUse(item)
                row.name:SetText(item.name .. (inUse and "  |cff1eff00(in use)|r" or ""))
                row.info:SetText(item.text)
                if level > 0 then
                    row.buy:SetText("Owned")
                    row.buy:SetEnabled(false)
                else
                    row.buy:SetText(FormatKills(price))
                    row.buy:SetEnabled(canBuy)
                end
            else
                local needs = item.requires and (db.shop[item.requires] or 0) == 0
                    and ("  |cffff2020(needs " .. SHOP.items[item.requires].name .. ")|r") or ""
                row.name:SetText(item.name .. "  |cff808080level " .. level .. "/" .. levels .. "|r" .. needs)
                local now = item.Describe(SHOP.Value(item.key))
                if price then
                    row.info:SetText(now .. "  |cff808080->|r  |cff1eff00" .. item.Describe(item.values[level + 2]) .. "|r")
                    row.buy:SetText(FormatKills(price))
                    row.buy:SetEnabled(canBuy)
                else
                    row.info:SetText(now)
                    row.buy:SetText("Max")
                    row.buy:SetEnabled(false)
                end
            end
        end
        empty:SetShown(shown == 0)
        list.Fit(math.max(top, ROW))
    end
    window:SetScript("OnShow", SyncWindow)

    owned:SetScript("OnClick", function(self)
        db.showOwned = self:GetChecked() and true or nil
        SyncWindow()
    end)

    -- Coin button left of the gear, shown from the shop reward on (the spells button sits left of it).
    local button = CreateFrame("Button", nil, decor)
    SHOP.button = button
    button:SetSize(16, 16)
    button:SetFrameLevel(decor:GetFrameLevel() + 5)
    button:SetPoint("RIGHT", options.gear, "LEFT", -4, 0)
    button:SetNormalTexture("Interface\\Icons\\INV_Misc_Coin_01")
    button:GetNormalTexture():SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button:Hide()
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Shop")
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)

    SHOP.Toggle = function()
        window:SetShown(Unlocked("shop") and not window:IsShown())
    end
    button:SetScript("OnClick", SHOP.Toggle)

    -- "Combo: xN" centered under the window while a combo multiplier applies (the user's wish,
    -- 2026-12-03), below the Quartermasters button since 2026-12-04, shimmering: its color sways
    -- between gold and pale yellow, its alpha breathes, and a sparkle turns behind it. Placement
    -- and look are the assistant's choice.
    local combo = CreateFrame("Frame", nil, decor)
    combo:SetSize(1, 1)
    combo:SetPoint("TOP", frame, "BOTTOM", 0, -44) -- under the faction toggle and Quartermasters buttons
    combo.text = combo:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    combo.text:SetPoint("TOP")
    combo.glint = combo:CreateTexture(nil, "ARTWORK")
    combo.glint:SetTexture(TEXTURES.sparkle)
    combo.glint:SetBlendMode("ADD")
    combo.glint:SetVertexColor(1, 0.8, 0.2)
    combo.glint:SetSize(48, 48)
    combo.glint:SetPoint("CENTER", combo.text, "CENTER")
    combo.t = 0
    -- Wavy styles (shop cosmetics): one FontString per letter, laid along the text (combo.letters,
    -- each with its x), the text itself kept but transparent so the glint stays centered on it.
    combo.letters = {}
    combo:Hide()

    -- The color `wave` (0 to 1) of the way between the style's two colors, or of the hue `hue`
    -- for a rainbow style.
    local function Color(look, wave, hue)
        if look and look.rainbow then
            return SHOP.Hue(hue)
        end
        local colors = look and look.colors or SHOP.comboColors
        local from, to = colors[1], colors[2]
        return from[1] + (to[1] - from[1]) * wave, from[2] + (to[2] - from[2]) * wave, from[3] + (to[3] - from[3]) * wave
    end

    combo:SetScript("OnUpdate", function(self, elapsed)
        self.t = self.t + elapsed
        local look = SHOP.Look("combo")
        local wave = 0.5 + 0.5 * math.sin(self.t * 6)
        local hue = self.t * 0.25
        self.text:SetTextColor(Color(look, wave, hue))
        self.text:SetAlpha(look and look.wavy and 0 or (0.7 + 0.3 * wave))
        self.glint:SetVertexColor(Color(look, 0, hue))
        self.glint:SetAlpha(0.3 + 0.5 * wave)
        self.glint:SetRotation(self.t * 1.5)
        for i, letter in ipairs(self.letters) do
            letter:SetShown(look and look.wavy and letter.x ~= nil)
            if letter:IsShown() then
                local letterWave = 0.5 + 0.5 * math.sin(self.t * 6 - i * 0.5)
                letter:SetTextColor(Color(look, letterWave, hue + i * 0.07))
                letter:SetPoint("BOTTOMLEFT", self.text, "BOTTOMLEFT", letter.x, 3 * math.sin(self.t * 5 - i * 0.7))
            end
        end
    end)
    function SHOP.ShowCombo()
        local multiplier = SHOP.Combo()
        local text = "Combo: x" .. multiplier
        combo.text:SetText(text)
        combo:SetShown(multiplier > 1)
        -- The letters, for the wavy styles. A space has no width of its own as a FontString: it
        -- gets what the whole text is wider than its letters.
        local x, spaces = 0, 0
        for i = 1, math.max(#text, #combo.letters) do
            local char = text:sub(i, i)
            local letter = combo.letters[i]
            if not letter and char ~= "" then
                letter = combo:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
                combo.letters[i] = letter
            end
            if char == "" or char == " " then
                letter:SetText("")
                letter.x = nil
                spaces = spaces + (char == " " and 1 or 0)
            else
                letter:SetText(char)
                letter.x = x
                x = x + letter:GetStringWidth()
            end
            letter.space = char == " "
        end
        local gap = spaces > 0 and math.max(combo.text:GetStringWidth() - x, 0) / spaces or 0
        x = 0
        for i = 1, #text do
            local letter = combo.letters[i]
            if letter.space then
                x = x + gap
            elseif letter.x then
                letter.x = x
                x = x + letter:GetStringWidth()
            end
        end
    end

    SHOP.Sync = function()
        if not ns.loaded then
            return
        end
        SHOP.ShowCombo() -- the levels may have changed (dev shop reset)
        local unlocked = Unlocked("shop")
        button:SetShown(unlocked)
        if not unlocked then
            window:Hide()
        elseif window:IsShown() then
            SyncWindow()
        end
    end
end
