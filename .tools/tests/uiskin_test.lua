local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
local register
_G.EllesmereUI = { RegisterSkin = function(_, fn) register = fn end }
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "Button", "IconButton", "RequirementLine" }) do addon("Core/UI/" .. f .. ".lua") end
local UI = ns.UI
ok(register, "skin registered")
eq(UI.Skinned(), false)

local early = UI.Button(UIParent, { text = "Hide finished" })
local function edges(b)
    local out = {}
    for _, c in ipairs(b.art.children) do
        if c.layer == "BORDER" and c.colorTexture then out[#out + 1] = c end
    end
    return out
end
eq(#edges(early), 4, "four border edges")
for _, e in ipairs(edges(early)) do eq(e.colorTexture[4], 1, "before the skin the idle border is drawn") end
local applied = 0
register({ Button = function() applied = applied + 1 end })
eq(applied, 1, "pending button skinned")
eq(UI.Skinned(), true)
for _, e in ipairs(edges(early)) do eq(e.colorTexture[4], 0, "a button built before the skin repaints when it arrives") end
local skinnedWith = {}
register({ Button = function(f, keep) skinnedWith[f] = keep or true end })
local arrow = UI.IconButton(UIParent, { icon = "info", skin = true })
local bare = UI.IconButton(UIParent, { icon = "info" })
eq(type(skinnedWith[arrow]), "table", "an opted-in icon button takes the skin"); eq(skinnedWith[arrow][1], "icon", "keeping its icon")
eq(skinnedWith[bare], nil, "icon buttons stay unskinned by default")

local calls = {}
register({ PageButton = function(f, dir) calls.page = { f, dir } end, ScrollBar = function(f) calls.scroll = f end,
    ApplyBarFill = function(f) calls.fill = f end, Inset = function(f) calls.inset = f end,
    Panel = function(f, o) calls.panel = { f, o } end })
local pb, bar, inset = CreateFrame("Button"), CreateFrame("StatusBar"), CreateFrame("Frame")
UI.SkinPageButton(pb, "<"); eq(calls.page[1], pb); eq(calls.page[2], "<", "page buttons pass their arrow")
UI.SkinBarFill(bar); eq(calls.fill, bar, "bar fill")
UI.SkinInset(inset); eq(calls.inset, inset, "inset")
UI.SkinPanel(inset, { inset = true }); eq(calls.panel[2].inset, true, "panels pass their options")

local free = UI.RequirementLine(UIParent)
free:Set("Reputation: Neutral with Barkskin Burrow", false)
local right
for _, p in ipairs(free.text.points or {}) do if p[1] == "RIGHT" then right = p end end
eq(right, nil, "an unsized line does not squeeze its text")
eq(free.text.width or 0, 0, "unsized text runs freely")
free:SetSize(300, 18); env.Fire(free, "OnSizeChanged", 300, 18)
eq(free.text.width, 300 - 14 - 8, "text follows the line width once sized")
local sized = UI.RequirementLine(UIParent, { width = 200 })
eq(sized.text.width, 200 - 14 - 8)

_G.EllesmereUI = nil
env.Restore()
