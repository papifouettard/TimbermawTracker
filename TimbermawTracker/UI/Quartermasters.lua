-- Quartermasters window.

local ADDON_NAME, ns = ...
local QUARTERMASTERS, options, StandingName = ns.QUARTERMASTERS, ns.options, ns.StandingName
local StandingOf, GetCurrentRep, IconTag = ns.StandingOf, ns.GetCurrentRep, ns.IconTag
local frame, decor = ns.frame, ns.decor

-- Quartermasters window -----------------------------------------------------
-- Opened by the "Quartermasters" button centered under the main window (user's request,
-- 2026-12-04): every item of QUARTERMASTERS under its faction, with the standing it needs; the
-- ones the player's standing already unlocks in white, the others greyed (user's choice). Hovering
-- an item shows its tooltip. Rows, sizes and colors are the assistant's choice.
do
    local ROW, HEADER, GAP, SHOWN, TOP, BOTTOM, WIDTH = 18, 22, 10, 16, 44, 14, 400
    local window = options.NewWindow("Quartermasters", WIDTH, "Furbolg Quartermasters")
    window:SetHeight(TOP + SHOWN * ROW + BOTTOM)
    local list = options.NewScrollList(window, TOP, BOTTOM, ROW)
    local GetName = C_Item and C_Item.GetItemNameByID or function(id) return (GetItemInfo(id)) end

    -- Rows are laid out once (the lists do not change); SyncWindow sets their texts and colors.
    local headers, rows, y = {}, {}, 0
    local function NewRow(height)
        local row = CreateFrame("Frame", nil, list)
        row:SetSize(WIDTH - 42, height)
        row:SetPoint("TOPLEFT", 0, -y)
        row.left = row:CreateFontString(nil, "OVERLAY", height == HEADER and "GameFontNormal" or "GameFontHighlightSmall")
        row.left:SetPoint("LEFT", 6, 0)
        row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.right:SetPoint("RIGHT", -4, 0)
        y = y + height
        return row
    end
    for i, quartermaster in ipairs(QUARTERMASTERS) do
        if i > 1 then
            y = y + GAP
        end
        local header = NewRow(HEADER)
        header.quartermaster = quartermaster
        headers[#headers + 1] = header
        for _, item in ipairs(quartermaster.items) do
            local row = NewRow(ROW)
            row.quartermaster, row.item = quartermaster, item
            row:EnableMouse(true)
            row:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                if item.id then
                    GameTooltip:SetItemByID(item.id)
                else
                    GameTooltip:SetText(item.name)
                end
                GameTooltip:AddLine("Sold by " .. quartermaster.vendor .. " from " .. StandingName(item.at) .. ".", 1, 1, 1, true)
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", GameTooltip_Hide)
            rows[#rows + 1] = row
        end
    end

    -- The standing with a quartermaster's faction, nil when unknown.
    local function Standing(quartermaster)
        local rep = GetCurrentRep(quartermaster.faction)
        return rep and StandingOf(rep)
    end

    local function SyncWindow()
        for _, header in ipairs(headers) do
            local standing = Standing(header.quartermaster)
            header.left:SetText(header.quartermaster.name .. "  |cff808080" .. header.quartermaster.vendor .. "|r")
            header.right:SetText(standing and StandingName(standing) or "|cff808080standing unknown|r")
        end
        for _, row in ipairs(rows) do
            local standing = Standing(row.quartermaster)
            local unlocked = standing ~= nil and standing >= row.item.at
            -- The client's (localized) item name once it has it, else the English one.
            local name = row.item.id and GetName(row.item.id) or row.item.name
            row.left:SetText(IconTag(row.item.id) .. " " .. name)
            row.right:SetText(StandingName(row.item.at))
            row.left:SetFontObject(unlocked and GameFontHighlightSmall or GameFontDisableSmall)
            row.right:SetTextColor(unlocked and 0.12 or 0.5, unlocked and 1 or 0.5, unlocked and 0 or 0.5)
        end
        list.Fit(y)
    end
    window:SetScript("OnShow", SyncWindow)
    -- Item names and icons come from the server the first time: show them once they arrive.
    window:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    window:SetScript("OnEvent", function(self)
        if self:IsShown() then
            SyncWindow()
        end
    end)

    local button = CreateFrame("Button", nil, decor, "UIPanelButtonTemplate")
    button:SetSize(120, 20)
    button:SetFrameLevel(decor:GetFrameLevel() + 5)
    button:SetPoint("TOPLEFT", frame, "BOTTOM", 2, -18) -- under the sprig, right of the faction toggle
    button:SetText("Quartermasters")
    button:SetScript("OnClick", function()
        window:SetShown(not window:IsShown())
    end)
end
