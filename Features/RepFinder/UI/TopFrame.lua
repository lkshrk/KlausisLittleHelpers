local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local Layout = R.UI.Layout

function R.UI.Call(handlers, name, ...)
    local fn = handlers[name]
    if fn then return fn(...) end
end

local function StepTip(handlers, delta, verb)
    return function()
        local lines = { { left = verb, gold = true } }
        local name = R.UI.Call(handlers, "stepName", delta)
        if name then lines[2] = { left = name, grey = true } end
        return lines
    end
end

function R.UI.TopFrame(view, handlers, current)
    local S = R.UI.Style
    handlers = handlers or {}
    view.nav = CreateFrame("Frame", nil, view)
    view.nav:SetPoint("TOPLEFT", view, "TOPLEFT", Layout.PAD, -Layout.NAV_TOP)
    view.nav:SetSize(Layout.NAV_SIZE * 2 + Layout.HOME_WIDTH + Layout.NAV_GAP * 2, Layout.NAV_SIZE)
    view.prev = S.PageButton(view.nav, -1, { tooltip = StepTip(handlers, -1, "Previous faction"), onClick = function() R.UI.Call(handlers, "onStep", -1) end })
    view.prev:SetPoint("LEFT", view.nav, "LEFT", 0, 0)
    view.home = S.Button(view.nav, { text = "Factions", width = Layout.HOME_WIDTH, template = "UIMenuButtonStretchTemplate",
        onClick = function() R.UI.Call(handlers, "onHome") end })
    view.home:SetPoint("LEFT", view.prev, "RIGHT", Layout.NAV_GAP, 0)
    view.home:SetPressed(current)
    view.next = S.PageButton(view.nav, 1, { tooltip = StepTip(handlers, 1, "Next faction"), onClick = function() R.UI.Call(handlers, "onStep", 1) end })
    view.next:SetPoint("LEFT", view.home, "RIGHT", Layout.NAV_GAP, 0)

    view.header = CreateFrame("Frame", nil, view)
    view.header:SetPoint("TOPLEFT", view, "TOPLEFT", Layout.PAD, -Layout.HEAD_TOP)
    view.header:SetPoint("TOPRIGHT", view, "TOPRIGHT", -Layout.PAD, -Layout.HEAD_TOP)
    view.header:SetHeight(Layout.HEAD_HEIGHT)

    view.divider = S.Divider(view)
    return view.header
end
