local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua"); addon("Core/UI/Palette.lua"); addon("Core/UI/Textures.lua"); addon("Core/UI/Style.lua"); addon("Core/UI/Menu.lua"); addon("Core/UI/ScrollArea.lua"); addon("Core/ListWindow.lua")
local UI, P = ns.UI, ns.UI.Palette
local function near(a, b, msg) ok(math.abs(a - b) < 1e-6, (msg or "near") .. ": " .. tostring(a) .. " ~= " .. tostring(b)) end

local MOCKUP = {
    bg = "#0e1116", panel = "#13171d", raise = "#181d25", line = "#262d38", lineSoft = "#1c222b",
    text = "#e7eaef", text2 = "#a2abb8", text3 = "#687282", good = "#57d16a", red = "#ff2020", gold = "#c79a2e", repeatable = "#66b3ff",
    warn = "#ff8700",
}
for key, hex in pairs(MOCKUP) do
    local want = { UI.Hex(hex) }
    ok(P[key] ~= nil, key .. " is a palette colour")
    for i = 1, 3 do near(P[key] and P[key][i] or -1, want[i], key .. " matches the mockup " .. hex) end
end
for key in pairs(P) do ok(MOCKUP[key] ~= nil, key .. " has a mockup colour") end

local function background(f)
    for _, c in ipairs(f.children) do
        if c.layer == "BACKGROUND" and c.colorTexture then return c.colorTexture end
    end
end
local function isBg(color, msg)
    ok(color ~= nil, msg)
    if not color then return end
    for i = 1, 3 do near(color[i], P.bg[i], msg) end
end

ns.GetSettings = function() return {} end
local list = ns.CreateListWindow({ key = "Demo", title = "Demo", width = 180 })
list:Build()
isBg(background(list.frame), "list windows use the palette background")

local anchor = CreateFrame("Frame", nil, UIParent)
UI.DropdownMenu(anchor, { { text = "One", onClick = function() end } })
local menu
for _, c in ipairs(UIParent.children) do if c.strata == "FULLSCREEN_DIALOG" then menu = c end end
ok(menu ~= nil, "the dropdown builds its menu")
isBg(menu and background(menu), "menus use the palette background")

env.Restore()
