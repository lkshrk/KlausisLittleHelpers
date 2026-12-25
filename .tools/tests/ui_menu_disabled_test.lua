local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Theme.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "Menu" }) do addon("Core/UI/" .. f .. ".lua") end
local UI = ns.UI

local owner = CreateFrame("Button", nil, UIParent); owner:SetSize(150, 22)
local hits, enabledHits = 0, 0
local items = {
    { text = "Go", onClick = function() enabledHits = enabledHits + 1 end },
    { text = "Not here", right = "why", disabled = true, onClick = function() hits = hits + 1 end },
}
UI.DropdownMenu(owner, items)
local menu
for _, f in ipairs(env.frames) do if f.buttons then menu = f end end
local b1, b2 = menu.buttons[1], menu.buttons[2]
eq(b2:IsShown(), true, "a disabled entry is shown")
eq(b2.text:GetAlpha(), UI.DISABLED_ALPHA); eq(b2.right:GetAlpha(), UI.DISABLED_ALPHA, "right text dims too")
eq(b2.mouse, false, "no hover, no mouse")
env.Fire(b2, "OnClick")
eq(hits, 0, "a click does nothing"); eq(menu:IsShown(), true, "and the menu stays open")
eq(b1.text:GetAlpha(), 1); eq(b1.mouse, true)

local reopened = { { text = "Back", right = "r", onClick = function() enabledHits = enabledHits + 1 end } }
UI.CloseMenus()
UI.DropdownMenu(owner, { { text = "x", disabled = true }, reopened[1] })
UI.CloseMenus()
UI.DropdownMenu(owner, { reopened[1], reopened[1] })
eq(b1.text:GetAlpha(), 1, "reused slot: text back at full alpha"); eq(b1.right:GetAlpha(), 1, "reused slot: right text back at full alpha")
eq(b1.mouse, true, "reused slot: mouse enabled again"); env.Fire(b1, "OnClick")
eq(enabledHits, 1, "and clickable again"); eq(menu:IsShown(), false)

local made, enabledState = {}, nil
rawset(_G, "MenuUtil", { CreateContextMenu = function(_, build)
    build(nil, { CreateButton = function(_, text)
        local d = { text = text, SetEnabled = function(_, on) enabledState = on end }
        made[#made + 1] = d
        return d
    end, CreateTitle = function() end, CreateRadio = function() end })
end })
UI.ContextMenu(owner, { { text = "Off", disabled = true, onClick = function() hits = hits + 1 end } })
eq(#made, 1, "the entry is created"); eq(enabledState, false, "and disabled")

local radio, radioOn = nil, nil
rawset(_G, "MenuUtil", { CreateContextMenu = function(_, build)
    build(nil, { CreateTitle = function() end, CreateButton = function() end,
        CreateRadio = function(_, text, _, onSelect)
            radio = { select = onSelect, SetEnabled = function(_, on) radioOn = on end }
            return radio
        end })
end })
UI.ContextMenu(owner, { { text = "R", isActive = false, disabled = true, onClick = function() hits = hits + 1 end } })
eq(radioOn, false, "a disabled radio is disabled in the MenuUtil menu")
radio.select(); eq(hits, 0, "a disabled radio ignores its select")
rawset(_G, "MenuUtil", nil)

local toggled, picked = 0, 0
local dis = {
    { text = "Check", checked = false, disabled = true, onClick = function() toggled = toggled + 1 end },
    { text = "Radio", isActive = false, disabled = true, onClick = function() picked = picked + 1 end },
}
UI.CloseMenus()
UI.DropdownMenu(owner, dis)
env.Fire(menu.buttons[1], "OnClick"); env.Fire(menu.buttons[2], "OnClick")
eq(toggled, 0, "a disabled check entry does not run"); eq(dis[1].checked, false, "and does not toggle")
eq(picked, 0, "a disabled radio entry does not run"); eq(menu:IsShown(), true, "and neither closes the menu")
