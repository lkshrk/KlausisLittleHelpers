local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local WIDTH, HEIGHT = 374, 112
local TEXT_X, TEXT_TOP, NAME_WIDTH = 92, 29, 222
local NAME_LINE, STAND_LINE, META_GAP = 18, 17, 2
local BADGE_RIGHT, BADGE_TOP, BADGE_GAP = -15, -14, 4
local HOVER_ALPHA, EUI_HOVER = 0.25, 0.06
local UPCOMING_GAP = 3

local function Plural(n, one, many)
    return n == 1 and one or many:format(n)
end

local function Meta(fm)
    if fm.questsUnavailable then return "Quest data unavailable" end
    local done, total = fm.done or 0, fm.total or 0
    if fm.allDone then return "All quests done" end
    if total == 0 then return "None right now" end
    if (fm.available or 0) > 0 then return ("%d of %d quests done"):format(done, total) end
    return "None right now" .. R.UI.Style.SEP .. ("%d of %d done"):format(done, total)
end

local function Art(card)
    local S = R.UI.Style
    local P = UI.Palette
    card.art = card:CreateTexture(nil, "BACKGROUND")
    card.art:SetAllPoints()
    card.hl = card:CreateTexture(nil, "HIGHLIGHT")
    card.hl:SetAllPoints()
    card.blizzard = S.Atlas(card.art, "renownCard", P.raise[1], P.raise[2], P.raise[3], 1)
    if card.blizzard and UI.Textures.Apply(card.hl, "renownCard") then
        card.hl:SetBlendMode("ADD")
        card.hl:SetAlpha(HOVER_ALPHA)
    else
        card.hl:SetColorTexture(1, 1, 1, EUI_HOVER)
    end
    card.OnSkinned = function(self)
        self.blizzard = false
        self.art:Hide()
        self.hl:SetColorTexture(1, 1, 1, EUI_HOVER)
        self.hl:SetBlendMode("BLEND")
        self.hl:SetAlpha(1)
    end
    card:SetScript("OnMouseDown", function(self)
        if self.blizzard then UI.Textures.Apply(self.art, "renownCardPressed") end
    end)
    card:SetScript("OnMouseUp", function(self)
        if self.blizzard then UI.Textures.Apply(self.art, "renownCard") end
    end)
    UI.SkinPanel(card)
end

local function Texts(card)
    local S = R.UI.Style
    card.name = S.Font(card, "GameFontHighlightMed2", "white")
    card.name:SetPoint("TOPLEFT", card, "TOPLEFT", TEXT_X, -TEXT_TOP)
    card.name:SetWidth(NAME_WIDTH)
    card.name:SetWordWrap(false)
    card.standing = S.Font(card, "GameFontNormalMed2", "gold")
    card.standing:SetPoint("TOPLEFT", card, "TOPLEFT", TEXT_X, -(TEXT_TOP + NAME_LINE))
    card.count = S.Text(card, "body")
    card.count:SetAlpha(0.72)
    card.count:SetPoint("LEFT", card.standing, "RIGHT", 6, 0)
    card.meta = S.Text(card, "muted")
    card.meta:SetPoint("TOPLEFT", card, "TOPLEFT", TEXT_X, -(TEXT_TOP + NAME_LINE + STAND_LINE + META_GAP))
    card.meta:SetWidth(NAME_WIDTH + 40)
    card.meta:SetWordWrap(false)
    card.upcoming = S.Font(card, "GameFontNormalSmall", "gold")
    card.upcoming:SetPoint("TOPLEFT", card.meta, "BOTTOMLEFT", 0, -UPCOMING_GAP)
    card.upcoming:SetWidth(NAME_WIDTH + 40)
    card.upcoming:SetMaxLines(2)
    card.upcoming:Hide()
end

local function Badge(card)
    local S = R.UI.Style
    card.badgeCount = S.Text(card, "section-title")
    card.badgeCount:SetJustifyH("RIGHT")
    card.badgeCount:SetPoint("TOPRIGHT", card, "TOPRIGHT", BADGE_RIGHT, BADGE_TOP)
    card.questIcon = card:CreateTexture(nil, "OVERLAY")
    card.questIcon:SetSize(16, 16)
    card.questIcon:SetPoint("RIGHT", card.badgeCount, "LEFT", -BADGE_GAP, 0)
    UI.Textures.Apply(card.questIcon, "questAvailable")
    card.check = card:CreateTexture(nil, "OVERLAY")
    card.check:SetSize(20, 19)
    card.check:SetPoint("TOPRIGHT", card, "TOPRIGHT", BADGE_RIGHT, BADGE_TOP)
    if not UI.Textures.Apply(card.check, "checkmark") then UI.Textures.Apply(card.check, "met") end
end

local function SetBadge(card, fm, completed)
    local n = fm.available or 0
    card.check:SetShown(completed)
    local open = not completed and n > 0
    card.questIcon:SetShown(open)
    card.badgeCount:SetShown(open)
    card.badgeCount:SetText(open and tostring(n) or "")
    card.tip = open and Plural(n, "1 quest you can pick up now", "%d quests you can pick up now") or nil
end

function R.UI.FactionCard(parent, onOpen)
    local card = CreateFrame("Button", nil, parent)
    card:SetSize(WIDTH, HEIGHT)
    Art(card)
    card.crest = R.UI.Crest(card)
    card.crest:SetPoint("LEFT", card, "LEFT", 20, 0)
    Texts(card)
    Badge(card)

    function card:Update(fm, completed)
        local S, L = R.UI.Style, ns.RepFinderLogic
        self.fm = fm
        self.name:SetText(fm.faction.name or "")
        local st = fm.standing or {}
        local r, g, b = S.StandingColor(L.Reaction(st))
        self.standing:SetText(st.label or "")
        self.standing:SetTextColor(r, g, b, 1)
        local count = UI.FormatNumber(st.cur or 0) .. " / " .. UI.FormatNumber(st.max or 0)
        if st.start then count = count .. S.SEP .. "not met yet" end
        self.count:SetText(count)
        self.count:SetShown(not st.capped)
        local frac = st.capped and 1 or ((st.max or 0) > 0 and (st.cur or 0) / st.max or 0)
        completed = completed and true or false
        self.crest:Set(fm.faction.icon, frac, r, g, b, completed)
        self.meta:SetText(Meta(fm))
        SetBadge(self, fm, completed)
        local upcoming = not completed and (fm.available or 0) == 0 and fm.upcoming or nil
        self.upcoming:SetText(upcoming or "")
        self.upcoming:SetShown(upcoming ~= nil)
        self.completed = completed
        if self.DesaturateHierarchy then self:DesaturateHierarchy(completed and 1 or 0) end
    end

    card:SetScript("OnEnter", function(self)
        if self.tip then UI.ShowTooltip(self, self.tip) end
    end)
    card:SetScript("OnLeave", function() UI.HideTooltip() end)
    card:SetScript("OnClick", function(self)
        if not self.fm then return end
        local sound = _G.SOUNDKIT and _G.SOUNDKIT.IG_SPELLBOOK_OPEN
        if sound and _G.PlaySound then _G.PlaySound(sound) end
        if onOpen then onOpen(self.fm.faction.id) end
    end)
    return card
end
