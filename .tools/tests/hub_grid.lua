local W = dofile(".tools/tests/repfinder_walk.lua")
local R = dofile(".tools/tests/hub_grid_rect.lua")
local Resolve = R.Resolve

local G = { Rect = R.Rect }

local EPS = 1e-6

local function N(v) return string.format("%g", v) end

local function Each(node, fn)
    for _, c in ipairs(node.children) do
        if c.shown ~= false then
            fn(c)
            Each(c, fn)
        end
    end
end

local function Slotted(page)
    local list = {}
    Each(page, function(f) if f.gridSlot then list[#list + 1] = f end end)
    return list
end

local function Name(f)
    if f.gridName then return f.gridName end
    local t = f.title and f.title.GetText and f.title:GetText()
    if t and t ~= "" then return t end
    return "slot " .. table.concat(f.gridSlot or {}, ",")
end

local function Part(c)
    local kind = W.Kind(c)
    if kind then return kind end
    if c.gridName then return c.gridName end
    local label = W.Label(c)
    if label ~= "?" then return label end
    return c.kind
end

local function Label(f)
    local text
    if f.label and f.label.GetText then text = f.label:GetText() end
    if (text == nil or text == "") and f.GetText then text = f:GetText() end
    return text or ""
end

local function Whole(v) return type(v) == "number" and v == math.floor(v) end

local function Boxes(a, b)
    return a[1] < b[1] + b[3] - EPS and b[1] < a[1] + a[3] - EPS and a[2] < b[2] + b[4] - EPS and b[2] < a[2] + a[4] - EPS
end

function G.Slots(page, UI)
    local out, GR = {}, UI.Grid
    for _, f in ipairs(Slotted(page)) do
        local c, span, r, n = unpack(f.gridSlot)
        local fits = Whole(c) and Whole(span) and Whole(r) and Whole(n)
            and c >= 0 and span >= 1 and c + span <= GR.COLS and r >= 0 and n >= 1 and r + n <= GR.TRACKS
        if not fits then
            out[#out + 1] = Name(f) .. ": slot " .. table.concat(f.gridSlot, ",") .. " outside the grid"
        else
            local x, y, w, h = G.Rect(f, page)
            local ex, ey, ew, eh = GR.Rect(c, span, r, n)
            if not x then
                out[#out + 1] = Name(f) .. " unresolved: " .. tostring(y)
            elseif math.abs(x - ex) > EPS or math.abs(y - ey) > EPS or math.abs(w - ew) > EPS or math.abs(h - eh) > EPS then
                out[#out + 1] = string.format("%s at %s,%s size %sx%s, expected %s,%s size %sx%s",
                    Name(f), N(x), N(y), N(w), N(h), N(ex), N(ey), N(ew), N(eh))
            end
        end
    end
    return out
end

function G.Cover(page, UI)
    local cov = {}
    for _, f in ipairs(Slotted(page)) do
        local c, span, r, n = unpack(f.gridSlot)
        for cc = c, c + span - 1 do
            for t = r, r + n - 1 do
                local key = cc * 100 + t
                cov[key] = (cov[key] or 0) + 1
            end
        end
    end
    local out = {}
    local tracks = page.gridTracks or UI.Grid.TRACKS
    for c = 0, UI.Grid.COLS - 1 do
        for t = 0, UI.Grid.TRACKS - 1 do
            local k = cov[c * 100 + t] or 0
            if k == 0 and t < tracks then
                out[#out + 1] = "column " .. c .. " track " .. t .. " not covered"
            elseif k > 0 and t >= tracks then
                out[#out + 1] = "column " .. c .. " track " .. t .. " past declared tracks"
            elseif k == 2 then
                out[#out + 1] = "column " .. c .. " track " .. t .. " covered twice"
            elseif k > 2 then
                out[#out + 1] = "column " .. c .. " track " .. t .. " covered " .. k .. " times"
            end
        end
    end
    return out
end

function G.Clipped(page)
    local out = {}
    for _, p in ipairs(Slotted(page)) do
        if not p.area and p.body and p.body.shown ~= false then
            local memo = {}
            local _, by, _, bh = Resolve(p.body, page, memo, {})
            local last
            for _, c in ipairs(p.body.children) do
                if c.shown ~= false then
                    local cx, cy, _, ch = Resolve(c, page, memo, {})
                    if cx and (not last or cy + ch > last) then last = cy + ch end
                end
            end
            if by and last and last - by > bh + EPS then
                out[#out + 1] = Name(p) .. ": last row ends at " .. N(last - by) .. ", body " .. N(bh)
            end
        end
    end
    return out
end

function G.Thumbs(page)
    local out = {}
    for _, p in ipairs(Slotted(page)) do
        local a = p.area
        if a and p.body and p.body.shown ~= false then
            local memo = {}
            local _, cy = Resolve(a.content, page, memo, {})
            local top, bottom
            local function Walk(node)
                for _, c in ipairs(node.children) do
                    if c.shown ~= false then
                        local x, y, _, h = Resolve(c, page, memo, {})
                        if x then
                            if not top or y < top then top = y end
                            if not bottom or y + h > bottom then bottom = y + h end
                        end
                        Walk(c)
                    end
                end
            end
            Walk(a.content)
            local real = a.contentHeight
            if cy and top and top < cy - EPS then
                out[#out + 1] = Name(p) .. ": content starts " .. N(cy - top) .. " above its top"
            end
            if cy and bottom and bottom - cy > a.contentHeight + EPS then
                real = bottom - cy
                out[#out + 1] = Name(p) .. ": content " .. N(real) .. " taller than its height " .. N(a.contentHeight)
            end
            if real > a:GetHeight() + EPS and not a.thumb:IsShown() then
                out[#out + 1] = Name(p) .. ": content " .. N(real) .. " over " .. N(a:GetHeight()) .. " shows no thumb"
            end
        end
    end
    return out
end

local function Outside(x, y, w, h, here)
    local bad = x < here.x - EPS or x + w > here.x + here.w + EPS
    if not here.horizontal then bad = bad or y < here.y - EPS or y + h > here.y + here.h + EPS end
    return bad
end

local function Describe(here)
    if here.horizontal then return "x " .. N(here.x) .. ".." .. N(here.x + here.w) end
    return N(here.x) .. "," .. N(here.y) .. " " .. N(here.w) .. "x" .. N(here.h)
end

local function PanelPart(panel, c)
    return c == panel.header or c == panel.footer or c == panel.fill or c == panel.rule or c == panel.empty or c == panel.body
end

-- The game's search box template places its own art; only the box itself is judged.
local GAME_TEMPLATE = "SearchBoxTemplate"

local function Inside(out, panel, page, memo, node, bound, path)
    for i, c in ipairs(node.children) do
        if c.shown ~= false then
            local here = bound
            if node == panel and not PanelPart(panel, c) then
                local bx, by, bw, bh = Resolve(panel.body, page, memo, {})
                here = bx and { x = bx, y = by, w = bw, h = bh } or bound
            end
            if node.scrollChild == c then
                local sx, sy, sw = Resolve(node, page, memo, {})
                if sx then
                    here = { x = sx, w = sw, horizontal = true }
                else
                    here = nil
                    out[#out + 1] = Name(panel) .. ": scroll frame unresolved: " .. tostring(sy)
                end
            end
            local label = path .. "/" .. Part(c) .. "(" .. c.kind .. ")"
            local x, y, w, h = Resolve(c, page, memo, {})
            if not x then
                out[#out + 1] = Name(panel) .. ": " .. label .. " unresolved: " .. tostring(y)
            elseif here and Outside(x, y, w, h, here) then
                out[#out + 1] = string.format("%s: %s at %s,%s size %sx%s outside %s", Name(panel), label, N(x), N(y), N(w), N(h), Describe(here))
            end
            local nextBound = here
            if x and (c == panel.header or c == panel.body or c == panel.footer) then
                nextBound = { x = x, y = y, w = w, h = h }
            elseif c == panel.empty then
                local bx, by, bw, bh = Resolve(panel.body, page, memo, {})
                nextBound = bx and { x = bx, y = by, w = bw, h = bh } or here
            end
            if c.template ~= GAME_TEMPLATE then Inside(out, panel, page, memo, c, nextBound, label) end
        end
    end
end

function G.Inside(page)
    local out = {}
    for _, p in ipairs(Slotted(page)) do
        local memo = {}
        local x, y, w, h = Resolve(p, page, memo, {})
        if x then
            Inside(out, p, page, memo, p, { x = x, y = y, w = w, h = h }, "")
        else
            out[#out + 1] = Name(p) .. " unresolved: " .. tostring(y)
        end
    end
    return out
end

local function BandParts(band)
    local list = {}
    for _, f in ipairs(band.children) do
        if f.shown ~= false and f.kind ~= "Texture" and f.kind ~= "FontString" and f ~= band.summaryHit then
            list[#list + 1] = f
        end
    end
    return list
end

local MAX_DROPDOWNS = 3

function G.Band(page, UI)
    local band = page.band
    local out = {}
    if not band then return out end
    local GR = UI.Grid
    local x1, x2 = UI.Layout.PAD, UI.Layout.PAD + GR.Width(GR.COLS)
    local y1, y2 = GR.BAND_TOP, GR.BAND_TOP + GR.BAND_H
    local labelled, dropdowns, boxes = {}, {}, {}
    for _, f in ipairs(BandParts(band)) do
        local name = Label(f)
        if name == "" then name = W.Label(f) end
        local x, y, w, h = G.Rect(f, page)
        if not x then
            out[#out + 1] = name .. " unresolved: " .. tostring(y)
        else
            boxes[#boxes + 1] = { x, y, w, h, name }
            if y < y1 - EPS or y + h > y2 + EPS then
                out[#out + 1] = name .. " at y " .. N(y) .. ".." .. N(y + h) .. " outside the band"
            end
            if x < x1 - EPS or x + w > x2 + EPS then
                out[#out + 1] = name .. " at x " .. N(x) .. ".." .. N(x + w) .. " outside the band"
            end
        end
        if (f.kind == "Button" or f.kind == "CheckButton") and Label(f) ~= "" and not f.bandTab then
            local list = f.bandDropdown and dropdowns or labelled
            list[#list + 1] = name
        end
    end
    for i = 1, #boxes do
        for j = i + 1, #boxes do
            if Boxes(boxes[i], boxes[j]) then out[#out + 1] = boxes[i][5] .. " and " .. boxes[j][5] .. " overlap" end
        end
    end
    local texts = { { band.title, "title" }, { band.summary, "summary" }, { band.help, "help" } }
    for _, t in ipairs(texts) do
        local fs, what = t[1], t[2]
        if fs and (fs:GetText() or "") ~= "" then
            local x, y, w, h = G.Rect(fs, page)
            if not x then
                out[#out + 1] = what .. " unresolved: " .. tostring(y)
            else
                if x + w > x2 + EPS then out[#out + 1] = what .. " runs past the band to x " .. N(x + w) end
                if y < y1 - EPS or y + h > y2 + EPS then out[#out + 1] = what .. " outside the band" end
                for _, b in ipairs(boxes) do
                    if Boxes({ x, y, w, h }, b) then out[#out + 1] = b[5] .. " overlaps the " .. what end
                end
            end
        end
    end
    if #labelled > 1 then
        out[#out + 1] = #labelled .. " labelled buttons without bandTab or bandDropdown (" .. table.concat(labelled, ", ") .. ")"
    end
    if #dropdowns > MAX_DROPDOWNS then
        out[#out + 1] = #dropdowns .. " dropdown buttons, at most " .. MAX_DROPDOWNS .. " (" .. table.concat(dropdowns, ", ") .. ")"
    end
    return out
end

local Rhythm = assert(loadfile(".tools/tests/hub_grid_rhythm.lua"))()
Rhythm(G, { Slotted = Slotted, Name = Name, Part = Part, N = N, Resolve = Resolve, EPS = EPS, Boxes = Boxes })

function G.Check(page, UI, allow, rhythm)
    if #Slotted(page) == 0 then return { "no grid panels" } end
    local out = {}
    for _, check in ipairs({ G.Slots, G.Cover, G.Clipped, G.Thumbs, G.Inside, G.Band }) do
        for _, finding in ipairs(check(page, UI)) do out[#out + 1] = finding end
    end
    local found, _, stats = G.Rhythm(page, UI, rhythm)
    for _, finding in ipairs(found) do
        if not finding:find(": unresolved child ", 1, true) then out[#out + 1] = finding end
    end
    if not page.band then out[#out + 1] = "no title band" end
    for i, c in ipairs(page.children) do
        if c.shown ~= false and not c.gridSlot and c ~= page.band then
            local label = Part(c)
            if not (allow and allow.Match(label)) then
                out[#out + 1] = label .. " is on the page but not on the grid"
            end
        end
    end
    return out, stats
end

function G.Judge(id, page, UI, exempt, rhythm)
    local findings, stats = G.Check(page, UI, nil, rhythm)
    for _, st in ipairs(stats or {}) do
        if st.count >= 2 and st.examined == 0 and not (rhythm and rhythm.Match(st.name .. ": no gaps")) then
            findings[#findings + 1] = st.name .. ": no gaps examined"
        end
        if st.shown and st.count == 0 and not (rhythm and rhythm.Match(st.name .. ": empty")) then
            findings[#findings + 1] = st.name .. ": no shown children"
        end
    end
    if exempt and exempt.Match(id) then
        if #findings == 0 then return { "stale exemption " .. id } end
        return {}
    end
    return findings
end

return G
