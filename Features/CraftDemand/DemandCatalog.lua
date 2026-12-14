local _, ns = ...

local D = ns.CraftDemand
local Catalog = {}
D.Catalog = Catalog

local entries, byItem, mark, groups

local function Data()
    local data = ns.Data and ns.Data.Recipes
    return type(data) == "table" and type(data.list) == "table" and data or nil
end

local function Build()
    entries, byItem, mark, groups = {}, {}, "0:0", {}
    local data = Data()
    if not data then return end
    local sum = 0
    for _, row in ipairs(data.list) do
        local item = row[3]
        sum = (sum + (ns.Plain.Number(row[1]) or 0) + (ns.Plain.Number(item) or 0)) % 2147483648
        local recipes = byItem[item]
        if not recipes then
            recipes = {}
            byItem[item] = recipes
        end
        recipes[#recipes + 1] = row
        local entry = { spell = row[1], profession = row[2], item = item, name = row[5], cooldown = type(row[7]) == "number" and row[7] or nil,
            teach = type(row.teach) == "table" and ns.Plain.Number(row.teach[1]) or nil, recipes = recipes }
        entry.quality = type(row.q) == "number" and row.q or nil
        entry.group = entry.cooldown and type(row.group) == "number" and row.group or nil
        if entry.group then
            groups[entry.group] = groups[entry.group] or {}
            table.insert(groups[entry.group], entry)
        end
        entries[#entries + 1] = entry
    end
    mark = ("%d:%d"):format(#entries, sum)
end

function Catalog.Entries()
    if not entries then Build() end
    return entries
end

function Catalog.Mark()
    if not entries then Build() end
    return mark
end

function Catalog.Recipes(item)
    if not byItem then Build() end
    return byItem[item]
end

function Catalog.Sharing(entry)
    if not groups then Build() end
    local out = {}
    for _, other in ipairs(type(entry) == "table" and groups[entry.group] or {}) do
        if other ~= entry then out[#out + 1] = other.name end
    end
    return out
end

function Catalog.ProfessionName(id)
    local data = Data()
    return data and type(data.professions) == "table" and data.professions[id] or nil
end

function Catalog.Professions()
    local data, out = Data(), {}
    for id, name in pairs(data and data.professions or {}) do out[#out + 1] = { id = id, name = name } end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

function Catalog.Mine()
    local mine, any = {}, false
    if type(_G.GetProfessions) ~= "function" or type(_G.GetProfessionInfo) ~= "function" then return nil end
    local ok, a, b, c, d, e = pcall(_G.GetProfessions)
    if not ok then return nil end
    for _, index in pairs({ a, b, c, d, e }) do
        index = ns.Plain.Number(index)
        local fine, line = false, nil
        if index then fine, line = pcall(function() return (select(7, _G.GetProfessionInfo(index))) end) end
        line = fine and ns.Plain.Number(line) or nil
        if line and Catalog.ProfessionName(line) then
            mine[line] = true
            any = true
        end
    end
    return any and mine or nil
end

function Catalog.Reset()
    entries, byItem, groups = nil, nil, nil
end
