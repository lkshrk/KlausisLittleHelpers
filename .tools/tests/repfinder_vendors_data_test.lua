addon("Features/RepFinder/Data/Factions.lua"); addon("Features/RepFinder/Data/Rewards.lua"); addon("Features/RepFinder/Data/RewardVendors.lua")
local V, Rewards, Sources = ns.Data.RepRewardVendors, ns.Data.RepRewards, ns.Data.RepRewardSources or {}
ok(type(V) == "table", "the reward vendor table exists")

local function Trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
local rows, noVendor = {}, {}
local f = assert(io.open("docs/rep-finder-rewards.md"))
local inSection = false
for line in f:lines() do
    if line:find("^## ") then inSection = line == "## Reward vendors" end
    if inSection and line:find("^| %d") then
        local cells = {}
        for cell in line:gmatch("|([^|]*)") do cells[#cells + 1] = Trim(cell) end
        local faction = tonumber(cells[1]:match("^(%d+)"))
        if cells[2] == "none" then
            ok(cells[5] and #cells[5] > 20, "faction " .. faction .. " without a vendor names its reason")
            noVendor[faction] = true
        else
            local npc = tonumber(cells[2])
            ok(npc, "a vendor row names an NPC id: " .. line)
            ok(cells[5] and cells[5]:find("http"), "vendor " .. tostring(npc) .. " names a source link")
            rows[faction .. ":" .. tostring(npc)] = { name = cells[3], side = cells[4] }
        end
    end
end
f:close()
ok(next(rows) ~= nil, "docs list the reward vendors")

local factionIds = {}
for _, faction in ipairs(ns.Data.RepFactions) do factionIds[faction.id] = faction end
local count = 0
for faction, list in pairs(V) do
    ok(factionIds[faction], "vendor faction " .. faction .. " is a Rep Finder faction")
    ok(#list > 0, "faction " .. faction .. " lists at least one vendor")
    local seen = {}
    for _, v in ipairs(list) do
        count = count + 1
        ok(type(v.npc) == "number" and v.npc > 0, "vendor npc id")
        ok(not seen[v.npc], "vendor " .. v.npc .. " listed once for " .. faction); seen[v.npc] = true
        ok(type(v.name) == "string" and v.name ~= "", "vendor " .. v.npc .. " has a name")
        ok(v.side == nil or v.side == "Alliance" or v.side == "Horde", "vendor " .. v.npc .. " side is Alliance, Horde or nil")
        local row = rows[faction .. ":" .. v.npc]
        ok(row, "vendor " .. v.npc .. " of " .. faction .. " has a source row in docs/rep-finder-rewards.md")
        if row then
            eq(row.name, v.name, "vendor " .. v.npc .. " name matches its source row")
            eq(row.side, v.side or "both", "vendor " .. v.npc .. " side matches its source row")
        end
    end
    ok(not noVendor[faction], "faction " .. faction .. " is not also listed without a vendor")
end
for key in pairs(rows) do
    local faction, npc = key:match("^(%d+):(%d+)$")
    local found = false
    for _, v in ipairs(V[tonumber(faction)] or {}) do found = found or v.npc == tonumber(npc) end
    ok(found, "docs row " .. key .. " is in the data")
end
ok(count >= 10, "vendors listed: " .. count)

local function Unsold(rewards, sources, vendors, none)
    local out = {}
    for faction, standings in pairs(rewards) do
        local bought = false
        for _, items in pairs(standings) do
            for _, item in ipairs(items) do
                if not (sources[faction] and sources[faction][item]) then bought = true end
            end
        end
        if bought and not (vendors[faction] or none[faction]) then out[#out + 1] = faction end
    end
    return out
end
eq(table.concat(Unsold(Rewards, Sources, V, noVendor), ", "), "", "every faction with vendor rewards has a vendor or a documented reason")
eq(table.concat(Unsold({ [1] = { [5] = { 99 } }, [2] = { [5] = { 98 } } }, { [2] = { [98] = { kind = "drop" } } }, {}, {}), ", "), "1",
    "seeded: a faction with vendor rewards and no vendor is flagged, a drop-only one is not")
