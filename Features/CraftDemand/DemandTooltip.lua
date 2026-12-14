local _, ns = ...

local D = ns.CraftDemand
local L = D.Logic
local Tip = {}
D.Tooltip = Tip

local watching

local function HasBlock(tip)
    local name = type(tip.GetName) == "function" and tip:GetName()
    local count = type(tip.NumLines) == "function" and tip:NumLines()
    if type(name) ~= "string" or type(count) ~= "number" then return false end
    for i = 1, count do
        local left = _G[name .. "TextLeft" .. i]
        local text = type(left) == "table" and type(left.GetText) == "function" and left:GetText()
        if ns.Plain.Text(text) == L.TIP_HEADER then return true end
    end
    return false
end

local function Hex(name)
    local r, g, b = ns.UI.Style.Color(name)
    return ("%02x%02x%02x"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end

function Tip.Text(segments)
    local out = {}
    for i, seg in ipairs(segments) do
        local hex = seg.color and Hex(seg.color)
        if seg.coins then
            out[i] = D.Format.Coins(seg.coins, hex)
        else
            out[i] = hex and ("|cff%s%s|r"):format(hex, seg.text) or seg.text
        end
    end
    return table.concat(out)
end

function Tip.Lines(item, now)
    local recipes = D.Catalog.Recipes(item)
    if not recipes then return nil end
    local sort = D.Sort()
    local e = D.Scan.Tip(item, sort, now)
    local note = type(e) == "table" and e.cooldown and D.Remaining.Note(D.Remaining.Spell(recipes, e.cooldown), now) or nil
    return L.TipLines(L.Profile(sort), e, D.Tsm.ItemName, note)
end

function Tip.AddBlock(tip, item)
    if type(tip) ~= "table" or type(item) ~= "number" or type(tip.AddDoubleLine) ~= "function" or HasBlock(tip) then return false end
    local lines = Tip.Lines(item, _G.GetTime and _G.GetTime() or 0)
    if not lines or #lines == 0 then return false end
    local color = ns.UI.Style.Color
    local wr, wg, wb = color("white")
    tip:AddLine(" ")
    for _, line in ipairs(lines) do
        local lr, lg, lb = color(line.leftColor or "white")
        tip:AddDoubleLine(line.left, Tip.Text(line.right), lr, lg, lb, wr, wg, wb)
    end
    return true
end

local function OnItemTooltip(tip, data)
    if not D.running or not D.Tooltips() or type(tip) ~= "table" then return end
    if tip ~= _G.GameTooltip and tip ~= _G.ItemRefTooltip then return end
    local item = type(data) == "table" and ns.Plain.Number(data.id) or nil
    if not item then return end
    local ok, problem = pcall(Tip.AddBlock, tip, item)
    if not ok then _G.geterrorhandler()(problem) end
end

function Tip.Watch()
    local processor, kinds = _G.TooltipDataProcessor, _G.Enum and _G.Enum.TooltipDataType
    if watching or type(processor) ~= "table" or type(processor.AddTooltipPostCall) ~= "function" then return watching == true end
    if type(kinds) ~= "table" or kinds.Item == nil then return false end
    watching = pcall(processor.AddTooltipPostCall, kinds.Item, OnItemTooltip)
    return watching
end
