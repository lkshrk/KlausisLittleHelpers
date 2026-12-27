local _, ns = ...

-- IDs from wago.tools Forever 1.60.1.71037 (SpellName, ItemSparse, ItemXItemEffect, ItemEffect: 1800000 ms category cooldown).
local BUFF_IDS = ns.IS_FOREVER and { 20707, 20762, 20763, 20764, 20765 } or { 20707 }
local ITEM_IDS = { 5232, 16892, 16893, 16895, 16896 }
local GCD = 1.5

local G = {}
ns.SoulstoneGame = G
G.BUFF_IDS = BUFF_IDS

local function IsSecret(value)
    local isSecret = _G.issecretvalue
    return isSecret ~= nil and isSecret(value) == true
end

local function Plain(value, kind)
    if type(value) ~= kind or IsSecret(value) then return nil end
    return value
end

local function Now()
    return _G.GetTime and Plain(_G.GetTime(), "number") or 0
end

local function ServerOffset()
    local clock = _G.GetServerTime or _G.time
    local server = clock and Plain(clock(), "number")
    return server and server - Now() or nil
end

local function InCombat()
    if _G.InCombatLockdown and _G.InCombatLockdown() then return true end
    return _G.UnitAffectingCombat ~= nil and Plain(_G.UnitAffectingCombat("player"), "boolean") == true
end

local function InstanceType()
    if not _G.IsInInstance then return "none" end
    local inside, kind = _G.IsInInstance()
    if not inside then return "none" end
    return Plain(kind, "string") or "none"
end

local function GroupUnits()
    local units = {}
    if not (_G.IsInGroup and _G.IsInGroup()) then return units end
    local count = _G.GetNumGroupMembers and Plain(_G.GetNumGroupMembers(), "number") or 0
    if _G.IsInRaid and _G.IsInRaid() then
        for i = 1, count do units[#units + 1] = "raid" .. i end
    else
        units[1] = "player"
        for i = 1, count - 1 do units[#units + 1] = "party" .. i end
    end
    return units
end

local function GroupBusy()
    if InCombat() then return true end
    if _G.IsEncounterInProgress and Plain(_G.IsEncounterInProgress(), "boolean") == true then return true end
    if _G.UnitIsDeadOrGhost and Plain(_G.UnitIsDeadOrGhost("player"), "boolean") == true then return true end
    if not _G.UnitAffectingCombat then return false end
    for _, unit in ipairs(GroupUnits()) do
        if Plain(_G.UnitAffectingCombat(unit), "boolean") == true then return true end
    end
    return false
end

local function FullName(unit)
    if not _G.UnitName then return nil end
    -- Forever returns the surname where retail returns the realm.
    local name, second = _G.UnitName(unit)
    name, second = Plain(name, "string"), Plain(second, "string")
    if not name or name == "" then return nil end
    if second and second ~= "" then return name .. (ns.IS_FOREVER and " " or "-") .. second end
    return name
end

local function ObserveCaster(aura, tracker)
    local source = Plain(aura.sourceUnit, "string")
    local guid = source and _G.UnitGUID and Plain(_G.UnitGUID(source), "string")
    local expires, duration = Plain(aura.expirationTime, "number"), Plain(aura.duration, "number")
    if guid and expires and duration and expires > 0 and duration > 0 then
        tracker:OnUsed(guid, expires - duration)
    end
end

local function HasStone(unit, tracker)
    local auras = _G.C_UnitAuras
    local find = auras and auras.GetUnitAuraBySpellID
    if not find then return false end
    for _, id in ipairs(BUFF_IDS) do
        local aura = find(unit, id)
        if aura ~= nil then
            if Plain(aura, "table") and tracker then ObserveCaster(aura, tracker) end
            return true, Plain(aura, "table") and Plain(aura.sourceUnit, "string") or nil
        end
    end
    return false
end

local function AurasHidden()
    local hidden = _G.C_Secrets and _G.C_Secrets.ShouldSpellAuraBeSecret
    return hidden ~= nil and hidden(BUFF_IDS[1]) == true
end

local function StoneKey(unit, tracker)
    local stone, source = HasStone(unit, tracker)
    if not stone then return false, nil end
    local by = source and _G.UnitGUID and Plain(_G.UnitGUID(source), "string")
    return by or true, source
end

local function ItemCooldown(id)
    local fn = (_G.C_Container and _G.C_Container.GetItemCooldown) or (_G.C_Item and _G.C_Item.GetItemCooldown)
    if not fn then return 0, 0 end
    local start, duration = fn(id)
    return Plain(start, "number") or 0, Plain(duration, "number") or 0
end

local function OwnStoneReady()
    local now = Now()
    for _, id in ipairs(ITEM_IDS) do
        if ns.Bags.Count(id) > 0 then
            local start, duration = ItemCooldown(id)
            if start == 0 or duration <= GCD or start + duration <= now then return true end
        end
    end
    return false
end

-- Zone of each group member by name from the raid roster, whose slots can have gaps; empty where the client gives none.
local function RosterZones()
    local zones = {}
    local roster = _G.GetRaidRosterInfo
    if not roster then return zones end
    for i = 1, _G.MAX_RAID_MEMBERS or 40 do
        local name, _, _, _, _, _, zone = roster(i)
        name, zone = Plain(name, "string"), Plain(zone, "string")
        if name and zone and zone ~= "" then zones[name] = zone end
    end
    return zones
end

local function Snapshot(tracker, seen, allowed)
    local playerGUID = _G.UnitGUID and Plain(_G.UnitGUID("player"), "string")
    local members = {}
    local zones = RosterZones()
    local myName = FullName("player")
    local myZone = myName and zones[myName]
    for _, unit in ipairs(GroupUnits()) do
        local exists = _G.UnitExists and _G.UnitExists(unit)
        local guid = exists and _G.UnitGUID and Plain(_G.UnitGUID(unit), "string")
        local name = guid and FullName(unit)
        local class = name and _G.UnitClass and Plain(select(2, _G.UnitClass(unit)), "string")
        if class then
            local role = _G.UnitGroupRolesAssigned and Plain(_G.UnitGroupRolesAssigned(unit), "string")
            local key, source = StoneKey(unit, tracker)
            local stone = key ~= false
            seen[unit] = key
            local member = {
                guid = guid, name = name, class = class, isHealer = role == "HEALER", role = role, hasStone = stone,
                level = _G.UnitLevel and Plain(_G.UnitLevel(unit), "number"),
                connected = _G.UnitIsConnected and Plain(_G.UnitIsConnected(unit), "boolean"),
                visible = _G.UnitIsVisible and Plain(_G.UnitIsVisible(unit), "boolean"),
            }
            if ns.IS_FOREVER and guid == playerGUID and class == "WARLOCK" then member.ownReady = OwnStoneReady() end
            if source then
                member.stoneBy = type(key) == "string" and key or nil
                member.stoneByName = member.stoneBy and FullName(source)
            end
            member.zone = zones[name]
            member.elsewhere = myZone ~= nil and member.zone ~= nil and member.zone ~= myZone
            members[#members + 1] = member
        end
    end
    return {
        instance = InstanceType(), allowed = allowed, inCombat = InCombat(), aurasHidden = AurasHidden(),
        now = Now(), player = playerGUID, members = members, tracker = tracker,
    }
end

G.Plain, G.Now, G.ServerOffset, G.InCombat, G.InstanceType = Plain, Now, ServerOffset, InCombat, InstanceType
G.GroupUnits, G.GroupBusy, G.FullName, G.HasStone, G.Snapshot = GroupUnits, GroupBusy, FullName, HasStone, Snapshot
G.StoneKey = StoneKey
