local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
local register
_G.EllesmereUI = { RegisterSkin = function(_, fn) register = fn end }
addon("Core/UI.lua"); addon("Core/Theme.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "IconButton", "ScrollArea", "Window" }) do
    addon("Core/UI/" .. f .. ".lua")
end
for _, f in ipairs({ "UI/Textures", "UI/IconButton", "UI/Confirm", "Widgets", "Widgets/Checkbox", "Widgets/Dropdown", "Widgets/Slider", "Widgets/Action", "Widgets/Input" }) do addon("Core/" .. f .. ".lua") end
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

local window = UI.Window({ title = "Demo" })
local input = W.Input(UIParent, { name = "Name", get = function() return "" end })
local slider = W.Slider(UIParent, { label = "Size", range = { min = 0, max = 10 }, get = function() return 1 end })
local checkbox = W.Checkbox(UIParent, { label = "Flag", get = function() return true end })
local dropdown = W.Dropdown(UIParent, { label = "Mode", values = { a = "A" }, get = function() return "a" end })
local function Hover(dd)
    local f = dd.button
    f.scripts.OnEnter(f)
    local wash, arrow = dd.row.wash.shown, dd.arrow.alpha
    f.scripts.OnLeave(f)
    return wash, arrow
end
local overlay = UI.Fill(UIParent, "BACKGROUND", "bg", 0.7)

bordered(window, true, "a window keeps its border")
bordered(input.editBox, true, "an input keeps its border")
bordered(slider.valueText, true, "a value box keeps its border")
bordered(checkbox.box, true, "a checkbox box draws its own edge")
color(fill(input.editBox), P.raise[1], P.raise[2], P.raise[3], UI.TILE_ALPHA, "an input is the raise colour at the tile alpha")
bordered(dropdown.button, true, "a dropdown face draws its own edge")
color(fill(dropdown.button), P.raise[1], P.raise[2], P.raise[3], UI.TILE_ALPHA, "a dropdown face is the input's surface")
eq(dropdown.arrow.shown, true, "a dropdown draws its own arrow")
local washed, lit = Hover(dropdown)
eq(washed, true, "and the row's hover wash"); eq(lit, 1, "and lights its arrow on hover")
color(fill(window.titleBar), P.panel[1], P.panel[2], P.panel[3], 1, "the title bar")
color(overlay, P.bg[1], P.bg[2], P.bg[3], 0.7, "an overlay fill has its own alpha")

local panel = { 0.2, 0.3, 0.4, 0.9 }
local looks
register({
    GetAccentColor = function() return 0.1, 0.2, 0.3 end,
    GetPanelColor = function() return unpack(panel) end,
    OnLooksChanged = function(fn) looks = fn end,
})
local function Lifted(tex, shade, a, msg)
    color(tex, panel[1] + (1 - panel[1]) * shade, panel[2] + (1 - panel[2]) * shade, panel[3] + (1 - panel[3]) * shade, a, msg)
end
local function Themed(when)
    for _, w in ipairs({ window, input.editBox, slider.valueText, checkbox.box, dropdown.button }) do bordered(w, true, when .. ": every part keeps its own frame") end
    Lifted(fill(window), 0, 1, when .. ": the window takes EUI's background, opaque")
    Lifted(fill(window.titleBar), 0.02, 1, when .. ": the title bar is a shade lighter")
    Lifted(fill(input.editBox), 0.04, UI.TILE_ALPHA, when .. ": inputs are lifted further")
    Lifted(edges(input.editBox)[1], 0.18, 1, when .. ": with a lighter edge")
    Lifted(overlay, 0, 0.7, when .. ": an overlay fill keeps its alpha")
    eq(dropdown.arrow.shown, true, when .. ": the dropdown keeps its arrow")
end
Themed("when EUI answers")
panel = { 0.5, 0.4, 0.3, 0.8 }
looks()
Themed("after a looks change")
washed, lit = Hover(dropdown)
eq(washed, true, "the row still washes on hover"); eq(lit, 1, "and the arrow lights")

_G.EllesmereUI = nil
env.Restore()
