local _, ns = ...

local KEY = "RepFinder"

local R = ns.RepFinder or {}
ns.RepFinder = R

function R.Render()
    local win = R.window
    if not win then return end
    R.ForgetVendorLocations()
    win.stale = false
    R.outdated = false
    local good, model = pcall(R.BuildModel)
    if not good then
        R.view.faction = nil
        win:Render({ notice = ("Rep Finder: couldn't read Questie (%s)."):format(R.ShortError(model)) })
        local handler = _G.geterrorhandler
        if handler then handler()(model) end
    else
        R.Reconcile(model)
        win:Render(model)
    end
    if ns.Hub then ns.Hub.Refresh() end
end

function R.Redraw()
    local win = R.window
    if not win then return end
    if not win.model then return R.Render() end
    R.Reconcile(win.model)
    win:Render(win.model)
end

local waiting

function R.ShowPage(target)
    local win = R.window
    local current = win and win.open and not win.stale and win.model and win.model.loading == false
    if not (win and win.open) then R.SelectionOpened() end
    if win then win.open = true end
    if not current then R.Retime() end
    if R.connected and not R.index and not waiting then
        waiting = true
        R.StartIndex(function()
            waiting = false
            if R.window:IsShown() then R.Render() else R.QueueRefresh() end
        end)
        if not R.building then waiting = false end
    end
    if type(target) == "table" and target.faction then R.OpenFaction(target.faction) end
    if current then R.Redraw() else R.Render() end
end

function R.Toggle()
    if ns.Hub then ns.Hub.Toggle("reputation") end
end

local MOST_LISTED = 2

local function HeldItemLines(model, lines)
    local found, seen = {}, {}
    for _, fm in ipairs(model.factions or {}) do
        local faction = ns.Plain.Text(fm.faction and fm.faction.name)
        for id, rec in pairs(fm.recs or {}) do
            local item = rec.startItem
            if item and not seen[id] and rec.canStart and not rec.inProgress and (ns.Plain.Number(item.have) or 0) > 0 then
                seen[id] = true
                found[#found + 1] = { id = id, text = ns.Plain.Text(item.name) or "Quest item", iconFile = item.icon,
                    detail = "Starts " .. tostring(rec.name) .. (faction and (" (" .. faction .. ")") or ""),
                    section = "reputation", target = { faction = fm.faction.id } }
            end
        end
    end
    table.sort(found, function(a, b)
        if a.text ~= b.text then return a.text < b.text end
        return a.id < b.id
    end)
    for _, line in ipairs(found) do
        line.id = nil
        lines[#lines + 1] = line
    end
end

local function HubToday()
    local model = R.CurrentModel()
    if not model then return end
    local lines = {}
    local available = ns.Plain.Number(model.available)
    if available and available > 0 then
        local listed = {}
        for _, fm in ipairs(model.factions or {}) do
            local n, name = ns.Plain.Number(fm.available), ns.Plain.Text(fm.faction and fm.faction.name)
            if n and n > 0 and name then listed[#listed + 1] = { name = name, n = n } end
        end
        table.sort(listed, function(a, b)
            if a.n ~= b.n then return a.n > b.n end
            return a.name < b.name
        end)
        local parts = {}
        for i = 1, math.min(#listed, MOST_LISTED) do parts[i] = listed[i].name .. " (" .. listed[i].n .. ")" end
        lines[1] = {
            text = "Reputation quests", detail = #parts > 0 and "Most: " .. table.concat(parts, ", ") or nil,
            value = tostring(available), icon = "hubReputation", section = "reputation",
        }
    end
    HeldItemLines(model, lines)
    if lines[1] then return lines end
end

local LOADING = "Loading quests"

local function HubState()
    local model = R.CurrentModel()
    if not model then return "Open Reputation to count quests" end
    if model.indexing then return LOADING end
    local available = model and model.available
    if type(available) == "number" and available > 0 then return available .. " to pick up" end
end

function R.HubCell()
    local cached = R.CurrentModel()
    local model = R.RealModel(cached)
    local available = model and ns.Plain.Number(model.available)
    if not available then
        if cached and cached.indexing then
            return { title = "To pick up", value = "-", valueColor = "grey", detail = LOADING, section = "reputation" }
        end
        return { title = "To pick up", value = "-", valueColor = "grey", detail = "Open Reputation", detail2 = "to count them", section = "reputation" }
    end
    local factions, starred = 0, 0
    for _, fm in ipairs(model.factions or {}) do
        local n = ns.Plain.Number(fm.available)
        if n and n > 0 then factions = factions + 1 end
    end
    for _, id in ipairs(R.Favourites()) do
        if model.byId and model.byId[id] then starred = starred + 1 end
    end
    local format = ns.UI.FormatNumber
    return {
        title = "To pick up", section = "reputation",
        value = available == 1 and "1 quest" or format(available) .. " quests",
        detail = factions == 1 and "in 1 faction" or "in " .. format(factions) .. " factions",
        detail2 = starred > 0 and starred .. " starred" or nil,
    }
end

ns.RegisterFeature({
    key = KEY,
    title = "Rep Finder",
    pageTitle = "Reputation", pageOrder = 2, uses = { "Guidance" },
    description = "Lists the reputation quests you can still do for the WoW Forever, Classic, battleground and Merchant's Favor factions, with what each one needs, marks their NPCs on the map and shows each faction's rewards.",
    help = "Open with /klh rep, a key binding or the Reputation page of Klausi's Little Helpers (/klh). Click a faction to see its quests, and a quest to see what it needs. The map pin marks its NPC; the pin above the list marks the NPCs of every quest you can pick up.",
    launcher = { text = "Rep Finder", onClick = function() R.Toggle() end },
    optional = { "Questie", "BtWQuests" },
    optionalReason = { Questie = "the quest lists", BtWQuests = "quest chain names" },
    alwaysOn = true,
    hub = { section = R.HubSection, today = HubToday, progress = R.HubCell, helper = { state = HubState } },
    defaults = { hideFinished = false, collapsed = { repeatable = true, later = true } },
    commands = { "rep" },
    enable = function()
        R.SessionStart()
        ns.RegisterSlashCommand("rep", function() R.Toggle() end)
        local notice = R.Connect(_G.QuestieLoader)
        R.notice = notice
        R.connected = not notice
        R.WatchEvents()
        R.WatchChainNames()
        R.RegisterRoutes()
    end,
    onReset = function()
        R.SessionStart()
        if R.window and R.window:IsShown() then R.Render() end
    end,
})
