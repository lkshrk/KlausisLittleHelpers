local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local WIDTH, HEIGHT = 384, 26
local ICON, ICON_X, NAME_X, NAME_W = 20, 4, 30, 146
local STAND_X, STAND_W, BAR_H = 182, 60, 6
local SLOT_X, SLOT, COUNT_X, RIGHT_X = 254, 14, 271, -26
local STAR, STAR_H, STAR_RIGHT, MARKER = 16, 14, -4, 12
local PLAIN_STAR = 8
local WHITE = { 1, 1, 1 }
local ICONS = { available = "questAvailable", repeatable = "questRepeatableNow", progress = "questInProgress", locked = "lockQuest" }

local function State(fm)
    if fm.exalted then return "exalted" end
    if fm.faction.noQuests then return "none" end
    if fm.questsUnavailable then return "nodata" end
    if (fm.available or 0) > 0 then return "available" end
    if fm.allDone then return "done" end
    if (fm.repeatableNow or 0) > 0 then return "repeatable" end
    if (fm.inProgress or 0) > 0 then return "progress" end
    return "locked"
end

local function Quests(n, tail)
    return R.UI.Plural(n, "1 quest " .. tail, "%d quests " .. tail)
end

local function StateLine(fm, state)
    if state == "exalted" then return { left = "Exalted: nothing left to earn.", grey = true } end
    if state == "none" then return { left = "No reputation quests in WoW Forever.", grey = true } end
    if state == "nodata" then return { left = tostring(fm.questsUnavailable), grey = true } end
    if state == "available" then return { left = Quests(fm.available, "to pick up now"), right = R.UI.RepText(fm.repNow or 0), rightColor = "green" } end
    if state == "done" then return { left = "All quests completed.", grey = true } end
    if state == "progress" then return { left = Quests(fm.inProgress, "in progress") } end
    if state == "repeatable" then return { left = "Only repeatable quests to pick up now." } end
    return { left = "Not available yet: needs a higher level, more standing or an earlier quest.", grey = true }
end

local function Upcoming(fm)
    return not fm.exalted and (fm.available or 0) + (fm.repeatableNow or 0) == 0 and fm.upcoming or nil
end

local function ShowsMarker(fm)
    return not fm.questsUnavailable and Upcoming(fm) ~= nil
end

local function Icon(row, content)
    row.icon = content:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ICON, ICON)
    row.icon:SetPoint("LEFT", content, "LEFT", ICON_X, 0)
    UI.Textures.CropIcon(row.icon)
    if content.CreateMaskTexture and row.icon.AddMaskTexture then
        local mask = content:CreateMaskTexture()
        mask:SetAllPoints(row.icon)
        if UI.Textures.Apply(mask, "circleMask") then row.icon:AddMaskTexture(mask) end
    end
end

local function Bar(row, content)
    local bar = CreateFrame("StatusBar", nil, content)
    bar:SetSize(STAND_W, BAR_H)
    bar:SetPoint("BOTTOMLEFT", content, "BOTTOMLEFT", STAND_X, 4)
    bar:SetMinMaxValues(0, 1)
    bar:SetStatusBarTexture((UI.Textures.Asset("barFlat")))
    row.barBg = bar:CreateTexture(nil, "BACKGROUND")
    row.barBg:SetAllPoints()
    row.bar = bar
    UI.SkinBarFill(bar, true)
end

local function Texts(row, content)
    local S = R.UI.Style
    row.name = S.Text(content, "body", "gold")
    row.name:SetPoint("LEFT", content, "LEFT", NAME_X, 0)
    row.name:SetWidth(NAME_W)
    row.name:SetWordWrap(false)
    row.standing = S.Text(content, "small", "gold")
    row.standing:SetPoint("TOPLEFT", content, "TOPLEFT", STAND_X, -3)
    row.standing:SetWidth(STAND_W)
    row.standing:SetWordWrap(false)
    row.count = S.Text(content, "small", "white")
    row.count:SetPoint("LEFT", content, "LEFT", COUNT_X, 0)
    row.count:SetWordWrap(false)
    row.dash = S.Text(content, "body", "grey")
    row.dash:SetPoint("CENTER", content, "LEFT", SLOT_X + SLOT / 2, 0)
    row.dash:SetText("-")
    row.rep = S.Text(content, "small", "green")
    row.rep:SetJustifyH("RIGHT")
    row.rep:SetPoint("RIGHT", content, "RIGHT", RIGHT_X, 0)
    row.statusIcon = content:CreateTexture(nil, "ARTWORK")
    row.marker = content:CreateTexture(nil, "OVERLAY")
    row.marker:SetSize(MARKER, MARKER)
    row.marker:SetPoint("RIGHT", content, "RIGHT", RIGHT_X, 0)
    if not UI.Textures.Apply(row.marker, "upcoming") then row.marker:SetColorTexture(S.Color("gold")) end
    row.marker:Hide()
end

local function SetStatus(row, fm, state)
    local tex, name, w, h = row.statusIcon, ICONS[state], nil, nil
    if state == "exalted" or state == "done" then
        w, h, name = R.UI.MarkDone(tex, SLOT)
    elseif name then
        UI.Textures.Apply(tex, name)
        w, h = UI.Textures.DrawDims(name, SLOT)
    end
    tex.iconName = name
    tex:SetShown(name ~= nil)
    if name then
        local x, y = UI.Textures.GlyphOffset(name, w)
        tex:SetSize(w, h)
        tex:ClearAllPoints()
        tex:SetPoint("CENTER", row.content, "LEFT", SLOT_X + SLOT / 2 + x, y)
    end
    local n = state == "available" and fm.available or state == "progress" and fm.inProgress
        or state == "repeatable" and fm.repeatableNow or nil
    row.count:SetText(n and tostring(n) or "")
    row.count:SetShown(n ~= nil)
    row.dash:SetShown(state == "none" or state == "nodata")
    row.rep:SetText(state == "available" and R.UI.RepText(fm.repNow or 0) or "")
    row.rep:SetShown(state == "available")
    row.marker:SetShown(ShowsMarker(fm))
end

local function Star(row, handlers)
    row.star = UI.IconButton(row, {
        size = STAR, iconSize = STAR,
        tooltip = function()
            return { { left = row.starred and "Remove from favourites" or "Add to favourites", gold = true },
                { left = row.fm and row.fm.faction.name or "", grey = true } }
        end,
        onClick = function()
            if row.fm and handlers.onStar then handlers.onStar(row.fm.faction.id) end
        end,
    })
    row.star:SetPoint("RIGHT", row, "RIGHT", STAR_RIGHT, 0)
    local plain = CreateFrame("Frame", nil, row.star)
    plain:SetSize(PLAIN_STAR, PLAIN_STAR)
    plain:SetPoint("CENTER", row.star, "CENTER", 0, 0)
    local r, g, b = R.UI.Style.Color("gold")
    plain.fill = UI.Solid(plain, "ARTWORK", r, g, b, 1)
    plain.fill:SetAllPoints()
    plain.edge = UI.Border(plain, r, g, b, 1)
    plain:Hide()
    row.plainStar = plain
end

local function SetStar(row, starred)
    row.starred = starred and true or false
    local star, skinned = row.star, UI.Skinned()
    star.idleColor = skinned and row.starred and { R.UI.Style.Color("gold") } or nil
    star.color = skinned and { R.UI.Style.Color("gold") } or WHITE
    star.idleAlpha = row.starred and 1 or UI.IDLE_ALPHA
    star:SetIcon(row.starred and "star" or "starEmpty")
    if star.iconName and not skinned then star.icon:SetSize(STAR, STAR_H) end
    row.plainStar:SetShown(star.iconName == nil)
    row.plainStar.fill:SetShown(row.starred)
end

local function CurrencyTooltip(row, fm)
    local lines = { { left = fm.faction.name or "", gold = true } }
    local held = R.UI.CurrencyText(fm.currency)
    lines[#lines + 1] = { left = held and (held .. " held") or "Amount unknown" }
    local note = fm.faction.note
    if note and note ~= "" then lines[#lines + 1] = { left = note, grey = true } end
    UI.ShowLinesTooltip(row, lines)
end

local function Tooltip(row)
    local fm = row.fm
    if not fm then return end
    if fm.currency then return CurrencyTooltip(row, fm) end
    local lines = { { left = fm.faction.name or "", gold = true } }
    local note = fm.faction.note
    if note and note ~= "" then lines[#lines + 1] = { left = note } end
    local upcoming = Upcoming(fm)
    if upcoming then lines[#lines + 1] = { left = upcoming } end
    lines[#lines + 1] = StateLine(fm, row.state)
    if (row.state == "available" or row.state == "repeatable") and (fm.inProgress or 0) > 0 then
        lines[#lines + 1] = { left = Quests(fm.inProgress, "in progress") }
    end
    if fm.discovered == false then lines[#lines + 1] = { left = "Not met yet", grey = true } end
    UI.ShowLinesTooltip(row, lines)
end

function R.UI.FactionRow(parent, handlers)
    handlers = handlers or {}
    local P = UI.Palette
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(WIDTH, HEIGHT)
    row.bg = UI.PanelFill(row, "BACKGROUND", { P.raise[1], P.raise[2], P.raise[3], UI.TILE_ALPHA })
    row.bg:SetAllPoints()
    UI.HoverWash(row)
    local content = CreateFrame("Frame", nil, row)
    content:SetAllPoints(row)
    row.content = content
    Icon(row, content)
    Bar(row, content)
    Texts(row, content)
    Star(row, handlers)

    function row:Update(fm, starred)
        local S, L = R.UI.Style, ns.RepFinderLogic
        self.fm = fm
        self.icon:SetTexture(fm.faction.icon)
        self.icon:SetDesaturated(fm.discovered == false)
        self.name:SetText(fm.faction.name or "")
        local st = fm.standing or {}
        local r, g, b = S.StandingColor(L.Reaction(st))
        self.bar:SetShown(not fm.currency)
        self.standing:ClearAllPoints()
        if fm.currency then
            self.standing:SetPoint("LEFT", self.content, "LEFT", STAND_X, 0)
            self.standing:SetText(R.UI.CurrencyText(fm.currency) or "")
            self.standing:SetTextColor(S.Color("white"))
        else
            self.standing:SetPoint("TOPLEFT", self.content, "TOPLEFT", STAND_X, -3)
            self.standing:SetText(st.label or "")
            self.standing:SetTextColor(r, g, b, 1)
        end
        self.bar:SetValue(st.capped and 1 or ((st.max or 0) > 0 and (st.cur or 0) / st.max or 0))
        self.barColor = { r, g, b }
        self.bar:SetStatusBarColor(r, g, b, 1)
        self.barBg:SetColorTexture(r, g, b, UI.TRACK_ALPHA)
        self.state = State(fm)
        SetStatus(self, fm, self.state)
        self.content:SetAlpha(fm.exalted and UI.IDLE_ALPHA or 1)
        SetStar(self, starred)
    end

    function row:OnLooksChanged()
        if self.fm then SetStar(self, self.starred) end
        local c = self.barColor
        if c then self.bar:SetStatusBarColor(c[1], c[2], c[3], 1) end
    end
    UI.OnLooksChanged(row)

    row:SetScript("OnEnter", Tooltip)
    row:SetScript("OnLeave", function() UI.HideTooltip() end)
    row:SetScript("OnClick", function(self)
        if not self.fm then return end
        local sound = _G.SOUNDKIT and _G.SOUNDKIT.IG_SPELLBOOK_OPEN
        if sound and _G.PlaySound then _G.PlaySound(sound) end
        if handlers.onOpen then handlers.onOpen(self.fm.faction.id) end
    end)
    return row
end
