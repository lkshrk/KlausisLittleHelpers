-- The rail order of the real sections, read from the sources, per client.
local FILES = { "Core/Hub/Features.lua", "Core/Hub/Helpers.lua", "Core/Hub/Settings.lua", "Features/Modules.lua",
    "Features/TurnInRoute/RoutePage.lua", "Features/RepFinder/UI/Page.lua", "Features/Books/UI/Page.lua", "Features/IconSearch/UI/Page.lua" }
local FOREVER_ONLY = { route = true, reputation = true, books = true, crafting = true }

addon("Core/Plain.lua")
addon("Core/Hub/Contract.lua")
local rank = {}
for i, g in ipairs(ns.HubContract.GROUPS) do rank[g.id] = i end

local sections = {}
for _, path in ipairs(FILES) do
    local f = assert(io.open(path)); local text = f:read("*a"); f:close()
    local found = 0
    for id, group, order in text:gmatch('id = "(%w+)", group = "(%w+)", order = (%d+)') do
        found = found + 1
        ok(rank[group], id .. " is in a known group")
        sections[#sections + 1] = { id = id, rank = rank[group] or 0, order = tonumber(order) }
    end
    ok(found > 0, path .. " declares a section")
end
table.sort(sections, function(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    return a.order < b.order
end)

local function Order(forever)
    local ids = {}
    for _, s in ipairs(sections) do
        if forever or not FOREVER_ONLY[s.id] then ids[#ids + 1] = s.id end
    end
    return table.concat(ids, " ")
end
eq(Order(true), "features route reputation books helpers crafting bossnotes icons settings", "Forever")
eq(Order(false), "features helpers bossnotes icons settings", "retail")
for i = 2, #sections do
    local a, b = sections[i - 1], sections[i]
    ok(a.rank ~= b.rank or a.order ~= b.order, a.id .. " and " .. b.id .. " share a place")
end
