local _, ns = ...

ns.CraftDemand = ns.CraftDemand or {}
local D = ns.CraftDemand
local C = {}
D.Cooldown = C

C.DAY, C.HOUR = 86400, 3600

local function Seconds(recipe)
    local s = type(recipe) == "table" and recipe[7]
    return type(s) == "number" and s >= C.HOUR and s or nil
end

function C.Of(recipes, priced)
    local any = false
    for _, recipe in ipairs(type(recipes) == "table" and recipes or {}) do any = any or Seconds(recipe) ~= nil end
    if not any then return nil end
    local best, least, shortest
    for _, recipe in ipairs(recipes) do
        local s, amount = Seconds(recipe), priced(recipe)
        if not s and amount then return nil end
        if s then
            if amount and (not least or amount < least) then best, least = recipe, amount end
            if not shortest or s < shortest[7] then shortest = recipe end
        end
    end
    local used = best or shortest
    return used[7], used[4]
end

function C.PerDay(profit, quantity, seconds)
    return math.max(1, math.floor(profit * quantity * C.DAY / seconds + 0.5))
end
