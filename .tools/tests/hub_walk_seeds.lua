-- Runs in the calling test's environment (setfenv): ok and CreateFrame are that file's.
local HUB = assert(loadfile(".tools/tests/hub_walk_lists.lua"))()
local Join = HUB.Join

return function(ctx)
    local Controls, Washes, W, UI, L = ctx.Controls, ctx.Washes, ctx.W, ctx.UI, ctx.L
    local found
    local hseed = CreateFrame("Frame", nil, UIParent)
    hseed.lines = {}
    local tallLine = CreateFrame("Button", nil, hseed); tallLine:SetSize(149, 30); hseed.lines[1] = tallLine
    hseed.settings = UI.SettingsButton(hseed, 24, function() end)
    local shortRun = CreateFrame("Button", nil, hseed); shortRun:SetSize(149, 26); shortRun.SetEntry = function() end; hseed.runLines = { shortRun }
    local tallMore = CreateFrame("Button", nil, hseed); tallMore:SetSize(149, 36); tallMore.isMore = true; hseed.moreSlot = tallMore
    found = table.concat(Controls(hseed, W.Allow(Join(HUB.controls)), L), "; ")
    ok(found:find("lines[] at 149x30", 1, true), "seeded: a rail line off the 149 x HEADER_H size is flagged: " .. found)
    ok(found:find("railRunning at 149x26", 1, true), "seeded: a running entry off the 149 x 36 size is flagged: " .. found)
    ok(found:find("railMore at 149x36", 1, true), "seeded: a +N more slot off the 149 x HEADER_H size is flagged: " .. found)
    ok(found:find("settings settings at 24x24", 1, true), "seeded: a gear that is not right-anchored in a title bar is flagged: " .. found)
    ok(table.concat(Controls(hseed, W.Allow({}), L), "; "):find("unlisted control 149x30", 1, true), "seeded: an unlisted rail line is flagged")

    local wseed = CreateFrame("Frame", nil, UIParent)
    wseed.lines = {}
    local function Line(current, alpha)
        local line = CreateFrame("Button", nil, wseed)
        wseed.lines[#wseed.lines + 1] = line
        line.current = current
        line.hl = line:CreateTexture(nil, "BACKGROUND"); line.hl:SetColorTexture(1, 1, 1, alpha); line.hl:SetAllPoints(line)
        line:SetScript("OnEnter", function(self) self.hl:Show() end)
        line:SetScript("OnLeave", function(self) if not self.current then self.hl:Hide() end end)
    end
    Line(true, UI.HOVER_ALPHA); Line(false, UI.SELECTED_ALPHA)
    local tileOwner = CreateFrame("Frame", nil, UIParent)
    local tile = CreateFrame("Button", nil, tileOwner); tileOwner.tile = tile
    tile.current = true
    tile.hl = tile:CreateTexture(nil, "BACKGROUND"); tile.hl:SetColorTexture(1, 1, 1, UI.SELECTED_ALPHA); tile.hl:SetAllPoints(tile)
    tile:SetScript("OnEnter", function(self) self.hl:Show() end)
    tile:SetScript("OnLeave", function() end)
    local tileFound = table.concat(Washes(tileOwner, W.Allow({}), UI, UI.SELECTED_ALPHA, ctx.Fire), "; ")
    ok(tileFound:find("hover wash alpha 0.15", 1, true), "seeded: a current frame other than a rail line is no selection: " .. tileFound)
    local hw = wseed:CreateTexture(nil, "HIGHLIGHT"); hw:SetColorTexture(1, 1, 1, 0.1); hw:SetAllPoints(wseed)
    local inset = wseed:CreateTexture(nil, "HIGHLIGHT"); inset:SetColorTexture(1, 1, 1, UI.HOVER_ALPHA)
    inset:SetPoint("TOPLEFT", wseed, "TOPLEFT", 0, -2); inset:SetPoint("BOTTOMRIGHT", wseed, "BOTTOMRIGHT", 0, 2)
    local row = CreateFrame("Button", nil, wseed); row.hl = row:CreateTexture(nil, "BACKGROUND"); row.hl:SetColorTexture(1, 1, 1, 0.2); row.hl:SetAllPoints(row); row.hl:Hide()
    row:SetScript("OnEnter", function(self) self.hl:Show() end)
    row:SetScript("OnLeave", function() end)
    found = table.concat(Washes(wseed, W.Allow({}), UI, UI.SELECTED_ALPHA, ctx.Fire), "; ")
    ok(found:find("wash colour", 1, true), "seeded: a literal hover alpha is flagged: " .. found)
    ok(found:find("wash inset", 1, true), "seeded: an inset wash is flagged")
    ok(found:find("hover wash alpha 0.2", 1, true), "seeded: a row's own hover alpha is flagged")
    ok(found:find("wash stays after leave", 1, true), "seeded: a wash that never clears is flagged")
    ok(found:find("hover wash alpha 0.06", 1, true), "seeded: a current line that hovers at the hover alpha is flagged")
    ok(found:find("hover wash alpha 0.15", 1, true), "seeded: a plain line that hovers at the selection alpha is flagged")
end
