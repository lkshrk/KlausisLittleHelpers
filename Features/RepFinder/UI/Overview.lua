local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local Lay = R.UI.Layout
local ROW_W, ROW_H, HINT_H = 384, 26, 16
local HEADER_H, LABEL_X = Lay.HEADER_H, Lay.LABEL_X
local GAP, GROUP_GAP = Lay.ROW_GAP, Lay.GROUP_GAP
local LIST_W = ROW_W * 2 + GAP
local TITLE_TOP, SUMMARY_GAP, BAR_GAP, NO_MATCH_TOP, MESSAGE_RIGHT = 10, 4, Lay.NAV_GAP, 20, 4

local function Headline(n, repeatables)
    if n == 0 and repeatables > 0 then return "Only repeatable quests to pick up now" end
    local count = n == 0 and "No quests" or n == 1 and "1 quest" or (UI.FormatNumber(n) .. " quests")
    return count .. " to pick up now"
end

local function TopBar(view, handlers)
    local S = R.UI.Style
    local head = R.UI.TopFrame(view, handlers, true)
    view.title = S.Text(head, "title")
    view.title:SetPoint("TOPLEFT", head, "TOPLEFT", 0, -TITLE_TOP)
    view.title:SetText("Factions")
    view.hide = UI.HideToggle(view.nav, { title = "Hide completed", shownText = "Exalted and completed factions are shown.",
        hiddenText = "Exalted and completed factions are hidden.", onToggle = function() R.UI.Call(handlers, "onHideFinished") end })
    view.hide:SetPoint("TOPRIGHT", view, "TOPRIGHT", -Lay.PAD, -Lay.NAV_TOP)
    view.filter = R.UI.FilterButton(view.nav, handlers)
    view.filter:SetPoint("RIGHT", view.hide, "LEFT", -BAR_GAP, 0)
    view.search = R.UI.SearchBox(view.nav, function(text) R.UI.Call(handlers, "onSearch", text) end)
    view.search:SetPoint("RIGHT", view.filter, "LEFT", -BAR_GAP, 0)
    view.filter:HookScript("OnSizeChanged", function(f) view.search:SetWidth(f:GetWidth()) end)
    view.search:SetWidth(view.filter:GetWidth())
    view.headline = S.Text(head, "small")
    view.headline:SetPoint("TOPLEFT", view.title, "BOTTOMLEFT", 0, -SUMMARY_GAP)
    view.headline:SetPoint("RIGHT", head, "RIGHT", -MESSAGE_RIGHT, 0)
    view.headline:SetJustifyH("LEFT")
    view.headline:SetWordWrap(true)
    view.headline:SetMaxLines(2)
    view.message = S.Text(head, "small")
    view.message:SetPoint("TOPLEFT", view.title, "BOTTOMLEFT", 0, -SUMMARY_GAP)
    view.message:SetPoint("RIGHT", head, "RIGHT", -MESSAGE_RIGHT, 0)
    view.message:SetJustifyH("LEFT")
    view.message:Hide()
end

local function GroupCount(group)
    local shown, total = #group.factions, group.total or #group.factions
    if shown < total then return shown .. "/" .. total end
    return shown
end

local function SetControlsShown(view, on)
    view.headline:SetShown(on)
    view.filter:SetShown(on)
    view.hide:SetShown(on)
    view.search:SetShown(on)
end

function R.UI.Overview(body, handlers)
    handlers = handlers or {}
    local S = R.UI.Style
    local view = CreateFrame("Frame", nil, body)
    view:SetAllPoints()
    view.rows, view.headers = {}, {}
    TopBar(view, handlers)

    view.grid = UI.ScrollArea(view)
    view.grid:SetPoint("TOPLEFT", view, "TOPLEFT", Lay.PAD, -Lay.CONTENT_TOP)
    view.grid:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -(Lay.PAD - view.grid.gutter), Lay.BOTTOM)
    view.shelfHeader = UI.ZoneHeader(view.grid.content, nil)
    view.shelfHeader:SetWidth(LIST_W)
    view.shelfHeader:Set("favourites", "Favourites", 0, false)
    view.shelfHeader:SetLocked(true)
    view.hint = S.Text(view.grid.content, "small", "grey")
    view.hint:SetHeight(HINT_H)
    view.hint:SetText("Star a faction to keep it here.")
    view.noMatch = S.Text(view.grid.content, "small", "grey")
    view.noMatch:SetSize(LIST_W - LABEL_X, HINT_H)
    view.noMatch:SetJustifyH("LEFT")
    view.noMatch:Hide()

    local function NewRow(parent) return R.UI.FactionRow(parent, handlers) end
    local function NewHeader(parent)
        local h = UI.ZoneHeader(parent, function(key)
            R.UI.Call(handlers, "onKindToggle", key)
        end)
        h:SetWidth(LIST_W)
        return h
    end

    local function Place(frame, x, y)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", view.grid.content, "TOPLEFT", x, -y)
    end

    local function PlaceRows(list, starred, y)
        for i, fm in ipairs(list) do
            local row = view.grid:Acquire("row", NewRow)
            row:Update(fm, starred)
            local col = (i - 1) % 2
            Place(row, col * (ROW_W + GAP), y)
            view.rows[#view.rows + 1] = row
            if col == 1 or i == #list then y = y + ROW_H + GAP end
        end
        return y
    end

    local function HideStatics(self)
        self.shelfHeader:Hide()
        self.hint:Hide()
        self.noMatch:Hide()
    end

    function view:Update(model, settings, opts)
        model, settings, opts = model or {}, settings or {}, opts or {}
        local grid = self.grid
        grid:ReleaseAll()
        self.rows, self.headers = {}, {}
        HideStatics(self)
        self.filter:SetState(opts.filter)
        self.hide:SetState(settings.hideFinished)
        self.search:Sync(opts.search)
        local message = model.loading and "Loading quests from Questie..." or model.notice
        self.message:SetText(message or "")
        self.message:SetShown(message ~= nil)
        SetControlsShown(self, message == nil)
        if message then
            grid:SetContentHeight(0)
            return
        end
        self.headline:SetText(model.questsUnavailable or Headline(model.available or 0, model.repeatableNow or 0))
        local layout = ns.RepFinderLogic.OverviewLayout(model.factions, opts)
        self.searching = opts.search ~= nil
        if layout.empty and opts.search then
            self.noMatch:SetText(("No faction matches %s."):format(opts.search))
            self.noMatch:Show()
            Place(self.noMatch, LABEL_X, NO_MATCH_TOP)
            grid:SetContentHeight(NO_MATCH_TOP + HINT_H)
            return
        end
        self.shelfHeader:Show()
        Place(self.shelfHeader, 0, 0)
        self.shelfHeader:Set("favourites", "Favourites", #layout.shelf, false)
        local y = HEADER_H + GAP
        if #layout.shelf == 0 and not opts.search then
            self.hint:Show()
            Place(self.hint, LABEL_X, y)
            y = y + HINT_H + GAP
        end
        y = PlaceRows(layout.shelf, true, y)
        for _, group in ipairs(layout.groups) do
            y = y + GROUP_GAP - GAP
            local h = grid:Acquire("header", NewHeader)
            h:Set(group.key, group.name, GroupCount(group), group.collapsed)
            h:SetLocked(self.searching)
            Place(h, 0, y)
            self.headers[#self.headers + 1] = h
            y = y + HEADER_H + GAP
            if not group.collapsed then y = PlaceRows(group.factions, false, y) end
        end
        grid:SetContentHeight(y - GAP)
    end

    return view
end
