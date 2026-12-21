local _, ns = ...
local UI = ns.UI

local HEADER_HEIGHT = 26
local DIVIDER_HEIGHT = 24
local BOX_SIZE = 14
local LABEL_GAP = 8

local function Label(g)
    return ("%s (%s)"):format(g.text:upper(), UI.FormatNumber(g.count))
end

local function Paint(g, hover)
    local P = UI.Palette
    local c = hover and P.text or P.text3
    g.label:SetTextColor(c[1], c[2], c[3], 1)
    local r, gr, b
    if g.color then r, gr, b = g.color[1], g.color[2], g.color[3] else r, gr, b = UI.Accent() end
    g.mark:SetTextColor(r, gr, b, 1)
    g.box.border:SetColor(r, gr, b, 0.6)
end

local function Repaint(g)
    Paint(g, g:IsMouseOver())
end

local function Line(frame, anchor)
    local P = UI.Palette
    local line = UI.Solid(frame, "ARTWORK", P.lineSoft[1], P.lineSoft[2], P.lineSoft[3], 1)
    line:SetHeight(1)
    line:SetPoint("LEFT", anchor, "RIGHT", LABEL_GAP, 0)
    line:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
    return line
end

function UI.GroupHeader(parent, opts)
    opts = opts or {}
    local g = CreateFrame("Button", nil, parent)
    g.width, g.height = opts.width, HEADER_HEIGHT
    g:SetSize(g.width or 0, g.height)
    g:SetMotionScriptsWhileDisabled(true)
    g.text, g.count = opts.text or "", opts.count or 0
    g.collapsed = opts.collapsed and true or false
    g.color = opts.color

    g.box = CreateFrame("Frame", nil, g)
    g.box:SetSize(BOX_SIZE, BOX_SIZE)
    g.box:SetPoint("LEFT", g, "LEFT", 0, 0)
    g.box.border = UI.Border(g.box, 1, 1, 1, 0.6)
    g.mark = UI.Style.Text(g.box, "body")
    g.mark:SetPoint("CENTER", g.box, "CENTER", 0, 0)
    g.label = UI.Style.Text(g, "body")
    g.label:SetPoint("LEFT", g.box, "RIGHT", LABEL_GAP, 0)
    g.line = Line(g, g.label)

    local function Refresh()
        g.mark:SetText(g.collapsed and "+" or "-")
        g.label:SetText(Label(g))
        Repaint(g)
    end

    function g:SetCollapsed(on)
        self.collapsed = on and true or false
        Refresh()
    end
    function g:SetText(text)
        self.text = text or ""
        Refresh()
    end
    function g:SetColor(r, gr, b)
        self.color = { r, gr, b }
        Repaint(self)
    end
    function g:SetCount(n)
        self.count = n or 0
        Refresh()
    end
    function g:IsCollapsed()
        return self.collapsed
    end

    g.OnLooksChanged = Repaint
    UI.OnLooksChanged(g)
    g:SetScript("OnEnter", function(self) Paint(self, true) end)
    g:SetScript("OnLeave", function(self) Paint(self, false) end)
    g:SetScript("OnClick", function(self)
        self:SetCollapsed(not self.collapsed)
        if opts.onToggle then opts.onToggle(self, self.collapsed) end
    end)
    Refresh()
    return g
end

function UI.Divider(parent, opts)
    opts = opts or {}
    local d = CreateFrame("Frame", nil, parent)
    d.width, d.height = opts.width, DIVIDER_HEIGHT
    d:SetSize(d.width or 0, d.height)
    local P = UI.Palette
    d.label = UI.Style.Text(d, "body")
    d.label:SetTextColor(P.text3[1], P.text3[2], P.text3[3])
    d.label:SetPoint("LEFT", d, "LEFT", 0, 0)
    d.line = Line(d, d.label)

    function d:SetText(text)
        self.label:SetText((text or ""):upper())
    end

    d:SetText(opts.text)
    return d
end
