local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Theme.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "ProgressBar", "EmptyState" }) do addon("Core/UI/" .. f .. ".lua") end
local UI = ns.UI
local p = CreateFrame("Frame")
local t2 = UI.Palette.text2

local plain = UI.ProgressBar(p, { width = 200, height = 6 })
eq(#(plain.ticks or {}), 0, "a bar never given ticks owns none")

local bar = UI.ProgressBar(p, { width = 200, height = 6 })
bar:SetTicks({ 0.25, 0.5, 1 })
local function shownX()
    local xs = {}
    for _, t in ipairs(bar.ticks) do
        if t:IsShown() then xs[#xs + 1] = t.points[1][4] end
    end
    return xs
end
local xs = shownX()
eq(#xs, 3); eq(xs[1], 50); eq(xs[2], 100); eq(xs[3], 199)
for _, t in ipairs(bar.ticks) do
    eq(t:GetWidth(), 1); eq(t:GetHeight(), 6)
    eq(t.colorTexture[1], t2[1]); eq(t.colorTexture[2], t2[2]); eq(t.colorTexture[3], t2[3]); eq(t.colorTexture[4], 1)
end
bar:SetBarWidth(100)
xs = shownX(); eq(xs[1], 25); eq(xs[2], 50); eq(xs[3], 99)
bar:SetTicks({ 0.5 }); eq(#shownX(), 1)
bar:SetTicks({ -0.1, 1.5, 0.5 }); eq(#shownX(), 1, "values outside 0..1 are skipped")
bar:SetTicks({ "x", true, 0.5 }); eq(#shownX(), 1, "non-number entries are skipped")
eq(bar.ticks[1].layer, "OVERLAY")
bar:SetTicks(nil); eq(#shownX(), 0)
local zero = UI.ProgressBar(p, { width = 0, height = 6 })
zero:SetTicks({ 0, 0.5 }); eq(zero.ticks[1].points[1][4], 0, "a zero-width bar never places a tick left of it")
bar:SetTicks({ 0.5 }); bar:SetTicks({}); eq(#shownX(), 0)
bar:SetTicks({ 0.25 })
bar:SetValue(1, 2); eq(bar.fill:GetWidth(), 50, "ticks leave the fill alone")

local e = UI.EmptyState(p)
eq(e:GetWidth(), 360); eq(e.heading:GetWidth(), 360)
local e2 = UI.EmptyState(p, 240)
eq(e2:GetWidth(), 240); eq(e2.heading:GetWidth(), 240)
env.Restore()
