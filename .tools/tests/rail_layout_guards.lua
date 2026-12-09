local function Point(o, name)
    for _, p in ipairs(o.points or {}) do
        if p[1] == name then return p end
    end
end

local function RailRhythm(rail, lay)
    local bad, items = {}, {}
    local function Collect(pool, kind)
        for _, o in ipairs(pool) do
            local p = o.shown ~= false and Point(o, "TOPLEFT")
            if p then items[#items + 1] = { kind = kind, y = -p[5], x = p[4], o = o } end
        end
    end
    Collect(rail.labels, "label"); Collect(rail.lines, "line")
    table.sort(items, function(x, y) return x.y < y.y end)
    if not items[1] or items[1].y ~= lay.PAD then bad[#bad + 1] = "first label not at PAD: " .. tostring(items[1] and items[1].y) end
    for i, it in ipairs(items) do
        if it.kind == "label" and it.x ~= lay.LABEL_X then bad[#bad + 1] = "label " .. i .. " x " .. tostring(it.x) .. ", want " .. lay.LABEL_X end
        local prev = items[i - 1]
        if prev then
            local want
            if it.kind == "line" and prev.kind == "label" then want = prev.y + prev.o:GetStringHeight() + lay.ROW_GAP
            elseif it.kind == "line" then want = prev.y + lay.HEADER_H
            else want = prev.y + lay.HEADER_H + lay.GROUP_GAP end
            if prev.kind == "label" and it.kind == "label" then want = nil; bad[#bad + 1] = "label " .. i .. " follows a label with no line" end
            if want and it.y ~= want then bad[#bad + 1] = it.kind .. " " .. i .. " at " .. it.y .. ", want " .. want end
        end
    end
    local ENTRY_H, MAX_ENTRIES = 36, 2
    local bottom = rail.bottomInset or lay.BOTTOM
    local runs = {}
    for _, o in ipairs(rail.runLines) do
        local p = o.shown ~= false and Point(o, "BOTTOMLEFT")
        if p then runs[#runs + 1] = { x = p[4], y = p[5], h = o:GetHeight() } end
    end
    table.sort(runs, function(x, y) return x.y < y.y end)
    local more = rail.more and rail.more.shown ~= false and Point(rail.more, "BOTTOMLEFT")
    local slot = more and lay.HEADER_H or 0
    if not runs[1] then bad[#bad + 1] = "no running line shown"; return bad, #items end
    if #runs > MAX_ENTRIES then bad[#bad + 1] = #runs .. " running entries, at most " .. MAX_ENTRIES end
    if runs[1].y ~= bottom + slot then bad[#bad + 1] = "running block bottom " .. runs[1].y .. ", want " .. bottom + slot end
    for i, r in ipairs(runs) do
        if r.x ~= 0 then bad[#bad + 1] = "running line " .. i .. " x " .. r.x end
        if r.h ~= ENTRY_H then bad[#bad + 1] = "running line " .. i .. " height " .. r.h .. ", want " .. ENTRY_H end
        if runs[i - 1] and r.y ~= runs[i - 1].y + ENTRY_H then bad[#bad + 1] = "running line " .. i .. " at " .. r.y .. ", want " .. runs[i - 1].y + ENTRY_H end
    end
    if more then
        local box = rail.moreSlot and rail.moreSlot.shown ~= false and Point(rail.moreSlot, "BOTTOMLEFT")
        if not box or box[4] ~= 0 or box[5] ~= bottom or rail.moreSlot:GetHeight() ~= lay.HEADER_H then bad[#bad + 1] = "more slot not at BOTTOM, 26 high" end
        local inside = more[5] >= bottom and more[5] + rail.more:GetStringHeight() <= bottom + lay.HEADER_H
        if more[4] ~= lay.LABEL_X or not inside then bad[#bad + 1] = "more line at " .. more[4] .. "," .. more[5] .. " outside its slot" end
    end
    local top = runs[#runs]
    local heading = rail.runHeading and rail.runHeading.shown ~= false and Point(rail.runHeading, "BOTTOMLEFT")
    local blockTop = top.y + top.h
    if heading then
        if heading[4] ~= lay.LABEL_X then bad[#bad + 1] = "running heading x " .. heading[4] end
        if heading[5] ~= top.y + top.h + lay.ROW_GAP then bad[#bad + 1] = "running heading at " .. heading[5] .. ", want " .. top.y + top.h + lay.ROW_GAP end
        blockTop = heading[5] + rail.runHeading:GetStringHeight()
    end
    local last = items[#items]
    if last and last.y + lay.HEADER_H > rail:GetHeight() - blockTop then bad[#bad + 1] = "running block overlaps the section lines" end
    return bad, #items
end

local function RailSeed(spec)
    local rail = CreateFrame("Frame", nil, UIParent)
    rail.labels, rail.lines, rail.runLines = {}, {}, {}
    rail.more = rail:CreateFontString(); rail.more:Hide()
    local function Label(y, x)
        local fs = rail:CreateFontString(); fs:SetText("Go"); fs:SetPoint("TOPLEFT", rail, "TOPLEFT", x or 10, -y)
        rail.labels[#rail.labels + 1] = fs
        return fs
    end
    local function Line(y)
        local line = CreateFrame("Button", nil, rail); line:SetSize(149, 26); line:SetPoint("TOPLEFT", rail, "TOPLEFT", 0, -y)
        rail.lines[#rail.lines + 1] = line
    end
    local h = Label(spec.first or 14, spec.labelX):GetStringHeight()
    Line(spec.line1 or (14 + h + 4)); Line(spec.line2 or (14 + h + 4 + 26))
    Label(spec.second or (14 + h + 4 + 52 + 10))
    Line(spec.line3 or (14 + h + 4 + 52 + 10 + h + 4))
    rail:SetSize(150, 470)
    rail.moreSlot = CreateFrame("Frame", nil, rail); rail.moreSlot:SetSize(149, 26)
    rail.moreSlot:SetPoint("BOTTOMLEFT", rail, "BOTTOMLEFT", 0, 10)
    local slot = spec.more and 26 or 0
    if spec.more then
        rail.more:SetText("+2 more"); rail.more:Show()
        rail.more:SetPoint("BOTTOMLEFT", rail, "BOTTOMLEFT", spec.moreX or 10, 10 + (26 - rail.more:GetStringHeight()) / 2)
    else
        rail.moreSlot:Hide()
    end
    for i = 1, spec.third and 3 or 2 do
        local run = CreateFrame("Button", nil, rail); run:SetSize(149, i == 1 and spec.runH or 36)
        local y = 10 + slot + 36 * (i - 1)
        if i == 1 and spec.bottom then y = spec.bottom elseif i == 2 and spec.run2 then y = spec.run2 end
        run:SetPoint("BOTTOMLEFT", rail, "BOTTOMLEFT", i == 1 and spec.runX or 0, y)
        rail.runLines[i] = run
    end
    rail.runHeading = rail:CreateFontString(); rail.runHeading:SetText("Running")
    rail.runHeading:SetPoint("BOTTOMLEFT", rail, "BOTTOMLEFT", 10, spec.heading or (10 + slot + 36 * (spec.third and 3 or 2) + 4))
    return rail
end

local function Seeds()
    local found
    local seedL = { PAD = 14, LABEL_X = 10, ROW_GAP = 4, GROUP_GAP = 10, HEADER_H = 26, BOTTOM = 10 }
    eq(table.concat((RailRhythm(RailSeed({}), seedL)), "; "), "", "the seeded rail follows the rhythm")
    local function Seeded(spec) return table.concat((RailRhythm(RailSeed(spec), seedL)), "; ") end
    found = Seeded({ first = 20 }); ok(found:find("first label not at PAD", 1, true), "seeded: a first label off PAD is flagged: " .. found)
    found = Seeded({ labelX = 6 }); ok(found:find("x 6, want 10", 1, true), "seeded: a label off LABEL_X is flagged: " .. found)
    found = Seeded({ line1 = 40 }); ok(found:find("line 2 at 40", 1, true), "seeded: a line off ROW_GAP below its label is flagged: " .. found)
    found = Seeded({ line2 = 70 }); ok(found:find("line 3 at 70", 1, true), "seeded: a gap between lines is flagged: " .. found)
    found = Seeded({ second = 80 }); ok(found:find("label 4 at 80", 1, true), "seeded: a group off GROUP_GAP is flagged: " .. found)
    found = Seeded({ bottom = 14 }); ok(found:find("running block bottom 14", 1, true), "seeded: a running block off BOTTOM is flagged: " .. found)
    found = Seeded({ bottom = 46, run2 = 82, heading = 122 }); ok(found:find("running block bottom 46, want 10", 1, true), "seeded: a block a Settings line too high is flagged: " .. found)
    found = Seeded({ third = true }); ok(found:find("3 running entries, at most 2", 1, true), "seeded: a third entry is flagged: " .. found)
    found = Seeded({ runH = 26 }); ok(found:find("running line 1 height 26, want 36", 1, true), "seeded: a 26 px entry is flagged: " .. found)
    eq(table.concat((RailRhythm(RailSeed({ more = true }), seedL)), "; "), "", "a seeded rail with its +N more slot follows the rhythm")
    found = Seeded({ more = true, moreX = 3 }); ok(found:find("more line at 3", 1, true), "seeded: a +N more text off LABEL_X is flagged: " .. found)
    found = Seeded({ more = true, bottom = 10 }); ok(found:find("running block bottom 10, want 36", 1, true), "seeded: an entry over the +N more slot is flagged: " .. found)
    found = Seeded({ runX = 3 }); ok(found:find("running line 1 x 3", 1, true), "seeded: a running line off x 0 is flagged: " .. found)
    found = Seeded({ run2 = 40 }); ok(found:find("running line 2 at 40, want 46", 1, true), "seeded: a gap between running lines is flagged: " .. found)
    found = Seeded({ heading = 70 }); ok(found:find("running heading at 70", 1, true), "seeded: a heading off ROW_GAP is flagged: " .. found)
    found = Seeded({ line3 = 330 }); ok(not found:find("overlaps", 1, true), "a rail with room does not overlap")
    found = Seeded({ line3 = 420 }); ok(found:find("overlaps the section lines", 1, true), "seeded: a section line running into the running block is flagged: " .. found)
end

return { Rhythm = RailRhythm, Seed = RailSeed, Seeds = Seeds }
