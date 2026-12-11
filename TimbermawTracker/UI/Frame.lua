-- The main window and its decorations.

local ADDON_NAME, ns = ...
local FACTIONS, TOOLTIP_BORDER, TEXTURES = ns.FACTIONS, ns.TOOLTIP_BORDER, ns.TEXTURES
local DRAGON, db, DescribeRep = ns.DRAGON, ns.db, ns.DescribeRep

-- Window --------------------------------------------------------------------

-- Text width: the default, or what the player set with the resize grip (db.width), within
-- LAYOUT.widthBounds. Resizing is responsive: the font and the furbolg head scale with the width,
-- so the lines wrap the same way at any size, and the height always fits the text. The window
-- adds its padding around the text.
local LAYOUT = {
    width = 300,
    widthBounds = { 260, 520 },
    headSize = 28,     -- furbolg head before the virtual kills line, at the default width
    bovineScale = 1.5, -- the secret Hell Bovine is a whole body: 1.5 times the head
    badgeSize = 20,    -- raid boss badges above the portrait, at the default width
}

-- Window font: the small highlight font, one pixel larger (user's wish), scaled by LayoutText.
local textFont = CreateFont(ADDON_NAME .. "TextFont")
textFont:CopyFontObject(GameFontHighlightSmall)
textFont.path, textFont.size, textFont.flags = textFont:GetFont()
textFont.size = textFont.size + 1

local frame = CreateFrame("Frame", ADDON_NAME .. "Frame", UIParent, BackdropTemplateMixin and "BackdropTemplate")
frame:SetWidth(LAYOUT.width + 20)
frame:SetClampedToScreen(true)
frame:SetMovable(true)
frame:SetResizable(true)
if frame.SetResizeBounds then
    frame:SetResizeBounds(LAYOUT.widthBounds[1] + 20, 60, LAYOUT.widthBounds[2] + 32, 600)
else
    frame:SetMinResize(LAYOUT.widthBounds[1] + 20, 60)
    frame:SetMaxResize(LAYOUT.widthBounds[2] + 32, 600)
end
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")

local function SavePoint()
    local point, _, relativePoint, x, y = frame:GetPoint()
    db.point = { point, relativePoint, x, y }
end

frame:SetScript("OnDragStart", frame.StartMoving)
frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    SavePoint()
end)

local function NewText()
    local fs = frame:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(textFont)
    fs:SetWidth(LAYOUT.width)
    fs:SetJustifyH("LEFT")
    return fs
end
local topText, killsText, bottomText, virtualText = NewText(), NewText(), NewText(), NewText()
killsText:SetPoint("TOPLEFT", topText, "BOTTOMLEFT", 0, -2)
bottomText:SetPoint("TOPLEFT", killsText, "BOTTOMLEFT", 0, -2)

-- An additive layer over the background, used by the gain flash and the Exalted glow; its fades
-- go in tex.anim.
local function NewLight()
    local tex = frame:CreateTexture(nil, "ARTWORK")
    tex:SetTexture("Interface\\Buttons\\WHITE8X8")
    tex:SetBlendMode("ADD")
    tex:SetAlpha(0)
    tex.anim = tex:CreateAnimationGroup()
    return tex
end

local function AddFade(group, from, to, duration, order)
    local anim = group:CreateAnimation("Alpha")
    anim:SetFromAlpha(from)
    anim:SetToAlpha(to)
    anim:SetDuration(duration)
    anim:SetOrder(order)
end

-- Soft golden shimmer on any Timbermaw gain.
local flash = NewLight()
flash:SetVertexColor(1, 0.85, 0.4)
AddFade(flash.anim, 0, 0.3, 0.15, 1)
AddFade(flash.anim, 0.3, 0, 0.6, 2)

-- Slow breathing glow at Exalted.
local glow = NewLight()
AddFade(glow.anim, 0.03, 0.12, 1.5, 1)
AddFade(glow.anim, 0.12, 0.03, 1.5, 2)
glow.anim:SetLooping("REPEAT")

-- Toxic pulse of the Felwood theme.
local themeLight = NewLight()
AddFade(themeLight.anim, 0.02, 0.1, 2, 1)
AddFade(themeLight.anim, 0.1, 0.02, 2, 2)
themeLight.anim:SetLooping("REPEAT")

-- The kills line blinks green twice when it goes down.
killsText.anim = killsText:CreateAnimationGroup()
AddFade(killsText.anim, 1, 0.3, 0.12, 1)
AddFade(killsText.anim, 0.3, 1, 0.12, 2)
AddFade(killsText.anim, 1, 0.3, 0.12, 3)
AddFade(killsText.anim, 0.3, 1, 0.12, 4)
killsText.anim:SetScript("OnFinished", function() killsText:SetTextColor(1, 1, 1) end)

-- Decorations drawn above the border: standing dial, sprig from Friendly, laurels from Honored,
-- dragon badge from Revered.
local decor = CreateFrame("Frame", nil, frame)
decor:SetAllPoints()
decor:SetFrameLevel(frame:GetFrameLevel() + 3)

-- Standing dial: a small plaque centered on the top edge, with the standing and a thin bar.
local dial = CreateFrame("Frame", nil, decor, BackdropTemplateMixin and "BackdropTemplate")
dial:SetSize(120, 30)
dial:SetPoint("CENTER", frame, "TOP", 0, 8)
dial:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = TOOLTIP_BORDER,
    tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
})
dial.text = dial:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
dial.text:SetPoint("TOP", 0, -5)
dial.bar = CreateFrame("StatusBar", nil, dial)
dial.bar:SetSize(96, 4)
dial.bar:SetPoint("BOTTOM", 0, 6)
dial.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
dial.bar:SetMinMaxValues(0, 1)
dial.bar.bg = dial.bar:CreateTexture(nil, "BACKGROUND")
dial.bar.bg:SetAllPoints()
dial.bar.bg:SetColorTexture(0, 0, 0, 0.6)
-- The dial sticks out above the window: dragging it moves the window, like the rest of it.
dial:EnableMouse(true)
dial:RegisterForDrag("LeftButton")
dial:SetScript("OnDragStart", function() frame:StartMoving() end)
dial:SetScript("OnDragStop", function() frame:GetScript("OnDragStop")(frame) end)
-- Hovering the dial shows the reputation of the faction shown (`dial.rep`, set by Refresh).
dial:SetScript("OnEnter", function(self)
    if not self.rep then
        return
    end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(FACTIONS[db.faction].title)
    GameTooltip:AddLine(DescribeRep(self.rep), 1, 1, 1)
    GameTooltip:Show()
end)
dial:SetScript("OnLeave", function() GameTooltip:Hide() end)

local sprig = decor:CreateTexture(nil, "ARTWORK")
sprig:SetTexture(TEXTURES.sprig)
sprig:SetSize(64, 32)
sprig:SetPoint("CENTER", frame, "BOTTOM", 0, -2)

local laurels = {}
for side = 1, 2 do
    local tex = decor:CreateTexture(nil, "ARTWORK")
    tex:SetTexture(TEXTURES.laurel)
    tex:SetSize(56, 112)
    if side == 1 then
        tex:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", 14, -10)
    else
        tex:SetTexCoord(1, 0, 0, 1)
        tex:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", -14, -10)
    end
    laurels[side] = tex
end

local badge = CreateFrame("Frame", nil, decor)
badge:SetSize(DRAGON.size[1], DRAGON.size[2])
badge:SetPoint("TOPLEFT", frame, "TOPRIGHT", -46, 44)
badge.portrait = badge:CreateTexture(nil, "BACKGROUND")
badge.portrait:SetSize(DRAGON.portrait.size, DRAGON.portrait.size)
badge.portrait:SetPoint("TOPLEFT", DRAGON.portrait.x, DRAGON.portrait.y)
badge.dragon = badge:CreateTexture(nil, "ARTWORK")
badge.dragon:SetAllPoints()
badge.dragon:SetTexCoord(unpack(DRAGON.crop))
badge:Hide()

-- Shared with the other files of the addon.
ns.LAYOUT, ns.textFont, ns.frame, ns.SavePoint = LAYOUT, textFont, frame, SavePoint
ns.topText, ns.killsText, ns.bottomText = topText, killsText, bottomText
ns.virtualText, ns.AddFade, ns.flash, ns.glow = virtualText, AddFade, flash, glow
ns.themeLight, ns.decor, ns.dial, ns.sprig, ns.laurels = themeLight, decor, dial, sprig, laurels
ns.badge = badge
