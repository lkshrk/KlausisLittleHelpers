local GRID = assert(loadfile(".tools/tests/hub_grid.lua"))()

local function PanelProblems(panel, ctx, L, UI, allow)
    local Point = ctx.Point
    local bad = {}
    local function Want(got, want, what)
        if got ~= want then bad[#bad + 1] = what .. " " .. tostring(got) .. ", want " .. tostring(want) end
    end
    for _, m in ipairs(GRID.PanelRhythm(panel, panel:GetParent(), UI, allow)) do bad[#bad + 1] = "rhythm " .. m end
    local n = panel.columns or 1
    local colW = math.floor((panel:BodyWidth() - (n - 1) * UI.Grid.GUTTER) / n)
    local spans = false
    for _, row in ipairs(panel.rows) do
        if row.stackSpan == "all" then spans = true end
    end
    for col = 1, spans and 0 or math.min(n, #panel.rows) do
        local first = panel.rows[col]
        local fp = Point(first, "TOPLEFT")
        local x = (panel.area and 0 or UI.Grid.INSET) + (col - 1) * (colW + UI.Grid.GUTTER) + (first.stackX or 0)
        Want(fp and fp[2], panel:Body(), "first row anchor")
        Want(fp and -fp[5], 0, "first row at")
        Want(fp and fp[4], x, col == 1 and "first row x" or ("column " .. col .. " first row x"))
    end
    local heights, tallest, slot = {}, 0, 0
    for i, row in ipairs(panel.rows) do
        if not row:IsShown() then bad[#bad + 1] = "row " .. i .. " hidden" end
        if row:GetParent() ~= panel:Body() then bad[#bad + 1] = "row " .. i .. " not in the body" end
        local span = row.stackSpan == "all"
        local col = span and 0 or slot % n
        local y = span and (i > 1 and tallest or nil) or heights[col]
        y = y and (y + (row.zoneHeader and L.GROUP_GAP or L.ROW_GAP)) or 0
        local wx = (panel.area and 0 or UI.Grid.INSET) + col * (colW + UI.Grid.GUTTER) + (row.stackX or 0)
        local rp = Point(row, "TOPLEFT")
        if not rp or rp[2] ~= panel:Body() or rp[4] ~= wx or -rp[5] ~= y then
            bad[#bad + 1] = string.format("row %d at x %s y %s, want x %s y %s", i, rp and tostring(rp[4]) or "?", rp and tostring(-rp[5]) or "?", wx, y)
        end
        local bottom = y + row:GetHeight()
        tallest = math.max(tallest, bottom)
        if span then
            for c = 0, n - 1 do heights[c] = bottom end
            tallest, slot = bottom, 0
        else
            heights[col] = bottom
            slot = slot + 1
        end
    end
    Want(panel.header:GetHeight(), L.HEADER_H, "header height")
    local tp = Point(panel.title, "LEFT")
    Want(tp and tp[4], L.LABEL_X, "title x")
    local rp = Point(panel.rule, "TOPLEFT")
    Want(rp and rp[5], -(L.HEADER_H - 1), "header rule y")
    Want(panel.rule:GetHeight(), 1, "header rule height")
    local bp = Point(panel.body, "TOPLEFT")
    Want(bp and bp[5], -L.HEADER_H, "body top")
    if panel.area then
        local ap = Point(panel.area, "TOPLEFT")
        Want(ap and ap[4], UI.Grid.INSET, "scroll area x")
    end
    if panel.footer then
        Want(panel.footer:GetHeight(), L.HEADER_H, "footer height")
        local fb = Point(panel.footer, "BOTTOMLEFT")
        Want(fb and fb[2], panel, "footer anchor")
        Want(fb and fb[5], 0, "footer bottom")
        local fr = Point(panel.footerRule, "TOPLEFT")
        Want(fr and fr[5], 0, "footer rule y")
    end
    local prev
    for _, t in ipairs(panel.tools) do
        if not t.hidden then
            local p = Point(t.button, "RIGHT")
            if prev then
                Want(p and p[2], prev, "tool anchor")
                Want(p and p[4], -L.ROW_GAP, "tool gap")
            else
                Want(p and p[2], panel.header, "first tool anchor")
                Want(p and p[4], -L.LABEL_X, "first tool x")
            end
            prev = t.button
        end
    end
    return bad
end

local function BandProblems(page, ctx, L, UI)
    local Point = ctx.Point
    local band, G_ = page.band, UI.Grid
    local bad = {}
    local function Want(got, want, what)
        if got ~= want then bad[#bad + 1] = what .. " " .. tostring(got) .. ", want " .. tostring(want) end
    end
    local p = Point(band, "TOPLEFT")
    Want(p and p[2], page, "band anchor")
    Want(p and p[4], L.PAD, "band x")
    Want(p and p[5], -G_.BAND_TOP, "band y")
    Want(band:GetWidth(), 772, "band width")
    Want(band:GetHeight(), G_.BAND_H, "band height")
    local tp = Point(band.title, "LEFT")
    Want(tp and tp[4], 0, "band title x")
    local prev
    for _, f in ipairs(band:Actions()) do
        local rp = Point(f, "RIGHT")
        Want(rp and rp[2], prev or band, "band action anchor")
        Want(rp and rp[4], prev and -8 or 0, "band action gap")
        prev = f
    end
    local x
    local progress = page.panels[2]
    local n = #page.cells
    local w = math.floor((progress:BodyWidth() - (n - 1) * G_.GUTTER) / n)
    for i, cell in ipairs(page.cells) do
        local cp = Point(cell, "TOPLEFT")
        Want(cell:GetWidth(), w, "cell " .. i .. " width")
        Want(cell:GetHeight(), progress:BodyHeight(), "cell " .. i .. " height")
        if x and cp then Want(cp[4] - x - w, G_.GUTTER, "cell " .. i .. " gap") end
        Want(cp and cp[2], progress:Body(), "cell " .. i .. " anchor")
        Want(cp and cp[4], G_.INSET + (w + G_.GUTTER) * (i - 1), "cell " .. i .. " x")
        Want(cp and cp[5], 0, "cell " .. i .. " y")
        Want(cell.rule:IsShown(), i ~= 1, "cell " .. i .. " rule")
        x = cp and cp[4]
    end
    return bad
end

return { PanelProblems = PanelProblems, BandProblems = BandProblems }
