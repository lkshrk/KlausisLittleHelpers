local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local HEIGHT, TITLE_HEIGHT = 496, 26

local function Then(fn)
    return function(...)
        fn(...)
        R.Redraw()
    end
end

function R.UI.CreateWindow()
    local win
    win = UI.Window({
        name = "KLHRepFinderWindow", title = "Rep Finder", settingsKey = "RepFinder",
        width = R.UI.Layout.WIDTH, height = HEIGHT, titleHeight = TITLE_HEIGHT,
    })
    local function CloseFilterMenu()
        if win.overview and UI.IsMenuOpen(win.overview.filter) then UI.CloseMenus() end
    end
    win:HookScript("OnHide", function()
        CloseFilterMenu()
        R.SelectionClosed()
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
        onStep = Then(Step), stepName = StepName,
        onHome = Then(function() R.ShowOverview() end),
        onCollapse = Then(function(key, on) R.SetCollapsed(key, on) end),
        onSelect = Then(function(rec) R.SelectRow(R.view.faction, rec, win.model and win.model.byId[R.view.faction]) end),
        onSelectStep = Then(function(rec) R.SelectStep(R.view.faction, rec.id) end),
        onChain = Then(function(rec) R.ToggleChain(R.view.faction, rec, win.model and win.model.byId[R.view.faction]) end),
        onMarkAll = Then(function(fm) R.MarkAll(fm, R.Redraw) end),
        onMap = Then(function(rec) R.ShowOnMap(rec) end),
        onPrereqMap = Then(function(req) R.ShowPrereqOnMap(req) end),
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
