local _, ns = ...

local Numbers = {}
ns.Numbers = Numbers

local function Separator(name, fallback)
    local s = rawget(_G, name)
    return type(s) == "string" and s ~= "" and s or fallback
end

local function Finite(n)
    return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function Group(digits)
    local head = #digits % 3
    local parts = { head > 0 and digits:sub(1, head) or nil }
    for i = head + 1, #digits, 3 do parts[#parts + 1] = digits:sub(i, i + 2) end
    return table.concat(parts, Separator("LARGE_NUMBER_SEPERATOR", ","))
end

function Numbers.Format(n)
    if not Finite(n) then return tostring(n) end
    local whole = math.floor(math.abs(n) + 0.5)
    return (n < 0 and whole > 0 and "-" or "") .. Group(("%.0f"):format(whole))
end

function Numbers.DecimalSeparator()
    return Separator("DECIMAL_SEPERATOR", ".")
end

function Numbers.Decimal(n, places)
    if not Finite(n) then return tostring(n) end
    local text = ("%." .. (places or 1) .. "f"):format(math.abs(n))
    local whole, frac = text:match("^(%d+)%.?(%d*)$")
    local out = (n < 0 and text:find("[1-9]") and "-" or "") .. Group(whole)
    if frac ~= "" then out = out .. Numbers.DecimalSeparator() .. frac end
    return out
end

function Numbers.Plural(n, one, many)
    if n == 1 then return one end
    return (many:gsub("%%d", "%%s")):format(Numbers.Format(n))
end
