local _, ns = ...

local UI = {}
ns.UI = UI

local ACCENT = { 0.05, 0.82, 0.62 }
UI.HOVER_ALPHA = 0.06
UI.RULE_ALPHA = 0.5
UI.IDLE_ALPHA = 0.6
UI.DISABLED_ALPHA = 0.35
UI.TILE_ALPHA = 0.6
UI.TRACK_ALPHA = 0.25
UI.SELECTED_ALPHA = 0.15
UI.WATCHER_ALPHA = 0.7
UI.EDGE_ALPHA = 0.8
UI.GLASS_ALPHA = 0.3
UI.Layout = { PAD = 14, GROUP_GAP = 10, ROW_GAP = 4, BOTTOM = 10, LABEL_X = 10, HEADER_H = 26, STATUS_ICON = 14, SMALL_ICON = 12 }
local FALLBACK_FONT = "Fonts\\FRIZQT__.TTF"

function UI.Accent()
    return ACCENT[1], ACCENT[2], ACCENT[3]
end

function UI.OnLooksChanged() end
function UI.SkinFont() end
function UI.Skinned() return false end

function UI.RuleColor()
    if UI.Skinned() then
        local r, g, b = UI.Accent()
        return r, g, b, UI.RULE_ALPHA
    end
    local c = UI.Palette.line
    return c[1], c[2], c[3], c[4] or 1
end

function UI.PaintRule(tex)
    tex:SetColorTexture(UI.RuleColor())
end

function UI.CheckColor()
    if UI.Skinned() then return UI.Accent() end
    return 1, 1, 1
end

UI.Plural = ns.Numbers.Plural

function UI.Minutes(minutes)
    if minutes < 60 then return minutes .. " min" end
    return ("%dh %02dm"):format(math.floor(minutes / 60), minutes % 60)
end

UI.FormatNumber = ns.Numbers.Format
UI.FormatDecimal = ns.Numbers.Decimal

function UI.HexCode(r, g, b)
    return ("%02x%02x%02x"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end

function UI.FormatMoney(copper)
    copper = math.floor((copper or 0) + 0.5)
    if copper >= 10000 then
        local silver = math.floor((copper + 50) / 100)
        return ("%sg %02ds"):format(UI.FormatNumber(math.floor(silver / 100)), silver % 100)
    end
    local s, c = math.floor(copper / 100), copper % 100
    if s > 0 then return ("%ds %02dc"):format(s, c) end
    return ("%dc"):format(c)
end

function UI.FontPath()
    return _G.STANDARD_TEXT_FONT or FALLBACK_FONT
end

local OTHER_SCRIPT = { ruRU = true, koKR = true, zhCN = true, zhTW = true }

-- Font addons replace STANDARD_TEXT_FONT; other scripts still need the client's choice.
function UI.ClientFontPath()
    if _G.GetLocale and OTHER_SCRIPT[_G.GetLocale()] then return UI.FontPath() end
    return FALLBACK_FONT
end

local ARROW_ATLASES = { "common-dropdown-a-button", "common-dropdown-classic-a-buttonDown" }
local EUI_ARROW = "Azerite-PointingArrow"
local ARROW_FILE = "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up"

function UI.SetArrowTexture(tex)
    local atlasInfo = _G.C_Texture and _G.C_Texture.GetAtlasInfo
    if atlasInfo and tex.SetAtlas then
        if UI.Skinned and UI.Skinned() and atlasInfo(EUI_ARROW) then
            tex:SetAtlas(EUI_ARROW)
            return EUI_ARROW
        end
        for _, name in ipairs(ARROW_ATLASES) do
            if atlasInfo(name) then
                tex:SetAtlas(name)
                return name
            end
        end
    end
    tex:SetTexture(ARROW_FILE)
    return ARROW_FILE
end

local FONT_OBJECTS = { [10] = "GameFontHighlightSmall", [12] = "GameFontHighlight", [16] = "GameFontNormalLarge", [20] = "GameFontNormalHuge" }

local function ScaleSize(size)
    size = size or 12
    if not FONT_OBJECTS[size] then error("UI.Font: size " .. tostring(size) .. " is not on the type scale (10, 12, 16, 20)", 3) end
    return size
end

function UI.FontObject(size)
    local obj = _G[FONT_OBJECTS[ScaleSize(size)]]
    if type(obj) == "table" then return obj end
end

function UI.TextWidth(fs)
    return fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
end

function UI.IsCut(fs, width)
    width = width or fs:GetWidth()
    return width > 0 and UI.TextWidth(fs) > width + 0.5
end

function UI.Font(parent, size, r, g, b, a)
    size = ScaleSize(size)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    local obj = UI.FontObject(size)
    if obj then fs:SetFontObject(obj) else fs:SetFont(UI.FontPath(), size, "") end
    fs:SetTextColor(r or 1, g or 1, b or 1, a or 1)
    UI.SkinFont(fs)
    return fs
end

function UI.Solid(parent, layer, r, g, b, a)
    local tex = parent:CreateTexture(nil, layer or "BACKGROUND")
    tex:SetColorTexture(r, g, b, a or 1)
    return tex
end

function UI.IsMouseFocus(frame, withChildren)
    local foci = _G.GetMouseFoci and _G.GetMouseFoci() or { _G.GetMouseFocus and _G.GetMouseFocus() or nil }
    for _, focus in ipairs(foci) do
        local f = focus
        while f do
            if f == frame then return true end
            if not withChildren then break end
            f = f.GetParent and f:GetParent() or nil
        end
    end
    return false
end

function UI.HoverWash(frame, opts)
    local manual = opts and opts.manual
    local tex = frame:CreateTexture(nil, manual and "BACKGROUND" or "HIGHLIGHT")
    tex:SetColorTexture(1, 1, 1, UI.HOVER_ALPHA)
    tex:SetBlendMode("BLEND")
    tex:SetAllPoints(frame)
    if manual then tex:Hide() end
    return tex
end

function UI.Border(frame, r, g, b, a)
    local edges = {}
    local function Edge(p1, p2, w, h)
        local t = frame:CreateTexture(nil, "BORDER")
        t:SetPoint(p1)
        t:SetPoint(p2)
        if w then t:SetWidth(w) end
        if h then t:SetHeight(h) end
        edges[#edges + 1] = t
    end
    Edge("TOPLEFT", "TOPRIGHT", nil, 1)
    Edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1)
    Edge("TOPLEFT", "BOTTOMLEFT", 1, nil)
    Edge("TOPRIGHT", "BOTTOMRIGHT", 1, nil)
    local border = {}
    function border.SetColor(_, cr, cg, cb, ca)
        for _, t in ipairs(edges) do t:SetColorTexture(cr, cg, cb, ca or 1) end
    end
    function border.Hide()
        for _, t in ipairs(edges) do t:Hide() end
    end
    border:SetColor(r, g, b, a)
    return border
end

local scaledFrom

local function RestoreTooltipScale()
    if scaledFrom then
        GameTooltip:SetScale(scaledFrom)
        scaledFrom = nil
    end
end

local restoreHooked

function UI.ShowItemTooltip(owner, itemID, extra)
    RestoreTooltipScale()
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(itemID)
    if type(extra) == "table" then
        GameTooltip:AddLine(" ")
        for _, line in ipairs(extra) do
            local r, g, b = UI.Style.Color(line[2] or "white")
            GameTooltip:AddLine(line[1], r, g, b, true)
        end
    elseif extra then
        GameTooltip:AddLine(" ")
        local r, g, b = UI.Style.Color("white")
        GameTooltip:AddLine(extra, r, g, b, true)
    end
    GameTooltip:Show()
end

--- Shows the game's quest tooltip plus extra { text, colorName } lines; false when the client shows none.
function UI.ShowQuestTooltip(owner, questID, extra)
    if type(GameTooltip.SetHyperlink) ~= "function" or type(GameTooltip.NumLines) ~= "function" then return false end
    RestoreTooltipScale()
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, "quest:" .. questID)
    if not ok or (ns.Plain.Number(GameTooltip:NumLines()) or 0) == 0 then
        GameTooltip:Hide()
        return false
    end
    if extra and #extra > 0 then
        GameTooltip:AddLine(" ")
        for _, line in ipairs(extra) do
            local r, g, b = UI.Style.Color(line[2] or "white")
            GameTooltip:AddLine(line[1], r, g, b, true)
        end
    end
    GameTooltip:Show()
    return true
end

--- Puts the quest's link into the open chat box on a chat-link click; true when it did.
function UI.LinkQuest(questID)
    if not (_G.IsModifiedClick and _G.IsModifiedClick("CHATLINK")) then return false end
    local ok, link = pcall(function() return _G.GetQuestLink and ns.Plain.Text(_G.GetQuestLink(questID)) end)
    if not (ok and link) then return false end
    local util = _G.ChatFrameUtil
    local insert = util and util.InsertLink or _G.ChatEdit_InsertLink
    return type(insert) == "function" and insert(link) and true or false
end

function UI.ShowCurrencyTooltip(owner, currencyID)
    RestoreTooltipScale()
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetCurrencyByID(currencyID)
    GameTooltip:Show()
end

--- anchor: a GameTooltip anchor such as "ANCHOR_TOP"; default "ANCHOR_RIGHT".
function UI.ShowTooltip(owner, text, anchor)
    RestoreTooltipScale()
    GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
    GameTooltip:SetText(text, 1, 1, 1, 1, true)
    GameTooltip:Show()
end

--- below: true opens it under owner with left edges aligned instead of to its right.
function UI.PinTooltip(name, point, seconds, instruction, extra)
    local P = ns.Plain
    local lines = { { left = P.Text(name) or "Map location", gold = true }, pinTooltip = true }
    if not point and not instruction then
        lines[#lines + 1] = { left = "No map location known.", grey = true }
        return lines
    end
    local parts = {}
    local x, y = point and P.Number(point.x), point and P.Number(point.y)
    if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
        parts[#parts + 1] = ("%.1f, %.1f"):format(x * 100, y * 100)
    end
    local t = P.Number(seconds)
    if t and t >= 0 and t < 1e7 then
        parts[#parts + 1] = (t < 60 and "<1 min" or UI.Minutes(math.ceil(t / 60))) .. " away"
    end
    if #parts > 0 then lines[#lines + 1] = { left = table.concat(parts, UI.Style.SEP) } end
    if instruction then
        lines[#lines + 1] = { left = instruction, grey = true }
    elseif ns.Waypoints.Provider() then
        lines[#lines + 1] = { left = "Click to mark on the map.", grey = true }
    else
        lines[#lines + 1] = { left = "No waypoint addon or game waypoint to mark with.", grey = true }
    end
    if extra then lines[#lines + 1] = { left = extra, grey = true } end
    if InCombatLockdown() then lines[#lines + 1] = { left = "Runs after combat.", grey = true } end
    return lines
end

function UI.ShowLinesTooltip(owner, lines, below)
    RestoreTooltipScale()
    if below then
        GameTooltip:SetOwner(owner, "ANCHOR_NONE")
        GameTooltip:ClearAllPoints()
        GameTooltip:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -4)
    else
        GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    end
    local C = UI.Style.Color
    local gr, gg, gb = C("grey")
    local wr, wg, wb = C("white")
    for _, l in ipairs(lines) do
        local rr, rg, rb = wr, wg, wb
        if l.rightColor then rr, rg, rb = C(l.rightColor) end
        if l.right and l.label then
            GameTooltip:AddDoubleLine(l.left, l.right, gr, gg, gb, rr, rg, rb)
        elseif l.right then
            GameTooltip:AddDoubleLine(l.left, l.right, wr, wg, wb, rr, rg, rb)
        elseif l.warn then
            local w = UI.Palette.warn
            GameTooltip:AddLine(l.left, w[1], w[2], w[3], true)
        elseif l.green then
            local r, g, b = C("green")
            GameTooltip:AddLine(l.left, r, g, b, true)
        elseif l.grey then
            GameTooltip:AddLine(l.left, gr, gg, gb, true)
        elseif l.header then
            local r, g, b = UI.Accent()
            GameTooltip:AddLine(l.left, r, g, b)
        elseif l.gold then
            local r, g, b = C("gold")
            GameTooltip:AddLine(l.left, r, g, b)
        elseif l.color then
            local r, g, b = C(l.color)
            GameTooltip:AddLine(l.left, r, g, b, true)
        else
            GameTooltip:AddLine(l.left, wr, wg, wb, true)
        end
    end
    GameTooltip:Show()
    local screen = UIParent and UIParent:GetHeight()
    local h = GameTooltip:GetHeight()
    if type(screen) == "number" and type(h) == "number" and h > screen * 0.95 then
        if not restoreHooked then
            GameTooltip:HookScript("OnHide", RestoreTooltipScale)
            restoreHooked = true
        end
        scaledFrom = scaledFrom or GameTooltip:GetScale()
        GameTooltip:SetScale(scaledFrom * screen * 0.95 / h)
    end
end

function UI.HideTooltip()
    GameTooltip:Hide()
    RestoreTooltipScale()
end

local pending, pendingOrder, watcher = {}, {}, nil

local function Flush()
    local order = pendingOrder
    local jobs = pending
    pending, pendingOrder = {}, {}
    for _, key in ipairs(order) do
        local fn = jobs[key]
        if fn then
            jobs[key] = nil
            xpcall(fn, _G.geterrorhandler())
        end
    end
end

--- Runs fn now out of combat, else once after combat ends; the latest call per key wins.
function UI.Defer(key, fn)
    if not (_G.InCombatLockdown and _G.InCombatLockdown()) then
        pending[key] = nil
        fn()
        return
    end
    if pending[key] == nil then pendingOrder[#pendingOrder + 1] = key end
    pending[key] = fn
    if not watcher then
        watcher = CreateFrame("Frame")
        watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
        watcher:SetScript("OnEvent", Flush)
    end
end
