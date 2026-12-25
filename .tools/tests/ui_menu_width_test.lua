local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Theme.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "Menu" }) do addon("Core/UI/" .. f .. ".lua") end
local UI = ns.UI

local owner = CreateFrame("Button", nil, UIParent); owner:SetSize(88, 22)
UI.DropdownMenu(owner, {
    { text = "This continent", right = "0", disabled = true },
    { text = "All continents", right = "6" },
})
local menu
for _, f in ipairs(env.frames) do if f.buttons then menu = f end end

local function Fits(b, what)
    local room = b:GetWidth() - 16
    local text = UI.TextWidth(b.text)
    ok(text <= b.text:GetWidth() + 0.5, what .. ": label not cut")
    local right = b.right:GetText() ~= "" and UI.TextWidth(b.right) or 0
    ok(b.text:GetWidth() + right < room, what .. ": label and right text do not overlap")
end
ok(menu:GetWidth() > 88, "a menu wider than its button grows to fit")
Fits(menu.buttons[1], "This continent"); Fits(menu.buttons[2], "All continents")

UI.CloseMenus()
local wide = CreateFrame("Button", nil, UIParent); wide:SetSize(200, 22)
UI.DropdownMenu(wide, { { text = "All", isActive = true }, { text = "Mine", isActive = false } })
eq(menu:GetWidth(), 200, "short entries keep the button width")

UI.CloseMenus()
UI.DropdownMenu(owner, { { text = "A long checked entry", checked = true } })
local b = menu.buttons[1]
ok(b.text:GetWidth() + b.check:GetWidth() < b:GetWidth() - 16, "a check entry leaves room for the check")
ok(UI.TextWidth(b.text) <= b.text:GetWidth() + 0.5, "and its label is not cut")
