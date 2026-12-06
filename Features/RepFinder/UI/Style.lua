local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local S = {}
R.UI.Style = S
setmetatable(S, { __index = function(_, k) return ns.UI.Style and ns.UI.Style[k] end })

S.SEP = " \194\183 "

R.UI.Layout = {
    WIDTH = 800, PAD = 14, NAV_TOP = 8, NAV_GAP = 4, NAV_SIZE = 22, HOME_WIDTH = 86,
    HEAD_TOP = 38, HEAD_HEIGHT = 64, DIVIDER_X = 33, DIVIDER_Y = 102, DIVIDER_W = 733, DIVIDER_H = 16, CONTENT_TOP = 122,
    GROUP_GAP = 10, ROW_GAP = 4, BOTTOM = 10, LABEL_X = 10, HEADER_H = 26, TILE_PAD = 14, HEAD_GAP = 16,
    SECTION_GAP = 14, COLUMN_GAP = 16, STATUS_ICON = 14, SMALL_ICON = 12,
}

function R.UI.Plural(n, one, many)
    return n == 1 and one or many:format(n)
end

function R.UI.MarkDone(mark, size)
    return UI.Textures.ApplyDone(mark, size)
end

local STANDING_FALLBACK = {
    { 0.8, 0.3, 0.22 }, { 0.8, 0.3, 0.22 }, { 0.75, 0.27, 0 }, { 0.9, 0.7, 0 },
    { 0, 0.6, 0.1 }, { 0, 0.6, 0.1 }, { 0, 0.6, 0.1 }, { 0, 0.6, 0.1 },
}

function S.EmptyText(groups)
    local repeatable, later = groups.repeatable or {}, groups.later or {}
    if #repeatable == 0 and #later == 0 then return "All quests completed." end
    for _, rec in ipairs(repeatable) do
        if rec.canStart then return "Only repeatable quests to pick up now." end
    end
    return "Nothing to pick up now."
end

function S.NpcText(npc)
    return npc.name .. (npc.zone and (" (" .. npc.zone .. ")") or "")
end

function S.FactionName(id)
    local api = _G.C_Reputation
    local data = api and api.GetFactionDataByID and api.GetFactionDataByID(id)
    if data and data.name then return data.name end
    local L = ns.RepFinderLogic
    local faction = L and L.FactionById and L.FactionById(id)
    return faction and faction.name
end

function S.LossText(loss)
    return (loss.name or S.FactionName(loss.id) or ("Faction " .. loss.id)) .. " -" .. UI.FormatNumber(loss.amount or 0)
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

local PAGE = { [-1] = "pagePrev", [1] = "pageNext" }
local PAGE_SIZE = 22

function S.PageButton(parent, delta, opts)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(PAGE_SIZE, PAGE_SIZE)
    local name = PAGE[delta]
    local art = UI.Textures.Resolve(name, true)
    b:SetNormalTexture(art.file)
    b:SetPushedTexture(art.pushed)
    b:SetDisabledTexture(art.disabled)
    b:SetHighlightTexture(UI.Textures.Asset("buttonHighlight"), "ADD")
    b:SetMotionScriptsWhileDisabled(true)
    S.ButtonHooks(b, opts)
    function b:OnSkinned()
        if self.arrow then return end
        local holder = CreateFrame("Frame", nil, self)
        holder:SetAllPoints(self)
        local arrow = holder:CreateTexture(nil, "OVERLAY")
        arrow:SetSize(14, 14)
        arrow:SetPoint("CENTER")
        UI.Textures.Apply(arrow, name)
        self.arrow = arrow
        local function Reflect() arrow:SetAlpha(self:IsEnabled() and 1 or UI.DISABLED_ALPHA) end
        self:HookScript("OnEnable", Reflect)
        self:HookScript("OnDisable", Reflect)
        Reflect()
    end
    UI.SkinButton(b)
    return b
end

function S.PaintRule(tex)
    tex:SetColorTexture(UI.RuleColor())
end

local function PaintDivider(d)
    local Lay = R.UI.Layout
    local y = -(Lay.DIVIDER_Y + Lay.DIVIDER_H / 2)
    d:ClearAllPoints()
    if not UI.Skinned() and UI.Textures.Apply(d, "renownDivider") then
        d:SetSize(Lay.DIVIDER_W, Lay.DIVIDER_H)
        d:SetPoint("LEFT", d.owner, "TOPLEFT", Lay.DIVIDER_X, y)
        return
    end
    S.PaintRule(d)
    d:SetHeight(1)
    d:SetPoint("LEFT", d.owner, "TOPLEFT", Lay.PAD, y)
    d:SetPoint("RIGHT", d.owner, "TOPRIGHT", -Lay.PAD, y)
end

function S.Divider(parent)
    local d = parent:CreateTexture(nil, "ARTWORK")
    d.owner = parent
    d.OnLooksChanged = PaintDivider
    PaintDivider(d)
    UI.OnLooksChanged(d)
    return d
end
