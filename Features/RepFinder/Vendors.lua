local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R

local located = {}

function R.LocateNpc(npcId, name)
    if not (ns.QuestieReady and ns.QuestieReady()) then return nil end
    local loader = _G.QuestieLoader
    local db, zones, distance = loader:ImportModule("QuestieDB"), loader:ImportModule("ZoneDB"), loader:ImportModule("DistanceUtils")
    if not (db and db.GetNPC and zones and zones.GetUiMapIdByAreaId and distance and distance.GetNearestFinisherOrStarter) then return nil end
    return R.DropOf({ npc = npcId, name = name }, function(id) return db:GetNPC(id) end, distance.GetNearestFinisherOrStarter,
        function(area) return zones:GetUiMapIdByAreaId(area) end)
end

function R.ForgetVendorLocations()
    located = {}
end

local function Locate(v)
    local found = located[v.npc]
    if found == nil then
        local ok, npc = pcall(R.LocateNpc, v.npc, v.name)
        if not ok or npc == nil then return nil end
        found = R.Located(npc) or false
        located[v.npc] = found
    end
    return found or nil
end

local function DataPoint(v)
    if v.mapID then return { name = v.name, npcId = v.npc, mapID = v.mapID, x = v.x, y = v.y, zone = v.zone } end
end

function R.RewardVendors(factionId, list)
    local all = list or ns.Data.RepRewardVendors and ns.Data.RepRewardVendors[factionId]
    if not all then return {} end
    local side = ns.Plain.Text(UnitFactionGroup("player"))
    local out = {}
    for _, v in ipairs(all) do
        if v.side == nil or v.side == side then
            out[#out + 1] = { name = v.name, npcId = v.npc, side = v.side, npc = Locate(v) or DataPoint(v) }
        end
    end
    return out
end
