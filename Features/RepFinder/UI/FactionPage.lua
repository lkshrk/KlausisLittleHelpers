local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local TITLE_X, TITLE_TOP, HOME_GAP, CREST_TOP, CLOCK, CLOCK_GAP = 74, 10, 4, 2, 12, 3
local STAND_WIDTH, STAND_TOP, BAR_HEIGHT = 335, 8, 18
local Lay = R.UI.Layout
local DETAIL_LEFT, DETAIL_BOTTOM = 354, Lay.BOTTOM
local STRETCH = "UIMenuButtonStretchTemplate"

local function Relay(handlers, name)
    return function(...) return R.UI.Call(handlers, name, ...) end
end

local function Bar(page, col)
    local T = UI.Textures
    local holder = CreateFrame("Frame", nil, col)
    holder:SetSize(STAND_WIDTH, BAR_HEIGHT)
    holder:SetPoint("TOPLEFT", page.standing, "BOTTOMLEFT", 0, -3)
    local bar = CreateFrame("StatusBar", nil, holder)
    bar:SetAllPoints()
    bar:SetMinMaxValues(0, 1)
    page.bar, page.barHolder = bar, holder
    bar:SetStatusBarTexture(T.Asset("renownBarFill") or T.Asset("barFlat"))
    page.barBg = bar:CreateTexture(nil, "BACKGROUND")
    page.barBg:SetAllPoints()
    page.barTrack = not T.Apply(page.barBg, "renownBarBg")
    page.barFrame = bar:CreateTexture(nil, "OVERLAY")
    page.barFrame:SetAllPoints()
    page.barFrame:SetShown(T.Apply(page.barFrame, "renownBarFrame"))
    bar.OnSkinned = function()
        page.barTrack = true
        page.barFrame:Hide()
    end
    UI.SkinBarFill(bar, true)
    UI.OnLooksChanged(function()
        local c = page.barColor
        if c then bar:SetStatusBarColor(c[1], c[2], c[3], 1) end
    end)
end

local function StandColumn(page, head)
    local S = R.UI.Style
    local col = CreateFrame("Frame", nil, head)
    col:SetSize(STAND_WIDTH, R.UI.Layout.HEAD_HEIGHT - STAND_TOP)
    col:SetPoint("TOPRIGHT", head, "TOPRIGHT", 0, -STAND_TOP)
    page.standCol = col
    page.standing = S.Text(col, "body", "gold")
    page.standing:SetPoint("TOPLEFT", col, "TOPLEFT", 0, 0)
    page.standingCount = S.Text(col, "small")
    page.standingCount:SetJustifyH("RIGHT")
    page.standingCount:SetPoint("TOPRIGHT", col, "TOPRIGHT", 0, -1)
    Bar(page, col)
    page.nextText = S.Text(col, "small")
    page.nextText:SetPoint("TOPLEFT", page.barHolder, "BOTTOMLEFT", 0, -4)
    page.nextText:SetPoint("RIGHT", col, "RIGHT", 0, 0)
    page.nextText:SetWordWrap(false)
    page.nextHit = CreateFrame("Frame", nil, col)
    page.nextHit:SetPoint("TOPLEFT", page.nextText, "TOPLEFT", 0, 0)
    page.nextHit:SetPoint("BOTTOMRIGHT", page.nextText, "BOTTOMRIGHT", 0, 0)
    page.nextHit:EnableMouse(true)
    page.nextHit:SetScript("OnEnter", function(self)
        if page.nextTip and UI.IsCut(page.nextText) then UI.ShowTooltip(self, page.nextTip) end
    end)
    page.nextHit:SetScript("OnLeave", function() UI.HideTooltip() end)
end

local function Upcoming(page, head)
    local S = R.UI.Style
    local icon = head:CreateTexture(nil, "ARTWORK")
    icon:SetSize(CLOCK, CLOCK)
    icon:SetPoint("TOPLEFT", page.homeLine, "BOTTOMLEFT", 0, -HOME_GAP)
    if not UI.Textures.Apply(icon, "upcoming") then icon:SetColorTexture(S.Color("gold")) end
    page.upcomingIcon = icon
    page.upcoming = S.Text(head, "small")
    page.upcoming:SetPoint("LEFT", icon, "RIGHT", CLOCK_GAP, 0)
    page.upcoming:SetPoint("RIGHT", page.standCol, "LEFT", -Lay.HEAD_GAP, 0)
    page.upcoming:SetWordWrap(false)
    local hit = CreateFrame("Frame", nil, head)
    hit:SetPoint("TOPLEFT", icon, "TOPLEFT", 0, 0)
    hit:SetPoint("BOTTOMRIGHT", page.upcoming, "BOTTOMRIGHT", 0, 0)
    hit:EnableMouse(true)
    hit:SetScript("OnEnter", function(self)
        if UI.IsCut(page.upcoming) then UI.ShowTooltip(self, page.upcoming:GetText()) end
    end)
    hit:SetScript("OnLeave", function() UI.HideTooltip() end)
    page.upcomingHit = hit
    for _, f in ipairs({ icon, page.upcoming, hit }) do f:Hide() end
end

local function FitName(page)
    local room = Lay.WIDTH - 2 * Lay.PAD - STAND_WIDTH - Lay.HEAD_GAP - TITLE_X - Lay.ROW_GAP - 16
    page.name:SetWidth(math.max(1, math.min(room, UI.TextWidth(page.name))))
end

local function Header(page, handlers)
    local S = R.UI.Style
    local head = R.UI.TopFrame(page, { onStep = Relay(handlers, "onStep"), onHome = Relay(handlers, "onHome"), stepName = Relay(handlers, "stepName") }, false)
    page.crest = R.UI.Crest(head)
    page.crest:SetPoint("TOPLEFT", head, "TOPLEFT", 0, -CREST_TOP)
    StandColumn(page, head)
    page.name = S.Text(head, "title")
    page.name:SetPoint("TOPLEFT", head, "TOPLEFT", TITLE_X, -TITLE_TOP)
    page.name:SetJustifyH("LEFT")
    R.UI.FavouriteStar(page, head, handlers)
    page.star:SetPoint("LEFT", page.name, "RIGHT", Lay.ROW_GAP, 0)
    UI.OnLooksChanged(function()
        if page.fm then
            FitName(page)
            R.UI.SetFavouriteStar(page, page.starred)
        end
    end)
    page.name:SetWordWrap(false)
    page.factionNameHit = CreateFrame("Frame", nil, head)
    page.factionNameHit:SetAllPoints(page.name)
    page.factionNameHit:EnableMouse(true)
    page.factionNameHit:SetScript("OnEnter", function(self)
        if UI.IsCut(page.name) then UI.ShowTooltip(self, page.name:GetText()) end
    end)
    page.factionNameHit:SetScript("OnLeave", function() UI.HideTooltip() end)
    page.homeLine = S.Text(head, "small")
    page.homeLine:SetPoint("TOPLEFT", page.name, "BOTTOMLEFT", 0, -HOME_GAP)
    page.homeLine:SetPoint("RIGHT", page.standCol, "LEFT", -Lay.HEAD_GAP, 0)
    page.homeLine:SetWordWrap(false)
    Upcoming(page, head)
end

local function NextText(fm)
    local note = fm.faction and fm.faction.note
    if note and note ~= "" then return note end
end

local function UpdateHeader(page, fm)
    local S, L = R.UI.Style, ns.RepFinderLogic
    local st = fm.standing or {}
    local r, g, b = S.StandingColor(L.Reaction(st))
    local frac = st.capped and 1 or ((st.max or 0) > 0 and (st.cur or 0) / st.max or 0)
    page.crest:Set(fm.faction.icon, frac, r, g, b)
    page.name:SetText(fm.faction.name or "")
    FitName(page)
    local starred = false
    for _, id in ipairs(R.Favourites()) do
        if id == fm.faction.id then starred = true; break end
    end
    R.UI.SetFavouriteStar(page, starred)
    page.homeLine:SetText(fm.faction.home or "")
    page.upcoming:SetText(fm.upcoming or "")
    for _, f in ipairs({ page.upcomingIcon, page.upcoming, page.upcomingHit }) do f:SetShown(fm.upcoming ~= nil) end
    page.barHolder:SetShown(not fm.currency)
    if fm.currency then
        local held = R.UI.CurrencyText(fm.currency)
        page.standing:SetText(held and (UI.FormatNumber(held) .. " held") or "")
        page.standing:SetTextColor(S.Color("white"))
    else
        page.standing:SetText(st.label or "")
        page.standing:SetTextColor(r, g, b, 1)
    end
    page.standingCount:SetText(UI.FormatNumber(st.cur or 0) .. " / " .. UI.FormatNumber(st.max or 0))
    page.standingCount:SetShown(not st.capped and not fm.currency)
    page.bar:SetValue(frac)
    page.barColor = { r, g, b }
    page.bar:SetStatusBarColor(r, g, b, 1)
    if page.barTrack then page.barBg:SetColorTexture(r, g, b, UI.TRACK_ALPHA) end
    local text = NextText(fm)
    page.nextTip = text
    page.nextText:SetText(text or "")
    page.nextText:SetShown(text ~= nil)
    page.nextHit:SetShown(text ~= nil)
    page:UpdateListHead(fm)
end

local function Nothing(groups)
    groups = groups or {}
    return #(groups.zones or {}) == 0 and #(groups.repeatable or {}) == 0 and #(groups.later or {}) == 0 and #(groups.professions or {}) == 0
        and #(groups.shared or {}) == 0
end

local function EmptySpec(fm)
    local f = fm.faction or {}
    local heading = (f.noQuests and "No reputation quests in WoW Forever.") or fm.questsUnavailable or R.UI.Style.EmptyText(fm.groups or {}, fm)
    return { icon = f.icon, heading = heading }
end

local function SelectedView(fm, view)
    local id = fm.faction.id
    local sel = view.selected and view.selected[id]
    if R.Rec(fm, sel) then return view, sel end
    sel = R.FirstQuest(fm)
    if not R.Rec(fm, sel) then sel = nil end
    return setmetatable({ selected = { [id] = sel } }, { __index = view }), sel
end

function R.UI.FactionPage(body, handlers)
    handlers = handlers or {}
    local page = CreateFrame("Frame", nil, body)
    page:SetAllPoints()
    page.rows, page.steps, page.headers, page.order = {}, {}, {}, {}
    R.UI.QuestList(page, { onSelect = Relay(handlers, "onSelect"), onSelectStep = Relay(handlers, "onSelectStep"), onChain = Relay(handlers, "onChain"),
        onCollapse = Relay(handlers, "onCollapse"), onMarkAll = Relay(handlers, "onMarkAll") })
    Header(page, handlers)
    page.questsButton = R.UI.Style.Button(page.nav, { text = "Quests", width = Lay.VIEW_WIDTH, template = STRETCH, onClick = function() page:SetView("quests") end })
    page.rewardsButton = R.UI.Style.Button(page.nav, { text = "Rewards", width = Lay.VIEW_WIDTH, template = STRETCH, onClick = function() page:SetView("rewards") end })
    page.rewardsButton:SetPoint("TOPRIGHT", page, "TOPRIGHT", -R.UI.Layout.PAD, -R.UI.Layout.NAV_TOP)
    page.questsButton:SetPoint("RIGHT", page.rewardsButton, "LEFT", -Lay.NAV_GAP, 0)
    page.writLink = R.UI.WritLink(page.nav)
    page.writLink:SetPoint("RIGHT", page.questsButton, "LEFT", -Lay.NAV_GAP, 0)
    page.actions = R.UI.PageActions({ page.writLink })
    page.rewards = R.UI.RewardsPage(page, { onQuest = function(info, action)
        if action == "quest" then page.activeView = "quests" end
        Relay(handlers, "onRewardQuest")(info, action)
    end })
    page.rewards:SetPoint("TOPLEFT", page, "TOPLEFT", R.UI.Layout.PAD, -R.UI.Layout.CONTENT_TOP)
    page.rewards:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -R.UI.Layout.PAD, DETAIL_BOTTOM)
    page.rewards:Hide()
    function page:SetView(view)
        if not (self.fm and self.fm.currency) then self.activeView = view end
        local rewards = view == "rewards"
        self.left:SetShown(not rewards and not self.nothing)
        self.detail:SetShown(not rewards and self.detail.rec ~= nil)
        self.emptyState:SetShown(not rewards and self.nothing == true)
        self.rewards:SetShown(rewards)
        self.questsButton:SetPressed(not rewards)
        self.rewardsButton:SetPressed(rewards)
        if rewards and self.fm then self.rewards:Update(self.fm) end
    end
    page.detail = R.UI.DetailPage(page, { onMap = Relay(handlers, "onMap"), onPrereqMap = Relay(handlers, "onPrereqMap") })
    page.detail:SetPoint("TOPLEFT", page, "TOPLEFT", DETAIL_LEFT, -R.UI.Layout.CONTENT_TOP)
    page.detail:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -R.UI.Layout.PAD, DETAIL_BOTTOM)
    page.emptyArea = CreateFrame("Frame", nil, page)
    page.emptyArea:SetPoint("TOPLEFT", page, "TOPLEFT", R.UI.Layout.PAD, -R.UI.Layout.CONTENT_TOP)
    page.emptyArea:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -R.UI.Layout.PAD, DETAIL_BOTTOM)
    page.emptyState = UI.EmptyState(page.emptyArea)
    page.emptyState:SetPoint("CENTER", page.emptyArea, "CENTER", 0, 0)

    function page:Update(fm, view)
        view = view or {}
        local same = self.fm and self.fm.faction.id == fm.faction.id
        local offset = self.list:GetScroll()
        self.fm = fm
        if not same then R.RewardItems.Prefetch(ns.RepFinderLogic.RewardItemIds(fm)) end
        local shown, sel = SelectedView(fm, view)
        UpdateHeader(self, fm)
        self.actions:Refresh(fm)
        self.shownView = shown
        self:BuildList(fm, shown)
        if same then self.list:SetScroll(offset) else self.list:ScrollToTop() end
        self.detail:Update(R.Rec(fm, sel), fm, view)
        self.nothing = Nothing(fm.groups) and #(fm.completedRows or {}) == 0
        if self.nothing then self.emptyState:Set(EmptySpec(fm)) end
        self.questsButton:SetShown(not fm.currency)
        self.rewardsButton:SetShown(not fm.currency)
        self:SetView(fm.currency and "rewards" or self.activeView or "quests")
    end

    function page:Reselect(view)
        local fm = self.fm
        local shown, sel = SelectedView(fm, view or {})
        local chosen = shown.selected[fm.faction.id]
        self.shownView = shown
        for _, row in ipairs(self.rows) do
            row.selected = row.rec ~= nil and row.rec.id == chosen
            row:Paint()
        end
        for _, step in ipairs(self.steps) do
            step.selected = step.stepRec ~= nil and step.step.id == chosen and step.step.id ~= step.repId
            step:Paint()
        end
        self.detail:Update(R.Rec(fm, sel), fm, view)
        self:SetView(fm.currency and "rewards" or self.activeView or "quests")
    end

    function page:ListOrder()
        return self.order
    end

    return page
end
