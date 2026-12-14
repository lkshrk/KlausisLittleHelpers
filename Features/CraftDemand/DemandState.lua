local _, ns = ...

local D = ns.CraftDemand
local L = D.Logic

D.KEY = "CraftDemand"
D.DEFAULTS = { profile = "regular", tooltips = true }
D.MINE, D.ALL = "mine", "all"

local function Char()
    return ns.CharData("craftDemand")
end

function D.Sort()
    local sort = Char().sort
    if not L.IsSort(sort) then sort = ns.GetSettings(D.KEY).profile end
    return L.IsSort(sort) and sort or D.DEFAULTS.profile
end

function D.SetSort(sort)
    if L.IsSort(sort) then Char().sort = sort end
end

function D.Collapsed(key)
    local char = Char()
    local own = type(char.collapsed) == "table" and char.collapsed or {}
    if type(own[key]) == "boolean" then return own[key] end
    if key ~= "fail" then return key ~= "pass" end
    local legacy = char.passOnly
    if type(legacy) ~= "boolean" then legacy = ns.GetSettings(D.KEY).passOnly end
    return legacy ~= false
end

function D.SetCollapsed(key, on)
    local char = Char()
    if type(char.collapsed) ~= "table" then char.collapsed = {} end
    char.collapsed[key] = on == true
end

D.ORDERS = { profession = "asc", rate = "desc", sold = "desc", profit = "desc", gold = "desc" }
D.ORDER = "gold"

function D.Order()
    local own = Char().order
    local key = type(own) == "table" and own.key
    if type(key) ~= "string" or not D.ORDERS[key] then return D.ORDER, D.ORDERS[D.ORDER] end
    local dir = own.dir
    return key, (dir == "asc" or dir == "desc") and dir or D.ORDERS[key]
end

function D.SetOrder(key)
    if not D.ORDERS[key] then return end
    local now, dir = D.Order()
    local to = D.ORDERS[key]
    if now == key then to = dir == "asc" and "desc" or "asc" end
    Char().order = { key = key, dir = to }
end

local search = ""

function D.Search()
    return search
end

function D.SetSearch(text)
    text = type(text) == "string" and text:match("^%s*(.-)%s*$") or ""
    if text == search then return false end
    search = text
    return true
end

function D.Tooltips()
    return ns.GetSettings(D.KEY).tooltips ~= false
end

function D.Profession()
    local own = Char().profession
    if own == D.ALL or own == D.MINE or (type(own) == "number" and D.Catalog.ProfessionName(own)) then return own end
    return D.MINE
end

function D.SetProfession(choice)
    Char().profession = choice
end

function D.Learned()
    local own = Char().learned
    return (own == "learned" or own == "unlearned") and own or D.ALL
end

function D.SetLearned(choice)
    Char().learned = choice
end

function D.Forget(field)
    Char()[field] = nil
end
