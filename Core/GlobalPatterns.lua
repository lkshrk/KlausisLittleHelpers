local _, ns = ...

local GP = {}
ns.GlobalPatterns = GP

local DEFAULT_FLOAT = "[%d%.]+"

local function split(body, sep)
    local alts = {}
    for alt in (body .. sep):gmatch("(.-)" .. sep) do alts[#alts + 1] = alt end
    return alts
end

local function escape(text)
    return (text:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
end

local function capture(captures, letter)
    if type(captures) == "table" then return captures[letter] or (letter == "f" and DEFAULT_FLOAT) or "(.-)" end
    if letter == "f" then return DEFAULT_FLOAT end
    return captures
end

function GP.Patterns(template, captures)
    captures = captures or "(.-)"
    local out = { "" }
    local function add(alts)
        local grown = {}
        for _, p in ipairs(out) do
            for _, a in ipairs(alts) do grown[#grown + 1] = p .. a end
        end
        out = grown
    end
    local i = 1
    while i <= #template do
        local _, stop, body = template:find("^|4([^;]*);", i)
        local _, stop1, one, many = template:find("^|1([^;]*);([^;]*);", i)
        local _, stopArg = template:find("^%%%d*%$?[sd]", i)
        local _, stopFloat = template:find("^%%%.?%d*f", i)
        if stop then
            local alts = split(body, ":")
            for k, alt in ipairs(alts) do alts[k] = escape(alt) end
            add(alts)
            i = stop + 1
        elseif stop1 then
            add({ escape(one), escape(many) })
            i = stop1 + 1
        elseif stopArg then
            add({ capture(captures, template:sub(stopArg, stopArg)) })
            i = stopArg + 1
        elseif stopFloat then
            add({ capture(captures, "f") })
            i = stopFloat + 1
        elseif template:sub(i, i + 1) == "%%" then
            add({ "%%" })
            i = i + 2
        else
            add({ escape(template:sub(i, i)) })
            i = i + 1
        end
    end
    return out
end

local function ArgRanks(template, captures)
    local args, n, positional = {}, 0, false
    for index, dollar, letter in template:gsub("%%%%", ""):gmatch("%%(%d*)(%$?)%.?%d*([sdf])") do
        n = n + 1
        if capture(captures, letter):find("(", 1, true) then
            args[#args + 1] = dollar == "$" and tonumber(index) or n
            positional = positional or dollar == "$"
        end
    end
    if not positional then return nil end
    local sorted, ranks = {}, {}
    for i = 1, #args do sorted[i] = i end
    table.sort(sorted, function(a, b)
        if args[a] ~= args[b] then return args[a] < args[b] end
        return a < b
    end)
    for rank, i in ipairs(sorted) do ranks[i] = rank end
    return ranks
end

function GP.Match(text, template, captures)
    if type(text) ~= "string" or type(template) ~= "string" or template == "" then return end
    captures = captures or "(.-)"
    for _, p in ipairs(GP.Patterns(template, captures)) do
        local found = { text:match("^" .. p .. "$") }
        if found[1] ~= nil then
            local ranks = ArgRanks(template, captures)
            if not ranks or #ranks ~= #found then return unpack(found) end
            local ordered = {}
            for i, value in ipairs(found) do ordered[ranks[i]] = value end
            return unpack(ordered, 1, #found)
        end
    end
end
