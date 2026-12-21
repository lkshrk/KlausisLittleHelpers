local _, ns = ...

local D = ns.CraftDemand
local L = D.Logic
local F = D.Format
local View = {}
D.View = View

View.MINE_LABEL, View.ALL_LABEL = "My professions", "All professions"
View.LEARNED = {
    { key = D.ALL, text = "All recipes", short = "All" },
    { key = "learned", text = "Learned" },
    { key = "unlearned", text = "Not learned" },
}
View.PROFILES = {}
for i, entry in ipairs(L.SORTS) do View.PROFILES[i] = { key = entry.key, text = entry.label } end
View.SECTIONS = { pass = "Pass", fail = "Fails a gate", loss = "No profit", nodata = "No data" }

local PASS = L.TIER.PASS
local VALUES = {
    profession = function(r) return D.Catalog.ProfessionName(r.profession) end,
    rate = function(_, e) return e.saleRate end,
    sold = function(_, e) return e.soldPerDay end,
    profit = function(_, e) return L.Signed(e) end,
    gold = function(_, e) return e.tier == PASS and e.gold or e.potential end,
}
local counted, ordered = {}, {}
local FOLDED = {}

function View.Filter()
    local choice = D.Profession()
    if choice == D.MINE then
        local mine = D.Catalog.Mine()
        if mine then return choice, mine, View.MINE_LABEL end
        return D.ALL, nil, View.ALL_LABEL
    end
    if choice == D.ALL then return choice, nil, View.ALL_LABEL end
    return choice, { [choice] = true }, D.Catalog.ProfessionName(choice)
end

function View.Choices()
    local out = {
        { key = D.MINE, text = View.MINE_LABEL, button = View.MINE_LABEL, disabled = D.Catalog.Mine() == nil },
        { key = D.ALL, text = View.ALL_LABEL, button = View.ALL_LABEL },
        { divider = true },
    }
    for _, p in ipairs(D.Catalog.Professions()) do out[#out + 1] = { key = p.id, text = p.name, button = p.name } end
    return out
end

local function Keeps(set, learned, r, e)
    return (not set or set[r.profession]) and (learned == D.ALL or (learned == "learned") == e.learned)
end

function View.Words(text)
    local words = {}
    for word in (type(text) == "string" and text or ""):lower():gmatch("%S+") do words[#words + 1] = word end
    return words
end

function View.Named(name, words)
    name = type(name) == "string" and name:lower() or ""
    for _, word in ipairs(words) do
        if not name:find(word, 1, true) then return false end
    end
    return true
end

local function Counts(info, set, learned)
    local matched, passed = 0, 0
    for i = 1, info.done do
        local r = info.rows[i]
        local e = info.evals[r]
        if Keeps(set, learned, r, e) then
            matched = matched + 1
            if e.tier == PASS then passed = passed + 1 end
        end
    end
    return matched, passed
end

local function Shown(failed, key, v, text)
    if not v then return { text = F.NONE, color = "grey" } end
    return { text = text(v), color = failed == key and "warn" or nil }
end

function View.Cells(e)
    local failed = e.fail and e.fail.key
    local cells = {
        rate = Shown(failed, "saleRate", e.saleRate, F.Percent),
        sold = Shown(failed, "soldPerDay", e.soldPerDay, F.Count),
        profit = Shown(failed, "profit", e.profit, F.Money),
        gold = Shown(nil, "gold", e.tier == PASS and e.gold or nil, F.Money),
    }
    if e.tier ~= PASS and e.potential then cells.gold = { text = F.Money(e.potential), color = "grey" } end
    if e.loss then
        cells.profit = { text = F.Money(L.Signed(e)), color = "red" }
    elseif L.Section(e) == "loss" then
        cells.profit = { text = "none", color = "red" }
    end
    return cells
end

function View.Row(entry, e)
    return { item = entry.item, name = entry.name, quality = entry.quality, cooldown = entry.cooldown and true or false,
        cd = entry.cooldown and { spell = entry.spell, seconds = entry.cooldown, others = D.Catalog.Sharing(entry) } or nil,
        profession = D.Catalog.ProfessionName(entry.profession) or "Profession", learned = e.learned == true,
        teach = not e.learned and entry.teach or nil, cells = View.Cells(e) }
end

local function Single(set)
    local n = 0
    for _ in pairs(set or {}) do n = n + 1 end
    return n == 1
end

local function SetKey(set)
    if not set then return "*" end
    local keys = {}
    for id in pairs(set) do keys[#keys + 1] = tostring(id) end
    table.sort(keys)
    return table.concat(keys, ",")
end

local function Ordered(m, info, set, learned, words)
    local key = { info, info.done, info.flags, SetKey(set), learned, m.order.key, m.order.dir, table.concat(words, " ") }
    local same = ordered.key ~= nil
    for i = 1, #key do
        if not same or ordered.key[i] ~= key[i] then same = false break end
    end
    if same then return ordered.lists end
    local lists, order = {}, { value = VALUES[m.order.key], desc = m.order.dir == "desc" }
    for _, r in ipairs(L.Ordered(info, function(r, e) return Keeps(set, learned, r, e) and View.Named(r.name, words) end, order)) do
        local e = info.evals[r]
        local section = L.Section(e)
        lists[section] = lists[section] or {}
        lists[section][#lists[section] + 1] = { kind = "row", entry = r, e = e }
    end
    ordered = { key = key, lists = lists }
    return lists
end

local function Sections(m, info, set, learned)
    local words = View.Words(m.search)
    local searching = #words > 0
    local lists = Ordered(m, info, set, learned, words)
    for _, key in ipairs(L.SECTIONS) do
        local list = lists[key]
        if list then
            local collapsed = not searching and D.Collapsed(key)
            local section = { key = key, title = View.SECTIONS[key], count = #list, collapsed = collapsed, locked = searching,
                rows = collapsed and FOLDED or list }
            m.found = m.found + #list
            m.listed = m.listed + #section.rows
            m.sections[#m.sections + 1] = section
        end
    end
end

function View.Model()
    local sort = D.Sort()
    local choice, set, label = View.Filter()
    local learned = D.Learned()
    local key, dir = D.Order()
    local single = Single(set)
    if single and key == "profession" then key, dir = D.ORDER, D.ORDERS[D.ORDER] end
    local m = { sort = sort, profile = L.Profile(sort), choice = choice, label = label, learned = learned, single = single,
        order = { key = key, dir = dir }, search = D.Search(), found = 0, sections = {}, matched = 0, passed = 0, listed = 0, done = 0, total = 0 }
    if not D.Tsm.Available() then
        m.state = "notsm"
        return m
    end
    local info = D.Scan.Info(sort)
    if not info then
        m.state = "idle"
        return m
    end
    if info.setup then
        m.state, m.missing = "setup", info.setup
        return m
    end
    m.state = info.complete and "ready" or "scanning"
    m.done, m.total = info.done, info.total
    m.matched, m.passed = Counts(info, set, learned)
    if info.complete and info.at then m.at, m.outdated = info.at, D.Scan.Outdated(sort) end
    Sections(m, info, set, learned)
    return m
end

function View.Passed()
    local sort = D.Sort()
    local info = D.Scan.Info(sort)
    if not info or info.setup or not info.complete or info.failed then return nil end
    local choice, set = View.Filter()
    local learned = D.Learned()
    if counted.info ~= info or counted.flags ~= info.flags or counted.choice ~= choice or counted.learned ~= learned then
        local _, passed = Counts(info, set, learned)
        counted = { info = info, flags = info.flags, choice = choice, learned = learned, passed = passed }
    end
    return counted.passed
end

function View.Count()
    local passed = View.Passed()
    if passed then return ns.Numbers.Format(passed), "green" end
end

function View.State()
    local passed = View.Passed()
    if passed then return ns.UI.Plural(passed, "1 recipe passes", "%d recipes pass") end
    return "Open Crafting to evaluate recipes"
end
