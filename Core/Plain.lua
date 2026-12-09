local _, ns = ...

local P = {}
ns.Plain = P

function P.IsSecret(value)
    local isSecret = _G.issecretvalue
    return isSecret ~= nil and isSecret(value) and true or false
end

function P.Value(value)
    if P.IsSecret(value) then return nil end
    return value
end

function P.Number(value)
    if P.IsSecret(value) or type(value) ~= "number" then return nil end
    return value
end

function P.Text(value)
    if P.IsSecret(value) or type(value) ~= "string" then return nil end
    return value
end

function P.Flag(value)
    return not P.IsSecret(value) and value == true
end
