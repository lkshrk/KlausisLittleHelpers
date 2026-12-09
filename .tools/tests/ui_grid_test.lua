local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/UI/Grid.lua")
local G = ns.UI.Grid
local f, page = CreateFrame("Frame"), CreateFrame("Frame")
eq(G.COLS, 12); eq(G.COL_W, 57); eq(G.GUTTER, 8); eq(G.TRACKS, 6); eq(G.TRACK_H, 62); eq(G.TRACK_GAP, 8)
eq(G.TOP, 48); eq(G.BAND_TOP, 8); eq(G.BAND_H, 32); eq(G.INSET, 6)
eq(G.X(0), 14); eq(G.X(6), 404); eq(G.X(11) + G.Width(1), 786, "the last column ends at the right margin")
for span, w in pairs({ [3] = 187, [4] = 252, [5] = 317, [6] = 382, [7] = 447, [8] = 512, [9] = 577, [12] = 772 }) do eq(G.Width(span), w) end
for n, h in ipairs({ 62, 132, 202, 272, 342, 412 }) do eq(G.Height(n), h) end
eq(G.Y(5) + G.Height(1), 460)
eq(G.Y(G.TRACKS - 1) + G.Height(1), 470 - ns.UI.Layout.BOTTOM, "the last track ends at BOTTOM")
local x, y, w, h = G.Rect(6, 6, 2, 4); eq(x, 404); eq(y, 188); eq(w, 382); eq(h, 272)
G.Place(f, page, 6, 6, 2, 4)
eq(f.points[1][1], "TOPLEFT"); eq(f.points[1][2], page); eq(f.points[1][4], 404); eq(f.points[1][5], -188)
eq(f:GetWidth(), 382); eq(f:GetHeight(), 272); eq(f.gridSlot[1], 6); eq(f.gridSlot[4], 4)
local before = f.gridSlot
local bads = { { 7, 6, 0, 1 }, { 0, 0, 0, 1 }, { 0, 3, 5, 2 }, { -1, 3, 0, 1 }, { 0, 3, 0, 0 }, { 0.5, 3, 0, 1 },
    { 0, 3, -1, 1 }, { 0, 3, 0, 7 }, { 0, 13, 0, 1 }, { "0", 3, 0, 1 }, { 0, 3, 0 } }
for _, bad in ipairs(bads) do
    local good, err = pcall(G.Place, f, page, bad[1], bad[2], bad[3], bad[4])
    ok(not good and tostring(err):find("grid"), "an off-grid slot asserts on the grid: " .. table.concat(bad, ","))
end
eq(f.gridSlot, before, "a rejected slot keeps the old gridSlot")
eq(#f.points, 1); eq(f.points[1][4], 404)
local g = CreateFrame("Frame")
ok(pcall(G.Place, g, page, 0, 12, 0, 6), "the exact fit is accepted")
eq(g:GetWidth(), 772); eq(g:GetHeight(), 412)
local h2 = CreateFrame("Frame")
ok(not pcall(G.Place, h2, page, 13, 1, 0, 1)); eq(#h2.points, 0, "a rejected Place sets no point"); eq(h2.gridSlot, nil)
G.Place(f, page, 0, 3, 1, 2)
eq(#f.points, 1, "a second Place leaves one point"); eq(f.points[1][4], 14); eq(f.points[1][5], -118)
eq(f.gridSlot[1], 0); eq(f.gridSlot[2], 3); eq(f.gridSlot[3], 1); eq(f.gridSlot[4], 2)
env.Restore()
