local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local S = {}
R.UI.Style = S
setmetatable(S, { __index = function(_, k) return ns.UI.Style and ns.UI.Style[k] end })

R.UI.Layout = {
    WIDTH = 800, NAV_TOP = 8, NAV_GAP = 4, NAV_SIZE = 22, HOME_WIDTH = 86,
    HEAD_TOP = 38, HEAD_HEIGHT = 64, DIVIDER_X = 33, DIVIDER_Y = 102, DIVIDER_W = 733, DIVIDER_H = 16, CONTENT_TOP = 122,
    TILE_PAD = 14, HEAD_GAP = 16, SECTION_GAP = 14, COLUMN_GAP = 16,
}
for k, v in pairs(UI.Layout) do R.UI.Layout[k] = v end

function R.UI.Plural(n, one, many)
    return UI.Plural(n, one, many)
end

function R.UI.MarkDone(mark, size)
    return UI.Textures.ApplyDone(mark, size)
end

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

S.StandingColor = ns.Reputation.Color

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

S.PaintRule = UI.PaintRule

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
