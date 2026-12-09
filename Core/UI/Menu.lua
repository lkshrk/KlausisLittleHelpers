local _, ns = ...
local UI = ns.UI

local fallbackMenu
local MENU_ROW_H = 20
local MENU_MAX_ROWS = 20
local MENU_TEXT_PAD = 8
local MENU_RIGHT_GAP = 12
local menuClosedHandlers = {}

local function InCombat()
    return _G.InCombatLockdown and _G.InCombatLockdown() and true or false
end

local function OnMenuShow(self)
    self:RegisterEvent("GLOBAL_MOUSE_DOWN")
    if not InCombat() then
        self:EnableKeyboard(true)
        self:SetPropagateKeyboardInput(true)
    end
end

local function OnMenuHide(self)
    self:UnregisterEvent("GLOBAL_MOUSE_DOWN")
    if not InCombat() then self:EnableKeyboard(false) end
    self.owner = nil
    for _, fn in ipairs(menuClosedHandlers) do fn() end
end

local function OnMenuKey(self, key)
    if InCombat() then return end
    if key == "ESCAPE" then
        self:SetPropagateKeyboardInput(false)
        self:Hide()
    else
        self:SetPropagateKeyboardInput(true)
    end
end

local function OnMenuMouseDown(self)
    local owner = self.owner
    if self:IsMouseOver() or (owner and owner.IsMouseOver and owner:IsMouseOver()) then return end
    self:Hide()
end

local function RightKind(item)
    if item.right then return "text" end
    if item.checked ~= nil or item.isActive ~= nil then return "check" end
end

local function FillMenu(menu)
    local rr, rg, rb, ra = UI.RuleColor()
    local cr, cg, cb = UI.CheckColor()
    for i = 1, menu.rows do
        local item = menu.items[menu.offset + i]
        local button = menu.buttons[i]
        button.item = item
        button.text:SetWidth(math.max(1, menu.textWidth))
        button.text:SetText(item.text or "")
        local kind = RightKind(item)
        button.right:SetText(kind == "text" and item.right or "")
        button.rule:SetShown(item.divider == true)
        button.rule:SetColorTexture(rr, rg, rb, ra)
        button.check:SetShown(item.checked == true or (item.isActive == true and kind == "check"))
        button.check:SetVertexColor(cr, cg, cb)
        if item.isActive or item.checked then button.text:SetTextColor(UI.Accent()) else button.text:SetTextColor(UI.Style.Color("white")) end
        local alpha = item.disabled and UI.DISABLED_ALPHA or 1
        button.text:SetAlpha(alpha)
        button.right:SetAlpha(alpha)
        button:EnableMouse(not item.title and not item.divider and not item.disabled)
        button:Show()
    end
    for i = menu.rows + 1, #menu.buttons do menu.buttons[i]:Hide() end
end

local function Measure(menu, text)
    menu.measure:SetText(text or "")
    return UI.TextWidth(menu.measure)
end

local function ContentWidths(menu)
    local textW, rightW = 0, 0
    local checkW = UI.Textures.DrawSize("checkmark", 12)
    for _, item in ipairs(menu.items) do
        if not item.divider then
            textW = math.max(textW, Measure(menu, item.text))
            local kind = RightKind(item)
            if kind == "text" then
                rightW = math.max(rightW, Measure(menu, item.right))
            elseif kind == "check" then
                rightW = math.max(rightW, checkW)
            end
        end
    end
    return textW, rightW
end

local function FitMenu(menu)
    local owner = menu.owner
    local base = menu.exactWidth and owner:GetWidth() or math.max(owner:GetWidth(), 120)
    local textW, rightW = ContentWidths(menu)
    local reserve = rightW > 0 and rightW + MENU_RIGHT_GAP or 0
    local width = math.max(base, math.ceil(textW + reserve + MENU_TEXT_PAD * 2))
    menu.textWidth = width - MENU_TEXT_PAD * 2 - reserve
    for i = 1, menu.rows do menu.buttons[i]:SetWidth(width) end
    menu:SetSize(width, menu.rows * MENU_ROW_H + 2)
end

local function OnMenuClick(button)
    local item = button.item
    if not item or item.title or item.divider or item.disabled then return end
    if item.checked ~= nil then
        if item.onClick then item.onClick() end
        item.checked = not item.checked
        if fallbackMenu:IsShown() then
            FitMenu(fallbackMenu)
            FillMenu(fallbackMenu)
        end
        return
    end
    fallbackMenu:Hide()
    if item.onClick then item.onClick() end
end

local function OnMenuWheel(menu, delta)
    local offset = math.max(0, math.min(#menu.items - menu.rows, menu.offset - delta))
    if offset == menu.offset then return end
    menu.offset = offset
    FillMenu(menu)
end

local function OpenFallbackMenu(owner, items, exactWidth)
    if not fallbackMenu then
        fallbackMenu = CreateFrame("Frame", nil, UIParent)
        fallbackMenu:SetFrameStrata("FULLSCREEN_DIALOG")
        fallbackMenu:EnableMouse(true)
        fallbackMenu:EnableMouseWheel(true)
        fallbackMenu:Hide()
        fallbackMenu:SetClampedToScreen(true)
        local bg = UI.Palette.bg
        UI.Solid(fallbackMenu, "BACKGROUND", bg[1], bg[2], bg[3], 1):SetAllPoints()
        fallbackMenu.border = UI.Border(fallbackMenu, 1, 1, 1, 0.25)
        if UI.SkinPanel then UI.SkinPanel(fallbackMenu) end
        fallbackMenu.buttons = {}
        fallbackMenu.measure = UI.Style.Text(fallbackMenu, "body")
        fallbackMenu.measure:Hide()
        fallbackMenu:SetScript("OnShow", OnMenuShow)
        fallbackMenu:SetScript("OnHide", OnMenuHide)
        fallbackMenu:SetScript("OnEvent", OnMenuMouseDown)
        fallbackMenu:SetScript("OnKeyDown", OnMenuKey)
        fallbackMenu:SetScript("OnMouseWheel", OnMenuWheel)
        UI.OnLooksChanged(function()
            if fallbackMenu:IsShown() then FillMenu(fallbackMenu) end
        end)
    end
    local menu = fallbackMenu
    menu.items, menu.offset, menu.rows = items, 0, math.min(#items, MENU_MAX_ROWS)
    menu.owner, menu.exactWidth = owner, exactWidth
    for i = 1, menu.rows do
        local button = menu.buttons[i]
        if not button then
            button = CreateFrame("Button", nil, menu)
            button:SetHeight(MENU_ROW_H)
            UI.HoverWash(button)
            button.text = UI.Style.Text(button, "body")
            button.text:SetPoint("LEFT", button, "LEFT", MENU_TEXT_PAD, 0)
            button.text:SetJustifyH("LEFT")
            button.text:SetWordWrap(false)
            button.right = UI.Style.Text(button, "body")
            button.right:SetPoint("RIGHT", button, "RIGHT", -MENU_TEXT_PAD, 0)
            button.right:SetJustifyH("RIGHT")
            button.check = button:CreateTexture(nil, "OVERLAY")
            button.check:SetPoint("RIGHT", button, "RIGHT", -MENU_TEXT_PAD, 0)
            UI.Textures.Apply(button.check, "checkmark")
            local size = UI.Textures.DrawSize("checkmark", 12)
            button.check:SetSize(size, size)
            button.check:Hide()
            local line = UI.Palette.line
            button.rule = UI.Solid(button, "ARTWORK", line[1], line[2], line[3], line[4] or 1)
            button.rule:SetHeight(1)
            button.rule:SetPoint("LEFT", button, "LEFT", MENU_TEXT_PAD, 0)
            button.rule:SetPoint("RIGHT", button, "RIGHT", -MENU_TEXT_PAD, 0)
            button.rule:Hide()
            button:SetScript("OnClick", OnMenuClick)
            menu.buttons[i] = button
        end
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", menu, "TOPLEFT", 0, -(i - 1) * MENU_ROW_H - 1)
    end
    FitMenu(menu)
    FillMenu(menu)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
    menu:Show()
end

function UI.CloseMenus()
    if fallbackMenu then fallbackMenu:Hide() end
end

function UI.IsMenuOpen(owner)
    if not (fallbackMenu and fallbackMenu:IsShown()) then return false end
    return owner == nil or fallbackMenu.owner == owner
end

function UI.OnMenuClosed(fn)
    menuClosedHandlers[#menuClosedHandlers + 1] = fn
end

function UI.DropdownMenu(anchor, items)
    if UI.IsMenuOpen(anchor) or #items == 0 then
        UI.CloseMenus()
        return
    end
    OpenFallbackMenu(anchor, items, true)
end

function UI.ContextMenu(owner, items)
    if _G.MenuUtil and _G.MenuUtil.CreateContextMenu then
        _G.MenuUtil.CreateContextMenu(owner, function(_, root)
            for _, item in ipairs(items) do
                if item.title then
                    root:CreateTitle(item.text)
                elseif item.isActive ~= nil then
                    local desc = root:CreateRadio(item.text, function() return item.isActive == true end, function()
                        if not item.disabled and item.onClick then item.onClick() end
                    end)
                    if item.disabled and desc and desc.SetEnabled then desc:SetEnabled(false) end
                else
                    local desc = root:CreateButton(item.text, function()
                        if not item.disabled and item.onClick then item.onClick() end
                    end)
                    if item.disabled and desc and desc.SetEnabled then desc:SetEnabled(false) end
                end
            end
        end)
        return
    end
    OpenFallbackMenu(owner, items)
end
