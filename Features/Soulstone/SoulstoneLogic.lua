local _, ns = ...

local Soulstone = {}
ns.Soulstone = Soulstone

Soulstone.REZ_CLASSES = { PRIEST = true, PALADIN = true, SHAMAN = true, DRUID = true }
Soulstone.REZ_LEVEL = { PRIEST = 10, PALADIN = 12, SHAMAN = 12, DRUID = 20 }
Soulstone.WARLOCK_LEVEL = 18
Soulstone.COOLDOWN = 1800
Soulstone.CHAT_GAP = 60

local HEADLINE = "No Soulstone on healer"
Soulstone.HEADLINE = HEADLINE

function Soulstone.NewTracker(used, offset)
    used = type(used) == "table" and used or {}
    local function Clock(now)
        local shift = offset and offset()
        return type(now) == "number" and now + (type(shift) == "number" and shift or 0) or nil
    end
    local tracker = {}
    function tracker.OnUsed(_, guid, now)
        now = Clock(now)
        if guid and now and (type(used[guid]) ~= "number" or now > used[guid]) then used[guid] = now end
    end
    function tracker.Ready(_, guid, now)
        local last = guid and used[guid]
        now = Clock(now)
        return type(last) ~= "number" or not now or now - last >= Soulstone.COOLDOWN
    end
    function tracker.Prune(_, now)
        now = Clock(now)
        if not now then return end
        for guid, last in pairs(used) do
            if type(last) ~= "number" or now - last >= Soulstone.COOLDOWN then used[guid] = nil end
        end
    end
    return tracker
end

function Soulstone.NewThrottle()
    local seen, last = {}, nil
    local throttle = {}
    function throttle.Allow(_, trigger, now)
        if trigger == nil or seen[trigger] then return false end
        if last and now - last < Soulstone.CHAT_GAP then return false end
        seen[trigger] = true
        last = now
        return true
    end
    return throttle
end

Soulstone.PEER_TTL = 300

function Soulstone.NewPeers()
    local seen = {}
    local peers = {}
    function peers.Seen(_, id, now)
        if id and type(now) == "number" and (seen[id] == nil or now > seen[id]) then seen[id] = now end
    end
    function peers.Prune(_, roster, now)
        for id, last in pairs(seen) do
            if not roster[id] or now - last > Soulstone.PEER_TTL then seen[id] = nil end
        end
    end
    function peers.Elected(_, self, now)
        for id, last in pairs(seen) do
            if id ~= self and now - last <= Soulstone.PEER_TTL and id < self then return false end
        end
        return true
    end
    return peers
end

local function InstanceAllowed(instance, allowed)
    if instance ~= "party" and instance ~= "raid" then return false end
    return allowed == "both" or allowed == instance
end

local function AtLeast(member, level)
    return member.level == nil or member.level >= level
end

local function IsReady(member, snap)
    if member.guid == snap.player then return member.ownReady == true end
    return snap.tracker == nil or snap.tracker:Ready(member.guid, snap.now)
end

--- Returns the reminder, or nil and why nothing is shown.
function Soulstone.Evaluate(snap)
    if snap.instance ~= "party" and snap.instance ~= "raid" then return nil, "not in a dungeon or raid" end
    if not InstanceAllowed(snap.instance, snap.allowed) then
        return nil, (snap.instance == "raid" and "raids are switched off in the settings" or "dungeons are switched off in the settings")
    end
    if snap.inCombat then return nil, "in combat" end
    local rez, healer, ready, readyMembers = nil, nil, {}, {}
    local selfWarlock = false
    for _, m in ipairs(snap.members or {}) do
        local online = m.connected ~= false and not m.elsewhere
        local rezLevel = online and Soulstone.REZ_LEVEL[m.class]
        if rezLevel and AtLeast(m, rezLevel) then
            if m.visible == false then return nil, m.name .. " is too far away to check for a soulstone" end
            if m.hasStone then return nil, m.name .. " already has a soulstone" end
            rez = rez or m.name
            if m.isHealer and not healer then healer = m.name end
        elseif online and m.class == "WARLOCK" and AtLeast(m, Soulstone.WARLOCK_LEVEL) and IsReady(m, snap) then
            ready[#ready + 1] = m.name
            readyMembers[#readyMembers + 1] = m
            if m.guid == snap.player then selfWarlock = true end
        end
    end
    if not rez then return nil, "no priest, paladin, shaman or druid who can resurrect" end
    if #ready == 0 then return nil, "no warlock with a ready soulstone" end
    local suggest = healer or rez
    local names = table.concat(ready, ", ")
    local whispers = {}
    for _, m in ipairs(readyMembers) do
        if m.guid ~= snap.player then
            whispers[#whispers + 1] = {
                target = m.name,
                text = "Your soulstone is ready; no healer has one. Suggest: " .. suggest .. ".",
            }
        end
    end
    local rows = { HEADLINE }
    if selfWarlock then rows[2] = "Put your soulstone on " .. suggest end
    for _, m in ipairs(readyMembers) do
        if m.guid ~= snap.player then rows[#rows + 1] = "Ready: " .. (m.name:match("^([^-]+)") or m.name) end
    end
    return {
        readyWarlocks = ready,
        suggest = suggest,
        selfWarlock = selfWarlock,
        rows = rows,
        announce = "Soulstone ready (" .. names .. "), no healer has one.",
        whispers = whispers,
    }
end

-- Retail: a soulstone on any healer is the raid's wipe protection, so readiness, class and level do not matter.
--- A true third value means it could not tell yet: ask again.
function Soulstone.EvaluateRaid(snap)
    if snap.instance ~= "raid" then return nil, "not in a raid" end
    if snap.inCombat then return nil, "in combat" end
    if snap.aurasHidden then return nil, "the game hides buffs right now", true end
    local healer, unseen, warlock, selfWarlock = nil, nil, false, false
    for _, m in ipairs(snap.members or {}) do
        if m.connected ~= false and not m.elsewhere then
            if m.isHealer then
                if m.hasStone then return nil, m.name .. " already has a soulstone" end
                if m.visible == false then unseen = unseen or m.name end
                healer = healer or m.name
            end
            if m.class == "WARLOCK" then
                warlock = true
                if m.guid == snap.player then selfWarlock = true end
            end
        end
    end
    if not healer then return nil, "no healer in the raid" end
    if unseen then return nil, unseen .. " is too far away to check for a soulstone", true end
    if not warlock then return nil, "no warlock in the raid" end
    local rows = { HEADLINE }
    if selfWarlock then rows[2] = "Put your soulstone on " .. healer end
    return { suggest = healer, selfWarlock = selfWarlock, rows = rows, announce = "No healer has a soulstone.", whispers = {} }
end

local function Short(name)
    return name and (name:match("^([^-]+)") or name)
end

local function Heals(m)
    if m.isHealer then return true end
    return (m.role == nil or m.role == "NONE") and Soulstone.REZ_CLASSES[m.class] == true
end

function Soulstone.NewPlacedWatch()
    local seen = {}
    local watch = {}
    function watch.Reset()
        seen = {}
    end
    function watch.Check(_, members)
        local now, placed = {}, {}
        for _, m in ipairs(members) do
            if m.guid then
                local had = seen[m.guid]
                local key = m.hasStone and (m.stoneBy or true) or false
                -- A stone out of sight reads as none; keeping the last answer stops a second announcement.
                if m.visible == false and not key then now[m.guid] = had else now[m.guid] = key end
                local restoned = type(had) == "string" and type(key) == "string" and had ~= key
                if (had == false or restoned) and m.hasStone and Heals(m) then placed[#placed + 1] = m end
            end
        end
        seen = now
        return placed
    end
    return watch
end

function Soulstone.PlacedLines(placed, scope, player)
    local lines = {}
    if scope ~= "own" and scope ~= "any" then return lines end
    for _, m in ipairs(placed) do
        local mine = player ~= nil and m.stoneBy == player
        if mine or scope == "any" then
            local from = (not mine and m.stoneByName) and (" (from " .. Short(m.stoneByName) .. ")") or ""
            lines[#lines + 1] = { text = "Soulstone on " .. Short(m.name) .. from .. ".", mine = mine }
        end
    end
    return lines
end
