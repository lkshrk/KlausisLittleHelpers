local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Button", "IconButton" }) do addon("Core/UI/" .. f .. ".lua") end
local UI = ns.UI
local skinned = {}
UI.SkinButton = function(b) skinned[b] = true end
local function edge(f)
    for _, c in ipairs((f.variant == "window" and f or f.art or f).children) do
        if c.layer == "BORDER" and c.colorTexture then return c.colorTexture end
    end
end
local function near(a, b, msg) ok(math.abs(a - b) < 1e-6, msg) end
local clicks = 0
local b = UI.Button(UIParent, { text = "Route all", variant = "primary", color = { 0.5, 0.75, 0.42 }, tooltip = "One route", onClick = function() clicks = clicks + 1 end })
eq(b.width, 9 * 5 + 24, "auto width from the text"); eq(b.height, 26)
env.Fire(b, "OnClick"); eq(clicks, 1)
eq(skinned[b], nil, "primary keeps its tint")
near(b.bg.colorTexture[4], 0.16, "primary idle bg alpha"); near(b.bg.colorTexture[1], 0.5)
near(edge(b)[4], 0.6, "primary idle border alpha"); near(b.label.textColor[2], 0.75, "primary label tint")
b:SetSelected(true); near(b.bg.colorTexture[4], 1, "selected primary has a solid background")
near(b.label.textColor[1], 0.027, "selected primary has a dark label")
env.Fire(b, "OnEnter"); env.Fire(b, "OnLeave"); near(b.bg.colorTexture[4], 1, "selected primary survives hover")
b:SetActive(false); near(b.bg.colorTexture[4], 0.16, "disabled selected primary uses idle background")
b:SetActive(true); near(b.bg.colorTexture[4], 1, "re-enabled primary restores selected background")
b:SetSelected(false); near(b.bg.colorTexture[4], 0.16, "unselected primary returns to idle")
env.Fire(b, "OnEnter")
near(b.bg.colorTexture[4], 1, "primary hover bg"); near(b.label.textColor[1], 0.027, "dark hover label")
near(b.label.textColor[3], 0.051)
b:SetColor(1, 0, 0); near(b.bg.colorTexture[1], 1, "SetColor repaints while hovered"); near(b.bg.colorTexture[4], 1)
env.Fire(b, "OnLeave"); near(b.bg.colorTexture[4], 0.16); b:SetColor(0.5, 0.75, 0.42)
b:SetText("Go"); eq(b.width, 2 * 5 + 24, "SetText re-fits auto width")
b:SetText("Route all")
env.Fire(b, "OnEnter"); eq(env.tooltip.text, "One route"); env.Fire(b, "OnLeave"); eq(env.tooltip.shown, false)
b:SetActive(false); eq(b:IsEnabled(), false); eq(b.label.alpha, 0.35)
env.Fire(b, "OnEnter"); eq(env.tooltip.shown, true, "tooltip while disabled")
b:SetActive(true)
env.Fire(b, "OnEnter"); b:SetActive(false); near(b.bg.colorTexture[4], 0.16, "disabled repaints idle"); near(b.label.alpha, 0.35)
env.Fire(b, "OnLeave")
b:SetActive(true); b:SetActive(false)
local p = UI.Button(UIParent, { text = "Hide finished", icon = "info", onClick = function() end })
eq(skinned[p], true, "plain buttons use the skin"); eq(p.width, 13 * 5 + 24 + 20)
local P = UI.Palette
near(p.label.textColor[1], P.text2[1], "plain idle label"); near(edge(p)[1], P.line[1], "plain idle border")
env.Fire(p, "OnEnter"); near(p.label.textColor[1], P.text[1], "plain hover label"); env.Fire(p, "OnLeave")
p:SetPressed(true); local r, _, bl = UI.Accent(); eq(p.label.textColor[1], r); eq(p.label.textColor[3], bl)
local i = UI.IconButton(UIParent, { icon = "questAvailable", size = 36, round = true, onClick = function() end })
eq(i.width, 36); ok(i.ring and i.ring.file == "Interface\\Minimap\\MiniMap-TrackingBorder", "round has the ring")
do
    local rp, rrel, rrp, rx, ry = i.ring:GetPoint(1)
    eq(i.ring:GetNumPoints(), 1); eq(rp, "CENTER"); eq(rrel, i); eq(rrp, "CENTER")
    near(i.ring.width, 36 * 0.82, "ring size"); eq(i.ring.width, i.ring.height)
    eq(rx, 0); eq(ry, 0)
    local tc = i.ring.texCoord
    near(tc[1], 2.25 / 64, "ring crop left edge"); near(tc[2], 37.25 / 64); near(tc[3], 1.5 / 64, "ring crop top edge"); near(tc[4], 36.5 / 64)
    near((tc[1] + tc[2]) / 2 * 64, 19.75, "crop centred on the gold circle x, not its lower-right shadow")
    near((tc[3] + tc[4]) / 2 * 64, 19, "crop centred on the gold circle y")
    near((tc[2] - tc[1]) * 64, 35, "crop width"); near((tc[4] - tc[3]) * 64, 35, "crop height")
    local ip, irel, irp, ix, iy = i.icon:GetPoint(1)
    eq(ip, "CENTER"); eq(irel, i); eq(irp, "CENTER")
    eq(i.icon.width, 16, "a 16 px quest icon is never upscaled to the 30 px slot"); eq(i.icon.height, 16)
    near(ix, -0.5, "the ! glyph sits 0.5 px right of its 16 px file centre"); near(iy, -0.5, "and 0.5 px above it")
    i:SetIconSize(22); eq(i.icon.width, 16, "still native at 22")
    i:SetIconSize(12); eq(i.icon.width, 12, "a smaller slot shrinks it"); ix = select(4, i.icon:GetPoint(1)); near(ix, -12 * 0.5 / 16, "offset follows the drawn size")
    i:SetIconSize(22); i:SetIcon("questActive"); ix, iy = select(4, i.icon:GetPoint(1)); near(ix, -1, "? glyph centre x"); near(iy, 0, "? glyph centre y")
    eq(i.icon.file, "Interface\\GossipFrame\\ActiveQuestIcon"); eq(i.icon.width, 16)
    i:SetIcon("questAvailable"); i:SetIconSize(30)
    local plain = UI.IconButton(UIParent, { icon = "gear", size = 20 })
    eq(select(4, plain.icon:GetPoint(1)), 0, "icons without a measured glyph stay centred"); eq(plain.icon.width, 14, "no native size, drawn at the slot")
end
i:SetIcon("gear"); i:SetActive(false)
eq(i.icon.file, "Interface\\WorldMap\\GEAR_64GREY"); eq(i.icon.alpha, 0.5); eq(i.ring.desaturated, true)
p:SetPressed(false); near(p.label.textColor[1], P.text2[1], "unpressed")
local fixed = UI.Button(UIParent, { text = "A very long label", width = 50 })
eq(fixed.width, 50); eq(fixed.label.width, 26, "label constrained to the button"); eq(fixed.label.wordWrap, false)
ok(UI.Button(UIParent), "nil opts")
ok(UI.IconButton(UIParent), "nil opts icon button")
local taps, tipOn = 0, "tip"
local ib = UI.IconButton(UIParent, { icon = "gear", tooltip = function() return tipOn end, color = { 0.2, 0.4, 0.6 }, onClick = function() taps = taps + 1 end })
env.Fire(ib, "OnClick"); eq(taps, 1)
env.Fire(ib, "OnEnter"); eq(env.tooltip.text, "tip"); near(ib.icon.vertexColor[1], 0.2, "hover colour")
ib:SetColor(0.9, 0.8, 0.7); near(ib.icon.vertexColor[1], 0.9, "SetColor repaints while hovered")
env.Fire(ib, "OnLeave"); near(ib.icon.vertexColor[1], 1); eq(env.tooltip.shown, false)
ib:SetActive(false); env.Fire(ib, "OnEnter"); eq(env.tooltip.shown, true, "icon tooltip while disabled")
env.Fire(ib, "OnLeave")
local bad = UI.IconButton(UIParent, { icon = "nope" }); eq(bad.icon.shown, false, "unknown texture hides the icon")
bad:SetIcon("gear"); eq(bad.icon.shown, true)
local soft = UI.IconButton(UIParent, { icon = "info", size = 18, iconSize = 18, color = { 0.2, 0.4, 0.6 }, idleColor = P.text2, idleAlpha = 0.8 })
eq(soft.icon.width, 18, "explicit icon size")
near(soft.icon.vertexColor[1], P.text2[1], "idle colour"); near(soft.icon.alpha, 0.8, "idle alpha")
env.Fire(soft, "OnEnter"); near(soft.icon.vertexColor[1], 0.2, "hover colour over idle"); near(soft.icon.alpha, 1, "hover alpha")
env.Fire(soft, "OnLeave"); near(soft.icon.vertexColor[1], P.text2[1]); near(soft.icon.alpha, 0.8)
soft:SetPressed(true); near(soft.icon.vertexColor[1], 0.2, "pressed keeps the hover colour"); near(soft.icon.alpha, 1)
env.Fire(soft, "OnEnter"); env.Fire(soft, "OnLeave"); near(soft.icon.vertexColor[1], 0.2, "pressed survives leave")
soft:SetPressed(false); near(soft.icon.vertexColor[1], P.text2[1], "unpressed returns to idle"); near(soft.icon.alpha, 0.8)
soft:SetPressed(true); env.Fire(soft, "OnEnter"); eq(soft.mouseOver, true)
near(soft.icon.vertexColor[1], 0.2, "pressed hover colour"); near(soft.icon.vertexColor[3], 0.6); near(soft.icon.alpha, 1, "pressed hover alpha")
env.Fire(soft, "OnLeave"); eq(soft.mouseOver, false)
near(soft.icon.vertexColor[1], 0.2, "leave keeps the pressed colour"); near(soft.icon.vertexColor[2], 0.4); near(soft.icon.alpha, 1, "leave keeps the pressed alpha")
env.Fire(soft, "OnEnter"); soft:SetPressed(false); near(soft.icon.vertexColor[1], 0.2, "unpressed while hovered keeps hover"); near(soft.icon.alpha, 1)
env.Fire(soft, "OnLeave"); near(soft.icon.vertexColor[1], P.text2[1], "leave after unpress idles"); near(soft.icon.vertexColor[3], P.text2[3]); near(soft.icon.alpha, 0.8, "idle alpha after leave")
soft:SetActive(false); near(soft.icon.alpha, 0.5, "disabled alpha")
soft:SetPressed(true); near(soft.icon.alpha, 0.5, "disabled ignores pressed")
soft:SetIconSize(22); eq(soft.icon.width, 22); eq(soft.icon.height, 22)
local plainIdle = UI.IconButton(UIParent, { icon = "gear" })
near(plainIdle.icon.vertexColor[1], 1, "default idle stays white"); near(plainIdle.icon.alpha, 1)
eq(UI.TextWidth(UI.Font(UIParent, 13)), 0)
local tw = UI.Font(UIParent, 13); tw:SetText("abcd"); eq(UI.TextWidth(tw), 20, "unbounded text width")
local function fade(btn)
    for _, region in ipairs({ btn:GetRegions() }) do region:SetAlpha(0) end
end
UI.SkinButton = fade
local sb = UI.Button(UIParent, { text = "Skinned", icon = "info" })
local function edges(btn)
    local out = {}
    for _, c in ipairs((btn.art or btn).children) do
        if c.layer == "BORDER" and c.colorTexture then out[#out + 1] = c end
    end
    return out
end
sb:SetPressed(true); fade(sb)
ok(sb.icon.alpha > 0 and sb.icon.shown, "skin fade leaves the icon visible")
ok(sb.label.alpha > 0, "skin fade leaves the label visible")
local ar, ag = UI.Accent()
eq(#edges(sb), 4, "four border edges")
for _, e in ipairs(edges(sb)) do
    ok(e.alpha > 0, "pressed border edge survives the fade"); near(e.colorTexture[1], ar); near(e.colorTexture[2], ag)
    ok(e.colorTexture[4] > 0, "pressed border edge is opaque")
end
local skinnedNow = true
UI.Skinned = function() return skinnedNow end
sb:SetPressed(false); fade(sb)
for _, e in ipairs(edges(sb)) do eq(e.colorTexture[4], 0, "idle plain border yields to the skin") end
sb:SetPressed(true)
for _, e in ipairs(edges(sb)) do eq(e.colorTexture[4], 1, "pressed accent shows while skinned") end
skinnedNow = false; sb:SetPressed(false)
for _, e in ipairs(edges(sb)) do eq(e.colorTexture[4], 1, "unskinned idle border is drawn") end
skinnedNow = true
local skinCalls = 0
UI.SkinButton = function() skinCalls = skinCalls + 1 end
local nb = UI.Button(UIParent, { text = "Nav", fill = P.raise, hoverBorder = P.text3 })
eq(skinCalls, 1, "a filled plain button still takes the skin")
for _, e in ipairs(edges(nb)) do eq(e.colorTexture[4], 0, "idle border yields to the skin") end
env.Fire(nb, "OnEnter")
for _, e in ipairs(edges(nb)) do near(e.colorTexture[1], P.text3[1], "skinned hover border colour"); eq(e.colorTexture[4], 1, "skinned hover border shows") end
env.Fire(nb, "OnLeave")
for _, e in ipairs(edges(nb)) do eq(e.colorTexture[4], 0, "skinned border hides again") end
skinnedNow = false
local ub = UI.Button(UIParent, { text = "Nav", fill = P.raise, hoverBorder = P.text3 })
eq(ub.bg.shown, true); near(ub.bg.colorTexture[1], P.raise[1], "fill colour"); eq(ub.bg.colorTexture[4], 1)
for _, e in ipairs(edges(ub)) do eq(e.colorTexture[4], 1, "unskinned border drawn"); near(e.colorTexture[1], P.line[1], "idle border is line") end
env.Fire(ub, "OnEnter")
for _, e in ipairs(edges(ub)) do near(e.colorTexture[1], P.text3[1], "hover border") end
env.Fire(ub, "OnLeave")
for _, e in ipairs(edges(ub)) do near(e.colorTexture[1], P.line[1], "border back to line") end
local reusable = UI.Button(UIParent, { text = "First", tooltip = function(self) return self.label.text end })
reusable:SetSelected(true); eq(reusable.pressed, true, "selected aliases pressed")
env.Fire(reusable, "OnEnter"); eq(env.tooltip.text, "First", "tooltip receives button")
reusable:SetText("Second"); reusable:SetSelected(false); reusable:SetActive(false)
eq(reusable.pressed, false); eq(reusable.label.alpha, 0.35)
reusable:SetActive(true); reusable:OnSkinned(); eq(reusable.label.alpha, 1)
env.Fire(reusable, "OnLeave")
local plainHover = UI.Button(UIParent, { text = "Plain" })
skinnedNow = true; env.Fire(plainHover, "OnEnter")
for _, e in ipairs(edges(plainHover)) do eq(e.colorTexture[4], 0, "without hoverBorder the skin keeps the hover") end
env.Fire(plainHover, "OnLeave"); skinnedNow = false
local window = UI.Button(UIParent, { variant = "window", width = 100, text = "Window" })
eq(window.height, 22); eq(skinned[window], nil, "window buttons are not skinned by default")
eq(window.label.width or 0, 0, "window labels are not constrained")
near(window.label.alpha, 0.7); near(window.bg.colorTexture[4], 0.5); near(edge(window)[4], 0.25)
window:SetSelected(true); eq(window.selected, true); near(window.bg.colorTexture[4], 0.35); near(edge(window)[4], 0.6)
window:SetActive(false); near(window.label.alpha, 0.3); near(edge(window)[4], 0.1); near(window.bg.colorTexture[4], 0.35)
window:SetActive(true); near(window.label.alpha, 1); window:SetSelected(false); eq(window.selected, nil)
window.label:ClearAllPoints(); window.label:SetPoint("LEFT", window, "LEFT", 8, 0)
window:SetText("Changed"); eq(window.label:GetPoint(1), "LEFT", "text changes preserve external anchors")
local autoWindow = UI.Button(UIParent, { variant = "window", text = "A" })
autoWindow.label:ClearAllPoints(); autoWindow.label:SetPoint("LEFT", autoWindow, "LEFT", 8, 0)
autoWindow:SetText("Longer"); eq(autoWindow.width, 6 * 5 + 24, "window auto width follows text")
eq(autoWindow.label:GetPoint(1), "LEFT", "auto width preserves external anchor")
autoWindow:SetIcon("info"); near(autoWindow.icon.alpha, 0.7, "window icon follows idle alpha")
autoWindow:SetText("Much longer"); near(select(4, autoWindow.icon:GetPoint(1)), -(14 + 4 + 11 * 5) / 2, "window icon group recentres on text change")
autoWindow.label:ClearAllPoints(); autoWindow.label:SetPoint("LEFT", autoWindow, "LEFT", 8, 0)
autoWindow:SetText("Short"); eq(select(2, autoWindow.label:GetPoint(1)), autoWindow, "icon text update preserves external label anchor")
autoWindow:SetActive(false); near(autoWindow.icon.alpha, 0.3, "window icon follows disabled alpha")
local beforeSkin = skinCalls
UI.Button(UIParent, { variant = "window", skin = true, width = 80 })
eq(skinCalls, beforeSkin + 1, "window skin is opt-in")
UI.SkinButton = fade
local skinnedWindow = UI.Button(UIParent, { variant = "window", skin = true, width = 80, text = "Skin" })
skinnedWindow:SetSelected(true)
for _, region in ipairs({ skinnedWindow:GetRegions() }) do
    if region:IsObjectType("Texture") then region:SetAlpha(0) end
end
skinnedWindow:OnSkinned()
ok(skinnedWindow.label.alpha > 0, "window label survives skin fade")
local windowEdges = {}
for _, region in ipairs({ skinnedWindow:GetRegions() }) do
    if region.layer == "BORDER" and region.colorTexture then windowEdges[#windowEdges + 1] = region end
end
eq(#windowEdges, 4, "window border belongs to button for skin fading")
for _, e in ipairs(windowEdges) do eq(e.alpha, 0, "skin hides legacy border") end
local clickButton, clickDown
local clickWindow = UI.Button(UIParent, { variant = "window", width = 60, onClick = function(_, button, down) clickButton, clickDown = button, down end })
env.Fire(clickWindow, "OnClick", "RightButton", true)
eq(clickButton, "RightButton", "click button forwarded"); eq(clickDown, true, "click down forwarded")
env.Restore()
