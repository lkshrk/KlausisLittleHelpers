local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local CARD_W, CARD_H, GAP, GROUP_GAP = 374, 112, 4, 4
local HEADER_H, TITLE_TOP, SUMMARY_GAP = 24, 10, 4
local WINDOW_W = 800
local GRID_X = (WINDOW_W - (CARD_W * 2 + GAP)) / 2

local function Headline(n)
    local count = n == 0 and "No quests" or n == 1 and "1 quest" or (n .. " quests")
    return count .. " available now"
end

local function NewHeader(parent)
    local S = R.UI.Style
    local h = CreateFrame("Frame", nil, parent)
    h:SetSize(CARD_W * 2 + GAP, HEADER_H)
    h.label = S.Text(h, "section-title")
    h.label:SetPoint("TOPLEFT", h, "TOPLEFT", 0, -2)
    h.count = S.Text(h, "body")
    h.count:SetPoint("TOPLEFT", h.label, "TOPRIGHT", 6, -3)
    return h
end

function R.UI.Overview(body, handlers)
    handlers = handlers or {}
    local S = R.UI.Style
    local view = CreateFrame("Frame", nil, body)
    view:SetAllPoints()
    view.cards, view.headers = {}, {}

    local head = R.UI.TopFrame(view, handlers, true)
    view.title = S.Text(head, "title")
    view.title:SetPoint("TOPLEFT", head, "TOPLEFT", GRID_X - R.UI.Layout.PAD, -TITLE_TOP)
    view.title:SetText("Factions")
    view.headline = S.Text(head, "caption")
    view.headline:SetPoint("TOPLEFT", view.title, "BOTTOMLEFT", 0, -SUMMARY_GAP)
    view.hide = S.Button(head, { text = "Hide completed", width = 120, template = "UIMenuButtonStretchTemplate",
        onClick = function() if handlers.onHideFinished then handlers.onHideFinished() end end })
    view.hide:SetPoint("RIGHT", head, "RIGHT", -4, 0)
    view.headline:SetPoint("RIGHT", view.hide, "LEFT", -12, 0)
    view.headline:SetJustifyH("LEFT")
    view.message = S.Text(head, "caption")
    view.message:SetPoint("TOPLEFT", view.title, "BOTTOMLEFT", 0, -SUMMARY_GAP)
    view.message:SetPoint("RIGHT", view.hide, "LEFT", -12, 0)
    view.message:SetJustifyH("LEFT")
    view.message:Hide()

    view.grid = UI.ScrollArea(view)
    view.grid:SetPoint("TOPLEFT", view, "TOPLEFT", GRID_X, -R.UI.Layout.CONTENT_TOP)
    view.grid:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -10, 0)

    local function NewCard(parent)
        return R.UI.FactionCard(parent, function(id)
            if handlers.onOpen then handlers.onOpen(id) end
        end)
    end

    local function Place(frame, x, y)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", view.grid.content, "TOPLEFT", x, -y)
    end

    function view:Update(model, settings)
        model, settings = model or {}, settings or {}
        local grid = self.grid
        grid:ReleaseAll()
        self.cards, self.headers = {}, {}
        self.hide:SetPressed(settings.hideFinished)
        local message = model.loading and "Loading quests from Questie..." or model.notice
        self.message:SetText(message or "")
        self.message:SetShown(message ~= nil)
        self.headline:SetShown(message == nil)
        self.hide:SetShown(message == nil)
        if message then
            grid:SetContentHeight(0)
            return
        end
        self.headline:SetText(model.questsUnavailable or Headline(model.available or 0))
        self.hide:SetShown(not model.questsUnavailable)
        local y = 0
        local groups = model.questsUnavailable and { { key = "unknown", name = "Factions", factions = model.factions } }
            or ns.RepFinderLogic.OverviewGroups(model.factions, settings.hideFinished)
        for _, group in ipairs(groups) do
            if y > 0 then y = y + GROUP_GAP end
            local h = grid:Acquire("header", NewHeader)
            h.label:SetText(group.name)
            h.count:SetText(tostring(#group.factions))
            h.key = group.key
            Place(h, 0, y)
            self.headers[#self.headers + 1] = h
            y = y + HEADER_H + GAP
            for i, fm in ipairs(group.factions) do
                local card = grid:Acquire("card", NewCard)
                card:Update(fm, group.key == "completed")
                local col = (i - 1) % 2
                Place(card, col * (CARD_W + GAP), y)
                self.cards[#self.cards + 1] = card
                if col == 1 or i == #group.factions then y = y + CARD_H + GAP end
            end
        end
        grid:SetContentHeight(y)
    end

    return view
end
