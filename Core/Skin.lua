local _, ns = ...
local UI = ns.UI

local skin, registered, subscribedTo
local pending, queued = {}, {}
local looksFns, looksTargets = {}, setmetatable({}, { __mode = "k" })

local baseAccent = UI.Accent

function UI.Accent()
    if skin and skin.GetAccentColor then return skin.GetAccentColor() end
    return baseAccent()
end

function UI.Skinned()
    return skin ~= nil
end

function UI.SkinMedia(rel)
    if skin then return "Interface\\AddOns\\EllesmereUI\\media\\" .. rel end
end

local function Apply(kind, frame, opts)
    local fn = skin and skin[kind]
    if fn then pcall(fn, frame, opts) end
    if type(frame.OnSkinned) == "function" then frame:OnSkinned() end
end

local function Skin(kind, frame, opts)
    if skin then
        Apply(kind, frame, opts)
    elseif registered then
        local kinds = queued[frame]
        if not kinds then kinds = {}; queued[frame] = kinds end
        if kinds[kind] then return end
        kinds[kind] = true
        pending[#pending + 1] = { kind, frame, opts }
    end
end

local function Report(good, err)
    if not good and type(_G.geterrorhandler) == "function" then _G.geterrorhandler()(err) end
end

local function FireLooks()
    for _, fn in ipairs(looksFns) do Report(pcall(fn)) end
    local targets = {}
    for target in pairs(looksTargets) do targets[#targets + 1] = target end
    for _, target in ipairs(targets) do Report(pcall(target.OnLooksChanged, target)) end
end

--- target: a function, or a table whose OnLooksChanged method runs; each target is kept once.
function UI.OnLooksChanged(target)
    if type(target) == "table" then
        looksTargets[target] = true
        return
    end
    for _, fn in ipairs(looksFns) do
        if fn == target then return end
    end
    looksFns[#looksFns + 1] = target
end

function UI.SkinWindow(frame)
    Skin("Shell", frame)
end

function UI.SkinCloseButton(button)
    Skin("CloseButton", button)
end

function UI.SkinButton(button, keepKeys)
    Skin("Button", button, keepKeys)
end

function UI.SkinEditBox(box)
    Skin("EditBox", box)
end

function UI.SkinPanel(frame, opts)
    Skin("Panel", frame, opts)
end

function UI.SkinInset(frame)
    Skin("Inset", frame)
end

function UI.SkinPageButton(button, arrow)
    Skin("PageButton", button, arrow)
end

function UI.SkinBarFill(bar, flat)
    Skin("ApplyBarFill", bar, flat)
end

function UI.SkinCheckbox(box, opts)
    Skin("Checkbox", box, opts)
end

function UI.SkinDropdown(button)
    Skin("Dropdown", button)
end

local eui = _G.EllesmereUI
if type(eui) == "table" and type(eui.RegisterSkin) == "function" then
    registered = true
    eui.RegisterSkin("KlausisLittleHelpers", function(S)
        skin = S
        local list = pending
        pending, queued = {}, {}
        for _, p in ipairs(list) do Apply(p[1], p[2], p[3]) end
        if type(S.OnLooksChanged) == "function" and subscribedTo ~= S then
            subscribedTo = S
            S.OnLooksChanged(function() if skin == S then FireLooks() end end)
        end
        FireLooks()
    end)
end
