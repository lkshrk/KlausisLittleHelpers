local _, ns = ...
local S = {}
ns.IconSearch = S
local D = ns.IconData
local fileIDs = {}

local function FileID(name)
    local id = fileIDs[name]
    if id == nil then
        id = D.FileID(name) or false
        fileIDs[name] = id
        ns.Async.Yield(true)
    end
    return id or nil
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
    if not ns.IconLowercase then ns.LoadModule("Icons") end
    return (text:lower():gsub("[\194-\244][\128-\191]+", ns.IconLowercase or {}))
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

function S.Unique(provider)
    local icons, keys, seen = {}, {}, {}
    for i = 1, provider:GetNumIcons() do
        ns.Async.Yield()
        local icon = provider:GetIconByIndex(i)
        local key = S.Key(icon)
        if key and not seen[key] then
            seen[key] = true
            icons[#icons + 1], keys[#keys + 1] = icon, key
        end
    end
    return { icons = icons, keys = keys }
end

local function RuntimeMatch(names, key, query)
    local own = names[key]
    if not own then return false end
    for name in pairs(own) do
        if name:find(query, 1, true) then return true end
    end
    return false
end

function S.Filter(provider, query, names, unique)
    unique = unique or S.Unique(provider)
    local hits, tags = D.Hits(query), query ~= "" and D.TagHits(query) or {}
    local results, icons = {}, unique.icons
    for i, key in ipairs(unique.keys) do
        ns.Async.Yield()
        local match = hits[key] or tags[key]
        if not match and type(key) == "string" then match = key:gsub("_", " "):find(query, 1, true) end
        if match or RuntimeMatch(names, key, query) then results[#results + 1] = icons[i] end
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
    ns.Bags.Each(nil, function(_, _, _, _, _, info) Item(info.hyperlink, ns.Plain.Value(info.iconFileID)) end)
    return names
end

function S.IDs(key)
    return ns.IconData.IDs(key)
end

S.TIP_IDS = 3

local function Grey(text)
    local UI = ns.UI
    if not (UI and UI.Style and UI.HexCode) then return text end
    return "|cff" .. UI.HexCode(UI.Style.Color("grey")) .. text .. "|r"
end

local function Named(api, method, id)
    if type(api) ~= "table" or type(api[method]) ~= "function" then return nil end
    local ok, name = pcall(api[method], tonumber(id))
    return ok and ns.Plain.Text(name) or nil
end

local function Friendly(spells, items)
    for _, id in ipairs(spells) do
        local name = Named(_G.C_Spell, "GetSpellName", id)
        if name then return name end
    end
    for _, id in ipairs(items) do
        local name = Named(_G.C_Item, "GetItemNameByID", id)
        if name then return name end
    end
end

function S.Friendly(icon)
    local key = S.Key(icon)
    if not key then return nil end
    local spells, _, items = S.IDs(key)
    return Friendly(spells, items)
end

function S.QuestionMark()
    return S.Key(ns.UI.Textures.Asset("itemUnknown"))
end

function S.Results(provider, query, names, unique)
    local results, key, question = {}, S.Key(provider:GetIconByIndex(1)), S.QuestionMark()
    unique = unique or S.Unique(provider)
    local icons = query == "" and unique.icons or S.Filter(provider, query, names, unique)
    local keys = query == "" and unique.keys or nil
    for i, icon in ipairs(icons) do
        ns.Async.Yield()
        local iconKey = keys and keys[i] or S.Key(icon)
        if iconKey ~= key and iconKey ~= question then results[#results + 1] = icon end
    end
    return results
end

function S.FileName(icon)
    local key = S.Key(icon)
    if type(key) == "string" then return key end
    local file = D.Name(key)
    return file and file:gsub(" ", "_") or nil
end

local function IdEntry(kind, noun, what, ids, total)
    local text = "Copy " .. noun .. " IDs"
    if #ids > 0 and total > #ids then text = text .. " (" .. ns.Numbers.Format(#ids) .. " of " .. ns.Numbers.Format(total) .. ")" end
    return { kind = kind, text = text, what = what, value = #ids > 0 and table.concat(ids, ", ") or nil }
end

function S.Copies(icon)
    local key = S.Key(icon)
    local spells, spellTotal, items, itemTotal = S.IDs(key)
    return {
        { kind = "name", text = "Copy file name", what = "File name", value = S.FileName(key) },
        { kind = "icon", text = "Copy icon ID", what = type(key) == "number" and "Icon ID " .. key or "Icon ID",
            value = type(key) == "number" and tostring(key) or nil },
        IdEntry("spells", "spell", "Spell IDs", spells, spellTotal),
        IdEntry("items", "item", "Item IDs", items, itemTotal),
    }
end

function S.ClickCopy(icon)
    local copies = S.Copies(icon)
    return copies[2].value and copies[2] or copies[1]
end

local function AddIds(lines, one, many, ids, total)
    if #ids == 0 then return end
    local shown = math.min(#ids, S.TIP_IDS)
    local text = table.concat(ids, ", ", 1, shown)
    if total > shown then text = text .. Grey(" +" .. (total - shown)) end
    lines[#lines + 1] = { left = total == 1 and one or many, right = text, label = true }
end

function S.TipLines(icon)
    local key = S.Key(icon)
    if not key then return nil end
    local file = D.Name(key)
    file = file and file:gsub(" ", "_") or type(key) == "string" and key or nil
    local spells, spellTotal, items, itemTotal = S.IDs(key)
    local name = Friendly(spells, items)
    local lines = { { left = name or file or "Icon " .. key, gold = true } }
    if name and file then lines[#lines + 1] = { left = file, grey = true } end
    if type(key) == "number" then lines[#lines + 1] = { left = "Icon ID", right = tostring(key), label = true } end
    AddIds(lines, "Spell ID", "Spell IDs", spells, spellTotal)
    AddIds(lines, "Item ID", "Item IDs", items, itemTotal)
    return lines
end
