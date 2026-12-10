-- Reputation: standings, the Diplomat bonus, the kill cap and the window's texts.

local ADDON_NAME, ns = ...
local FACTIONS, THRESHOLDS, EXALTED_MAX, CAPS = ns.FACTIONS, ns.THRESHOLDS, ns.EXALTED_MAX, ns.CAPS
local STANDING_FALLBACK, GetCount, GetIcon = ns.STANDING_FALLBACK, ns.GetCount, ns.GetIcon
local GetCVarBool, db, charDb, Format = ns.GetCVarBool, ns.db, ns.charDb, ns.Format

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

-- Absolute reputation with a faction, nil when the client does not know it (or no ID is given).
local function GetCurrentRep(factionId)
    if not factionId then
        return nil
    end
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local data = C_Reputation.GetFactionDataByID(factionId)
        if data and data.name then
            return data.currentStanding
        end
    end
    if GetFactionInfoByID then
        local name, _, _, _, _, barValue = GetFactionInfoByID(factionId)
        if name then
            return barValue
        end
    end
    return nil
end

-- An item's icon in a text; a question mark when the item or its ID is not known.
local function IconTag(itemId)
    return "|T" .. (itemId and GetIcon(itemId) or "Interface\\Icons\\INV_Misc_QuestionMark") .. ":14:14|t"
end

-- Diplomat legacy perk (spell 1225485): +2% reputation per rank, on every gain. Its rank is read
-- from the character's Legacy Tree (trait system 45, the way Questie reads it), on entering the
-- world and when the tree changes; rank 0 while it cannot be read (no rank set by hand since 2.14.0).
local diplomat = { spell = 1225485, traitSystem = 45 }

-- The Diplomat rank in the Legacy Tree; nil when the tree or its Diplomat node cannot be read.
function diplomat.Read()
    if not (C_Traits and C_Traits.GetConfigIDBySystemID) then
        return nil
    end
    local configId = C_Traits.GetConfigIDBySystemID(diplomat.traitSystem)
    local config = configId and C_Traits.GetConfigInfo(configId)
    if not (config and config.treeIDs) then
        return nil
    end
    for _, treeId in ipairs(config.treeIDs) do
        for _, nodeId in ipairs(C_Traits.GetTreeNodes(treeId) or {}) do
            local node = C_Traits.GetNodeInfo(configId, nodeId)
            for _, entryId in ipairs(node and node.entryIDs or {}) do
                local entry = C_Traits.GetEntryInfo(configId, entryId)
                local definition = entry and entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID)
                if definition and definition.spellID == diplomat.spell then
                    return node.currentRank or 0
                end
            end
        end
    end
    return nil
end

-- Reads the rank again (in pcall: the trait API may differ on this client) into diplomat.rank.
function diplomat.Update()
    local ok, rank = pcall(diplomat.Read)
    diplomat.rank = ok and rank or nil
end

-- The rank in use and whether it was read from the Legacy Tree.
function diplomat.Rank()
    return diplomat.rank or 0, diplomat.rank ~= nil
end

local function Mult()
    return 1 + 0.02 * diplomat.Rank()
end

local function Title(style)
    local faction = FACTIONS[db.faction]
    local items = faction.items
    local title = "|cff" .. style.title .. faction.title .. "|r"
    if style.icons == 1 then
        return IconTag(items[1].id) .. " " .. title
    elseif style.icons == 2 then
        return IconTag(items[1].id) .. " " .. title .. " " .. IconTag((items[2] or items[1]).id)
    end
    return title
end

-- Kill cap: the standing where normal kills stop giving reputation. The guides disagree, so the
-- addon watches it (2026-12-04, the user's pick). `wait` seconds after a counted kill, a gain of
-- that faction's reputation since the kill (or up to 1 s before it: the gain may come first) is a
-- "gain", none is a "miss". `streak` verdicts alike in a row at one standing settle it, saved per
-- faction in db.killCaps[key]: misses set `seen` (kills stop at that standing), gains set `gain`
-- (kills still give reputation there). One gain counts once, however many kills share it. A
-- faction with no known killRep also learns its reputation per kill from the gains (`rep`: the
-- smallest gain under 100 seen, so a pack dying at once is not taken for one kill). Session state
-- (`watch`) is per faction: the last gain (time, standing before it, amount, id) and the streak.
local killCap = { wait = 3, streak = 3, watch = {} }

function killCap.State(key)
    db.killCaps[key] = db.killCaps[key] or {}
    return db.killCaps[key]
end

function killCap.Watch(key)
    killCap.watch[key] = killCap.watch[key] or { gainId = 0, count = 0 }
    return killCap.watch[key]
end

-- Standing ID where kills stop: the one seen, else the assumed one, moved above a standing where
-- kills were seen giving reputation; 8 when they give it up to Exalted.
function killCap.Id(key)
    local state = killCap.State(key)
    if state.seen then
        return state.seen
    end
    local id = CAPS[state.assumed or FACTIONS[key].cap]
    if state.gain and state.gain >= id then
        id = state.gain + 1
    end
    return math.min(id, 8)
end

-- Reputation per normal kill, Diplomat bonus included; nil while unknown.
function killCap.Rep(key)
    local known = FACTIONS[key].killRep
    if known then
        return known * Mult()
    end
    return killCap.State(key).rep
end

-- Called by Refresh when a faction's reputation went up from `from` to `to`.
function killCap.OnGain(key, from, to)
    local watch = killCap.Watch(key)
    watch.gainTime, watch.gainStanding, watch.gainDelta = GetTime(), StandingOf(from), to - from
    watch.gainId = watch.gainId + 1
end

-- Verdict on a kill made at `killedAt` (GetTime), `wait` seconds later.
function killCap.Judge(key, killedAt)
    local rep = GetCurrentRep(FACTIONS[key].id)
    if not rep or rep >= THRESHOLDS[8] then
        return
    end
    local watch, state = killCap.Watch(key), killCap.State(key)
    local gained = watch.gainTime ~= nil and watch.gainTime >= killedAt - 1
    if gained then
        if watch.counted == watch.gainId then
            return
        end
        watch.counted = watch.gainId
        if not FACTIONS[key].killRep and watch.gainDelta < 100 then
            state.rep = math.min(state.rep or watch.gainDelta, watch.gainDelta)
        end
    end
    local verdict = gained and "gain" or "miss"
    local standing = gained and watch.gainStanding or StandingOf(rep)
    if watch.verdict ~= verdict or watch.standing ~= standing then
        watch.verdict, watch.standing, watch.count = verdict, standing, 0
    end
    watch.count = watch.count + 1
    if watch.count < killCap.streak then
        return
    end
    if gained then
        state.gain = math.max(state.gain or 0, standing)
        if state.seen and state.seen <= standing then
            state.seen = nil
        end
    else
        state.seen = standing
        if state.gain and state.gain >= standing then
            state.gain = nil
        end
    end
end

-- What `rep` reputation takes in items, items with the same rate together:
-- "2,100 Feathers or Beads, or 1,050 Legashi Horns or Blackmaw Pouches".
local function ItemsFor(items, rep)
    local groups, order = {}, {}
    for _, item in ipairs(items) do
        local rate = item.per .. ":" .. item.rep
        if not groups[rate] then
            groups[rate] = { count = math.ceil(rep / (item.rep * Mult())) * item.per, labels = {} }
            order[#order + 1] = groups[rate]
        end
        table.insert(groups[rate].labels, item.label)
    end
    local parts = {}
    for _, group in ipairs(order) do
        parts[#parts + 1] = Format(group.count) .. " " .. table.concat(group.labels, " or ")
    end
    return table.concat(parts, ", or ")
end

-- Returns the window text in three parts: above the kills line, the kills line, below it.
local function BuildText(rep, style)
    local key = db.faction
    local faction = FACTIONS[key]
    local mult = Mult()
    local top = { Title(style) } -- the standing and its progress are in the dial's tooltip
    local bottom = {}

    -- One line per turn-in item: the count held, then what its full turn-ins give, or the rate.
    local itemRep = 0
    for _, item in ipairs(faction.items) do
        local n = GetCount(item.id, true) or 0
        local gain = math.floor(math.floor(n / item.per) * item.rep * mult)
        itemRep = itemRep + gain
        local line = IconTag(item.id) .. " " .. item.label .. ": " .. Format(n)
        if gain > 0 then
            line = line .. "  |cff40ff40+" .. Format(gain) .. " rep ready|r"
        else
            line = line .. string.format("  |cff999999(%d for %d rep)|r", item.per, item.rep)
        end
        top[#top + 1] = line
    end
    top[#top + 1] = "Furbolgs killed: " .. Format(charDb[faction.killsKey] or 0)
    if not GetCVarBool("nameplateShowEnemies") then
        top[#top + 1] = "|cffff3333Show enemy nameplates (Ctrl+V) to count kills.|r"
    end

    if rep >= THRESHOLDS[8] then
        top[#top + 1] = "|cff00ff00Exalted reached!|r"
        return table.concat(top, "\n"), "", ""
    end

    if itemRep > 0 then
        top[#top + 1] = string.format("All turn-ins: +%s -> %s",
            Format(itemRep), DescribeRep(math.min(rep + itemRep, EXALTED_MAX - 1)))
    end

    -- "(assumed)" until the addon has seen kills stop giving reputation.
    local capId = killCap.Id(key)
    local capRep = THRESHOLDS[capId]
    local seen = killCap.State(key).seen ~= nil
    local kills
    if rep < capRep then
        local perKill = killCap.Rep(key)
        kills = string.format("Kills until %s%s: %s", StandingName(capId), seen and "" or " (assumed)",
            perKill and Format(math.ceil((capRep - rep) / perKill)) or "? (rep per kill not seen yet)")
        if capId < 8 then
            bottom[#bottom + 1] = "|cff999999Keep your items: kills stop giving rep there, items don't.|r"
        end
    else
        kills = string.format("Kills no longer give rep%s: items only.", seen and "" or " (assumed)")
    end

    if capId < 8 then
        local missingRep = THRESHOLDS[8] - (math.max(rep, capRep) + itemRep)
        if missingRep > 0 then
            bottom[#bottom + 1] = "Still needed for Exalted: " .. Format(missingRep) .. " rep"
            bottom[#bottom + 1] = "= " .. ItemsFor(faction.items, missingRep)
        else
            bottom[#bottom + 1] = "|cff00ff00Enough items for Exalted.|r"
        end
    end
    if faction.keep then
        bottom[#bottom + 1] = string.format("|cff999999Keep %d %s to buy the %s.|r",
            faction.keep.count, faction.items[1].label, faction.keep.text)
    end

    return table.concat(top, "\n"), kills, table.concat(bottom, "\n")
end

-- Shared with the other files of the addon.
ns.StandingName, ns.StandingOf, ns.Progress = StandingName, StandingOf, Progress
ns.DescribeRep, ns.GetCurrentRep, ns.IconTag = DescribeRep, GetCurrentRep, IconTag
ns.diplomat, ns.killCap, ns.BuildText = diplomat, killCap, BuildText
