local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local TITLE_X, TITLE_TOP, HOME_GAP, CREST_TOP = 74, 10, 4, 2
local STAND_WIDTH, STAND_TOP, BAR_HEIGHT = 335, 8, 18
local DETAIL_LEFT, DETAIL_BOTTOM = 354, 10
local WHITE = "Interface\\Buttons\\WHITE8x8"
local BAR_FALLBACK = "Interface\\TargetingFrame\\UI-StatusBar"
local TRACK_ALPHA = 0.25

local function Call(handlers, name)
    return function(...)
        local fn = handlers[name]
        if fn then fn(...) end
    end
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
    local fill = T.Resolve("renownBarFill")
    bar:SetStatusBarTexture(fill and fill.atlas or BAR_FALLBACK)
    page.barBg = bar:CreateTexture(nil, "BACKGROUND")
    page.barBg:SetAllPoints()
    page.barTrack = not T.Apply(page.barBg, "renownBarBg")
    page.barFrame = bar:CreateTexture(nil, "OVERLAY")
    page.barFrame:SetAllPoints()
    page.barFrame:SetShown(T.Apply(page.barFrame, "renownBarFrame"))
    bar.OnSkinned = function(self)
        page.barSkinned, page.barTrack = true, true
        page.barFrame:Hide()
        self:SetStatusBarTexture(WHITE)
    end
    UI.SkinPanel(holder)
    UI.SkinBarFill(bar)
end

local function StandColumn(page, head)
    local S = R.UI.Style
    local col = CreateFrame("Frame", nil, head)
    col:SetSize(STAND_WIDTH, R.UI.Layout.HEAD_HEIGHT - STAND_TOP)
    col:SetPoint("TOPRIGHT", head, "TOPRIGHT", 0, -STAND_TOP)
    page.standCol = col
    page.standing = S.Font(col, "GameFontNormal", "gold")
    page.standing:SetPoint("TOPLEFT", col, "TOPLEFT", 0, 0)
    page.standingCount = S.Text(col, "caption")
    page.standingCount:SetJustifyH("RIGHT")
    page.standingCount:SetPoint("TOPRIGHT", col, "TOPRIGHT", 0, -1)
    Bar(page, col)
    page.nextLabel = S.Font(col, "GameFontNormalSmall", "gold")
    page.nextLabel:SetPoint("TOPLEFT", page.barHolder, "BOTTOMLEFT", 0, -4)
    page.nextText = S.Text(col, "caption")
    page.nextText:SetPoint("LEFT", page.nextLabel, "RIGHT", 3, 0)
    page.nextText:SetPoint("RIGHT", col, "RIGHT", 0, 0)
    page.nextText:SetWordWrap(false)
    page.nextHit = CreateFrame("Frame", nil, col)
    page.nextHit:SetPoint("TOPLEFT", page.nextLabel, "TOPLEFT", 0, 0)
    page.nextHit:SetPoint("BOTTOMRIGHT", page.nextText, "BOTTOMRIGHT", 0, 0)
    page.nextHit:EnableMouse(true)
    page.nextHit:SetScript("OnEnter", function(self)
        if page.nextTip then UI.ShowTooltip(self, page.nextTip) end
    end)
    page.nextHit:SetScript("OnLeave", function() UI.HideTooltip() end)
end

local function Header(page, handlers)
    local S = R.UI.Style
    local head = R.UI.TopFrame(page, { onStep = Call(handlers, "onStep"), onHome = Call(handlers, "onHome") }, false)
    page.crest = R.UI.Crest(head)
    page.crest:SetPoint("TOPLEFT", head, "TOPLEFT", 0, -CREST_TOP)
    StandColumn(page, head)
    page.name = S.Text(head, "title")
    page.name:SetPoint("TOPLEFT", head, "TOPLEFT", TITLE_X, -TITLE_TOP)
    page.name:SetPoint("RIGHT", page.standCol, "LEFT", -16, 0)
    page.name:SetWordWrap(false)
    page.homeLine = S.Text(head, "caption")
    page.homeLine:SetPoint("TOPLEFT", page.name, "BOTTOMLEFT", 0, -HOME_GAP)
    page.homeLine:SetPoint("RIGHT", page.standCol, "LEFT", -16, 0)
    page.homeLine:SetWordWrap(false)
    page.upcoming = S.Font(head, "GameFontNormalSmall", "gold")
    page.upcoming:SetPoint("TOPLEFT", page.homeLine, "BOTTOMLEFT", 0, -HOME_GAP)
    page.upcoming:SetPoint("RIGHT", page.standCol, "LEFT", -16, 0)
    page.upcoming:SetWordWrap(false)
    page.upcoming:Hide()
end

local function NextTexts(fm)
    local note = fm.faction and fm.faction.note
    if note and note ~= "" then return nil, note, note end
end

local function UpdateHeader(page, fm)
    local S, L = R.UI.Style, ns.RepFinderLogic
    local st = fm.standing or {}
    local r, g, b = S.StandingColor(L.Reaction(st))
    local frac = st.capped and 1 or ((st.max or 0) > 0 and (st.cur or 0) / st.max or 0)
    page.crest:Set(fm.faction.icon, frac, r, g, b)
    page.name:SetText(fm.faction.name or "")
    page.homeLine:SetText(fm.faction.home or "")
    page.upcoming:SetText(fm.upcoming or "")
    page.upcoming:SetShown(fm.upcoming ~= nil)
    page.standing:SetText(st.label or "")
    page.standing:SetTextColor(r, g, b, 1)
    page.standingCount:SetText(UI.FormatNumber(st.cur or 0) .. " / " .. UI.FormatNumber(st.max or 0))
    page.standingCount:SetShown(not st.capped)
    page.bar:SetValue(frac)
    if not page.barSkinned then page.bar:SetStatusBarColor(r, g, b, 1) end
    if page.barTrack then page.barBg:SetColorTexture(r, g, b, TRACK_ALPHA) end
    local label, text, tip = NextTexts(fm)
    page.nextTip = tip
    page.nextLabel:SetText(label or "")
    page.nextLabel:SetShown(label ~= nil)
    page.nextText:ClearAllPoints()
    if label then
        page.nextText:SetPoint("LEFT", page.nextLabel, "RIGHT", 3, 0)
    else
        page.nextText:SetPoint("TOPLEFT", page.barHolder, "BOTTOMLEFT", 0, -4)
    end
    page.nextText:SetPoint("RIGHT", page.standCol, "RIGHT", 0, 0)
    page.nextText:SetText(text or "")
    page.nextText:SetShown(text ~= nil)
    page.nextHit:SetShown(text ~= nil)
    page:UpdateListHead(fm)
end

local function SelectedView(fm, view)
    local id = fm.faction.id
    local sel = view.selected and view.selected[id]
    if sel and fm.recs[sel] then return view, sel end
    sel = ns.RepFinderLogic.FirstQuest(fm.groups or { zones = {}, repeatable = {}, later = {} })
    if not (sel and fm.recs[sel]) then sel = nil end
    return setmetatable({ selected = { [id] = sel } }, { __index = view }), sel
end

function R.UI.FactionPage(body, handlers)
    handlers = handlers or {}
    local page = CreateFrame("Frame", nil, body)
    page:SetAllPoints()
    page.rows, page.steps, page.headers, page.order = {}, {}, {}, {}
    R.UI.QuestList(page, { onSelect = Call(handlers, "onSelect"), onChain = Call(handlers, "onChain"),
        onCollapse = Call(handlers, "onCollapse"), onRouteAll = Call(handlers, "onRouteAll") })
    Header(page, handlers)
    page.questsButton = R.UI.Style.Button(page.nav, { text = "Quests", width = 72, onClick = function() page:SetView("quests") end })
    page.rewardsButton = R.UI.Style.Button(page.nav, { text = "Rewards", width = 78, onClick = function() page:SetView("rewards") end })
    page.rewardsButton:SetPoint("TOPRIGHT", page, "TOPRIGHT", -R.UI.Layout.PAD, -R.UI.Layout.NAV_TOP - 2)
    page.questsButton:SetPoint("RIGHT", page.rewardsButton, "LEFT", -4, 0)
    page.rewards = R.UI.RewardsPage(page)
    page.rewards:SetPoint("TOPLEFT", page, "TOPLEFT", R.UI.Layout.PAD, -R.UI.Layout.CONTENT_TOP)
    page.rewards:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -R.UI.Layout.PAD, DETAIL_BOTTOM)
    page.rewards:Hide()
    function page:SetView(view)
        self.activeView = view
        local rewards = view == "rewards"
        self.left:SetShown(not rewards)
        self.detail:SetShown(not rewards)
        self.rewards:SetShown(rewards)
        self.questsButton:SetPressed(not rewards)
        self.rewardsButton:SetPressed(rewards)
        if rewards and self.fm then self.rewards:Update(self.fm) end
    end
    page.detail = R.UI.DetailPage(page, { onChain = Call(handlers, "onDetailChain"), onMap = Call(handlers, "onMap"),
        onRoute = Call(handlers, "onRoute"), onRoutePrereq = Call(handlers, "onRoutePrereq") })
    page.detail:SetPoint("TOPLEFT", page, "TOPLEFT", DETAIL_LEFT, -R.UI.Layout.CONTENT_TOP)
    page.detail:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -R.UI.Layout.PAD, DETAIL_BOTTOM)

    function page:Update(fm, view)
        view = view or {}
        local same = self.fm and self.fm.faction.id == fm.faction.id
        local offset = self.list:GetScroll()
        self.fm = fm
        local shown, sel = SelectedView(fm, view)
        UpdateHeader(self, fm)
        self.shownView = shown
        self:BuildList(fm, shown)
        if same then self.list:SetScroll(offset) else self.list:ScrollToTop() end
        self.detail:Update(sel and fm.recs[sel], fm, view)
        self:SetView(self.activeView or "quests")
    end

    function page:ListOrder()
        return self.order
    end

    return page
end
