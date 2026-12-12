local _, ns = ...
local S = {}
ns.IconSearch = S
local fileIDs

local function FileID(name)
    if not fileIDs then
        fileIDs = {}
        for id, alias in pairs(ns.IconNames or {}) do
            local filename = alias:gsub(" ", "_")
            if not fileIDs[filename] then fileIDs[filename] = id end
        end
    end
    return fileIDs[name]
end

function S.Key(icon)
    icon = ns.Plain.Value(icon)
    if type(icon) == "number" then return icon end
    if type(icon) == "string" then
        local name = icon:lower():gsub("^interface[/\\]icons[/\\]", ""):gsub("%.blp$", "")
        return tonumber(name) or FileID(name) or name
    end
end

local function Lower(text)
    return (text:lower():gsub("[\194-\244][\128-\191]+", ns.IconLowercase))
end

function S.Query(text)
    return Lower(text):match("^%s*(.-)%s*$")
end

function S.Add(names, icon, name)
    local key = S.Key(icon)
    name = ns.Plain.Text(name)
    if not key or not name then return end
    local list = names[key] or {}
    names[key] = list
    list[Lower(name)] = true
end

local function VisualMatch(key, query)
    local tags = ns.IconVisualTags and ns.IconVisualTags[key]
    if not tags then return false end
    local padded = " " .. tags .. " "
    for word in query:gmatch("%S+") do
        if not padded:find(" " .. word .. " ", 1, true) then return false end
    end
    return query ~= ""
end

function S.Filter(provider, query, names)
    local results, seen = {}, {}
    for i = 1, provider:GetNumIcons() do
        local icon = provider:GetIconByIndex(i)
        local key = S.Key(icon)
        if key and not seen[key] then
            seen[key] = true
            local source = ns.IconNames and ns.IconNames[key] or type(key) == "string" and key:gsub("_", " ")
            local match = source and source:find(query, 1, true)
            local display = ns.IconDisplayNames and ns.IconDisplayNames[key]
            if not match and display then match = display:find(query, 1, true) end
            if not match then
                for name in pairs(names[key] or {}) do
                    if name:find(query, 1, true) then match = true; break end
                end
            end
            if match or VisualMatch(key, query) then results[#results + 1] = icon end
        end
    end
    return results
end

function S.Names()
    local names = {}
    local B = C_SpellBook
    if B and B.GetNumSpellBookSkillLines and B.GetSpellBookItemName and B.GetSpellBookItemTexture then
        for line = 1, B.GetNumSpellBookSkillLines() do
            local info = B.GetSpellBookSkillLineInfo(line)
            if not ns.Plain.IsSecret(info) and info then
                local count = ns.Plain.Number(info.numSpellBookItems) or 0
                local offset = ns.Plain.Number(info.itemIndexOffset)
                if offset then
                    for i = offset + 1, offset + count do
                        local bank = Enum.SpellBookSpellBank.Player
                        S.Add(names, B.GetSpellBookItemTexture(i, bank), B.GetSpellBookItemName(i, bank))
                    end
                end
            end
        end
    end
    local function Item(link, icon)
        if not ns.Plain.Text(link) then return end
        local name = link:match("%[([^%]]+)%]")
        S.Add(names, icon, name)
    end
    if _G.GetInventoryItemLink and _G.GetInventoryItemTexture then
        for i = 1, 19 do Item(_G.GetInventoryItemLink("player", i), _G.GetInventoryItemTexture("player", i)) end
    end
    local C = C_Container
    if C and C.GetContainerNumSlots and C.GetContainerItemInfo then
        for bag = 0, 5 do
            for slot = 1, ns.Plain.Number(C.GetContainerNumSlots(bag)) or 0 do
                local info = C.GetContainerItemInfo(bag, slot)
                if not ns.Plain.IsSecret(info) and info then Item(info.hyperlink, info.iconFileID) end
            end
        end
    end
    return names
end
