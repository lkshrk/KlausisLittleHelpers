local _, ns = ...

ns.CraftDemand = ns.CraftDemand or {}
local D = ns.CraftDemand
local S = {}
D.Strings = S

S.COST = "crafting"
S.MAX_DEPTH = 6
S.MAX_GATES = 12

local SCALE = 1000
local WORD = "%f[%w_]%a[%w_]*%f[^%w_]"
local HOLDS = {
    ifgt = function(a, b) return a > b end,
    ifgte = function(a, b) return a >= b end,
    iflt = function(a, b) return a < b end,
    iflte = function(a, b) return a <= b end,
}

local function Num(v)
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge and v or nil
end

-- A source that never reaches the cost keeps its name, so TSM reuses its compiled custom source.
local function Expand(text, sources, amount, depth, all)
    if depth > S.MAX_DEPTH then return nil end
    local broken, costed = false, false
    local out = text:lower():gsub(WORD, function(word)
        if word == S.COST then
            costed = true
            return amount
        end
        local inner = rawget(sources, word)
        if type(inner) ~= "string" then return nil end
        local expanded, reaches = Expand(inner, sources, amount, depth + 1, all)
        if not expanded then
            broken = true
            return nil
        end
        if not (reaches or all) then return nil end
        costed = costed or reaches
        return "(" .. expanded .. ")"
    end)
    if broken then return nil end
    return out, costed
end

local function Amount(v)
    if type(v) == "string" then return v ~= "" and "(" .. v .. ")" or nil end
    if not Num(v) or v <= 0 then return nil end
    return ("%d"):format(math.max(1, math.floor(v + 0.5)))
end

S.Amount = Amount

function S.WithCost(name, sources, cost)
    local amount = Amount(cost)
    if type(sources) ~= "table" or type(name) ~= "string" or not amount then return nil end
    local text = rawget(sources, name)
    if type(text) ~= "string" or text == "" then return nil end
    return (Expand(text, sources, amount, 1))
end

function S.Inlined(name, sources)
    if type(sources) ~= "table" or type(name) ~= "string" then return nil end
    local text = rawget(sources, name)
    if type(text) ~= "string" or text == "" then return nil end
    return (Expand(text, sources, S.COST, 1, true))
end

local function Args(inner)
    local args, depth, start = {}, 0, 1
    for i = 1, #inner do
        local c = inner:sub(i, i)
        if c == "(" then
            depth = depth + 1
        elseif c == ")" then
            depth = depth - 1
        elseif c == "," and depth == 0 then
            args[#args + 1] = inner:sub(start, i - 1)
            start = i + 1
        end
    end
    args[#args + 1] = inner:sub(start)
    return args
end

local function Trim(text)
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

function S.Gates(text)
    local gates = {}
    local rest = type(text) == "string" and text:lower() or ""
    while #gates < S.MAX_GATES do
        local name, body = rest:match("^%s*(%a+)%s*(%b())%s*$")
        if not (name and HOLDS[name]) then break end
        local args = Args(body:sub(2, -2))
        if #args ~= 3 then break end
        gates[#gates + 1] = { op = name, left = Trim(args[1]), right = Trim(args[2]) }
        rest = args[3]
    end
    return gates, rest
end

function S.Result(name, sources, cost)
    if type(sources) ~= "table" or type(name) ~= "string" then return nil end
    local gates, rest = S.Gates(rawget(sources, name))
    rest = Trim(rest)
    if #gates == 0 or rest == "" then return nil end
    if cost == nil then return rest end
    local amount = Amount(cost)
    return amount and (Expand(rest, sources, amount, 1)) or nil
end

function S.Tail(name, sources, cost)
    if type(sources) ~= "table" or type(name) ~= "string" then return nil end
    local text = rawget(sources, name)
    if type(text) ~= "string" then return nil end
    local gates, rest = S.Gates(text)
    rest = Trim(#gates > 0 and rest or text:lower())
    if rest == "" then return nil end
    if cost == nil then return rest end
    local amount = Amount(cost)
    return amount and (Expand(rest, sources, amount, 1)) or nil
end

-- TSM gives no value below zero, so the shortfall is read from the negated expression.
function S.Below(name, sources, itemID, value, cost)
    if type(value) ~= "function" then return nil end
    local text = S.Tail(name, sources, cost)
    if not text then return nil end
    local v = Num(value(("0 - (%s)"):format(text), itemID))
    if v and v > 0 then return v end
    if Num(value(("(%s) + 1"):format(text), itemID)) == 1 then return 0 end
    return nil
end

local function Side(expression, itemID, value, sources, amount, known)
    if type(known) == "table" and Num(known[expression]) then return known[expression] end
    local text = expression
    if amount then text = Expand(expression, sources, amount, 1) end
    if not text then return nil end
    local scaled = Num(value(("(%s) * %d"):format(text, SCALE), itemID))
    return scaled and scaled / SCALE or nil
end

-- A side TSM gives no value for is zero or invalid; either way TSM's own check fails there.
function S.Failed(name, sources, itemID, value, cost, known)
    if type(sources) ~= "table" or type(name) ~= "string" or type(value) ~= "function" then return nil end
    local amount = cost ~= nil and Amount(cost) or nil
    if cost ~= nil and not amount then return nil end
    for _, gate in ipairs(S.Gates(rawget(sources, name))) do
        local left = Side(gate.left, itemID, value, sources, amount, known)
        local right = Side(gate.right, itemID, value, sources, amount, known)
        if not left then return { expression = gate.left, op = gate.op, value = 0, needs = right } end
        if not right then return nil end
        if not HOLDS[gate.op](left, right) then return { expression = gate.left, op = gate.op, value = left, needs = right } end
    end
    return nil
end
