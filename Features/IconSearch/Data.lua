local _, ns = ...
local D = {}
ns.IconData = D

local byte = string.byte
local EQUALS, NEWLINE, SEMICOLON = 61, 10, 59
local overrideText, overrideIds

local function Packed()
    if not ns.IconPacked then ns.LoadModule("Icons") end
    local packed = ns.IconPacked or {}
    if not ns.IS_FOREVER then packed.tagsForever = nil end
    return packed
end

local function IdAt(text, i)
    local id, start, b = 0, i, byte(text, i)
    while b and b >= 48 and b <= 57 do
        id = id * 10 + b - 48
        i = i + 1
        b = byte(text, i)
    end
    if i > start and b == EQUALS then return id, i end
end

-- Binary search over byte offsets; the generator writes lines in ascending id order.
local function Locate(text, key)
    if type(text) ~= "string" or type(key) ~= "number" then return nil end
    local lo, hi = 1, #text
    while lo <= hi do
        local mid = math.floor((lo + hi) / 2)
        local nl = text:find("\n", mid, true)
        local id, eq
        if nl and nl <= hi then id, eq = IdAt(text, nl + 1) end
        if id == key then return eq end
        if id and id < key then lo = nl + 1 else hi = mid - 1 end
    end
end

local function Lookup(text, key)
    local eq = Locate(text, key)
    return eq and text:match("^[^\n]*", eq + 1) or nil
end

-- One side of an ids value, "id,id,...[;total]", parsed in place from pos up to stop.
local function IdList(text, pos, stop)
    local ids, total = {}, nil
    while pos < stop do
        local b = byte(text, pos)
        if b == SEMICOLON then
            for i = pos + 1, stop - 1 do total = (total or 0) * 10 + byte(text, i) - 48 end
            break
        elseif b >= 48 and b <= 57 then
            local _, last = text:find("^%d+", pos)
            ids[#ids + 1] = text:sub(pos, last)
            pos = last + 1
        else
            pos = pos + 1
        end
    end
    return ids, total or #ids
end

local function LineOf(text, s)
    local i = s
    while i > 1 and byte(text, i - 1) ~= NEWLINE do i = i - 1 end
    return IdAt(text, i)
end

local function Scan(text, query, out)
    if type(text) ~= "string" then return end
    if query == "" then
        for id in text:gmatch("\n(%d+)=") do out[tonumber(id)] = true end
        return
    end
    local pos, atLine = 1, false
    while true do
        ns.Async.Yield()
        local s = text:find(query, pos, true)
        if not s then return end
        local id, eq, nl
        if atLine then
            nl = text:find("\n", pos, true)
            if not nl or nl > s then id, eq = IdAt(text, pos) end
        end
        if not eq then
            id, eq = LineOf(text, s)
            nl = nil
        end
        if id and s > eq then
            out[id] = true
            pos, atLine = (nl or text:find("\n", s, true) or #text) + 1, true
        else
            pos, atLine = s + 1, false
        end
    end
end

local function Words(text, word, out, skip)
    if type(text) ~= "string" then return end
    for _, needle in ipairs({ " " .. word .. " ", " " .. word .. "\n", "=" .. word .. " ", "=" .. word .. "\n" }) do
        local pos = 1
        while true do
            ns.Async.Yield()
            local s = text:find(needle, pos, true)
            if not s then break end
            local id, eq = LineOf(text, s + 1)
            if id and (s == eq or s > eq and byte(text, s) ~= EQUALS) and not (skip and skip[id]) then out[id] = true end
            pos = s + 1
        end
    end
end

local function Overrides(text)
    if type(text) ~= "string" then return nil end
    if text ~= overrideText then
        overrideIds = {}
        for id in text:gmatch("\n(%d+)=") do overrideIds[tonumber(id)] = true end
        overrideText = text
    end
    return overrideIds
end

function D.Name(key)
    return Lookup(Packed().names, key)
end

function D.Display(key)
    return Lookup(Packed().display, key)
end

function D.Tags(key)
    local packed = Packed()
    return Lookup(packed.tagsForever, key) or Lookup(packed.tags, key)
end

function D.IDs(key)
    local text = Packed().ids
    local eq = Locate(text, key)
    if not eq then return {}, 0, {}, 0 end
    local stop = text:find("\n", eq, true) or #text + 1
    local bar = text:find("|", eq, true)
    if not bar or bar > stop then bar = stop end
    local spells, spellTotal = IdList(text, eq + 1, bar)
    local items, itemTotal = IdList(text, bar + 1, stop)
    return spells, spellTotal, items, itemTotal
end

function D.FileID(file)
    local text = Packed().names
    if type(text) ~= "string" or type(file) ~= "string" or file:find("[ \n]") then return nil end
    local needle = "=" .. file:gsub("_", " ") .. "\n"
    local s = text:find(needle, 1, true)
    while s do
        local id, eq = LineOf(text, s + 1)
        if id and eq == s then return id end
        s = text:find(needle, s + 1, true)
    end
end

function D.Hits(query)
    local packed, out = Packed(), {}
    Scan(packed.names, query, out)
    Scan(packed.display, query, out)
    return out
end

function D.TagHits(query)
    local packed, set = Packed(), nil
    local skip = Overrides(packed.tagsForever)
    for word in query:gmatch("%S+") do
        local hit = {}
        Words(packed.tags, word, hit, skip)
        Words(packed.tagsForever, word, hit)
        if set then
            for id in pairs(set) do
                if not hit[id] then set[id] = nil end
            end
        else
            set = hit
        end
        if not next(set) then break end
    end
    return set or {}
end
