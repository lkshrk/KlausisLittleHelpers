local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local S = {}
R.UI.Style = S
setmetatable(S, { __index = function(_, k) return ns.UI.Style and ns.UI.Style[k] end })

R.UI.Layout = {
    WIDTH = 800, NAV_TOP = 8, NAV_GAP = 4, NAV_SIZE = 22, HOME_WIDTH = 86, VIEW_WIDTH = 88, BAR_WIDTH = 180,
    HEAD_TOP = 38, HEAD_HEIGHT = 64, DIVIDER_Y = 102, DIVIDER_H = 16, CONTENT_TOP = 122,
    TILE_PAD = 14, HEAD_GAP = 16, SECTION_GAP = 14, COLUMN_GAP = 16,
}
for k, v in pairs(UI.Layout) do R.UI.Layout[k] = v end

function R.UI.Plural(n, one, many)
    return UI.Plural(n, one, many)
end

function R.UI.CurrencyText(currency)
    local held = currency and currency.held
    if not held then return nil end
    local text = UI.FormatNumber(held)
    if currency.max then text = text .. " / " .. UI.FormatNumber(currency.max) end
    return text
end

function R.UI.MarkDone(mark, size)
    return UI.Textures.ApplyDone(mark, size)
end

function S.EmptyText(groups, fm)
    local repeatable, later = groups.repeatable or {}, groups.later or {}
    if #repeatable == 0 and #later == 0 then
        if #(groups.professions or {}) + #(groups.shared or {}) > 0 and (not fm or (fm.total or 0) == 0) then return "Nothing to pick up now." end
        return "All quests completed."
    end
    for _, rec in ipairs(repeatable) do
        if rec.canStart then return "Only repeatable quests to pick up now." end
    end
    return "Nothing to pick up now."
end

function S.NpcText(npc)
    return npc.name .. (npc.zone and (" (" .. npc.zone .. ")") or "")
end

S.FactionName = ns.Reputation.FactionName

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
    b:SetMotionScriptsWhileDisabled(true)
    S.ButtonHooks(b, opts)
    UI.FlatButton(b)
    local arrow = S.ButtonFace(b):CreateTexture(nil, "OVERLAY")
    arrow:SetSize(14, 14)
    arrow:SetPoint("CENTER")
    UI.Textures.Apply(arrow, name)
    b.arrow = arrow
    local function Reflect() arrow:SetAlpha(b:IsEnabled() and 1 or UI.DISABLED_ALPHA) end
    b:HookScript("OnEnable", Reflect)
    b:HookScript("OnDisable", Reflect)
    Reflect()
    return b
end

S.PaintRule = UI.PaintRule

local function PaintDivider(d)
    local Lay = R.UI.Layout
    local y = -(Lay.DIVIDER_Y + Lay.DIVIDER_H / 2)
    d:ClearAllPoints()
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

local STAR = 16

function R.UI.FavouriteStar(row, parent, handlers)
    row.star = UI.IconButton(parent, {
        size = STAR, iconSize = STAR,
        tooltip = function()
            return { { left = row.starred and "Remove from favourites" or "Add to favourites", gold = true },
                { left = row.fm and row.fm.faction.name or "", grey = true } }
        end,
        onClick = function()
            if row.fm and handlers.onStar then handlers.onStar(row.fm.faction.id) end
        end,
    })
end

function R.UI.SetFavouriteStar(row, starred)
    row.starred = starred and true or false
    local star = row.star
    star.idleColor = row.starred and { R.UI.Style.Color("gold") } or nil
    star.color = { R.UI.Style.Color("gold") }
    star.idleAlpha = row.starred and 1 or UI.IDLE_ALPHA
    star:SetIcon(row.starred and "star" or "starEmpty")
end
