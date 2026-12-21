addon("Core/Plain.lua")
addon("Features/CraftDemand/DemandConfig.lua"); addon("Features/CraftDemand/DemandStrings.lua"); addon("Features/CraftDemand/DemandMaterials.lua")
local M = ns.CraftDemand.Materials

eq(M.ForItem("min(dbmarket, crafting, vendorbuy, convert(dbmarket))", 22),
    "min(dbmarket(i:22), crafting(i:22), vendorbuy(i:22), convert(dbmarket, i:22))", "TSM's default text: convert gets the item as its second argument")
eq(M.ForItem("convert(DBMarket, i:5) + Convert (dbminbuyout)", 22), "convert(dbmarket, i:5) + convert (dbminbuyout, i:22)",
    "a convert with its own item stays; a spaced call is still a convert")
eq(M.ForItem("max(min(dbmarket, avg(dbminbuyout, dbregionmarketavg)), vendorsell)", 22),
    "max(min(dbmarket(i:22), avg(dbminbuyout(i:22), dbregionmarketavg(i:22))), vendorsell(i:22))", "nested functions")
eq(M.ForItem("first(dbmarket(i:5), 95%dbmarket, 1g)", 22), "first(dbmarket(i:5), 95%dbmarket(i:22), 1g)", "a source called with its own item stays")
eq(M.ForItem("dbmarket(baseitem) * 2", 22), "dbmarket(baseitem) * 2")
eq(M.ForItem("dbmarket(|cffffffff|Hitem:2589::::::::|h[Linen Cloth]|h|r)", 22), nil, "an item link names one fixed item: no per-item text")
eq(M.ForItem("conversion", 22), "conversion(i:22)", "a source that starts with convert is no convert")

local function Price(source, id) return source == "matprice" and ({ [20] = 300, [21] = 100 })[id] or nil end
local function Made(quantity, reagents) return { 1, 197, 6, quantity, "Made", reagents } end
local function Bound(id) return id == 22 or id == 23 end
local _, _, farmed = M.Cost({ Made(1, { 20, 1, 22, 1 }), Made(1, { 21, 1, 23, 1 }) }, Price, nil, nil, nil, Bound)
eq(farmed, nil, "two priced recipes leaving out different materials: none is named, TSM picks one")
_, _, farmed = M.Cost({ Made(1, { 20, 1, 22, 1 }), Made(1, { 21, 1 }) }, Price, nil, nil, nil, Bound)
eq(farmed, nil, "a priced recipe that leaves nothing out: none is named")
_, _, farmed = M.Cost({ Made(1, { 20, 1, 22, 1 }), Made(2, { 21, 1, 22, 1 }) }, Price, nil, nil, nil, Bound)
eq(farmed, 22, "every priced recipe leaves out the same material")
_, _, farmed = M.Cost({ Made(1, { 22, 1 }), Made(1, { 20, 1, 23, 1 }) }, Price, nil, nil, nil, Bound)
eq(farmed, 23, "a recipe with no priced part does not count")
