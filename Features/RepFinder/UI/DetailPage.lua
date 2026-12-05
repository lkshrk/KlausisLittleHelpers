local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local PAD_X, PAD_TOP = 14, 8
local TITLE_RIGHT, META_GAP = 60, 2
local BUTTON_TOP, BUTTON_GAP = 48, 6
local SCROLL_TOP, SCROLL_RIGHT, SCROLL_BOTTOM, SCROLL_INSET = 78, 6, 8, 8
local SECTION_GAP = 8
local LINE_HEIGHT, LINE_GAP = 18, 3
local ITEM_SIZE, ITEM_GAP, ITEM_TEXT_GAP = 30, 4, 8
local TEXT_MAX_WIDTH = 400

local function Restyle(s)
    local S = R.UI.Style
    S.SetFont(s.title, "GameFontNormal", "gold")
    S.SetFont(s.text, "GameFontHighlight", "white")
    return s
end

local function NewSection(parent)
    return Restyle(UI.Section(parent, { textMaxWidth = TEXT_MAX_WIDTH }))
end

local function NewNotes(parent)
    return Restyle(UI.Section(parent, { icon = "info", textMaxWidth = TEXT_MAX_WIDTH }))
end

local function RouteTarget(line)
    local req = line.req
    return req and req.routable and req.giver and req
end

local function NewLine(parent, handlers)
    local line = UI.RequirementLine(parent)
    R.UI.Style.SetFont(line.text, "GameFontHighlight", "white")
    line:SetScript("OnMouseUp", function(_, button)
        if button ~= "LeftButton" then return end
        local req = RouteTarget(line)
        if req and handlers.onRoutePrereq then handlers.onRoutePrereq(req) end
    end)
    line:SetScript("OnEnter", function()
        local req = RouteTarget(line)
        if not req then return end
        line:SetHover(true)
        if req.giver.name then UI.ShowTooltip(line, "Route to " .. req.giver.name) end
    end)
    line:SetScript("OnLeave", function()
        line:SetHover(false)
        UI.HideTooltip()
    end)
    return line
end

local function NewItem(parent)
    local S = R.UI.Style
    local item = CreateFrame("Frame", nil, parent)
    item:SetHeight(ITEM_SIZE)
    item.slot = CreateFrame("Frame", nil, item)
    item.slot:SetSize(ITEM_SIZE, ITEM_SIZE)
    item.slot:SetPoint("LEFT", item, "LEFT", 0, 0)
    item.placeholder = UI.Solid(item.slot, "BACKGROUND", 0.1, 0.1, 0.1, 1)
    item.placeholder:SetAllPoints()
    UI.Border(item.slot, 0, 0, 0, 1)
    item.icon = item.slot:CreateTexture(nil, "ARTWORK")
    item.icon:SetAllPoints()
    UI.Textures.CropIcon(item.icon)
    item.label = S.Text(item, "body")
    item.label:SetPoint("LEFT", item.slot, "RIGHT", ITEM_TEXT_GAP, 0)
    item.label:SetWordWrap(false)
    item.have = S.Font(item, "GameFontDisable", "grey")
    item.have:SetPoint("LEFT", item.label, "RIGHT", 4, 0)
    return item
end

local function Giver(rec)
    if rec.inProgress and rec.finisher and rec.finisher.name then
        local f = rec.finisher
        return "Turn in to", f.name .. (f.zone and (", " .. f.zone) or "")
    end
    local giver = rec.giver
    if giver and giver.name then return "Quest giver", giver.name .. (giver.zone and (", " .. giver.zone) or "") end
    if rec.startItem and rec.startItem.name then return "Starts from", "Use " .. rec.startItem.name .. " to start the quest." end
end

local function Meta(rec)
    local S = R.UI.Style
    local parts = {}
    local level = tonumber(rec.questLevel or rec.level)
    if level then parts[1] = S.Wrap("Level " .. level, S.DifficultyColor(level)) end
    if rec.repeatable then parts[#parts + 1] = "Repeatable" end
    local zone = rec.giver and rec.giver.zone
    if zone then parts[#parts + 1] = zone end
    return table.concat(parts, S.SEP)
end

local function RouteTip(rec)
    local npc = R.RouteNpc(rec)
    if not (npc and npc.name) then return nil end
    return "Route to " .. npc.name .. (rec.inProgress and " to turn in" or "")
end

local function Header(page)
    local S = R.UI.Style
    page.title = S.Font(page, "QuestTitleFont", "gold")
    page.title:SetPoint("TOPLEFT", page, "TOPLEFT", PAD_X, -PAD_TOP)
    page.title:SetPoint("RIGHT", page, "RIGHT", -TITLE_RIGHT, 0)
    page.title:SetWordWrap(false)
    page.rep = S.Font(page, "GameFontHighlightLarge", "green")
    page.rep:SetJustifyH("RIGHT")
    page.rep:SetPoint("TOPRIGHT", page, "TOPRIGHT", -PAD_X, -(PAD_TOP + 2))
    page.meta = S.Text(page, "caption")
    page.meta:SetPoint("TOPLEFT", page.title, "BOTTOMLEFT", 0, -META_GAP)
    page.meta:SetPoint("RIGHT", page, "RIGHT", -PAD_X, 0)
    page.meta:SetWordWrap(false)
end

local function Buttons(page, handlers)
    local S = R.UI.Style
    local function Call(name, enabled)
        return function()
            local rec = page.rec
            if rec and enabled(rec) and handlers[name] then handlers[name](rec) end
        end
    end
    page.routeButton = S.Button(page, { text = "Route", width = 110, tooltip = function() return page.rec and RouteTip(page.rec) end,
        onClick = Call("onRoute", function(rec) return R.RouteNpc(rec) ~= nil end) })
    page.routeButton:SetPoint("TOPLEFT", page, "TOPLEFT", PAD_X, -BUTTON_TOP)
    page.mapButton = S.Button(page, { text = "Show on Map", width = 110,
        onClick = Call("onMap", function(rec) return rec.giver ~= nil end) })
    page.mapButton:SetPoint("LEFT", page.routeButton, "RIGHT", BUTTON_GAP, 0)
    page.chainToggle = S.Button(page, { text = "Show Quest Chain", width = 128,
        onClick = Call("onChain", function(rec) return #(rec.chain or {}) >= 2 end) })
    page.chainToggle:SetPoint("LEFT", page.mapButton, "RIGHT", BUTTON_GAP, 0)
end

local function Methods(page, handlers)
    local area = page.scroll
    local function NewReqLine(parent) return NewLine(parent, handlers) end

    local function AddSection(state, title, kind, text)
        local s = area:Acquire(kind or "section", kind == "notes" and NewNotes or NewSection)
        s:SetTitle(title)
        s:SetContentWidth(state.width)
        if text then s:SetText(text) end
        state.sections[#state.sections + 1] = { titleText = title, section = s, text = text }
        return s
    end

    local function Finish(state, s)
        state.y = state.y + (state.y > 0 and SECTION_GAP or 0)
        s:ClearAllPoints()
        s:SetPoint("TOPLEFT", area.content, "TOPLEFT", 0, -state.y)
        s:SetWidth(state.width)
        state.y = state.y + s:Layout()
    end

    local function Chain(state, rec)
        local s = AddSection(state, "Quest Chain")
        local body = s:Body()
        page.chain:SetParent(body)
        page.chain:ClearAllPoints()
        page.chain:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
        page.chain:Show()
        s:SetBodyHeight(page.chain:Update(rec.chain, state.width))
        Finish(state, s)
    end

    local function Requirements(state, rec)
        local reqs = rec.requirements or {}
        if not reqs[1] then return end
        local s = AddSection(state, "Requirements")
        local body = s:Body()
        local texts = {}
        for i, req in ipairs(reqs) do
            local line = area:Acquire("req", NewReqLine)
            line:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -(i - 1) * (LINE_HEIGHT + LINE_GAP))
            line:SetLineWidth(state.width)
            line:Set(req.text or "", req.met)
            line.req = req
            line:EnableMouse(RouteTarget(line) ~= nil)
            page.reqLines[i] = line
            texts[i] = req.text or ""
        end
        s:SetBodyHeight(#reqs * LINE_HEIGHT + (#reqs - 1) * LINE_GAP)
        state.sections[#state.sections].text = table.concat(texts, "\n")
        Finish(state, s)
    end

    local function Bring(state, rec)
        local items = rec.items or {}
        if not items[1] then return end
        local s = AddSection(state, "Bring")
        local body = s:Body()
        local texts = {}
        for i, it in ipairs(items) do
            local item = area:Acquire("item", NewItem)
            item:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -(i - 1) * (ITEM_SIZE + ITEM_GAP))
            item:SetWidth(state.width)
            item.label:SetText(it.name or "?")
            item.have:SetText("(" .. tostring(it.have or 0) .. " in bags)")
            item.label:SetWidth(math.max(0, math.min(UI.TextWidth(item.label), state.width - ITEM_SIZE - ITEM_TEXT_GAP - 80)))
            item.icon:SetTexture(it.icon)
            item.placeholder:SetShown(it.icon == nil)
            page.items[i] = item
            texts[i] = (it.name or "?") .. " (" .. tostring(it.have or 0) .. " in bags)"
        end
        s:SetBodyHeight(#items * ITEM_SIZE + (#items - 1) * ITEM_GAP)
        state.sections[#state.sections].text = table.concat(texts, "\n")
        Finish(state, s)
    end

    local function Layout(self)
        local rec, view = self.rec, self.view
        area:ReleaseAll()
        self.reqLines, self.items, self.sections = {}, {}, {}
        local state = { y = 0, width = math.max(0, area:ContentWidth() - SCROLL_INSET), sections = self.sections }
        local hasChain = #(rec.chain or {}) >= 2
        local open = hasChain and view and view.detailChain and view.detailChain[rec.id]
        self.chain:SetShown(open and true or false)
        if open then Chain(state, rec) end
        if rec.objective and rec.objective ~= "" then Finish(state, AddSection(state, "Objective", nil, rec.objective)) end
        local title, text = Giver(rec)
        if title then Finish(state, AddSection(state, title, nil, text)) end
        Requirements(state, rec)
        Bring(state, rec)
        local hint = rec.hint and rec.hint.text
        if hint and hint ~= "" then Finish(state, AddSection(state, "Notes", "notes", hint)) end
        area:SetContentHeight(state.y)
    end

    local function Actions(self, rec)
        local hasChain = #(rec.chain or {}) >= 2
        local open = self.view and self.view.detailChain and self.view.detailChain[rec.id]
        self.routeButton:SetActive(R.RouteNpc(rec) ~= nil)
        self.mapButton:SetActive(rec.giver ~= nil)
        self.chainToggle:SetShown(hasChain)
        self.chainToggle:SetText(open and "Hide Quest Chain" or "Show Quest Chain")
    end

    function page:Update(rec, fm, view)
        local same = rec and self.rec and self.rec.id == rec.id
        self.rec, self.fm, self.view = rec, fm, view
        local shown = rec ~= nil
        for _, f in ipairs({ self.title, self.rep, self.meta, self.routeButton, self.mapButton, area }) do f:SetShown(shown) end
        self.chainToggle:SetShown(shown)
        self.empty:SetShown(not shown)
        if not shown then
            area:ReleaseAll()
            self.chain:Hide()
            self.reqLines, self.items, self.sections = {}, {}, {}
            local groups = fm and fm.groups or {}
            self.empty:SetText(R.UI.Style.EmptyText(groups))
            return
        end
        self.title:SetText(rec.name or "")
        self.rep:SetText("+" .. UI.FormatNumber(rec.rep or 0))
        self.meta:SetText(Meta(rec))
        Actions(self, rec)
        local offset = area:GetScroll()
        Layout(self)
        if same then area:SetScroll(offset) else area:ScrollToTop() end
    end

    function page:Sections()
        return self.sections
    end

    function page:SectionText(title)
        for _, s in ipairs(self.sections) do
            if s.titleText == title then return s.text end
        end
    end

    area:HookScript("OnSizeChanged", function()
        if page.rec then
            local offset = area:GetScroll()
            Layout(page)
            area:SetScroll(offset)
        end
    end)
end

function R.UI.DetailPage(parent, handlers)
    handlers = handlers or {}
    local S = R.UI.Style
    local page = CreateFrame("Frame", nil, parent, "InsetFrameTemplate")
    page.reqLines, page.items, page.sections = {}, {}, {}
    UI.SkinInset(page)
    UI.SkinPanel(page, { inset = true })
    Header(page)
    Buttons(page, handlers)
    page.scroll = UI.ScrollArea(page)
    page.scroll:SetPoint("TOPLEFT", page, "TOPLEFT", PAD_X, -SCROLL_TOP)
    page.scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -SCROLL_RIGHT, SCROLL_BOTTOM)
    page.empty = S.Font(page, "GameFontHighlight", "grey")
    page.empty:SetPoint("TOPLEFT", page, "TOPLEFT", PAD_X, -PAD_TOP)
    page.empty:Hide()
    page.chain = R.UI.ChainList(page.scroll.content)
    page.chain:Hide()
    Methods(page, handlers)
    return page
end
