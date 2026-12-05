local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local Layout = {
    PAD = 14, NAV_TOP = 8, NAV_GAP = 4, NAV_SIZE = 26, HOME_WIDTH = 86,
    HEAD_TOP = 38, HEAD_HEIGHT = 64, DIVIDER_X = 33, DIVIDER_Y = 102, CONTENT_TOP = 122,
}
R.UI.Layout = Layout

local function Call(handlers, name, ...)
    local fn = handlers[name]
    if fn then fn(...) end
end

function R.UI.TopFrame(view, handlers, current)
    local S = R.UI.Style
    handlers = handlers or {}
    view.nav = CreateFrame("Frame", nil, view)
    view.nav:SetPoint("TOPLEFT", view, "TOPLEFT", Layout.PAD, -Layout.NAV_TOP)
    view.nav:SetSize(Layout.NAV_SIZE * 2 + Layout.HOME_WIDTH + Layout.NAV_GAP * 2, Layout.NAV_SIZE)
    view.prev = S.PageButton(view.nav, -1, { tooltip = "Previous faction", onClick = function() Call(handlers, "onStep", -1) end })
    view.prev:SetPoint("LEFT", view.nav, "LEFT", 0, 0)
    view.home = S.Button(view.nav, { text = "Factions", width = Layout.HOME_WIDTH, template = "UIMenuButtonStretchTemplate",
        onClick = function() Call(handlers, "onHome") end })
    view.home:SetPoint("LEFT", view.prev, "RIGHT", Layout.NAV_GAP, 0)
    view.home:SetPressed(current)
    view.next = S.PageButton(view.nav, 1, { tooltip = "Next faction", onClick = function() Call(handlers, "onStep", 1) end })
    view.next:SetPoint("LEFT", view.home, "RIGHT", Layout.NAV_GAP, 0)

    view.header = CreateFrame("Frame", nil, view)
    view.header:SetPoint("TOPLEFT", view, "TOPLEFT", Layout.PAD, -Layout.HEAD_TOP)
    view.header:SetPoint("TOPRIGHT", view, "TOPRIGHT", -Layout.PAD, -Layout.HEAD_TOP)
    view.header:SetHeight(Layout.HEAD_HEIGHT)

    view.divider = S.Divider(view)
    view.divider:SetPoint("TOPLEFT", view, "TOPLEFT", Layout.DIVIDER_X, -Layout.DIVIDER_Y)
    return view.header
end
