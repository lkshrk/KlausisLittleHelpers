local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local WIDTH, HEIGHT, TITLE_HEIGHT = 800, 496, 26

local function Then(fn)
    return function(...)
        fn(...)
        R.Redraw()
    end
end

function R.UI.CreateWindow()
    local win
    local function Toast(text) win:Toast(text) end
    win = UI.Window({
        name = "KLHRepFinderWindow", title = "Rep Finder", settingsKey = "RepFinder",
        width = WIDTH, height = HEIGHT, titleHeight = TITLE_HEIGHT,
        onSettings = function() ns.OpenFeatureOptions("RepFinder") end,
    })
    win:HookScript("OnHide", function() R.SelectionClosed() end)
    local function Step(delta) if win.model then R.StepFaction(win.model, delta) end end
    win.overview = R.UI.Overview(win.body, {
        onStep = Then(Step),
        onHome = Then(function() R.ShowOverview() end),
        onOpen = Then(function(id) R.OpenFaction(id) end),
        onHideFinished = Then(function() R.ToggleHideFinished() end),
    })
    win.page = R.UI.FactionPage(win.body, {
        onStep = Then(Step),
        onHome = Then(function() R.ShowOverview() end),
        onCollapse = Then(function(key, on) R.SetCollapsed(key, on) end),
        onSelect = Then(function(rec) R.Select(R.view.faction, rec.id) end),
        onChain = Then(function(rec) R.ToggleExpanded(rec.id) end),
        onDetailChain = Then(function(rec) R.ToggleDetailChain(rec.id) end),
        onRoute = Then(function(rec) R.RouteQuest(rec, Toast) end),
        onRouteAll = Then(function(fm) R.RouteAll(fm, Toast) end),
        onMap = Then(function(rec) Toast(R.ShowOnMap(rec)) end),
        onRoutePrereq = Then(function(req) R.RoutePrereq(req, Toast) end),
    })
    win.page:Hide()
    win.toast = UI.Toast(win.body)

    function win:Render(model)
        self.model = model
        local fm = R.view.faction and model.byId and model.byId[R.view.faction]
        if fm then
            self.overview:Hide()
            self.page:Show()
            self.page:Update(fm, R.view)
        else
            self.page:Hide()
            self.overview:Show()
            self.overview:Update(model, R.Settings())
        end
    end

    function win:Toast(text)
        self.toast:Flash(text)
    end

    return win
end
