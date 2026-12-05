local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local S = {}
R.UI.Style = S
setmetatable(S, { __index = function(_, k) return ns.UI.Style and ns.UI.Style[k] end })

S.SEP = " \194\183 "

local STANDING_FALLBACK = {
    { 0.8, 0.3, 0.22 }, { 0.8, 0.3, 0.22 }, { 0.75, 0.27, 0 }, { 0.9, 0.7, 0 },
    { 0, 0.6, 0.1 }, { 0, 0.6, 0.1 }, { 0, 0.6, 0.1 }, { 0, 0.6, 0.1 },
}

function S.EmptyText(groups)
    local repeatable, later = groups.repeatable or {}, groups.later or {}
    if #repeatable == 0 and #later == 0 then return "No quests left for this faction." end
    for _, rec in ipairs(repeatable) do
        if rec.canStart then return "Only repeatable quests right now." end
    end
    return "Nothing to pick up right now."
end

function S.Hex(r, g, b)
    return "|cff" .. UI.HexCode(r, g, b)
end

function S.Wrap(text, r, g, b)
    return S.Hex(r, g, b) .. text .. "|r"
end

function S.StandingColor(reaction)
    local bar = _G.FACTION_BAR_COLORS
    local r, g, b = S.Unpack(type(bar) == "table" and bar[reaction])
    if r then return r, g, b end
    local c = STANDING_FALLBACK[reaction] or STANDING_FALLBACK[4]
    return c[1], c[2], c[3]
end

local PAGE = { [-1] = { "Prev", "left" }, [1] = { "Next", "right" } }

function S.PageButton(parent, delta, opts)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(26, 26)
    local base = "Interface\\Buttons\\UI-SpellbookIcon-" .. PAGE[delta][1] .. "Page-"
    b:SetNormalTexture(base .. "Up")
    b:SetPushedTexture(base .. "Down")
    b:SetDisabledTexture(base .. "Disabled")
    b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    b:SetMotionScriptsWhileDisabled(true)
    S.ButtonHooks(b, opts)
    function b:OnSkinned()
        if self.arrow then return end
        local holder = CreateFrame("Frame", nil, self)
        holder:SetAllPoints(self)
        local arrow = holder:CreateTexture(nil, "OVERLAY")
        arrow:SetSize(14, 14)
        arrow:SetPoint("CENTER")
        arrow:SetTexture(UI.SkinMedia("icons\\eui-arrow-" .. PAGE[delta][2] .. ".png"))
        self.arrow = arrow
        local function Reflect() arrow:SetAlpha(self:IsEnabled() and 0.9 or 0.35) end
        self:HookScript("OnEnable", Reflect)
        self:HookScript("OnDisable", Reflect)
        Reflect()
    end
    UI.SkinButton(b)
    return b
end

function S.Divider(parent)
    local d = parent:CreateTexture(nil, "ARTWORK")
    d:SetSize(733, 16)
    if not UI.Textures.Apply(d, "renownDivider") then
        local r, g, b = S.Color("gold")
        d:SetColorTexture(r, g, b, 0.35)
        d:SetHeight(1)
    end
    return d
end
