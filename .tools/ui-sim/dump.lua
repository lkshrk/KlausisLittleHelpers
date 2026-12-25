local K = KLHSim
local rows

local function N(v) return type(v) == "number" and string.format("%.1f", v) or "-" end
local function S(v) return (tostring(v or ""):gsub("[\t\r\n]", " ")) end

local function Rect(o)
    local l, b, w, h = o:GetRect()
    if not l then return end
    local s = o:GetEffectiveScale()
    return l * s, b * s, w * s, h * s
end

local function Add(...)
    local n, cells = select("#", ...), { ... }
    for i = 1, n do cells[i] = tostring(cells[i]) end
    rows[#rows + 1] = table.concat(cells, "\t")
end

local function Region(r, parent, clip, alpha)
    local l, b, w, h = Rect(r)
    if r:GetObjectType() == "FontString" then
        local text = r:GetText()
        if not text or text == "" then return end
        local _, size = r:GetFont()
        Add(0, parent, clip, "T", r:GetJustifyH(), N(l), N(b), N(w), N(h), N(r:GetAlpha() * alpha), S(text), N(r:GetStringWidth()),
            N(r:GetUnboundedStringWidth()), N(r:GetStringHeight()), N(size))
    elseif r:GetObjectType() == "Texture" then
        local _, _, _, a = r:GetVertexColor()
        Add(0, parent, clip, "X", r:GetDrawLayer(), N(l), N(b), N(w), N(h), N((a or 1) * r:GetAlpha() * alpha), S(r:GetAtlas() or r:GetTexture()))
    end
end

local id
local function Walk(f, parent, clip)
    if not f:IsVisible() then return end
    id = id + 1
    local me, l, b, w, h = id, Rect(f)
    if f:DoesClipChildren() or f:GetObjectType() == "ScrollFrame" then clip = me end
    Add(me, parent, clip, "F", f:GetObjectType(), N(l), N(b), N(w), N(h), N(f:GetEffectiveAlpha()), S(f:GetName()))
    for _, r in ipairs({ f:GetRegions() }) do
        if r:IsVisible() then Region(r, me, clip, f:GetEffectiveAlpha()) end
    end
    for _, child in ipairs({ f:GetChildren() }) do Walk(child, me, clip) end
end

--- Hands the layout of the given windows to scripts/ui-sim-lint.py.
function K.Dump(...)
    rows, id = {}, 0
    for i = 1, select("#", ...) do
        local window = select(i, ...)
        if window then Walk(window, 0, 0) end
    end
    local err = K.Errors()
    if err ~= "" then Add(0, 0, 0, "E", S(err)) end
    -- print never reaches the simulator's output; the dumped tree does.
    local out = CreateFrame("Frame", "KLHOUT", UIParent)
    out:SetSize(1, 1)
    out:SetPoint("BOTTOMLEFT", -5000, -5000)
    for _, row in ipairs(rows) do out:CreateFontString(nil, "OVERLAY", "GameFontNormal"):SetText(row) end
end

function K.Shot(page)
    K.Open(page)
    for _ = 1, 60 do
        if page ~= "reputation" or not Questie or KLH.RepFinder.RealModel(KLH.RepFinder.CurrentModel()) then break end
        K.Pump(1)
    end
    K.Alone(KLHHubWindow, KLHBossNotesWindow or false)
    K.Dump(KLHHubWindow, KLHBossNotesWindow or false)
end
