-- Timbermaw Tracker: Timbermaw Hold reputation, kills left and pending turn-ins.
-- Values are those reported for WoW Forever (November 2026).

local ADDON_NAME, ns = ...
local DEV_MODE = ns.devMode == true -- set by Dev.lua, present only on a development machine

local FACTION_ID = 576
local REP_PER_KILL = 5          -- normal Deadwood / Winterfall furbolg
local REP_PER_TURNIN = 50
local ITEMS_PER_TURNIN = 5
local ITEMS = {
    { id = 21377, label = "Feathers" }, -- Deadwood Headdress Feather
    { id = 21383, label = "Beads" },    -- Winterfall Spirit Beads
}

-- Normal Deadwood (Felwood) and Winterfall (Winterspring) furbolgs counted in the kill total,
-- by NPC ID (warcraft.wiki.gg, November 2026). Named and rare furbolgs are not counted.
local FURBOLGS = {
    [7153] = true, [7154] = true, [7155] = true, [7156] = true, [7157] = true, [7158] = true, -- Deadwood
    [7438] = true, [7439] = true, [7440] = true, [7441] = true, [7442] = true,               -- Winterfall
    [10916] = true, [14372] = true,                                                          -- Winterfall
}

-- Lower bound of each standing, in absolute reputation (1 = Hated ... 8 = Exalted).
local THRESHOLDS = { -42000, -6000, -3000, 0, 3000, 9000, 21000, 42000 }
local EXALTED_MAX = 43000
local CAPS = { honored = 6, revered = 7 }
local STANDING_KEYS = { neutral = 4, friendly = 5, honored = 6, revered = 7, exalted = 8 }
local STANDING_FALLBACK = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }

-- Window style per standing: anything below Friendly uses the Neutral one.
local TOOLTIP_BORDER = "Interface\\Tooltips\\UI-Tooltip-Border"
local DIALOG_BORDER = "Interface\\DialogFrame\\UI-DialogBox-Border"
local STYLES = {
    [4] = { edge = TOOLTIP_BORDER, size = 16, inset = 4, pad = 10, border = { 0.6, 0.6, 0.6 }, bg = { 0, 0, 0 }, title = "ffd100" },
    -- accent: tint of the ornaments (bottom sprig from Friendly, laurels from Honored).
    [5] = { edge = TOOLTIP_BORDER, size = 16, inset = 4, pad = 10, border = { 0.25, 0.85, 0.25 }, bg = { 0, 0.04, 0 }, title = "40ff40",
            accent = { 0.25, 0.85, 0.25 } },
    [6] = { edge = DIALOG_BORDER, size = 24, inset = 6, pad = 14, border = { 0.55, 0.75, 1 }, bg = { 0.02, 0.05, 0.12 }, title = "4da6ff",
            accent = { 0.45, 0.85, 0.4 }, laurel = true },
    [7] = { edge = DIALOG_BORDER, size = 24, inset = 6, pad = 14, border = { 1, 0.82, 0.2 }, bg = { 0.08, 0.03, 0.12 }, title = "c080ff", icons = 1,
            accent = { 0.85, 0.88, 0.95 }, laurel = true, dragon = "Rare" },
    [8] = { edge = DIALOG_BORDER, size = 32, inset = 8, pad = 16, border = { 1, 0.75, 0.1 }, bg = { 0.12, 0.07, 0 }, title = "ff8000", icons = 2, glow = true,
            accent = { 1, 0.8, 0.25 }, laurel = true, dragon = "Elite" },
}

-- Ornaments drawn by tools/make-laurel.ps1: the left laurel branch (mirrored for the right
-- side) and the small sprig on the bottom edge.
local LAUREL_TEXTURE = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Laurel"
local SPRIG_TEXTURE = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Sprig"
-- Dragon taken from the game's own target frame (silver = rare, gold = elite). The crop keeps the
-- portrait ring and the dragon around it; the values are estimates of the 256x128 texture layout.
local DRAGON_TEXTURE = "Interface\\TargetingFrame\\UI-TargetingFrame-"
local DRAGON_CROP = { 146 / 256, 1, 0, 100 / 128 }
local DRAGON_SIZE = { 110, 100 }
local PORTRAIT = { x = 4, y = -12, size = 64 }

-- Virtual kills: a small furbolg pops up anywhere on the screen now and then and runs a stretch,
-- and a click on it counts one. Unverified in game: the model, its facing, its animations, the
-- sizes and offsets.
local FURBOLG_NPC_ID = 7153        -- Deadwood Warrior, shown with PlayerModel:SetCreature
local RUN_DELAY = { 15, 50 }       -- seconds before the next furbolg
local RUN_TIME = { 1, 10 }         -- seconds a run lasts
local RUN_DISTANCE = 360           -- pixels a run covers (about the old crossing below the window)
local RUNNER_SIZE = 56
local FACING_RIGHT = math.pi / 2   -- model facing when running to the right; flip if it runs backwards
local ANIM = { stand = 0, death = 1, run = 5, roar = 55, sit = 97 } -- AnimationData IDs
local GOLDEN_ODDS = 6              -- one run in GOLDEN_ODDS is golden, at random (user's choice)
local GOLDEN_SOUND = 3175          -- plays when a golden furbolg pops up, chosen by the user in game
local GOLDEN_KILLS = 10            -- virtual kills for a golden furbolg
local PAW_TEXTURE = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Paw" -- tools/make-paw.ps1
local PAW_STEP = 14                -- pixels between two paw prints
local PAW_POOL = 200               -- enough for a swarm (prints are recycled oldest first)
-- Swarm (reward, the user's design): about one pop in SWARM_ODDS, at random, is a swarm instead of
-- one furbolg: SWARM_SIZE furbolgs pop up at random moments during SWARM_TIME seconds, each
-- running for SWARM_RUN_TIME seconds, golden 1 in SWARM_GOLDEN_ODDS.
local SWARM_ODDS = 15
local SWARM_SIZE = { 55, 65 }
local SWARM_TIME = 10
local SWARM_RUN_TIME = { 1, 3 }
local SWARM_GOLDEN_ODDS = 10
local SPARKLE_TEXTURE = "Interface\\Cooldown\\star4"
local CROWN_TEXTURE = "Interface\\GroupFrame\\UI-Group-LeaderIcon"
local CATCH_SOUND = SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND or 120
-- Sound kit IDs (Wowhead's "Sounds" tab of an NPC lists them; check with /run PlaySound(id)).
local CRY_SOUND = 357              -- furbolg cry from the 500 reward, chosen by the user in game
-- Secret reward: sounds and art from another game (Diablo) supplied by the user, in Secret\.
-- The plain release zip leaves that folder out: without the files PlaySoundFile does not play
-- (the unlock is silent and a click plays the furbolg cry) and the furbolg head stays.
local SECRET_DIR = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Secret\\"
local SECRET_UNLOCK_SOUND = SECRET_DIR .. "Tristram.mp3"  -- once, when the secret reward is reached
local SECRET_SOUNDS = {                                  -- one at random on each click from then on
    SECRET_DIR .. "CowDeath1.mp3",
    SECRET_DIR .. "CowDeath2.mp3",
    SECRET_DIR .. "CowDeath3.mp3",
}
-- Hell Bovine replacing the furbolg head: idle flipbook built by tools/make-bovine.ps1, 256x256,
-- 64x64 frames, 4 per row.
local BOVINE = { texture = SECRET_DIR .. "Bovine", frames = 10, perRow = 4, cell = 64 / 256, frameTime = 0.1 }

-- Rewards unlocked by virtual kills. Themes are named after their reward key.
-- From the furbolg head on, each reward also brings a title, closer to the legend each time; the
-- window shows the last one unlocked, in its item quality color.
local REWARDS = {
    { kills = 10,   key = "paws",         text = "paw prints behind the running furbolg" },
    { kills = 25,   key = "golden",       text = "golden furbolgs (1 in " .. GOLDEN_ODDS .. ", worth " .. GOLDEN_KILLS .. ")" },
    { kills = 50,   key = "spotter",      text = "a furbolg head", title = "Furbolg Spotter", color = "1eff00" },
    { kills = 100,  key = "companion",    text = "a furbolg companion sitting on the window", title = "Furbolg Tracker", color = "1eff00" },
    { kills = 200,  key = "felwood",      text = "the Felwood theme (/grume theme felwood)", title = "Deadwood Hunter", color = "0070dd" },
    { kills = 200,  key = "swarm",        text = "furbolg swarms (about 1 pop in " .. SWARM_ODDS .. ")" },
    { kills = 500,  key = "sounds",       text = "furbolg sounds", title = "Winterfall Bane", color = "0070dd" },
    { kills = 1000, key = "winterspring", text = "the Winterspring theme (/grume theme winterspring)", title = "Timbermaw Champion", color = "a335ee" },
    { kills = 2000, key = "legend",       text = "crowns and a golden statuette", title = "Timbermaw Legend", color = "ff8000" },
    -- Secret: not listed by /grume rewards nor announced as the next reward until reached.
    { kills = 5000, key = "secret",       text = "a new furbolg cry", title = "Timbermaw Secret God", color = "e6cc80", secret = true },
}
-- fall: what drifts down over the window. size in pixels, colors picked at random per particle,
-- spin in radians per second (random sign).
local LEAF_TEXTURE = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Leaf" -- tools/make-sprites.ps1
local THEMES = {
    felwood = { bg = { 0.03, 0.1, 0.02 }, light = { 0.4, 1, 0.15 },
                fall = { texture = LEAF_TEXTURE, blend = "BLEND", alpha = 0.85, size = { 9, 15 }, spin = 1.5,
                         sway = 10, colors = { { 0.45, 0.8, 0.1 }, { 0.65, 0.75, 0.15 }, { 0.55, 0.4, 0.12 } } } },
    winterspring = { bg = { 0.06, 0.09, 0.16 },
                     fall = { texture = SPARKLE_TEXTURE, blend = "ADD", alpha = 0.5, size = { 6, 12 }, spin = 0,
                              sway = 4, colors = { { 0.8, 0.9, 1 } } } },
}
local PARTICLES = 12

local DEFAULTS = { cap = "revered", diplo = 0, shown = true, virtualKills = 0, pop = true }

local GetCount = (C_Item and C_Item.GetItemCount) or GetItemCount
local GetIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
local GetCVarBool = (C_CVar and C_CVar.GetCVarBool) or GetCVarBool
local db, charDb -- account-wide settings, per-character kill total
local countedDeaths = {} -- GUIDs already counted this session: a death is seen by several units
local lastRep, previewStanding, currentStyle

local function Format(n)
    return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n)
end

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffd100Timbermaw Tracker:|r " .. msg)
end

local REWARD_AT = {}
for _, reward in ipairs(REWARDS) do
    REWARD_AT[reward.key] = reward.kills
end

local function Unlocked(key)
    return db.virtualKills >= REWARD_AT[key]
end

-- "a furbolg head and the title Furbolg Spotter"
local function RewardText(reward)
    if reward.title then
        return reward.text .. " and the title |cff" .. reward.color .. reward.title .. "|r"
    end
    return reward.text
end

-- "Furbolg Spotter  Virtual kills: 37 (next reward at 50)"
local function VirtualLine()
    local nextReward
    for _, reward in ipairs(REWARDS) do
        if reward.kills > db.virtualKills and not reward.secret then
            nextReward = reward.kills
            break
        end
    end
    local title = ""
    for _, reward in ipairs(REWARDS) do
        if reward.title and Unlocked(reward.key) then
            title = "|cff" .. reward.color .. reward.title .. "|r  "
        end
    end
    local goal = nextReward and ("next reward at " .. Format(nextReward)) or "all rewards unlocked"
    return string.format("%sVirtual kills: %s (%s)", title, Format(db.virtualKills), goal)
end

local function StandingName(id)
    return _G["FACTION_STANDING_LABEL" .. id] or STANDING_FALLBACK[id]
end

local function StandingOf(rep)
    for id = #THRESHOLDS, 1, -1 do
        if rep >= THRESHOLDS[id] then
            return id
        end
    end
    return 1
end

-- Standing, reputation earned in it and size of it: 6, 5400, 12000.
local function Progress(rep)
    local id = StandingOf(rep)
    local floor = THRESHOLDS[id]
    return id, rep - floor, (THRESHOLDS[id + 1] or EXALTED_MAX) - floor
end

-- "Honored 5,400 / 12,000"
local function DescribeRep(rep)
    local id, earned, size = Progress(rep)
    return string.format("%s %s / %s", StandingName(id), Format(earned), Format(size))
end

local function GetCurrentRep()
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local data = C_Reputation.GetFactionDataByID(FACTION_ID)
        if data and data.name then
            return data.currentStanding
        end
    end
    if GetFactionInfoByID then
        local name, _, _, _, _, barValue = GetFactionInfoByID(FACTION_ID)
        if name then
            return barValue
        end
    end
    return nil
end

local function IconTag(itemId)
    return "|T" .. (GetIcon(itemId) or "Interface\\Icons\\INV_Misc_QuestionMark") .. ":14:14|t"
end

local function Title(style)
    local title = "|cff" .. style.title .. "Timbermaw Hold|r"
    if style.icons == 1 then
        return IconTag(ITEMS[1].id) .. " " .. title
    elseif style.icons == 2 then
        return IconTag(ITEMS[1].id) .. " " .. title .. " " .. IconTag(ITEMS[2].id)
    end
    return title
end

-- Returns the window text in three parts: above the kills line, the kills line, below it.
local function BuildText(rep, style)
    local mult = 1 + 0.02 * db.diplo
    local top = { Title(style), "Standing: " .. DescribeRep(rep) }
    local bottom = {}

    local turnIns, counts = 0, {}
    for _, item in ipairs(ITEMS) do
        local n = GetCount(item.id, true) or 0
        turnIns = turnIns + math.floor(n / ITEMS_PER_TURNIN)
        counts[#counts + 1] = item.label .. ": " .. n
    end
    local itemRep = math.floor(turnIns * REP_PER_TURNIN * mult)
    top[#top + 1] = table.concat(counts, "   ")
    top[#top + 1] = "Furbolgs killed: " .. Format(charDb.kills)
    if not GetCVarBool("nameplateShowEnemies") then
        top[#top + 1] = "|cffff3333Show enemy nameplates (Ctrl+V) to count kills.|r"
    end

    if rep >= THRESHOLDS[8] then
        top[#top + 1] = "|cff00ff00Exalted reached!|r"
        return table.concat(top, "\n"), "", ""
    end

    if turnIns > 0 then
        top[#top + 1] = string.format("Turn-ins ready: %d (+%s) -> %s",
            turnIns, Format(itemRep), DescribeRep(math.min(rep + itemRep, EXALTED_MAX - 1)))
    else
        top[#top + 1] = "Turn-ins ready: none"
    end

    local kills
    local capId = CAPS[db.cap]
    local capRep = THRESHOLDS[capId]
    if rep < capRep then
        kills = string.format("Kills until %s: %s", StandingName(capId),
            Format(math.ceil((capRep - rep) / (REP_PER_KILL * mult))))
        bottom[#bottom + 1] = "|cff999999Keep your items: kills stop giving rep there, items don't.|r"
    else
        kills = "Kills no longer give rep: items only."
    end

    local missingRep = THRESHOLDS[8] - (math.max(rep, capRep) + itemRep)
    if missingRep > 0 then
        local itemsMissing = math.ceil(missingRep / (REP_PER_TURNIN * mult)) * ITEMS_PER_TURNIN
        bottom[#bottom + 1] = "Items still needed for Exalted: " .. Format(itemsMissing)
    else
        bottom[#bottom + 1] = "|cff00ff00Enough items for Exalted.|r"
    end

    return table.concat(top, "\n"), kills, table.concat(bottom, "\n")
end

-- Window --------------------------------------------------------------------

-- Text width: the default, or what the player set with the resize grip (db.width), within
-- TEXT_WIDTH_BOUNDS. Resizing is responsive: the font and the furbolg head scale with the width,
-- so the lines wrap the same way at any size, and the height always fits the text. The window
-- adds its padding around the text.
local TEXT_WIDTH = 300
local TEXT_WIDTH_BOUNDS = { 260, 520 }
local HEAD_SIZE = 28   -- furbolg head before the virtual kills line, at the default width
local BOVINE_SCALE = 1.5 -- the secret Hell Bovine is a whole body: 1.5 times the head

-- Window font: the small highlight font, one pixel larger (user's wish), scaled by LayoutText.
local textFont = CreateFont("TimbermawTrackerTextFont")
textFont:CopyFontObject(GameFontHighlightSmall)
local FONT_PATH, FONT_SIZE, FONT_FLAGS = textFont:GetFont()
FONT_SIZE = FONT_SIZE + 1

local frame = CreateFrame("Frame", "TimbermawTrackerFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate")
frame:SetWidth(TEXT_WIDTH + 20)
frame:SetClampedToScreen(true)
frame:SetMovable(true)
frame:SetResizable(true)
if frame.SetResizeBounds then
    frame:SetResizeBounds(TEXT_WIDTH_BOUNDS[1] + 20, 60, TEXT_WIDTH_BOUNDS[2] + 32, 600)
else
    frame:SetMinResize(TEXT_WIDTH_BOUNDS[1] + 20, 60)
    frame:SetMaxResize(TEXT_WIDTH_BOUNDS[2] + 32, 600)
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
    fs:SetWidth(TEXT_WIDTH)
    fs:SetJustifyH("LEFT")
    return fs
end
local topText, killsText, bottomText, virtualText = NewText(), NewText(), NewText(), NewText()
killsText:SetPoint("TOPLEFT", topText, "BOTTOMLEFT", 0, -2)
bottomText:SetPoint("TOPLEFT", killsText, "BOTTOMLEFT", 0, -2)

-- An additive layer over the background, used by the gain flash and the Exalted glow.
local function NewLight()
    local tex = frame:CreateTexture(nil, "ARTWORK")
    tex:SetTexture("Interface\\Buttons\\WHITE8X8")
    tex:SetBlendMode("ADD")
    tex:SetAlpha(0)
    return tex, tex:CreateAnimationGroup()
end

local function AddFade(group, from, to, duration, order)
    local anim = group:CreateAnimation("Alpha")
    anim:SetFromAlpha(from)
    anim:SetToAlpha(to)
    anim:SetDuration(duration)
    anim:SetOrder(order)
end

-- Soft golden shimmer on any Timbermaw gain.
local flash, flashAnim = NewLight()
flash:SetVertexColor(1, 0.85, 0.4)
AddFade(flashAnim, 0, 0.3, 0.15, 1)
AddFade(flashAnim, 0.3, 0, 0.6, 2)

-- Slow breathing glow at Exalted.
local glow, glowAnim = NewLight()
AddFade(glowAnim, 0.03, 0.12, 1.5, 1)
AddFade(glowAnim, 0.12, 0.03, 1.5, 2)
glowAnim:SetLooping("REPEAT")

-- Toxic pulse of the Felwood theme.
local themeLight, themeAnim = NewLight()
AddFade(themeAnim, 0.02, 0.1, 2, 1)
AddFade(themeAnim, 0.1, 0.02, 2, 2)
themeAnim:SetLooping("REPEAT")

-- The kills line blinks green twice when it goes down.
local killsAnim = killsText:CreateAnimationGroup()
AddFade(killsAnim, 1, 0.3, 0.12, 1)
AddFade(killsAnim, 0.3, 1, 0.12, 2)
AddFade(killsAnim, 1, 0.3, 0.12, 3)
AddFade(killsAnim, 0.3, 1, 0.12, 4)
killsAnim:SetScript("OnFinished", function() killsText:SetTextColor(1, 1, 1) end)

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
local dialText = dial:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
dialText:SetPoint("TOP", 0, -5)
local dialBar = CreateFrame("StatusBar", nil, dial)
dialBar:SetSize(96, 4)
dialBar:SetPoint("BOTTOM", 0, 6)
dialBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
dialBar:SetMinMaxValues(0, 1)
local dialBarBg = dialBar:CreateTexture(nil, "BACKGROUND")
dialBarBg:SetAllPoints()
dialBarBg:SetColorTexture(0, 0, 0, 0.6)

local sprig = decor:CreateTexture(nil, "ARTWORK")
sprig:SetTexture(SPRIG_TEXTURE)
sprig:SetSize(64, 32)
sprig:SetPoint("CENTER", frame, "BOTTOM", 0, -2)

local laurels = {}
for side = 1, 2 do
    local tex = decor:CreateTexture(nil, "ARTWORK")
    tex:SetTexture(LAUREL_TEXTURE)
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
badge:SetSize(DRAGON_SIZE[1], DRAGON_SIZE[2])
badge:SetPoint("TOPLEFT", frame, "TOPRIGHT", -46, 44)
local portrait = badge:CreateTexture(nil, "BACKGROUND")
portrait:SetSize(PORTRAIT.size, PORTRAIT.size)
portrait:SetPoint("TOPLEFT", PORTRAIT.x, PORTRAIT.y)
local dragon = badge:CreateTexture(nil, "ARTWORK")
dragon:SetAllPoints()
dragon:SetTexCoord(unpack(DRAGON_CROP))
badge:Hide()

-- Furbolg models (virtual kills) ----------------------------------------------

-- Facing, animation and zoom are applied again once the model has loaded, since a model that is
-- still loading ignores them.
local function ApplyPose(model)
    if model.facing then
        model:SetFacing(model.facing)
    end
    if model.anim then
        model:SetAnimation(model.anim)
    end
    if model.zoom then
        model:SetPortraitZoom(model.zoom)
    end
end

local function NewModel(parent, size)
    local model = CreateFrame("PlayerModel", nil, parent)
    model:SetSize(size, size)
    if model:HasScript("OnModelLoaded") then
        model:SetScript("OnModelLoaded", ApplyPose)
    end
    model:Hide()
    return model
end

local function Pose(model, facing, anim)
    model.facing, model.anim = facing, anim
    ApplyPose(model)
end

-- The creature is set when the model is shown: it may be missing from the client cache before.
local function ShowModel(model, shown)
    if shown and not model:IsShown() then
        model:Show()
        model:SetCreature(FURBOLG_NPC_ID)
        ApplyPose(model)
    elseif not shown then
        model:Hide()
    end
end

-- Gold body of the golden runner: gold fog over the model (the user wants the furbolg itself
-- golden; a gold light was tried first and was not it). Fog goes from none at `near` to full
-- gold at `far`, in model space distances from the camera, so a small `far` gives a flat gold
-- silhouette and a large one only a tint. Near 0, far 8 was approved by the user in game; tune
-- with the dev command `/grume fog <near> <far>`. Calls in pcall in case a client lacks them.
local GOLD_FOG = { r = 1, g = 0.78, b = 0.2, near = 0, far = 8 }
local function SetGoldFog(model, gold)
    if gold then
        pcall(model.SetFogColor, model, GOLD_FOG.r, GOLD_FOG.g, GOLD_FOG.b)
        pcall(model.SetFogNear, model, GOLD_FOG.near)
        pcall(model.SetFogFar, model, GOLD_FOG.far)
    else
        pcall(model.ClearFog, model)
    end
end

-- A crown on the model's head (reward), on a child frame so it is drawn above the model.
local function NewCrown(model, size, y)
    local holder = CreateFrame("Frame", nil, model)
    holder:SetAllPoints()
    holder:SetFrameLevel(model:GetFrameLevel() + 2)
    local crown = holder:CreateTexture(nil, "OVERLAY")
    crown:SetTexture(CROWN_TEXTURE)
    crown:SetSize(size, size)
    crown:SetPoint("TOP", 0, y)
    return holder
end

-- A runner: a furbolg model above the laurels, with its golden effects (a spinning sparkle on a
-- child frame drawn above the model, a larger pulsing glow on a child frame of a lower level, drawn
-- under it), its crown, and the "+1" rising when it is caught, with a sparkle burst for a golden
-- one. Runners are made when needed and reused, so a swarm can show many at once.
local function NewRunnerModel()
    local model = NewModel(frame, RUNNER_SIZE)
    model:SetFrameLevel(decor:GetFrameLevel() + 2)
    model:EnableMouse(true)
    local front = CreateFrame("Frame", nil, model)
    front:SetAllPoints()
    front:SetFrameLevel(model:GetFrameLevel() + 1)
    local aura = front:CreateTexture(nil, "ARTWORK")
    aura:SetTexture(SPARKLE_TEXTURE)
    aura:SetBlendMode("ADD")
    aura:SetVertexColor(1, 0.8, 0.2)
    aura:SetAlpha(0.6)
    aura:SetSize(RUNNER_SIZE * 1.2, RUNNER_SIZE * 1.2)
    aura:SetPoint("CENTER")
    local auraAnim = aura:CreateAnimationGroup()
    local auraSpin = auraAnim:CreateAnimation("Rotation")
    auraSpin:SetDegrees(-360)
    auraSpin:SetDuration(4)
    auraAnim:SetLooping("REPEAT")
    local back = CreateFrame("Frame", nil, model)
    back:SetAllPoints()
    back:SetFrameLevel(math.max(model:GetFrameLevel() - 1, 0))
    local backGlow = back:CreateTexture(nil, "BACKGROUND")
    backGlow:SetTexture(SPARKLE_TEXTURE)
    backGlow:SetBlendMode("ADD")
    backGlow:SetVertexColor(1, 0.65, 0.1)
    backGlow:SetSize(RUNNER_SIZE * 2, RUNNER_SIZE * 2)
    backGlow:SetPoint("CENTER")
    local backSpinAnim = backGlow:CreateAnimationGroup()
    local backSpin = backSpinAnim:CreateAnimation("Rotation")
    backSpin:SetDegrees(360)
    backSpin:SetDuration(6)
    backSpinAnim:SetLooping("REPEAT")
    local backPulseAnim = backGlow:CreateAnimationGroup()
    AddFade(backPulseAnim, 1, 0.4, 0.8, 1)
    backPulseAnim:SetLooping("BOUNCE")
    model.goldTextures = { aura, backGlow }
    model.goldAnims = { auraAnim, backSpinAnim, backPulseAnim }
    model.crown = NewCrown(model, 16, -2)

    local catchText = decor:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    local catchAnim = catchText:CreateAnimationGroup()
    local rise = catchAnim:CreateAnimation("Translation")
    rise:SetOffset(0, 24)
    rise:SetDuration(1.2)
    rise:SetOrder(1)
    AddFade(catchAnim, 1, 0, 1.2, 1)
    catchAnim:SetScript("OnFinished", function() catchText:Hide() end)
    local burst = decor:CreateTexture(nil, "OVERLAY")
    burst:SetTexture(SPARKLE_TEXTURE)
    burst:SetBlendMode("ADD")
    burst:SetVertexColor(1, 0.85, 0.3)
    burst:SetSize(80, 80)
    burst:SetAlpha(0)
    local burstAnim = burst:CreateAnimationGroup()
    local spin = burstAnim:CreateAnimation("Rotation")
    spin:SetDegrees(180)
    spin:SetDuration(0.8)
    spin:SetOrder(1)
    AddFade(burstAnim, 1, 0, 0.8, 1)
    model.catchText, model.catchAnim, model.burst, model.burstAnim = catchText, catchAnim, burst, burstAnim
    return model
end

-- Golden look of a runner: gold body, sparkles in front, a glow behind.
local function SetGoldenRunner(model, golden)
    SetGoldFog(model, golden)
    for _, texture in ipairs(model.goldTextures) do
        texture:SetShown(golden)
    end
    for _, anim in ipairs(model.goldAnims) do
        if golden then
            anim:Play()
        else
            anim:Stop()
        end
    end
end

-- Paw prints left behind the runner (reward), reused from a pool.
local paws, pawIndex = {}, 0

-- Companion sitting on the top left edge (reward), golden statuette right of the dial (reward).
local companion = NewModel(decor, 56)
companion:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 8, -14)
Pose(companion, FACING_RIGHT * 0.3, ANIM.sit)
local companionCrown = NewCrown(companion, 14, -4)
local statue = NewModel(decor, 40)
statue:SetPoint("BOTTOMLEFT", dial, "BOTTOMRIGHT", 0, -6)
Pose(statue, FACING_RIGHT * 0.3, ANIM.stand)
local statueGlow = decor:CreateTexture(nil, "ARTWORK")
statueGlow:SetTexture(SPARKLE_TEXTURE)
statueGlow:SetBlendMode("ADD")
statueGlow:SetVertexColor(1, 0.75, 0.15)
statueGlow:SetSize(56, 56)
statueGlow:SetPoint("CENTER", statue)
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
local head = NewModel(frame, HEAD_SIZE)
head.zoom = 1
head:SetPoint("RIGHT", virtualText, "LEFT", -4, 0)

-- From the secret reward on, an animated Hell Bovine takes the head's place, a little larger since
-- it is a whole body. SetTexture is expected to return false when the file is missing (a release
-- or a clone without Secret\), in which case the head stays; that return value is unverified.
local bovine = CreateFrame("Frame", nil, frame)
bovine:SetPoint("RIGHT", virtualText, "LEFT", -4, 0)
bovine:Hide()
local bovineTexture = bovine:CreateTexture(nil, "ARTWORK")
bovineTexture:SetAllPoints()
local bovineLoaded = bovineTexture:SetTexture(BOVINE.texture)
local bovineFrame, bovineElapsed = 0, 0
local function ShowBovineFrame()
    local col, row = bovineFrame % BOVINE.perRow, math.floor(bovineFrame / BOVINE.perRow)
    bovineTexture:SetTexCoord(col * BOVINE.cell, (col + 1) * BOVINE.cell, row * BOVINE.cell, (row + 1) * BOVINE.cell)
end
ShowBovineFrame()
bovine:SetScript("OnUpdate", function(_, elapsed)
    bovineElapsed = bovineElapsed + elapsed
    if bovineElapsed >= BOVINE.frameTime then
        bovineElapsed = bovineElapsed % BOVINE.frameTime
        bovineFrame = (bovineFrame + 1) % BOVINE.frames
        ShowBovineFrame()
    end
end)

-- Particles of a theme (leaves, snowflakes) drifting down over the window.
local fall = CreateFrame("Frame", nil, frame)
fall:SetAllPoints()
fall:SetFrameLevel(frame:GetFrameLevel() + 1)
fall:Hide()
local particles = {}
for i = 1, PARTICLES do
    local particle = fall:CreateTexture(nil, "ARTWORK")
    -- Position as a fraction of the window, fall speed in window heights per second.
    particle.x, particle.y, particle.speed, particle.phase = math.random(), math.random(), 0.04 + math.random() * 0.06, math.random() * 6
    particle.angle = 0
    particles[i] = particle
end
local fallStyle -- the theme's fall table the particles are set up for

local function SetFall(style)
    fall:SetShown(style ~= nil)
    if not style or style == fallStyle then
        return
    end
    fallStyle = style
    for _, particle in ipairs(particles) do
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
    for _, particle in ipairs(particles) do
        particle.y = particle.y + particle.speed * elapsed
        if particle.y > 1 then
            particle.x, particle.y = math.random(), 0
        end
        particle.phase = particle.phase + elapsed
        if particle.spin ~= 0 then
            particle.angle = particle.angle + particle.spin * elapsed
            particle:SetRotation(particle.angle)
        end
        particle:SetPoint("CENTER", self, "TOPLEFT",
            10 + particle.x * (width - 20) + math.sin(particle.phase) * fallStyle.sway,
            -(8 + particle.y * (height - 16)))
    end
end)

-- The companion stands up and roars for two seconds.
local function Cheer()
    if not companion:IsShown() then
        return
    end
    Pose(companion, companion.facing, ANIM.roar)
    C_Timer.After(2, function() Pose(companion, companion.facing, ANIM.sit) end)
end

local function Flash(blinkKills)
    flashAnim:Stop()
    flashAnim:Play()
    if not blinkKills then
        return
    end
    killsAnim:Stop()
    killsText:SetTextColor(0.4, 1, 0.4)
    killsAnim:Play()
end

local function ApplyStyle(style)
    if style == currentStyle then
        return
    end
    currentStyle = style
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
        glowAnim:Play()
    else
        glowAnim:Stop()
    end
    dial:SetBackdropColor(style.bg[1], style.bg[2], style.bg[3], 0.95)
    dial:SetBackdropBorderColor(unpack(style.border))
    dialBar:SetStatusBarColor(unpack(style.accent or style.border))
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
        local icon = GetIcon(ITEMS[1].id)
        if not (icon and pcall(SetPortraitToTexture, portrait, icon)) then
            portrait:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        end
        dragon:SetTexture(DRAGON_TEXTURE .. style.dragon)
        dragon:SetTexCoord(unpack(DRAGON_CROP))
        badge:Show()
    else
        badge:Hide()
    end
end

-- A theme (reward) replaces the standing's background only: border and ornaments stay.
-- Runs on every refresh, after ApplyStyle, since a new backdrop resets its color.
local function ApplyTheme(style)
    local theme = db.theme and Unlocked(db.theme) and THEMES[db.theme]
    local bg = theme and theme.bg or style.bg
    frame:SetBackdropColor(bg[1], bg[2], bg[3], 0.85)
    if theme and theme.light then
        themeLight:SetVertexColor(unpack(theme.light))
        if not themeAnim:IsPlaying() then
            themeAnim:Play()
        end
    else
        themeAnim:Stop()
    end
    SetFall(theme and theme.fall or nil)
end

-- Reward visuals that do not depend on a run: companion, statuette, crowns, head, line.
local function ApplyRewards()
    ShowModel(companion, Unlocked("companion"))
    ShowModel(statue, Unlocked("legend"))
    statueGlow:SetShown(Unlocked("legend"))
    companionCrown:SetShown(Unlocked("legend"))
    local showBovine = bovineLoaded and Unlocked("secret")
    bovine:SetShown(showBovine)
    ShowModel(head, Unlocked("spotter") and not showBovine)
    virtualText:SetText(VirtualLine())
end

-- Lays the text out for a text width: font and head scaled to it, the virtual kills line making
-- room for the head. Returns the extra height that room takes.
local function LayoutText(width)
    local scale = width / TEXT_WIDTH
    textFont:SetFont(FONT_PATH, math.floor(FONT_SIZE * scale + 0.5), FONT_FLAGS)
    for _, text in ipairs({ topText, killsText, bottomText }) do
        text:SetWidth(width)
    end
    local headSize = math.floor(HEAD_SIZE * scale + 0.5)
    head:SetSize(headSize, headSize)
    local bovineSize = math.floor(headSize * BOVINE_SCALE + 0.5)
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
    virtualText:ClearAllPoints()
    virtualText:SetPoint("TOPLEFT", bottomText, "BOTTOMLEFT", indent, -4 - margin)
    return 2 * margin
end

-- Resize grip in the bottom right corner. While it is dragged the text follows the width, and
-- Refresh leaves the size alone.
local sizing = false
local grip = CreateFrame("Button", nil, decor)
grip:SetSize(16, 16)
grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -3, 3)
grip:SetFrameLevel(decor:GetFrameLevel() + 5)
grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
grip:SetScript("OnMouseDown", function(_, button)
    if button == "LeftButton" and currentStyle then
        sizing = true
        frame:StartSizing("BOTTOMRIGHT")
    end
end)

local Refresh
grip:SetScript("OnMouseUp", function()
    if not sizing then
        return
    end
    frame:StopMovingOrSizing()
    sizing = false
    local width = frame:GetWidth() - 2 * currentStyle.pad
    db.width = math.floor(math.max(TEXT_WIDTH_BOUNDS[1], math.min(TEXT_WIDTH_BOUNDS[2], width)) + 0.5)
    SavePoint()
    Refresh()
end)

frame:SetScript("OnSizeChanged", function(self, width)
    if sizing then
        LayoutText(math.max(TEXT_WIDTH_BOUNDS[1], width - 2 * currentStyle.pad))
    end
end)

Refresh = function()
    if not db then
        return
    end
    local rep = GetCurrentRep()
    if rep and lastRep and rep > lastRep then
        Flash(lastRep < THRESHOLDS[CAPS[db.cap]])
        Cheer()
    end
    lastRep = rep
    if not frame:IsShown() then
        return
    end

    local style = STYLES[math.max(previewStanding or StandingOf(rep or 0), 4)]
    ApplyStyle(style)
    ApplyTheme(style)
    ApplyRewards()
    local textWidth = db.width or TEXT_WIDTH
    local headRoom = 0
    if not sizing then
        headRoom = LayoutText(textWidth)
        frame:SetWidth(textWidth + 2 * style.pad)
    end
    dial:SetShown(rep ~= nil)
    if rep then
        local top, kills, bottom = BuildText(rep, style)
        topText:SetText(top)
        killsText:SetText(kills)
        bottomText:SetText(bottom)
        local standing, earned, size = Progress(rep)
        dialText:SetText("|cff" .. style.title .. StandingName(previewStanding or standing) .. "|r")
        dialBar:SetValue(earned / size)
    else
        topText:SetText("Timbermaw Hold not discovered yet.")
        killsText:SetText("")
        bottomText:SetText("")
    end
    if not sizing then
        frame:SetHeight(topText:GetStringHeight() + killsText:GetStringHeight() + bottomText:GetStringHeight()
            + virtualText:GetStringHeight() + 8 + headRoom + 2 * style.pad)
    end
end

-- Runs: now and then a furbolg pops up somewhere on the screen and runs a stretch. From the swarm
-- reward, about one pop in SWARM_ODDS is a swarm instead. The next pop is scheduled once no
-- furbolg is left on the screen. `/grume pop off` (db.pop) stops scheduling them. ---------------

local runners = {}    -- runner models; runner.run is its current run, nil when it is free
local swarm, runTimer -- the swarm still popping furbolgs, and the timer of the next pop
local StartPop

-- A pop is pending or in progress.
local function Busy()
    if runTimer or swarm then
        return true
    end
    for _, runner in ipairs(runners) do
        if runner.run then
            return true
        end
    end
    return false
end

local function ScheduleRun()
    if runTimer then
        runTimer:Cancel()
        runTimer = nil
    end
    if not db.pop then
        return
    end
    runTimer = C_Timer.NewTimer(math.random(RUN_DELAY[1], RUN_DELAY[2]), function()
        runTimer = nil
        StartPop()
    end)
end

local function HideRunner(runner)
    runner.run = nil
    runner:Hide()
    SetGoldenRunner(runner, false)
end

local function EndRun(runner)
    HideRunner(runner)
    if frame:IsShown() and not Busy() then
        ScheduleRun()
    end
end

-- The window was hidden or pops were switched off: no furbolg runs.
local function StopRuns()
    if runTimer then
        runTimer:Cancel()
        runTimer = nil
    end
    swarm = nil
    for _, runner in ipairs(runners) do
        HideRunner(runner)
    end
end

-- run.x and run.y are the runner's bottom left corner, from the bottom left of the screen. The
-- runner stays a child of the window (hidden with it, same scale), only its anchor is UIParent.
local function PlaceRunner(runner)
    runner:ClearAllPoints()
    runner:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", runner.run.x, runner.run.y)
end

local function DropPaw(run)
    pawIndex = pawIndex % PAW_POOL + 1
    local paw = paws[pawIndex]
    if not paw then
        paw = decor:CreateTexture(nil, "BACKGROUND")
        paw:SetTexture(PAW_TEXTURE)
        paw:SetSize(10, 10)
        paw.fade = paw:CreateAnimationGroup()
        AddFade(paw.fade, 0.8, 0, 2.5, 1)
        paw.fade:SetScript("OnFinished", function() paw:Hide() end)
        paws[pawIndex] = paw
    end
    -- Brown prints, gold behind a golden furbolg.
    if run.golden then
        paw:SetVertexColor(1, 0.8, 0.2)
    else
        paw:SetVertexColor(0.55, 0.4, 0.25)
    end
    -- Toes point up in the texture: turn them toward the running direction, alternate the feet.
    paw:SetRotation(run.speed > 0 and -math.pi / 2 or math.pi / 2)
    paw:ClearAllPoints()
    paw:SetPoint("CENTER", UIParent, "BOTTOMLEFT", run.x + RUNNER_SIZE / 2,
        run.y + 6 + (pawIndex % 2 == 0 and 3 or -3))
    paw:Show()
    paw.fade:Stop()
    paw.fade:Play()
end

local function RunnerUpdate(runner, elapsed)
    local run = runner.run
    if not run or run.caught then
        return
    end
    run.x = run.x + run.speed * elapsed
    if (run.speed > 0 and run.x >= run.to) or (run.speed < 0 and run.x <= run.to) then
        EndRun(runner)
        return
    end
    PlaceRunner(runner)
    if Unlocked("paws") and math.abs(run.x - run.lastPaw) >= PAW_STEP then
        run.lastPaw = run.x
        DropPaw(run)
    end
end

-- A golden furbolg adds several kills at once, so a milestone counts as reached when crossed.
local function AddVirtualKills(amount)
    local before = db.virtualKills
    db.virtualKills = before + amount
    for _, reward in ipairs(REWARDS) do
        if before < reward.kills and reward.kills <= db.virtualKills then
            Print((reward.secret and "|cffff8000secret|r reward" or "reward") .. " unlocked at "
                .. Format(reward.kills) .. " virtual kills: " .. RewardText(reward) .. "!")
            Flash(false)
            if reward.key == "secret" then
                PlaySoundFile(SECRET_UNLOCK_SOUND, "SFX")
            end
        end
    end
    Refresh()
end

-- A click kills the furbolg: it plays its death, the "+1" (or "+10") rises, then it vanishes.
-- The "+1" and the burst are placed on the screen, not on the runner, which may run again soon.
local function CatchRunner(runner, button)
    local caught = runner.run
    if button ~= "LeftButton" or not caught or caught.caught then
        return
    end
    caught.caught = true
    runner:EnableMouse(false)
    Pose(runner, runner.facing, ANIM.death)
    if Unlocked("secret") and PlaySoundFile(SECRET_SOUNDS[math.random(#SECRET_SOUNDS)], "SFX") then
        -- played
    elseif Unlocked("sounds") then
        PlaySound(CRY_SOUND)
    else
        PlaySound(CATCH_SOUND)
    end
    local centerX, top = caught.x + RUNNER_SIZE / 2, caught.y + RUNNER_SIZE
    local catchText = runner.catchText
    catchText:ClearAllPoints()
    catchText:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", centerX, top - 12)
    local amount = caught.golden and GOLDEN_KILLS or 1
    catchText:SetText("+" .. amount)
    if caught.golden then
        catchText:SetTextColor(1, 0.82, 0)
        runner.burst:ClearAllPoints()
        runner.burst:SetPoint("CENTER", UIParent, "BOTTOMLEFT", centerX, caught.y + RUNNER_SIZE / 2)
        runner.burstAnim:Stop()
        runner.burstAnim:Play()
    else
        catchText:SetTextColor(0.4, 1, 0.4)
    end
    catchText:Show()
    runner.catchAnim:Stop()
    runner.catchAnim:Play()
    AddVirtualKills(amount)
    C_Timer.After(1, function()
        if runner.run == caught then
            EndRun(runner)
        end
    end)
end

-- A free runner, made if they are all running.
local function GetRunner()
    for _, runner in ipairs(runners) do
        if not runner.run then
            return runner
        end
    end
    local runner = NewRunnerModel()
    runner:SetScript("OnUpdate", RunnerUpdate)
    runner:SetScript("OnMouseDown", CatchRunner)
    runners[#runners + 1] = runner
    return runner
end

-- One furbolg runs a stretch that stays on the screen, at a random height, for a random time in
-- `time` ({ min, max } seconds). golden: true forces a golden furbolg (dev command), otherwise it
-- is golden 1 in `odds` once golden furbolgs are unlocked.
local function StartRun(time, odds, golden)
    if not frame:IsShown() then
        return
    end
    local maxX = math.max(UIParent:GetWidth() - RUNNER_SIZE, 0)
    local distance = math.min(RUN_DISTANCE, maxX)
    local from = math.random() * (maxX - distance)
    local to = from + distance
    if math.random(2) == 1 then
        from, to = to, from
    end
    local duration = time[1] + math.random() * (time[2] - time[1])
    local runner = GetRunner()
    local run = {
        x = from, to = to, lastPaw = from,
        y = math.random() * math.max(UIParent:GetHeight() - RUNNER_SIZE, 0),
        speed = (to - from) / duration,
        golden = golden or (Unlocked("golden") and math.random(odds) == 1),
    }
    runner.run = run
    PlaceRunner(runner)
    runner:EnableMouse(true)
    ShowModel(runner, true)
    Pose(runner, run.speed > 0 and FACING_RIGHT or -FACING_RIGHT, ANIM.run)
    SetGoldenRunner(runner, run.golden)
    if run.golden then
        PlaySound(GOLDEN_SOUND)
    end
    runner.crown:SetShown(Unlocked("legend"))
end

-- SWARM_SIZE furbolgs pop up at random moments during SWARM_TIME. Each pending pop checks that its
-- swarm is still the current one: StopRuns (or a newer swarm) drops the rest.
local function StartSwarm()
    local this = { pending = math.random(SWARM_SIZE[1], SWARM_SIZE[2]) }
    swarm = this
    for _ = 1, this.pending do
        C_Timer.After(math.random() * SWARM_TIME, function()
            if swarm ~= this then
                return
            end
            this.pending = this.pending - 1
            if this.pending == 0 then
                swarm = nil
            end
            StartRun(SWARM_RUN_TIME, SWARM_GOLDEN_ODDS)
        end)
    end
end

-- kind: nil for a random pop, "golden" or "swarm" to force one (dev commands).
StartPop = function(kind)
    if runTimer then
        runTimer:Cancel()
        runTimer = nil
    end
    if not frame:IsShown() then
        return
    end
    if kind == "swarm" or (not kind and Unlocked("swarm") and math.random(SWARM_ODDS) == 1) then
        StartSwarm()
    else
        StartRun(RUN_TIME, GOLDEN_ODDS, kind == "golden")
    end
end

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
    if not guid or countedDeaths[guid] then
        return
    end
    -- Creature GUID: "Creature-0-server-instance-zone-npcId-spawn".
    local unitType, _, _, _, _, npcId = strsplit("-", guid)
    if unitType == "Creature" and FURBOLGS[tonumber(npcId)] then
        countedDeaths[guid] = true
        charDb.kills = charDb.kills + 1
        Refresh()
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
        TimbermawTrackerDB = TimbermawTrackerDB or {}
        db = TimbermawTrackerDB
        for key, value in pairs(DEFAULTS) do
            if db[key] == nil then
                db[key] = value
            end
        end
        TimbermawTrackerCharDB = TimbermawTrackerCharDB or {}
        charDb = TimbermawTrackerCharDB
        charDb.kills = charDb.kills or 0
        PlaceFrame()
        SetShown(db.shown)
        return
    end
    Refresh()
end)

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("UPDATE_FACTION")
frame:RegisterEvent("BAG_UPDATE")
frame:RegisterEvent("PLAYERBANKSLOTS_CHANGED")
frame:RegisterEvent("UNIT_HEALTH")
frame:RegisterEvent("CVAR_UPDATE") -- enemy nameplates switched on or off

-- Slash commands ------------------------------------------------------------

local function PrintRewards()
    Print("virtual kills: " .. Format(db.virtualKills) .. ". Rewards:")
    for _, reward in ipairs(REWARDS) do
        local unlocked = Unlocked(reward.key)
        if unlocked or not reward.secret then
            local mark = unlocked and "|cff00ff00[x]|r " or "|cff999999[ ]|r "
            DEFAULT_CHAT_FRAME:AddMessage(mark .. Format(reward.kills) .. ": " .. RewardText(reward))
        end
    end
end

SLASH_TIMBERMAWTRACKER1 = "/grume"
SLASH_TIMBERMAWTRACKER2 = "/timbermaw"
SlashCmdList.TIMBERMAWTRACKER = function(input)
    local cmd, arg = strtrim(input or ""):lower():match("^(%S*)%s*(.-)$")
    if cmd == "" then
        SetShown(not frame:IsShown())
    elseif cmd == "cap" and CAPS[arg] then
        db.cap = arg
        Print("kills stop counting at " .. StandingName(CAPS[arg]) .. ".")
        Refresh()
    elseif cmd == "diplo" and tonumber(arg) and tonumber(arg) >= 0 and tonumber(arg) <= 5 then
        db.diplo = math.floor(tonumber(arg))
        Print("Diplomat rank set to " .. db.diplo .. " (+" .. db.diplo * 2 .. "% rep).")
        Refresh()
    elseif cmd == "reset" then
        db.point, db.width = nil, nil
        PlaceFrame()
        SetShown(true)
    elseif cmd == "rewards" then
        PrintRewards()
    elseif cmd == "pop" and (arg == "" or arg == "on" or arg == "off") then
        if arg == "" then
            db.pop = not db.pop
        else
            db.pop = arg == "on"
        end
        if not db.pop then
            StopRuns()
        elseif frame:IsShown() and not Busy() then
            ScheduleRun()
        end
        Print("furbolgs " .. (db.pop and "pop up on the screen again." or "no longer pop up."))
    elseif cmd == "theme" and (THEMES[arg] or arg == "off") then
        if arg == "off" then
            db.theme = nil
            Print("theme off.")
        elseif Unlocked(arg) then
            db.theme = arg
            Print(arg .. " theme on.")
        else
            Print("the " .. arg .. " theme unlocks at " .. Format(REWARD_AT[arg]) .. " virtual kills.")
        end
        Refresh()
    elseif DEV_MODE and cmd == "preview" and (STANDING_KEYS[arg] or arg == "off") then
        previewStanding = STANDING_KEYS[arg]
        SetShown(true)
        Flash(true)
        Cheer()
    elseif DEV_MODE and cmd == "furbolg" and (arg == "" or arg == "golden" or arg == "swarm") then
        SetShown(true)
        StartPop(arg ~= "" and arg or nil)
    elseif DEV_MODE and cmd == "fog" and tonumber(arg:match("^(%S+)%s") or "")
            and tonumber(arg:match("%s(%S+)$") or "") then
        -- Session only: report the values that look right so they become GOLD_FOG's defaults.
        GOLD_FOG.near, GOLD_FOG.far = tonumber(arg:match("^(%S+)%s")), tonumber(arg:match("%s(%S+)$"))
        Print("gold fog near " .. GOLD_FOG.near .. ", far " .. GOLD_FOG.far .. ".")
        SetShown(true)
        StartPop("golden")
    elseif DEV_MODE and cmd == "vkills" and tonumber(arg) and tonumber(arg) >= 0 then
        db.virtualKills = math.floor(tonumber(arg))
        Print("virtual kills set to " .. Format(db.virtualKills) .. ".")
        Refresh()
    else
        -- The dev commands (preview, furbolg, fog, vkills) are left out on purpose: the user wants
        -- only the player commands listed, even on the development machine.
        Print("/grume - show or hide the window")
        Print("/grume cap honored|revered - standing where kills stop giving rep")
        Print("/grume diplo 0-5 - your Diplomat legacy perk rank")
        Print("/grume rewards - your virtual kills and the rewards unlocked")
        Print("/grume pop [on|off] - furbolgs popping up on the screen (virtual kills)")
        Print("/grume theme felwood|winterspring|off - window theme, once unlocked")
        Print("/grume reset - move the window back to the center, default size")
    end
end
