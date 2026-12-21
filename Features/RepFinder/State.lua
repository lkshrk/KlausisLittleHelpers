local _, ns = ...
local L = ns.RepFinderLogic

local R = ns.RepFinder or {}
ns.RepFinder = R

R.view = { faction = nil, selected = {}, expanded = {}, search = nil }
R.BUILD = "KLH_RepFinderBuild"

function R.CachedModel()
    return R.window and R.window.model or R.model
end

function R.CurrentModel()
    local model = R.CachedModel()
    if not model then return end
    if R.outdated and R.QueueRefresh then R.QueueRefresh() end
    return model
end

function R.Settings()
    return ns.GetSettings("RepFinder")
end

local generation = 0
local closed = false

local function ScheduleExpiry()
    generation = generation + 1
    local current = generation
    if not closed or not R.view.faction then return end
    C_Timer.After(300, function()
        if current ~= generation or not closed then return end
        R.ShowOverview()
        R.view.search = nil
    end)
end

function R.SessionStart()
    generation = generation + 1
    closed = false
    R.view.faction = nil
    R.view.search = nil
    R.view.trail = nil
    R.Settings().lastFaction = nil
end

function R.SelectionOpened()
    closed = false
    R.view.search = nil
    R.view.trail = nil
    generation = generation + 1
end

function R.SelectionClosed()
    closed = true
    ScheduleExpiry()
end

function R.OpenFaction(id)
    if R.view.faction ~= id then R.view.expanded = {} end
    R.view.faction = id
    R.Settings().lastFaction = id
end

function R.ShowOverview()
    R.view.expanded = {}
    R.view.trail = nil
    R.view.faction = nil
    R.Settings().lastFaction = nil
end

local function CharState()
    return ns.CharData("repFinder")
end

function R.Favourites()
    local data = CharState()
    if type(data.favourites) ~= "table" then data.favourites = {} end
    return data.favourites
end

function R.ToggleFavourite(id)
    local list = R.Favourites()
    for i, v in ipairs(list) do
        if v == id then
            table.remove(list, i)
            return
        end
    end
    list[#list + 1] = id
end

local function ValidFilter(value)
    for _, f in ipairs(L.OVERVIEW_FILTERS) do
        if f.key == value then return value end
    end
    return L.OVERVIEW_FILTERS[1].key
end

function R.OverviewFilter()
    return ValidFilter(CharState().filter)
end

function R.SetOverviewFilter(value)
    CharState().filter = ValidFilter(value)
end

local function KindCollapsed()
    local data = CharState()
    if type(data.kindCollapsed) ~= "table" then data.kindCollapsed = {} end
    return data.kindCollapsed
end

function R.IsKindCollapsed(key)
    return KindCollapsed()[key] == true
end

function R.SetKindCollapsed(key, on)
    KindCollapsed()[key] = on and true or nil
end

function R.Trim(text)
    return type(text) == "string" and text:match("^%s*(.-)%s*$") or ""
end

function R.SetSearch(text)
    local trimmed = R.Trim(text)
    R.view.search = trimmed ~= "" and trimmed or nil
end

function R.OverviewOptions()
    return {
        favourites = R.Favourites(),
        filter = R.OverviewFilter(),
        hideCompleted = R.Settings().hideFinished,
        search = R.view.search,
        collapsed = KindCollapsed(),
    }
end

local function Ids(order)
    local ids = {}
    for i, fm in ipairs(order) do ids[i] = fm.faction.id end
    return ids
end

local function IndexOf(ids, id)
    for i, v in ipairs(ids) do
        if v == id then return i end
    end
end

local function Remember(order)
    local id = R.view.faction
    if id and not R.view.search and IndexOf(Ids(order), id) then R.view.trail = { faction = id, ids = Ids(order) } end
end

local function WalkFrom(ids, id, delta, inOrder)
    local at = IndexOf(ids, id)
    if not at then return nil end
    for step = 1, #ids - 1 do
        local candidate = ids[(at - 1 + step * delta) % #ids + 1]
        if inOrder[candidate] then return candidate end
    end
end

local function Unfiltered(model)
    local opts = R.OverviewOptions()
    opts.filter, opts.hideCompleted, opts.collapsed = "all", false, {}
    return Ids(L.OverviewLayout(model.factions, opts).order)
end

local function StepTarget(model, delta)
    local order = L.OverviewLayout(model.factions, R.OverviewOptions()).order
    local count = #order
    if count == 0 then return nil, order end
    local id = R.view.faction
    local index = IndexOf(Ids(order), id)
    local target
    if index then
        target = order[(index - 1 + delta) % count + 1].faction.id
    elseif id then
        local inOrder = {}
        for _, v in ipairs(Ids(order)) do inOrder[v] = true end
        local trail = R.view.trail
        target = trail and trail.faction == id and WalkFrom(trail.ids, id, delta, inOrder)
            or WalkFrom(Unfiltered(model), id, delta, inOrder)
    end
    return target or (delta < 0 and order[count] or order[1]).faction.id, order
end

function R.StepTarget(model, delta)
    return (StepTarget(model, delta))
end

function R.StepFaction(model, delta)
    local target, order = StepTarget(model, delta)
    if not target then return end
    R.OpenFaction(target)
    Remember(order)
end

function R.ExpandKey(rec)
    return rec.entry and rec.entry.key or rec.id
end

local function EntryChain(rec)
    return rec.entry and rec.entry.chain or rec.chain or {}
end

function R.EntryOf(fm, id)
    local repId = fm.memberOf and fm.memberOf[id]
    return repId and R.Rec(fm, repId) or nil
end

local function OpenOnly(key)
    local set = R.view.expanded
    for k in pairs(set) do set[k] = nil end
    if key ~= nil then set[key] = true end
end

function R.SelectStep(factionId, questId)
    R.view.selected[factionId] = questId
end

local function FirstOpenStep(fm, rec)
    for _, step in ipairs(EntryChain(rec)) do
        if step.state ~= "done" and R.Rec(fm, step.id) then return step.id end
    end
    return rec.id
end

function R.ToggleChain(factionId, rec, fm)
    local key = R.ExpandKey(rec)
    if R.view.expanded[key] then
        OpenOnly(nil)
        R.view.selected[factionId] = rec.id
    else
        OpenOnly(key)
        R.view.selected[factionId] = FirstOpenStep(fm, rec)
    end
end

function R.SelectRow(factionId, rec, fm)
    if #EntryChain(rec) >= 2 then
        R.ToggleChain(factionId, rec, fm)
    else
        OpenOnly(nil)
        R.view.selected[factionId] = rec.id
    end
end

function R.SelectQuest(factionId, questId)
    OpenOnly(nil)
    R.view.selected[factionId] = questId
end

function R.ToggleHideFinished()
    local s = R.Settings()
    s.hideFinished = not s.hideFinished
end

local function Collapsed()
    local s = R.Settings()
    if type(s.collapsed) ~= "table" then s.collapsed = { repeatable = true, later = true } end
    return s.collapsed
end

function R.IsCollapsed(key)
    local v = Collapsed()[key]
    if v == nil then return key == "repeatable" or key == "later" or key == "shared" or tostring(key):find("^profession:") ~= nil end
    return v == true
end

function R.SetCollapsed(key, on)
    Collapsed()[key] = on and true or false
end

function R.Rec(fm, id)
    if not (fm and id) then return nil end
    return fm.recs and fm.recs[id] or fm.extra and fm.extra[id] or fm.completed and fm.completed[id] or nil
end

local function Migrate(set, keys, byHead)
    local moved = {}
    for id in pairs(set) do
        if not keys[id] then
            local head, start = nil, nil
            if type(id) == "string" then head, start = id:match("^(%d+)>(%d+)$") end
            local entry = head and keys[tonumber(head)]
            if byHead[id] then
                for _, key in ipairs(byHead[id]) do moved[key] = true end
            elseif entry and entry.members and entry.members[tonumber(start)] then
                moved[tonumber(head)] = true
            end
        end
    end
    for key in pairs(moved) do set[key] = true end
end

local function Prune(set, fm)
    local heads, byHead = {}, {}
    for _, rec in ipairs(fm.entries or {}) do
        local key = R.ExpandKey(rec)
        heads[key] = rec.entry or true
        local head = rec.entry and rec.entry.head
        if head and head ~= key then
            byHead[head] = byHead[head] or {}
            table.insert(byHead[head], key)
        end
    end
    for _, rec in ipairs(fm.completedRows or {}) do
        if #EntryChain(rec) >= 2 then heads[R.ExpandKey(rec)] = rec.entry or true end
    end
    Migrate(set, heads, byHead)
    local kept = {}
    for id in pairs(set) do
        local keep = heads[id] or (not fm.entries and R.Rec(fm, id))
        if keep then kept[#kept + 1] = id else set[id] = nil end
    end
    if #kept > 1 then
        local sel = R.EntryOf(fm, R.view.selected[fm.faction and fm.faction.id])
        local key = sel and R.ExpandKey(sel)
        if not set[key] then
            table.sort(kept, function(a, b) return tostring(a) < tostring(b) end)
            key = kept[1]
        end
        OpenOnly(key)
    end
end

local function OpenEntry(fm)
    local key = next(R.view.expanded)
    if key == nil or next(R.view.expanded, key) ~= nil then return nil end
    for _, rec in ipairs(fm.entries or {}) do
        if R.ExpandKey(rec) == key then return rec end
    end
    for _, rec in ipairs(fm.completedRows or {}) do
        if R.ExpandKey(rec) == key then return rec end
    end
end

function R.FirstQuest(fm)
    return L.FirstQuest(fm.groups or { zones = {}, repeatable = {}, later = {} })
        or (fm.completedRows and fm.completedRows[1] and fm.completedRows[1].id)
end

function R.Reconcile(model)
    if model.loading or model.notice or model.questsUnavailable then return end
    local view = R.view
    if view.faction == nil then
        local last = R.Settings().lastFaction
        if last and model.byId[last] then view.faction = last
        elseif last then R.Settings().lastFaction = nil end
    elseif not model.byId[view.faction] then
        R.ShowOverview()
    end
    local fm = view.faction and model.byId[view.faction]
    if not fm then return end
    Remember(L.OverviewLayout(model.factions, R.OverviewOptions()).order)
    Prune(view.expanded, fm)
    local id = view.faction
    if not R.Rec(fm, view.selected[id]) then
        local open = OpenEntry(fm)
        view.selected[id] = open and FirstOpenStep(fm, open) or R.FirstQuest(fm)
    end
    if next(view.expanded) == nil then
        local sel = view.selected[id]
        local rep = sel and R.EntryOf(fm, sel)
        if rep and rep.id ~= sel and #EntryChain(rep) >= 2 then OpenOnly(R.ExpandKey(rep)) end
    end
end
