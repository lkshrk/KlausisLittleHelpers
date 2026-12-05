local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
local register
_G.EllesmereUI = { RegisterSkin = function(_, fn) register = fn end }
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "Button", "IconButton", "ScrollArea", "ListRow", "Toast", "Window" }) do
    addon("Core/UI/" .. f .. ".lua")
end
addon("Core/Widgets.lua"); addon("Core/ListWindow.lua")
ns.GetSettings = function() return {} end
local UI, P, W = ns.UI, ns.UI.Palette, ns.Widgets
local createButton = UI.Style.Button
UI.Style.Button = function(...)
    local button = createButton(...)
    local label = button:CreateFontString(nil, "OVERLAY")
    button.GetFontString = function() return label end
    return button
end

local function near(a, b, msg) ok(math.abs((a or -1) - b) < 1e-6, (msg or "near") .. ": " .. tostring(a) .. " vs " .. tostring(b)) end
local function edges(f)
    local out = {}
    for _, c in ipairs(f.children) do
        if c.kind == "Texture" and c.layer == "BORDER" and c.colorTexture then out[#out + 1] = c end
    end
    return out
end
local function bordered(f, shown, msg)
    local list = edges(f)
    ok(#list >= 4, msg .. ": has its border edges")
    for _, e in ipairs(list) do eq(e.shown, shown, msg) end
end
local function fill(f, layer)
    for _, c in ipairs(f.children) do
        if c.kind == "Texture" and c.layer == (layer or "BACKGROUND") and c.colorTexture then return c end
    end
end
local function color(tex, r, g, b, a, msg)
    local c = tex and tex.colorTexture or {}
    near(c[1], r, msg); near(c[2], g, msg); near(c[3], b, msg); near(c[4], a, msg)
end

near(select(1, UI.PanelColor()), P.panel[1], "without the skin the panel colour is the palette's")
eq(select(4, UI.PanelColor()), 1, "with alpha 1")

local window = UI.Window({ title = "Demo" })
local list = ns.CreateListWindow({ key = "Surfaces", title = "Surfaces" })
list:SetEntries({ { text = "Act", button = true }, { text = "Plain" } })

local listFrame = list.frame
local input = W.Input(UIParent, { name = "Name", get = function() return "" end })
local dropdown = W.Dropdown(UIParent, { name = "Pick", values = { a = "A" }, get = function() return "a" end })
local row = UI.ListRow(UIParent, { width = 200 })
local toast = UI.Toast(UIParent)
local overlay = UI.PanelFill(UIParent, "BACKGROUND", P.bg, 0.7)
local orphan = CreateFrame("Frame")
local orphanBorder = UI.Border(orphan, 1, 1, 1, 1)
UI.SkinReplaces(orphan, orphanBorder)
UI.SkinPanel(orphan, { noBorder = true })
local broken = CreateFrame("Frame")
local brokenFill = UI.Solid(broken, "BACKGROUND", 0, 0, 0, 1)
UI.SkinReplaces(broken, brokenFill, UI.Border(broken, 1, 1, 1, 1))
UI.SkinPanel(broken)
local twice = CreateFrame("Frame")
local twiceFill = UI.Solid(twice, "BACKGROUND", 0, 0, 0, 1)
UI.SkinReplaces(twice, twiceFill)
UI.SkinReplaces(twice, UI.Border(twice, 1, 1, 1, 1))
UI.SkinPanel(twice)

bordered(window, true, "an unskinned window keeps its border")
bordered(listFrame, true, "an unskinned list window keeps its border")
bordered(input.editBox, true, "an unskinned input keeps its border")
bordered(dropdown.button, true, "an unskinned dropdown keeps its border")
color(fill(window.titleBar), P.panel[1], P.panel[2], P.panel[3], 1, "unskinned title bar")
color(fill(list.header), P.panel[1], P.panel[2], P.panel[3], 1, "unskinned list header")
color(fill(row), P.raise[1], P.raise[2], P.raise[3], 1, "unskinned list row")
color(fill(toast), P.raise[1], P.raise[2], P.raise[3], 1, "unskinned toast")
color(overlay, P.bg[1], P.bg[2], P.bg[3], 0.7, "an unskinned overlay fill keeps its colour and alpha")
local box = list.rows[1].box
color(box, 0, 0, 0, 0.5, "unskinned button row box")

local panel = { 0.2, 0.3, 0.4, 0.9 }
local looksFns = {}
local skinned = {}
local function Mark(kind) return function(f) skinned[f] = kind end end
register({
    Shell = Mark("Shell"), EditBox = Mark("EditBox"), Dropdown = Mark("Dropdown"),
    Button = Mark("Button"), Checkbox = Mark("Checkbox"), CloseButton = Mark("CloseButton"),
    Panel = function(f) if f == broken then error("boom") end; skinned[f] = "Panel" end,
    GetAccentColor = function() return 0.1, 0.2, 0.3 end,
    GetPanelColor = function() return panel[1], panel[2], panel[3], panel[4] end,
    OnLooksChanged = function(fn) looksFns[#looksFns + 1] = fn end,
})
eq(skinned[window], "Shell")
bordered(window, false, "a shell window hides its own border")
eq(fill(window).shown, false, "and its own backdrop")
bordered(listFrame, false, "a shell list window hides its own border")
bordered(input.editBox, false, "a skinned input hides its own border")
bordered(dropdown.button, false, "a skinned dropdown hides its own border")
bordered(orphan, true, "KLH does not hide the border of a panel skinned with noBorder (EUI's FadeRegions still fades it in game)")
bordered(broken, true, "a bordering skin that errors keeps the frame's own border")
eq(brokenFill.shown, true, "and its own fill")
bordered(twice, false, "parts named in two SkinReplaces calls all hide")
eq(twiceFill.shown, false, "including the first call's")
local after = CreateFrame("Frame")
UI.SkinPanel(after)
local afterFill = UI.Solid(after, "BACKGROUND", 0, 0, 0, 1)
UI.SkinReplaces(after, afterFill, UI.Border(after, 1, 1, 1, 1))
bordered(after, false, "parts named after the frame was skinned hide at once")
eq(afterFill.shown, false)
local afterBare = CreateFrame("Frame")
UI.SkinPanel(afterBare, { noBorder = true })
UI.SkinReplaces(afterBare, UI.Border(afterBare, 1, 1, 1, 1))
bordered(afterBare, true, "parts named after a noBorder panel stay")
bordered(row, true, "EUI draws no list row border, so the row keeps its own")
bordered(toast, true, "EUI draws no toast border, so the toast keeps its own")

near(select(1, UI.PanelColor()), 0.2, "the skinned panel colour is EUI's"); near(select(4, UI.PanelColor()), 0.9)
color(fill(window.titleBar), 0.2, 0.3, 0.4, 0.9, "skinned title bar")
color(fill(list.header), 0.2, 0.3, 0.4, 0.9, "skinned list header")
color(fill(row), 0.2, 0.3, 0.4, 0.9, "skinned list row")
color(fill(toast), 0.2, 0.3, 0.4, 0.9, "skinned toast")
color(overlay, 0.2, 0.3, 0.4, 0.7, "a skinned overlay fill takes the panel colour at its own alpha")
color(box, 0.2, 0.3, 0.4, 0.9, "skinned button row box")

panel = { 0.5, 0.4, 0.3, 0.8 }
for _, fn in ipairs(looksFns) do fn() end
color(fill(window.titleBar), 0.5, 0.4, 0.3, 0.8, "title bar follows a panel colour change")
color(fill(list.header), 0.5, 0.4, 0.3, 0.8, "list header follows a panel colour change")
color(fill(row), 0.5, 0.4, 0.3, 0.8, "list row follows a panel colour change")
color(fill(toast), 0.5, 0.4, 0.3, 0.8, "toast follows a panel colour change")
color(overlay, 0.5, 0.4, 0.3, 0.7, "an overlay fill keeps its alpha through a panel colour change")
color(box, 0.5, 0.4, 0.3, 0.8, "button row box follows a panel colour change")
local late = UI.ListRow(UIParent, { width = 200 })
color(fill(late), 0.5, 0.4, 0.3, 0.8, "a row created after the skin starts in the panel colour")
local lateWindow = UI.Window({ title = "Late" })
bordered(lateWindow, false, "a window built after the skin hides its border at once")

_G.EllesmereUI = nil
env.Restore()
