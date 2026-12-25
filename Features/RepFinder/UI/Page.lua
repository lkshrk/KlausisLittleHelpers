local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local function Then(fn)
    return function(...)
        fn(...)
        R.Redraw()
    end
end

local function OpenKeys()
    local keys = {}
    for key in pairs(R.view.expanded or {}) do keys[#keys + 1] = tostring(key) end
    table.sort(keys)
    return table.concat(keys, "\n")
end

local function Select(win, fn)
    return function(...)
        local before = OpenKeys()
        fn(...)
        local page, model = win.page, win.model
        local current = model and model.byId and model.byId[R.view.faction]
        if OpenKeys() == before and page:IsShown() and page.fm and page.fm == current then return page:Reselect(R.view) end
        R.Redraw()
    end
end

function R.UI.CreatePage(host, width, height)
    local win = CreateFrame("Frame", nil, host)
    win:SetAllPoints(host)
    win:SetSize(width, height)
    win.body = win
    local function CloseFilterMenu()
        if win.overview and UI.IsMenuOpen(win.overview.filter) then UI.CloseMenus() end
    end
    local function Closed()
        return not ns.Hub.IsShown() or ns.Hub.Current() ~= R.HubSection.id
    end
    local function Close()
        win.open = false
        R.SelectionClosed()
    end
    win:SetScript("OnHide", function()
        win.stale = true
        CloseFilterMenu()
        if not win.open then return end
        if Closed() then return Close() end
        -- An ancestor hide or another section's build hides the host; only a later switch makes it a close.
        C_Timer.After(0, function()
            if win.open and not win:IsShown() and Closed() then Close() end
        end)
    end)
    local function Step(delta) if win.model then R.StepFaction(win.model, delta) end end
    local function StepName(delta)
        local id = win.model and R.StepTarget(win.model, delta)
        local fm = id and win.model.byId and win.model.byId[id]
        return fm and fm.faction.name
    end
    win.overview = R.UI.Overview(win.body, {
        onStep = Then(Step), stepName = StepName,
        onHome = Then(function() R.ShowOverview() end),
        onOpen = Then(function(id) R.OpenFaction(id) end),
        onHideFinished = Then(function() R.ToggleHideFinished() end),
        onStar = Then(function(id) R.ToggleFavourite(id) end),
        onFilter = Then(function(value) R.SetOverviewFilter(value) end),
        onKindToggle = Then(function(key) R.SetKindCollapsed(key, not R.IsKindCollapsed(key)) end),
        onSearch = function(text)
            R.SetSearch(text)
            if win.model and win.overview:IsShown() then win.overview:Update(win.model, R.Settings(), R.OverviewOptions()) end
        end,
    })
    win.page = R.UI.FactionPage(win.body, {
        onStar = Then(function(id) R.ToggleFavourite(id) end),
        onStep = Then(Step), stepName = StepName,
        onHome = Then(function() R.ShowOverview() end),
        onCollapse = Then(function(key, on) R.SetCollapsed(key, on) end),
        onSelect = Select(win, function(rec) R.SelectRow(R.view.faction, rec, win.model and win.model.byId[R.view.faction]) end),
        onSelectStep = Select(win, function(rec) R.SelectStep(R.view.faction, rec.id) end),
        onChain = Then(function(rec) R.ToggleChain(R.view.faction, rec, win.model and win.model.byId[R.view.faction]) end),
        onMarkAll = function(fm) R.MarkAll(fm, R.RefreshMarks) end,
        onMap = Then(function(rec) R.ShowOnMap(rec) end),
        onPrereqMap = Then(function(req) R.ShowPrereqOnMap(req) end),
        onRewardQuest = Then(function(info, action)
            if action == "quest" then R.SelectQuest(R.view.faction, info.quest) else R.ShowRewardQuestOnMap(info) end
        end),
    })
    win.page:Hide()

    function win:Render(model)
        self.model = model
        local fm = R.view.faction and model.byId and model.byId[R.view.faction]
        if fm then
            CloseFilterMenu()
            self.overview:Hide()
            self.page:Show()
            self.page:Update(fm, R.view)
        else
            self.page:Hide()
            self.overview:Show()
            self.overview:Update(model, R.Settings(), R.OverviewOptions())
        end
    end

    return win
end

function R.HubCount()
    local model = R.CurrentModel()
    local n = model and model.available
    if type(n) == "number" and n > 0 then return ns.Numbers.Format(n) end
end

function R.RefreshActions()
    local page = R.window and R.window.page
    if page and page:IsShown() and page.fm then page.actions:Refresh(page.fm) end
end

R.HubSection = {
    id = "reputation", group = "quests", order = 20, title = "Reputation", icon = "hubReputation",
    build = function(h, w, ht)
        R.window = R.UI.CreatePage(h, w, ht)
        return R.window
    end,
    show = function(_, target) R.ShowPage(target) end,
    count = R.HubCount,
    refresh = function() R.RefreshActions() end,
}
