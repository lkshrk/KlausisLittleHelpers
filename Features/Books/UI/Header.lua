local _, ns = ...
local UI = ns.UI

ns.Books = ns.Books or {}
local B = ns.Books
B.UI = B.UI or {}

local TOP, CONTROL_H, CONTROL_GAP, RULE_GAP = 8, 22, 8, 8
local ROUTE_W, ICON_GAP = 88, 3
local ALL_FOUND = "Every book is found."

function B.UI.HeaderHeight()
    return TOP + CONTROL_H + RULE_GAP + 1
end

local function BookCount(targets)
    local books, n = {}, 0
    for _, t in ipairs(targets) do
        for _, quest in ipairs(t.quests) do
            if not books[quest] then books[quest], n = true, n + 1 end
        end
    end
    return n
end

local function MarkState(h)
    if not h.model then return false, "", 0 end
    local Wp = ns.Waypoints
    local targets, unlocated = h.targets, h.unlocated
    local reason = Wp.ManyMarksReason()
    if reason then return false, reason, BookCount(targets) end
    if #targets == 0 and unlocated == 0 then return false, ALL_FOUND, 0 end
    if #targets == 0 then return false, "No map location known.", 0 end
    local open = BookCount(Wp.Unmarked(targets))
    if open == 0 then return false, "Every book is already marked.", 0 end
    return true, UI.Plural(open, "1 book to mark", "%d books to mark"), open, targets
end

function B.UI.RouteCounts(model)
    local data = ns.Data.Books
    local L = ns.BooksLogic
    local here = L.RouteStops(model.books, model.states, "here", model.facts.continent, data.zones, B.MapKnown)
    local all = L.RouteStops(model.books, model.states, "all", model.facts.continent, data.zones, B.MapKnown)
    return #here, #all
end

local function RouteState(h)
    local model = h.model
    if not model then return false, "" end
    local good, reason = B.CanRoute()
    if not good then return false, reason end
    if model.progress.remaining == 0 then return false, ALL_FOUND end
    if h.here == 0 and h.all == 0 then return false, "No map location known." end
    if B.ScopeOff("here") and B.ScopeOff("all") then return false, B.OFF end
    return true
end

local function RouteTip(h)
    local model = h.model
    local active, reason = RouteState(h)
    local lines = { { left = "Add to the route", gold = true } }
    if not active then
        if reason and reason ~= "" then lines[#lines + 1] = { left = reason, grey = true } end
        return lines
    end
    lines[#lines + 1] = { left = "Adds every book left on this continent or on all.", grey = true }
    if model.facts.continent == nil then
        local why = model.facts.inInstance and "not available inside an instance" or "your zone is on no known continent"
        lines[#lines + 1] = { left = "This continent: " .. why .. ".", grey = true }
    end
    local Wp = ns.Waypoints
    local provider = Wp.Provider()
    if not provider then
        lines[#lines + 1] = { left = "No waypoint addon: the route shows on the map only.", grey = true }
    elseif not provider.caps.marks then
        lines[#lines + 1] = { left = provider.label .. " shows one stop at a time.", grey = true }
    end
    if InCombatLockdown() then lines[#lines + 1] = { left = "Runs after combat.", grey = true } end
    return lines
end

local function NextLine(p)
    local n = p.next
    if not n then return nil end
    if n.ready and n.level then return "Reward at level " .. n.level end
    if n.ready then return "Reward ready: " .. (n.name or "") end
    return n.need .. " more for " .. (n.name or "")
end

function B.UI.CountLines(p)
    local lines = {
        { left = "Library Books", gold = true },
        { left = (p.handedIn or 0) .. " handed in" },
        { left = (p.found or 0) .. " found, not handed in" },
    }
    local nextLine = NextLine(p)
    if nextLine then lines[#lines + 1] = { left = nextLine } end
    if (p.toHandIn or 0) > 0 then
        lines[#lines + 1] = { left = p.toHandIn .. " ready to hand in" }
        lines[#lines + 1] = { left = "Add Quests on the Route page to hand them in.", grey = true }
    end
    return lines
end

local function Count(h)
    local Lay = UI.Layout
    h.countIcon = h:CreateTexture(nil, "ARTWORK")
    h.countIcon:SetPoint("CENTER", h, "TOPLEFT", Lay.PAD + Lay.LABEL_X + Lay.STATUS_ICON / 2, -(TOP + CONTROL_H / 2))
    h.countIcon:SetSize(UI.Textures.ApplyDone(h.countIcon, Lay.STATUS_ICON))
    h.count = UI.Style.Text(h, "small", "white")
    h.count:SetPoint("LEFT", h.countIcon, "RIGHT", ICON_GAP, 0)
    h.countHit = CreateFrame("Frame", nil, h)
    h.countHit:SetPoint("TOPLEFT", h.countIcon, "TOPLEFT")
    h.countHit:SetPoint("BOTTOMRIGHT", h.count, "BOTTOMRIGHT")
    h.countHit:EnableMouse(true)
    h.countHit:SetScript("OnEnter", function(self)
        local p = h.model and h.model.progress
        if p then UI.ShowLinesTooltip(self, B.UI.CountLines(p)) end
    end)
    h.countHit:SetScript("OnLeave", function() UI.HideTooltip() end)
end

local function RouteButton(h, handlers)
    local b
    b = UI.Style.Button(h, { text = "Route", width = ROUTE_W, template = "UIMenuButtonStretchTemplate",
        tooltip = function() return RouteTip(h) end,
        onClick = function(self)
            if RouteState(h) then b:Open(self) end
        end })
    function b:Items()
        local model = h.model
        local here, all = h.here, h.all
        return {
            { text = "This continent", right = tostring(here), disabled = here == 0 or model.facts.continent == nil or B.ScopeOff("here"),
                onClick = function() handlers.onRoute("here") end },
            { text = "All continents", right = tostring(all), disabled = all == 0 or B.ScopeOff("all"),
                onClick = function() handlers.onRoute("all") end },
        }
    end
    function b:Open(anchor)
        UI.DropdownMenu(anchor, self:Items())
    end
    return b
end

function B.UI.Header(parent, handlers)
    local Lay = UI.Layout
    local h = CreateFrame("Frame", nil, parent)
    h:SetHeight(B.UI.HeaderHeight())
    Count(h)
    h.hide = UI.HideToggle(h, { title = "Hide handed in", shownText = "Handed-in books are shown.",
        hiddenText = "Handed-in books are hidden.", onToggle = function() handlers.onHideDone() end })
    h.hide:SetPoint("TOPRIGHT", h, "TOPRIGHT", -Lay.PAD, -TOP)
    h.route = RouteButton(h, handlers)
    h.route:SetPoint("RIGHT", h.hide, "LEFT", -CONTROL_GAP, 0)
    h.markAll = UI.MarkButton(h, {
        state = function() return MarkState(h) end,
        onClick = function()
            local _, _, _, targets = MarkState(h)
            if targets then handlers.onMarkAll(targets) end
        end })
    h.markAll:SetPoint("RIGHT", h.route, "LEFT", -CONTROL_GAP, 0)
    h.rule = h:CreateTexture(nil, "ARTWORK")
    h.rule:SetHeight(1)
    h.rule:SetPoint("TOPLEFT", h, "TOPLEFT", Lay.PAD, -(TOP + CONTROL_H + RULE_GAP))
    h.rule:SetPoint("TOPRIGHT", h, "TOPRIGHT", -Lay.PAD, -(TOP + CONTROL_H + RULE_GAP))
    UI.PaintRule(h.rule)
    UI.OnLooksChanged(function()
        UI.PaintRule(h.rule)
        h.countIcon:SetSize(UI.Textures.ApplyDone(h.countIcon, Lay.STATUS_ICON))
    end)

    function h:Update(model, view)
        self.model = model
        self.targets, self.unlocated = ns.BooksLogic.MarkTargets(model.books, model.states, B.MapKnown)
        self.here, self.all = B.UI.RouteCounts(model)
        local p = model.progress or {}
        self.count:SetText((p.handedIn or 0) .. "/" .. (p.total or 0))
        self.markAll:Refresh()
        self.route:SetActive(RouteState(self) and true or false)
        self.hide:SetState(view.hideDone)
    end

    return h
end
