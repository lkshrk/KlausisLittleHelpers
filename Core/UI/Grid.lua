local _, ns = ...
local UI = ns.UI

local G = {
    COLS = 12, COL_W = 57, GUTTER = 8, TRACKS = 6, TRACK_H = 62, TRACK_GAP = 8,
    TOP = 48, BAND_TOP = 8, BAND_H = 32, INSET = 6,
}
UI.Grid = G

local function whole(v) return type(v) == "number" and v == math.floor(v) end

function G.X(c) return UI.Layout.PAD + (G.COL_W + G.GUTTER) * c end
function G.Width(span) return (G.COL_W + G.GUTTER) * span - G.GUTTER end
function G.Y(r) return G.TOP + (G.TRACK_H + G.TRACK_GAP) * r end
function G.Height(n) return (G.TRACK_H + G.TRACK_GAP) * n - G.TRACK_GAP end

function G.Rect(c, span, r, n)
    return G.X(c), G.Y(r), G.Width(span), G.Height(n)
end

function G.Place(frame, page, c, span, r, n)
    assert(whole(c) and whole(span) and whole(r) and whole(n), "grid slot needs whole numbers")
    assert(c >= 0 and span >= 1 and c + span <= G.COLS, "grid columns out of range")
    assert(r >= 0 and n >= 1 and r + n <= G.TRACKS, "grid tracks out of range")
    local x, y, w, h = G.Rect(c, span, r, n)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", page, "TOPLEFT", x, -y)
    frame:SetSize(w, h)
    frame.gridSlot = { c, span, r, n }
end
