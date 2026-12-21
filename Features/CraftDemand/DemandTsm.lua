local _, ns = ...

local D = ns.CraftDemand
local L = D.Logic
local Tsm = {}
D.Tsm = Tsm

local Core = ns.Tsm
local Call = Core.Call

Tsm.Available, Tsm.Value, Tsm.Valid, Tsm.Texts, Tsm.MatCost = Core.Available, Core.Value, Core.Valid, Core.Texts, Core.MatCost
Tsm.DataTimes = Core.DataTimes

function Tsm.Reader()
    return { value = Tsm.Value, valid = Tsm.Valid, texts = Tsm.Texts, matCost = Tsm.MatCost }
end

function Tsm.Setup()
    local out = {}
    for _, name in ipairs(L.AllSources()) do out[#out + 1] = { name = name, valid = Tsm.Valid(name) } end
    return out
end

function Tsm.ItemName(itemID)
    return ns.Plain.Text(Call(_G.C_Item and _G.C_Item.GetItemNameByID, itemID))
end

function Tsm.ItemLink(itemID)
    local api = _G.C_Item
    if type(api) ~= "table" or type(api.GetItemInfo) ~= "function" then return nil end
    local ok, _, link = pcall(api.GetItemInfo, itemID)
    return ok and ns.Plain.Text(link) or nil
end

function Tsm.ItemIcon(itemID)
    return ns.Plain.Number(Call(_G.C_Item and _G.C_Item.GetItemIconByID, itemID))
end

function Tsm.ItemQuality(itemID)
    return ns.Plain.Number(Call(_G.C_Item and _G.C_Item.GetItemQualityByID, itemID))
end
