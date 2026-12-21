local _, ns = ...

ns.CraftDemand = ns.CraftDemand or {}
local D = ns.CraftDemand
local S = D.Strings
local M = {}
D.Materials = M

M.MATERIAL = "matprice"

local WORD = "()(%f[%w_]%a[%w_]*%f[^%w_])()"
local ARGS = { baseitem = true }

local function Num(v)
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge and v or nil
end

local function Positive(v)
    return Num(v) and v > 0 and v or nil
end

local function Words(text, id)
    return (text:gsub(WORD, function(_, word, after)
        local next = text:sub(after, after)
        if ARGS[word] or next == "(" or next == ":" then return nil end
        return ("%s(i:%d)"):format(word, id)
    end))
end

-- TSM's convert takes a source name and an optional item, never a priced source.
function M.ForItem(text, id)
    if type(text) ~= "string" or not Num(id) then return nil end
    local lower = text:lower()
    if lower:find("|h", 1, true) then return nil end
    local out, pos = {}, 1
    while true do
        local first, last = lower:find("%f[%w_]convert%s*%b()", pos)
        if not first then break end
        out[#out + 1] = Words(lower:sub(pos, first - 1), id)
        local call = lower:sub(first, last)
        if not call:find(",", 1, true) then call = ("%s, i:%d)"):format(call:sub(1, -2), id) end
        out[#out + 1] = call
        pos = last + 1
    end
    out[#out + 1] = Words(lower:sub(pos), id)
    return table.concat(out)
end

-- TSM has a matprice only for materials of recipes it has seen; fallback is the user's default material cost text.
function M.Price(id, value, fallback, prices, valid)
    local known = prices and prices[id]
    if known ~= nil then return known or nil end
    local text
    if Positive(Num(value(M.MATERIAL, id))) then
        text = ("%s(i:%d)"):format(M.MATERIAL, id)
    elseif fallback and Positive(Num(value(fallback, id))) then
        local own = M.ForItem(fallback, id)
        if own and not (type(valid) == "function" and not valid(own)) then
            text = "(" .. own .. ")"
        else
            text = S.Amount(Num(value(fallback, id)))
        end
    end
    if prices then prices[id] = text or false end
    return text
end

-- A bound material without a price is farmed, not bought, so the cost leaves it out.
function M.Recipe(recipe, value, fallback, prices, valid, bound)
    local reagents = type(recipe) == "table" and recipe[6]
    local made = type(recipe) == "table" and Positive(recipe[4])
    if type(reagents) ~= "table" or #reagents < 2 or not made or type(value) ~= "function" then return nil end
    local parts, farmed = {}, nil
    for i = 1, #reagents, 2 do
        local id, count = Num(reagents[i]), Positive(reagents[i + 1])
        if not (id and count) then return nil end
        local price = M.Price(id, value, fallback, prices, valid)
        if price then
            parts[#parts + 1] = ("%s * %s"):format(tostring(count), price)
        elseif type(bound) == "function" and bound(id) then
            farmed = farmed or id
        else
            return nil, id
        end
    end
    if #parts == 0 then return nil, farmed end
    local sum = "(" .. table.concat(parts, " + ") .. ")"
    if made == 1 then return sum, nil, farmed end
    return ("(%s / %s)"):format(sum, tostring(made)), nil, farmed
end

function M.Cost(recipes, value, fallback, prices, valid, bound)
    local texts, missing, farmed, same = {}, nil, nil, true
    for _, recipe in ipairs(type(recipes) == "table" and recipes or {}) do
        local text, lacks, left = M.Recipe(recipe, value, fallback, prices, valid, bound)
        if text then
            texts[#texts + 1] = text
            if #texts == 1 then farmed = left elseif left ~= farmed then same = false end
        end
        missing = missing or lacks
    end
    if #texts == 0 then return nil, missing end
    if not same then farmed = nil end
    if #texts == 1 then return texts[1], nil, farmed end
    return "min(" .. table.concat(texts, ", ") .. ")", nil, farmed
end
