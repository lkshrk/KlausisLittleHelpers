local F = assert(loadfile(".tools/tests/frames.lua"))()
F.Install()
addon("Core/UI.lua"); addon("Core/Theme.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "Menu", "ScrollBar" }) do addon("Core/UI/" .. f .. ".lua") end
local Pack = setfenv(assert(loadfile(".tools/tests/icon_pack.lua")), getfenv(1))()
ns.IconPacked = { names = Pack({ [136225] = "spell_nature_heal", [132090] = "inv_sword_04" }), ids = Pack({ [132090] = "53,96;2|232455" }) }
addon("Features/IconSearch/Data.lua")
addon("Features/IconSearch/Index.lua")
addon("Features/IconSearch/UI/Grid.lua")

local UI, S, G = ns.UI, ns.IconSearch, ns.IconGrid
eq(G.CELL, 36)
eq(G.GAP, 4)

local copies = {}
local grid = G(UIParent, 600, 300, function(entry, icon) copies[#copies + 1] = { entry = entry, icon = icon } end)
local box = grid.box
grid.bar:SetHeight(300)
eq(box.view:GetStride(), 14, "stride from the width less the bar strip")
eq(box.view.elementSize[1], 36, "element width")
eq(box.view.elementSize[2], 36, "element height")
eq(box.view.hSpacing, 4)
eq(box.view.vSpacing, 4)
eq(box.view.padding[1], UI.Layout.GROUP_GAP, "room above the first row")
eq(box.view.padding[2], UI.Layout.GROUP_GAP, "room below the last row")
eq(grid:Count(), 0)
grid:SetIcons({})
ok(not grid.bar:IsShown(), "bar hidden on an empty grid")

local function Cells()
    local out = {}
    box:ForEachFrame(function(frame) out[#out + 1] = frame end)
    return out
end

grid:SetIcons({ 136225, 132090 })
eq(grid:Count(), 2)
local cells = Cells()
eq(#cells, 2)
eq(cells[1].klhKind, "iconCell")
eq(cells[1].width, 36)
eq(cells[1].height, 36)
eq(cells[1].tex:GetTexture(), 136225)
eq(cells[2].tex:GetTexture(), 132090)
eq(cells[1].clicks[1], "LeftButtonUp")
eq(cells[1].clicks[2], "RightButtonUp")
eq(cells[1].highlight.colorTexture[4], UI.HOVER_ALPHA, "hover wash")
eq(cells[1].highlight.layer, "HIGHLIGHT")

cells[1].scripts.OnClick(cells[1], "LeftButton")
eq(#copies, 1)
eq(copies[1].entry.kind, "icon")
eq(copies[1].entry.value, "136225")
eq(copies[1].icon, 136225)

ok(not cells[1].mark:IsShown() and not cells[2].mark:IsShown(), "nothing marked yet")
grid:Selected(136225)
ok(cells[1].mark:IsShown(), "selected cell marked")
ok(not cells[2].mark:IsShown(), "other cell unmarked")
local ar, ag, ab = UI.Accent()
local edge = (cells[1].mark:GetRegions())
eq(edge.colorTexture[1], ar); eq(edge.colorTexture[2], ag); eq(edge.colorTexture[3], ab)

grid:SetIcons({ 132090, 136225 })
cells = Cells()
ok(not cells[1].mark:IsShown(), "pooled cell with another icon loses the mark")
ok(cells[2].mark:IsShown(), "the mark follows the icon")
eq(cells[1].tex:GetTexture(), 132090, "pooled cell takes its new icon")

grid:SetIcons({ "my_custom_icon" })
cells = Cells()
cells[1].scripts.OnClick(cells[1], "LeftButton")
eq(copies[#copies].entry.kind, "name", "a string icon copies its name")
eq(copies[#copies].entry.value, "my_custom_icon")

local menus = {}
local savedMenu = UI.ContextMenu
UI.ContextMenu = function(owner, items) menus[#menus + 1] = { owner = owner, items = items } end
grid:SetIcons({ 136225, 132090 })
cells = Cells()
cells[1].scripts.OnClick(cells[1], "RightButton")
eq(#menus, 1)
local items = menus[1].items
eq(menus[1].owner, cells[1])
eq(#items, 5)
ok(items[1].title, "title first")
eq(items[1].text, "spell_nature_heal", "file name when no friendly name")
local want = S.Copies(136225)
for i = 1, 4 do
    eq(items[i + 1].text, want[i].text)
    eq(items[i + 1].isActive, nil, "plain entries, not radios")
    eq(items[i + 1].disabled, want[i].value == nil or nil)
end
ok(items[4].disabled and items[5].disabled, "no spells or items: disabled")
local n = #copies
items[2].onClick()
eq(#copies, n + 1)
eq(copies[#copies].entry.kind, "name")
eq(copies[#copies].icon, 136225)

cells[2].scripts.OnClick(cells[2], "RightButton")
eq(menus[2].items[1].text, S.Friendly(132090) or S.FileName(132090))
eq(menus[2].items[4].disabled, nil, "spell entry enabled")
UI.ContextMenu = savedMenu
eq(#copies, n + 1, "right-click alone copies nothing")

local tips, hidden = {}, 0
local savedShow, savedHide = UI.ShowLinesTooltip, UI.HideTooltip
UI.ShowLinesTooltip = function(owner, lines) tips[#tips + 1] = { owner = owner, lines = lines } end
UI.HideTooltip = function() hidden = hidden + 1 end
cells[2].scripts.OnEnter(cells[2])
eq(#tips, 1)
eq(tips[1].owner, cells[2])
local wantLines = S.TipLines(132090)
eq(#tips[1].lines, #wantLines)
eq(tips[1].lines[1].left, wantLines[1].left)
ok(tips[1].lines[1].gold, "gold subject")
cells[2].scripts.OnLeave(cells[2])
eq(hidden, 1)
UI.ShowLinesTooltip, UI.HideTooltip = savedShow, savedHide

local bar = grid.bar
eq(bar.thumb.width, 4)
eq(bar.track.colorTexture[4], UI.TRACK_ALPHA)
ok(not bar:IsShown(), "bar hidden when everything fits")

local many = {}
for i = 1, 14 * 8 do many[i] = 100000 + i end
grid:SetIcons(many)
eq(grid:Count(), 112)
ok(bar:IsShown(), "bar shown when it scrolls")
eq(grid.box:GetScrollPercentage(), 0)
local function ThumbTop()
    for _, pt in ipairs(bar.thumb.points) do if pt[1] == "TOP" or pt[1] == "TOPRIGHT" then return pt[5] end end
end
eq(ThumbTop(), 0)
grid.box:SetScrollPercentage(1)
eq(grid.box:GetScrollPercentage(), 1)
local thumbH = bar.thumb.height
ok(thumbH >= 20, "thumb at least 20 px")
eq(ThumbTop(), -(300 - thumbH), "thumb at the bottom")
grid.box:SetScrollPercentage(0.5)
eq(ThumbTop(), -(300 - thumbH) / 2, "thumb follows the scroll")
box:SetScrollPercentage(0)
eq(ThumbTop(), 0, "thumb follows the box's own scroll")
ok(bar.mouseWheel, "bar takes the wheel")
bar.scripts.OnMouseWheel(bar, -1)
ok(grid.box:GetScrollPercentage() > 0, "wheel on the bar scrolls the grid")
local afterWheel = ThumbTop()
ok(afterWheel < 0, "thumb moves with the wheel")
bar.scripts.OnMouseWheel(bar, 1)
eq(grid.box:GetScrollPercentage(), 0, "wheel up scrolls back")
local cursor, savedCursor, savedTop = 0, _G.GetCursorPosition, bar.GetTop
_G.GetCursorPosition = function() return 0, cursor end
bar.GetTop = function() return 300 end
cursor = 10
bar.scripts.OnMouseDown(bar, "LeftButton")
ok(grid.box:GetScrollPercentage() > 0, "a click below the thumb pages down")
local paged = grid.box:GetScrollPercentage()
cursor = 299
bar.scripts.OnMouseDown(bar, "LeftButton")
ok(grid.box:GetScrollPercentage() < paged, "a click above the thumb pages up")
grid.box:SetScrollPercentage(0)
cursor = 295
bar.scripts.OnMouseDown(bar, "LeftButton")
ok(bar.scripts.OnUpdate, "a press on the thumb starts a drag")
cursor = 250
bar.scripts.OnUpdate(bar)
ok(grid.box:GetScrollPercentage() > 0, "dragging the thumb down scrolls")
bar.scripts.OnMouseUp(bar)
_G.GetCursorPosition, bar.GetTop = savedCursor, savedTop
grid.box:SetScrollPercentage(0)

grid:SetIcons({ 136225 })
eq(grid.box:GetScrollPercentage(), 0, "new icons start at the top")
ok(not bar:IsShown(), "bar hidden again")

local W = assert(loadfile(".tools/tests/repfinder_walk.lua"))()
local CONTROL_OK = setfenv(assert(loadfile(".tools/tests/walk_controls.lua")), getfenv(1))()
local cell = Cells()[1]
eq(W.Kind(cell), "iconCell", "walks see the cell kind")
ok(CONTROL_OK.iconCell(cell), "36 px cell passes the control size check")
cell:SetSize(30, 30)
ok(not CONTROL_OK.iconCell(cell), "seeded: a 30 px cell fails")
cell:SetSize(36, 36)

local accent = UI.Accent
UI.Accent = function() return 0.1, 0.2, 0.3 end
grid:SetIcons({ 132090 })
local pooled = Cells()[1]
eq(pooled, cell, "the cell is pooled")
local border = (pooled.mark:GetRegions())
eq(border.colorTexture[1], 0.1, "a re-used cell takes the current accent")
eq(border.colorTexture[2], 0.2); eq(border.colorTexture[3], 0.3)
UI.Accent = accent

local shown = {}
local show, hide = UI.ShowLinesTooltip, UI.HideTooltip
UI.ShowLinesTooltip = function(owner, lines) shown[#shown + 1] = lines[1].left; show(owner, lines) end
pooled.scripts.OnEnter(pooled)
pooled.mouseOver = true
eq(#shown, 1)
grid:SetIcons({ 136225 })
eq(#shown, 2, "a cell re-used under the mouse shows the tooltip again")
eq(shown[2], "spell_nature_heal", "for its new icon")
pooled.mouseOver = false
grid:SetIcons({ 132090 })
eq(#shown, 2, "a cell not under the mouse leaves the tooltip alone")
pooled.mouseOver = true
GameTooltip:SetOwner(UIParent, "ANCHOR_RIGHT")
grid:SetIcons({ 136225 })
eq(#shown, 2, "a tooltip owned by another frame is left alone")
UI.ShowLinesTooltip, UI.HideTooltip = show, hide

do
    local barW = UI.ScrollBar.WIDTH
    local centred
    for i, width in ipairs({ 600, 517, 803, 401, 44, 517, 600 }) do
        if i <= 5 then centred = G(UIParent, width, 300) else centred:SetRowWidth(width) end
        local stride = centred.box.view:GetStride()
        local content = stride * G.CELL + (stride - 1) * G.GAP
        local _, _, _, left = centred.box:GetPoint(1)
        local _, _, _, right = centred.box:GetPoint(2)
        local rightGap = width - barW - left - content
        ok(-right - barW >= 0 and -right - barW <= rightGap, "the box ends before the scroll bar at width " .. width)
        ok(width < barW + G.CELL or width - barW - content < G.CELL + G.GAP, "the columns fill the width " .. width)
        ok(math.abs(left - rightGap) <= 1, ("the grid is centred at width %d: %s left, %s right"):format(width, left, rightGap))
    end
    local _, _, point, x = centred.bar:GetPoint(1)
    eq(point, "TOPRIGHT"); eq(x, 0)
end
