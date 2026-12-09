return function()
    local G = assert(loadfile(".tools/tests/hub_grid.lua"))()
    return function(win, UI)
        local out = {}
        local function Check(frame, name, c, span, r, n)
            local x, y, w, h = G.Rect(frame, win)
            if x ~= UI.Grid.X(c) or y ~= UI.Grid.Y(r) or w ~= UI.Grid.Width(span) or h ~= UI.Grid.Height(n) then
                out[#out + 1] = name .. " geometry"
            end
        end
        Check(win.collectionPanel, "collection", 0, 6, 0, 6)
        Check(win.detailPanel, "detail", 6, 6, 0, 3)
        Check(win.rewardsPanel, "rewards", 6, 6, 3, 3)
        local x, y, w, h = G.Rect(win.band, win)
        if x ~= UI.Layout.PAD or y ~= UI.Grid.BAND_TOP or w ~= UI.Grid.Width(12) or h ~= UI.Grid.BAND_H then
            out[#out + 1] = "band geometry"
        end
        return out
    end
end
