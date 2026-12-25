local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
local register
local function Load(withEUI)
    ns = { Data = {} }
    register = nil
    _G.EllesmereUI = withEUI and { RegisterSkin = function(_, fn) register = fn end } or nil
    addon("Core/UI.lua"); addon("Core/UI/Palette.lua"); addon("Core/Theme.lua")
    return ns.UI
end
local function near(a, b, msg) ok(math.abs((a or -1) - b) < 1e-6, (msg or "near") .. ": " .. tostring(a) .. " vs " .. tostring(b)) end
local function same(c, want, msg)
    for i = 1, 3 do near(c[i], want[i], msg) end
end
local function edge(frame)
    for _, c in ipairs(frame.children) do if c.layer == "BORDER" then return c.colorTexture end end
end
local OWN = { 14 / 255, 17 / 255, 22 / 255 }

local UI = Load(false)
eq(UI.Themed(), false, "no theme without EUI")
same(UI.Fill(CreateFrame("Frame"), nil, "bg").colorTexture, OWN, "KLH's own background without EUI")
eq(pcall(UI.Fill, CreateFrame("Frame"), nil, "purple"), false, "an unknown shade errors")

UI = Load(true)
ok(register, "registers with EUI")
eq(UI.Themed(), false, "not themed until EUI answers")
local frame = CreateFrame("Frame")
local early = UI.Fill(frame, "BACKGROUND", "bg", 0.5)
UI.Edge(frame, "edge")
same(early.colorTexture, OWN, "own colours until EUI answers, or when EUI's switch for KLH is off")
local panel, accent, change = { 0.08, 0.08, 0.08, 0.92 }, { 0.6, 0.4, 0.3 }, nil
local painted = 0
local function Paint() painted = painted + 1 end
register({ GetPanelColor = function() return unpack(panel) end, GetAccentColor = function() return unpack(accent) end,
    OnLooksChanged = function(fn) change = fn end, Button = Paint, Shell = Paint, Panel = Paint, EditBox = Paint, Dropdown = Paint })
eq(UI.Themed(), true)
same(early.colorTexture, panel, "a fill built early takes EUI's background")
near(early.colorTexture[4], 0.5, "and keeps its own opacity")
same({ UI.Accent() }, accent, "EUI's accent")
near(edge(frame)[1], 0.08 + 0.92 * 0.18, "an edge built early is lifted from EUI's background")
ok(UI.Palette.panel[1] < UI.Palette.raise[1] and UI.Palette.raise[1] < UI.Palette.line[1], "the shades keep their order")
for _, f in ipairs({ "Textures", "Style", "SearchBox", "Window", "IconButton" }) do addon("Core/UI/" .. f .. ".lua") end
UI.Style.Button(UIParent, { text = "Quests" }); UI.SearchBox(UIParent, 100, 22, "Search")
eq(painted, 0, "EUI paints none of KLH's parts")
local soft = CreateFrame("Frame")
UI.Edge(soft, "line", 0.4)
near(edge(soft)[4], 0.4, "an edge takes an opacity")

panel = { 0.2, 0.1, 0.3, 1 }
change()
same(early.colorTexture, panel, "a looks change repaints fills")
near(edge(frame)[2], 0.1 + 0.9 * 0.18, "and edges")
near(edge(soft)[1], 0.2 + 0.8 * 0.105, "a see-through edge follows too"); near(edge(soft)[4], 0.4, "and stays see-through")
panel = {}
change()
same(early.colorTexture, OWN, "no colour from EUI means KLH's own")

-- shades go through UI.Fill and UI.Edge, and nothing calls EUI's painters
local VALUES = { GetAccentColor = true, GetPanelColor = true, GetFont = true, OnLooksChanged = true }
local OWN_REPAINT = { ["Core/Theme.lua"] = "sets the shades", ["Core/UI.lua"] = "UI.RuleColor, repainted by UI.PaintRule" }
local function Faults(path, src)
    local out = {}
    if not OWN_REPAINT[path] then
        for _, shade in ipairs({ "bg", "panel", "raise", "lineSoft", "line", "edge" }) do
            local hit = src:find("[Pp]alette%." .. shade .. "%f[^%w_]")
            for alias in src:gmatch("([%a_][%w_]*) = UI%.Palette%f[^%w_.]") do
                hit = hit or src:find("%f[%w_]" .. alias .. "%." .. shade .. "%f[^%w_]")
            end
            if hit then out[#out + 1] = shade end
        end
    end
    if src:find("UI%.Skin%u") then out[#out + 1] = "skin call" end
    for name in src:gmatch("%f[%w]theme%.(%a+)") do
        if path == "Core/Theme.lua" and not VALUES[name] then out[#out + 1] = name end
    end
    return table.concat(out, ",")
end
eq(Faults("Core/X.lua", "local c = UI.Palette.line"), "line", "seeded: a shade read as numbers")
eq(Faults("Core/X.lua", "local P = UI.Palette\nlocal c = P.line[1]"), "line", "seeded: through a short name")
eq(Faults("Core/X.lua", "UI.SkinButton(b)"), "skin call", "seeded: a skin call")
eq(Faults("Core/Theme.lua", "theme.Button(b)"), "Button", "seeded: an EUI painter")
local scanned = 0
for line in assert(loadfile(".tools/tests/toc.lua"))().Lines() do
    local path = line:gsub("\r$", ""):gsub("%s+%[AllowLoadGameType [%a, ]+%]$", ""):gsub("\\", "/")
    if (path:find("^Core/") or path:find("^Features/")) and path:find("%.lua$") then
        local f = assert(io.open(path, "rb"))
        eq(Faults(path, f:read("*a")), "", path .. " takes shades by name and paints itself")
        f:close()
        scanned = scanned + 1
    end
end
ok(scanned > 100, "the scan reads the TOC files")

_G.EllesmereUI = nil
env.Restore()
