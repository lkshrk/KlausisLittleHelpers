local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "IconButton", "ScrollArea" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Core/ListWindow.lua")
local UI = ns.UI
ns.GetSettings = function() return {} end

local function closeButton(header)
    for _, c in ipairs(header.children) do
        if c.template == "UIPanelCloseButtonNoScripts" then return c end
    end
end

UI.Palette.bg = { 0.13, 0.24, 0.35 }
UI.Palette.panel = { 0.21, 0.32, 0.43 }
UI.Palette.lineSoft = { 0.31, 0.42, 0.53 }
UI.Palette.text2 = { 0.41, 0.52, 0.63 }
local areas, realScroll = {}, UI.ScrollArea
UI.ScrollArea = function(...) local area = realScroll(...); areas[area] = true; return area end
local plain = ns.CreateListWindow({ key = "Plain", title = "Plain", buttons = { { close = true, onClick = function() end } } })
plain:Build()
eq(plain.frame.strata, "MEDIUM", "below the world map (HIGH)"); eq(plain.frame.toplevel, true, "still raises among KLH windows")
UI.ScrollArea = realScroll
local title, panel, divider
for _, child in ipairs(plain.header.children) do
    if child.kind == "FontString" and child.text == "Plain" then title = child end
    if child.kind == "Texture" and child.layer == "BACKGROUND" then panel = child end
    if child.kind == "Texture" and child.layer == "BORDER" then divider = child end
end
ok(title and title.points[1][1] == "CENTER", "list title is centered like other windows")
ok(panel, "list header has a panel background")
ok(divider, "list header has a bottom divider")
for i = 1, 3 do
    eq(panel.colorTexture[i], UI.Palette.panel[i], "list header panel palette")
    eq(divider.colorTexture[i], UI.Palette.lineSoft[i], "list header divider palette")
    eq(title.textColor[i], UI.Palette.text2[i], "list header title palette")
end
eq(panel.colorTexture[4], 1, "list header panel alpha")
eq(divider.colorTexture[4], 1, "list header divider alpha")
eq(title.textColor[4], 1, "list header title alpha")
local background
for _, child in ipairs(plain.frame.children) do
    if child.kind == "Texture" and child.layer == "BACKGROUND" then background = child end
end
for i = 1, 3 do eq(background.colorTexture[i], UI.Palette.bg[i], "list background palette") end
eq(background.colorTexture[4], 1, "list background alpha")
ok(areas[plain.scrollArea] and plain.scrollArea.content == plain.content, "list owns its constructed shared scroll area content")
ok(plain.scrollArea.SetContentHeight and plain.scrollArea.ScrollToTop, "list uses shared scroll area behavior")
local separator = plain:Separator("testSeparator", plain.frame)
eq(separator.colorTexture[1], UI.Palette.line[1], "content dividers use the shared line palette")
eq(plain.settings, nil, "no onSettings, no gear")
eq(plain.SetInfo, nil, "list windows have no info icon")

local opened = 0
local list = ns.CreateListWindow({ key = "Demo", title = "Demo", onSettings = function() opened = opened + 1 end,
    buttons = { { close = true, onClick = function() end } } })
list:Build()
local gear, close = list.settings, closeButton(list.header)
local listTitle
for _, child in ipairs(list.header.children) do
    if child.kind == "FontString" and child.text == "Demo" then listTitle = child end
end
ok(listTitle.width and listTitle.width <= 250 - 2 * (close.width + gear.width + 4), "centered title reserves space for both controls")
local narrow = ns.CreateListWindow({ key = "Narrow", width = 60, title = "A very long title that must not wrap",
    onSettings = function() end, buttons = { { close = true, onClick = function() end } } })
narrow:Build()
local narrowTitle
for _, child in ipairs(narrow.header.children) do
    if child.kind == "FontString" and child.text == "A very long title that must not wrap" then narrowTitle = child end
end
eq(narrowTitle.wordWrap, false, "long title remains single-line")
eq(narrowTitle.shown, false, "title hides when controls leave no centered space")
ok(gear ~= nil, "onSettings adds a gear"); eq(gear.parent, list.header)
eq(gear.icon.file, "Interface\\WorldMap\\GEAR_64GREY", "the same gear texture as UI.Window")
eq(gear.width, close.width, "gear as large as the close button")
local p = gear.points[1]
eq(p[1], "RIGHT"); eq(p[2], close); eq(p[3], "LEFT", "gear sits left of the header buttons")
env.Fire(gear, "OnEnter"); eq(env.tooltip.text, "Settings"); env.Fire(gear, "OnLeave"); eq(env.tooltip.shown, false)
env.Fire(gear, "OnClick"); eq(opened, 1, "gear click calls onSettings")

UI.SkinMedia = function(rel) return "Skin\\" .. rel end
local clicked = 0
local early = ns.CreateListWindow({ key = "Early", title = "Early", onSettings = function() end,
    buttons = { { close = true, onClick = function() clicked = clicked + 1 end } } })
early:Build()
local iconClose = early.settings.points[1][2]
assert(iconClose.icon, "early EUI close uses the shared icon button")
eq(iconClose.icon.file, "Skin\\icons\\eui-close.png", "early EUI close uses shared close media")
eq(iconClose.width, 24, "close matches shared window size")
env.Fire(iconClose, "OnEnter"); eq(env.tooltip.shown, false, "close has no unsolicited tooltip")
env.Fire(iconClose, "OnLeave"); eq(env.tooltip.shown, false)
env.Fire(iconClose, "OnClick"); eq(clicked, 1, "close invokes its supplied callback")
local skinned = ns.CreateListWindow({ key = "Skin", title = "Skin", onSettings = function() end })
skinned:Build()
eq(skinned.settings.icon.file, "Skin\\icons\\cogs.png", "skinned gear is EUI's cogs")
eq(skinned.settings.points[1][2], skinned.header, "without buttons the gear anchors to the header edge")
env.Restore()
