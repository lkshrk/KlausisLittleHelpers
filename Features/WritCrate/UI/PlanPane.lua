local _, ns = ...
local UI = ns.UI
local WP = ns.WritPage

local STRETCH = "UIMenuButtonStretchTemplate"
local BUTTON_H, RESET_W, CREATE_W = 22, 78, 176
local CREATE_LABEL = "Create Auctionator list"

local function Tip(title, detail)
    local lines = { { left = title, gold = true } }
    if detail then lines[2] = { left = detail, grey = true } end
    return lines
end

local function NewLine(parent)
    local S = UI.Style
    local line = CreateFrame("Frame", nil, parent)
    line.left = S.Text(line, "body", "white")
    line.left:SetPoint("TOPLEFT", line, "TOPLEFT", 0, 0)
    line.left:SetWordWrap(true)
    line.right = S.Text(line, "body", "white")
    line.right:SetPoint("TOPRIGHT", line, "TOPRIGHT", 0, 0)
    line.right:SetJustifyH("RIGHT")
    line.right:SetWordWrap(false)
    return line
end

local function PaintLeft(fs, spec)
    local S = UI.Style
    if spec.warn then
        local w = UI.Palette.warn
        fs:SetTextColor(w[1], w[2], w[3])
    else
        fs:SetTextColor(S.Color((spec.gold and "gold") or ((spec.label or spec.grey) and "grey") or "white"))
    end
end

local function PlaceLine(line, spec, width, y)
    line:SetPoint("TOPLEFT", line:GetParent(), "TOPLEFT", 0, -y)
    line.right:SetText(spec.right or "")
    local rightW = (spec.right or "") ~= "" and UI.TextWidth(line.right) + UI.Layout.GROUP_GAP or 0
    PaintLeft(line.left, spec)
    line.left:SetWidth(math.max(1, width - rightW))
    line.left:SetText(spec.left or "")
    local h = math.max(line.left:GetStringHeight(), line.right:GetStringHeight())
    line:SetSize(width, h)
    return h
end

local function Create(parent, width, height, handlers)
    local S, Lay = UI.Style, UI.Layout
    local p = CreateFrame("Frame", nil, parent)
    p:SetSize(width, height)
    p.fill = UI.PanelFill(p, "BACKGROUND", UI.Palette.raise, UI.TILE_ALPHA)
    p.fill:SetAllPoints(p)
    p.title = S.Text(p, "body", "gold")
    p.title:SetPoint("TOPLEFT", p, "TOPLEFT", Lay.LABEL_X, -6)
    p.title:SetText("Selected plan")

    p.reset = S.Button(p, { text = "Reset", width = RESET_W, template = STRETCH, onClick = function() handlers.onReset() end,
        tooltip = Tip("Reset", "Clears the amount and the plan.") })
    p.reset:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", Lay.LABEL_X, Lay.ROW_GAP)
    p.create = S.Button(p, { text = CREATE_LABEL, width = CREATE_W, template = STRETCH, onClick = function() handlers.onCreate() end,
        tooltip = function(self) return self.tipLines end })
    p.create:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -Lay.LABEL_X, Lay.ROW_GAP)

    p.area = UI.ScrollArea(p)
    local room = height - Lay.ROW_GAP - BUTTON_H - Lay.GROUP_GAP - Lay.HEADER_H
    p.area:SetPoint("TOPLEFT", p, "TOPLEFT", Lay.LABEL_X, -Lay.HEADER_H)
    p.area:SetSize(width - Lay.LABEL_X, room)
    local contentW = p.area:ContentWidth()
    p.area.content:SetWidth(contentW)
    p.summary = S.Text(p.area.content, "body", "white")
    p.summary:SetPoint("TOPLEFT", p.area.content, "TOPLEFT", 0, 0)
    p.summary:SetWidth(contentW)
    p.summary:SetWordWrap(true)

    function p:Update(ds, planLines)
        local area, pad = self.area, WP.UI.Layout.LINE_PAD
        area:ReleaseAll()
        local text = ds.summary and ds.summary.text or ""
        self.summary:SetText(text)
        local y = text ~= "" and self.summary:GetStringHeight() + Lay.GROUP_GAP or 0
        for _, spec in ipairs(planLines or {}) do
            local line = area:Acquire("line", NewLine)
            y = y + PlaceLine(line, spec, contentW, y) + pad
        end
        area:SetContentHeight(y)
        self.create:SetActive(ds.createOn and true or false)
        self.create.tipLines = Tip(CREATE_LABEL, ds.createOn and "Makes an Auctionator shopping list of the plan." or ds.createTip)
    end

    return p
end

WP.UI.PlanPane = Create
