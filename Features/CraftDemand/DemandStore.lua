local _, ns = ...

local D = ns.CraftDemand
local L = D.Logic
local Store = {}
D.Store = Store

Store.VERSION = 2
Store.MAX_AGE = 86400
Store.REASONS = { data = "Recipe data changed.", sources = "Your TSM sources changed.", age = "Older than a day." }

local T = L.TIER
local SEP, LINE, PART = ";", "\n", ","
local CHUNK = 100
local FLAGS = { learned = "l", capped = "c", noSales = "n" }
local FLAG_ORDER = { "learned", "capped", "noSales" }
local MODULUS = 4294967296

local function Num(v)
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge and v or nil
end

local function Put(v)
    v = Num(v)
    if not v then return "" end
    if v == math.floor(v) and math.abs(v) < 1e15 then return ("%d"):format(v) end
    for digits = 6, 17 do
        local text = ("%." .. digits .. "g"):format(v)
        if tonumber(text) == v then return text end
    end
    return ""
end

local function Word(v)
    return type(v) == "string" and not v:find("[;,\n]") and v or ""
end

local function Phrase(fail)
    local label = type(fail.label) == "string" and not fail.label:find("[;\n]") and fail.label or ""
    return Word(fail.key) .. PART .. Word(fail.kind) .. PART .. label
end

function Store.Encode(e, words)
    local flags = ""
    for _, field in ipairs(FLAG_ORDER) do
        if e[field] then flags = flags .. FLAGS[field] end
    end
    local parts = { Put(e.tier), Put(e.gold), Put(e.profit), Put(e.cost), Put(e.saleRate), Put(e.soldPerDay), Put(e.cooldown), flags, Put(e.missing) }
    local fail = type(e.fail) == "table" and type(words) == "table" and e.fail or nil
    if fail then
        local phrase = Phrase(fail)
        local index = words.index[phrase]
        if not index then
            index = #words.list + 1
            words.list[index], words.index[phrase] = phrase, index
        end
        local own = fail.key and fail.value ~= nil and e[fail.key] == fail.value
        parts[10], parts[11], parts[12], parts[13] = Put(index), Word(fail.op), own and "" or Put(fail.value), Put(fail.needs)
    end
    for i = #parts + 1, 13 do parts[i] = "" end
    parts[14] = Put(e.potential)
    parts[15] = Put(e.loss)
    parts[16] = Put(e.farmed)
    return (table.concat(parts, SEP):gsub(SEP .. "+$", ""))
end

local function Split(text, sep)
    local out, from = {}, 1
    while true do
        local at = text:find(sep, from, true)
        if not at then break end
        out[#out + 1] = text:sub(from, at - 1)
        from = at + 1
    end
    out[#out + 1] = text:sub(from)
    return out
end

local function Get(part)
    if part == nil or part == "" then return nil end
    return Num(tonumber(part))
end

local function Text(part)
    return part ~= nil and part ~= "" and part or nil
end

function Store.Decode(text, words)
    if type(text) ~= "string" then return nil end
    local p = Split(text, SEP)
    local tier = Get(p[1])
    if not tier or tier ~= math.floor(tier) or tier < T.SETUP or tier > T.PASS then return nil end
    local e = { tier = tier, gold = Get(p[2]), profit = Get(p[3]), cost = Get(p[4]), saleRate = Get(p[5]), soldPerDay = Get(p[6]),
        cooldown = Get(p[7]), missing = Get(p[9]), potential = Get(p[14]), loss = Get(p[15]),
        farmed = Get(p[16]) }
    local flags = p[8] or ""
    e.learned = flags:find(FLAGS.learned, 1, true) ~= nil
    e.capped = flags:find(FLAGS.capped, 1, true) and true or nil
    e.noSales = flags:find(FLAGS.noSales, 1, true) and true or nil
    local phrase = type(words) == "table" and words[Get(p[10]) or 0]
    if tier == T.FAIL and type(phrase) == "string" then
        local key, kind, label = phrase:match("^([^,]*),([^,]*),(.*)$")
        if not key then return nil end
        e.fail = { key = Text(key), kind = Text(kind), label = Text(label), op = Text(p[11]), value = Get(p[12]), needs = Get(p[13]) }
        if e.fail.value == nil and e.fail.key then e.fail.value = e[e.fail.key] end
    end
    return e
end

function Store.Signature(sort, texts, matCost)
    if type(texts) ~= "table" then return nil end
    local h, n = 5381, 0
    local function Feed(text)
        n = n + #text
        for i = 1, #text do h = (h * 33 + text:byte(i)) % MODULUS end
    end
    for _, name in ipairs(L.Sources(sort)) do Feed(name .. "=" .. (D.Strings.Inlined(name, texts) or "?") .. SEP) end
    if matCost then Feed("matcost=" .. matCost .. SEP) end
    return ("%d:%.0f"):format(n, h)
end

function Store.Pack(info)
    local ids, words = {}, { list = {}, index = {} }
    for item in pairs(info.byItem) do
        if type(item) == "number" then ids[#ids + 1] = item end
    end
    table.sort(ids)
    local chunks, lines = {}, {}
    for i, item in ipairs(ids) do
        lines[#lines + 1] = ("%d:%s"):format(item, Store.Encode(info.byItem[item], words))
        if #lines == CHUNK or i == #ids then
            chunks[#chunks + 1] = table.concat(lines, LINE)
            lines = {}
        end
    end
    return { v = Store.VERSION, at = info.at, sig = info.sig, data = info.mark, words = words.list, items = chunks }
end

function Store.Unpack(record, rows, sort)
    if type(record) ~= "table" or record.v ~= Store.VERSION or type(record.items) ~= "table" or type(rows) ~= "table" then return nil end
    local at = Num(record.at)
    if not at or at <= 0 then return nil end
    local words = type(record.words) == "table" and record.words or {}
    local byItem = {}
    for _, chunk in ipairs(record.items) do
        if type(chunk) ~= "string" then return nil end
        for _, line in ipairs(chunk ~= "" and Split(chunk, LINE) or {}) do
            local id, text = line:match("^(%d+):(.*)$")
            local e = id and Store.Decode(text, words) or nil
            if not e then return nil end
            byItem[tonumber(id)] = e
        end
    end
    local info = { sort = sort, rows = rows, evals = {}, byItem = byItem, counts = {}, passed = 0, known = 0, done = #rows, total = #rows,
        complete = true, stored = true, at = at, sig = type(record.sig) == "string" and record.sig or nil,
        mark = type(record.data) == "string" and record.data or nil }
    for _, r in ipairs(rows) do
        local e = byItem[r.item]
        if not e then
            e = { tier = T.UNKNOWN, learned = false }
            byItem[r.item] = e
        end
        info.evals[r] = e
        info.counts[e.tier] = (info.counts[e.tier] or 0) + 1
        if e.tier == T.PASS then info.passed = info.passed + 1 end
        if e.tier > T.UNKNOWN then info.known = info.known + 1 end
    end
    return info
end

function Store.Outdated(info, now, sig, mark)
    if type(info) ~= "table" or not Num(info.at) then return nil end
    if mark and info.mark ~= mark then return "data" end
    if sig and info.sig ~= sig then return "sources" end
    if Num(now) and now - info.at > Store.MAX_AGE then return "age" end
    return nil
end
