local _, ns = ...
local UI = ns.UI

local PAD = 8
local MAX_LETTERS = 4000

function UI.TextArea(parent, width, height, opts)
    opts = opts or {}
    local host = CreateFrame("Button", nil, parent)
    host:SetSize(width, height)
    local fill = UI.PanelFill(host, "BACKGROUND", UI.Palette.bg)
    fill:SetAllPoints(host)
    UI.SkinReplaces(host, fill, UI.Border(host, unpack(UI.Palette.line)))
    UI.SkinEditBox(host)

    local area = UI.ScrollArea(host)
    area:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -PAD)
    local box = CreateFrame("EditBox", nil, area.content)
    box:SetPoint("TOPLEFT", area.content, "TOPLEFT", 0, 0)
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    box:SetMaxLetters(opts.maxLetters or MAX_LETTERS)
    UI.Style.SetText(box, "body")
    host.area, host.box = area, box
    host.hint = UI.Style.Text(area.content, "body", "grey")
    host.hint:SetPoint("TOPLEFT", area.content, "TOPLEFT", 0, 0)
    host.hint:SetText(opts.placeholder or "")

    local function Hint()
        host.hint:SetShown((box:GetText() or "") == "")
    end

    -- the cursor can move below the text before the client has grown the box
    local function Fit(bottom)
        area:SetContentHeight(math.max(area:GetHeight(), box:GetHeight(), bottom or 0))
    end

    local function Resize()
        area:SetSize(math.max(0, host:GetWidth() - 2 * PAD), math.max(0, host:GetHeight() - 2 * PAD - (opts.foot or 0)))
        area.content:SetWidth(area:ContentWidth())
        box:SetWidth(area:ContentWidth())
        host.hint:SetWidth(area:ContentWidth())
        Fit()
    end

    function host:SetText(text)
        box:SetText(text or "")
        box:SetCursorPosition(0)
        Hint()
        Fit()
        area:ScrollToTop()
    end

    function host:GetText()
        return box:GetText() or ""
    end

    function host:Insert(text)
        box:SetFocus()
        box:Insert(text)
        if opts.onChange then opts.onChange(self:GetText()) end
    end

    --- Inserts text at the cursor with a space on each side that lacks one.
    function host:InsertWord(text)
        local all, at = self:GetText(), box:GetCursorPosition()
        local before = at > 0 and not all:sub(at, at):find("%s") and " " or ""
        local after = all:sub(at + 1, at + 1):find("%s") and "" or " "
        self:Insert(before .. text .. after)
    end

    function host:SetRowWidth(rowWidth)
        self:SetWidth(rowWidth)
        Resize()
    end

    box:SetScript("OnTextChanged", function(_, userInput)
        Hint()
        Fit()
        if userInput == true and opts.onChange then opts.onChange(host:GetText()) end
    end)
    box:SetScript("OnCursorChanged", function(_, _, y, _, h)
        y, h = ns.Plain.Number(y), ns.Plain.Number(h)
        if not y or not h then return end
        local top, view = -y, area:GetHeight()
        Fit(top + h)
        if top < area:GetScroll() then
            area:SetScroll(top)
        elseif top + h > area:GetScroll() + view then
            area:SetScroll(top + h - view)
        end
    end)
    box:SetScript("OnSizeChanged", function() Fit() end)
    box:SetScript("OnEscapePressed", function() box:ClearFocus() end)
    host:SetScript("OnClick", function() box:SetFocus() end)
    host:SetScript("OnHide", function() box:ClearFocus() end)
    host:SetScript("OnSizeChanged", Resize)

    Resize()
    return host
end
