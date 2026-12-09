local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local LIMIT, LABEL_H = 12, 14
local NO_MODEL, LOADING = "Open Reputation to list factions here.", "Loading factions..."
local STAR_HINT, MOST, NEXT = "Star a faction to keep it here.", "Most to pick up", "Closest to the next standing:"

local function Num(v) return ns.Plain.Number(v) end

local function Available(fm) return Num(fm.available) or 0 end

local function Name(fm) return ns.Plain.Text(fm.faction and fm.faction.name) or "" end

local function Ratio(fm)
    local st = fm.standing
    local cur, max = st and Num(st.cur), st and Num(st.max)
    if cur and max and max > 0 then return cur / max end
    return 0
end

local function MostFirst(a, b)
    local x, y = Available(a), Available(b)
    if x ~= y then return x > y end
    return Name(a) < Name(b)
end

local function ClosestFirst(a, b)
    local x, y = Ratio(a), Ratio(b)
    if x ~= y then return x > y end
    return Name(a) < Name(b)
end

local function Candidate(fm)
    return fm.discovered ~= false and not fm.exalted and not fm.currency and not (fm.standing and fm.standing.capped)
end

function R.HubFactions(limit)
    local model = R.RealModel(R.CurrentModel())
    if not model then return nil end
    local starred, others, closest = {}, {}, {}
    local isStarred = {}
    for _, id in ipairs(R.Favourites()) do
        local fm = model.byId and model.byId[id]
        if fm and not isStarred[id] then
            isStarred[id] = true
            starred[#starred + 1] = fm
        end
    end
    local pool = {}
    for _, fm in ipairs(model.factions or {}) do
        local id = fm.faction and fm.faction.id
        if not isStarred[id] then
            pool[#pool + 1] = fm
            if Available(fm) > 0 then others[#others + 1] = fm end
        end
    end
    table.sort(others, MostFirst)
    local cap = Num(limit) or 0
    for i = #others, cap + 1, -1 do others[i] = nil end
    local shown = {}
    for _, fm in ipairs(others) do shown[fm] = true end
    for _, fm in ipairs(pool) do
        if Candidate(fm) and not shown[fm] then closest[#closest + 1] = fm end
    end
    table.sort(closest, ClosestFirst)
    for i = #closest, cap + 1, -1 do closest[i] = nil end
    return { starred = starred, others = others, closest = closest }
end

local function Label(panel, key)
    local labels = panel.factionLabels
    if not labels then
        labels = {}
        panel.factionLabels = labels
    end
    local f = labels[key]
    if not f then
        f = CreateFrame("Frame", nil, panel:Body())
        f:SetHeight(LABEL_H)
        f.stackX = UI.Layout.LABEL_X - UI.Grid.INSET
        f.text = UI.Style.Text(f, "small", "grey")
        f.text:SetWordWrap(false)
        f.text:SetJustifyH("LEFT")
        f.text:SetPoint("LEFT", f, "LEFT", 0, 0)
        f.text:SetPoint("RIGHT", f, "RIGHT", 0, 0)
        labels[key] = f
    end
    return f
end

local function PooledRow(panel, i)
    panel.factionPool = panel.factionPool or {}
    local row = panel.factionPool[i]
    if not row then
        row = R.UI.FactionRow(panel:Body(), {
            onOpen = function(id) ns.Hub.Open("reputation", { faction = id }) end,
            onStar = function(id)
                R.ToggleFavourite(id)
                ns.Hub.Refresh()
            end,
        })
        panel.factionPool[i] = row
    end
    return row
end

local function Room(panel, frames, label)
    local gap = UI.Layout.ROW_GAP
    local used = -gap
    for _, f in ipairs(frames) do used = used + gap + f:GetHeight() end
    if label > 0 then used = used + gap + label end
    return math.max(0, math.floor((panel:BodyHeight() - used) / (gap + R.UI.FACTION_ROW_H)))
end

function R.UI.FillHubFactions(panel)
    local data = R.HubFactions(LIMIT)
    if not data then
        local model = R.CurrentModel()
        panel:SetCount(nil)
        panel:Stack({})
        panel:SetEmpty({ heading = model and model.indexing and LOADING or NO_MODEL })
        return
    end
    panel:SetEmpty(nil)
    panel:SetCount(#data.starred .. " starred")
    local frames, n = {}, 0
    local function Row(fm, starred)
        n = n + 1
        local row = PooledRow(panel, n)
        row:Update(fm, starred)
        frames[#frames + 1] = row
    end
    local function Group(key, text)
        local label = Label(panel, key)
        label.text:SetText(text)
        frames[#frames + 1] = label
    end
    for _, fm in ipairs(data.starred) do Row(fm, true) end
    local closest = data.closest
    local combined = #data.others == 0 and #data.starred == 0 and #closest > 0
    if #data.starred == 0 then Group("hint", combined and (STAR_HINT .. " " .. NEXT) or STAR_HINT) end
    if #data.others > 0 then Group("most", MOST) end
    for _, fm in ipairs(data.others) do Row(fm, false) end
    local fit = Room(panel, frames, combined and 0 or LABEL_H)
    if fit > 0 and #closest > 0 then
        if not combined then Group("next", NEXT) end
        for i = 1, math.min(fit, #closest) do Row(closest[i], false) end
    end
    panel:Stack(frames)
end
