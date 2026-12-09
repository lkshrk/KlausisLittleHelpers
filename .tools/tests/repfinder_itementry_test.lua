local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/Reputation.lua"); addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style" }) do addon("Core/UI/" .. f .. ".lua") end
for _, f in ipairs({ "Style", "ItemEntry" }) do addon("Features/RepFinder/UI/" .. f .. ".lua") end
local saved = {}
for _, k in ipairs({ "C_Item", "ITEM_QUALITY_COLORS", "IsModifiedClick", "HandleModifiedItemClick", "EllesmereUI" }) do saved[k] = rawget(_G, k) end
local info = { [5] = { "Deadwood Key", "|cff1eff00|Hitem:5|h[Deadwood Key]|h|r", 2, 135 } }
_G.C_Item = {
    GetItemInfo = function(id)
        local i = info[id]
        if i then return i[1], i[2], i[3], nil, nil, nil, nil, nil, nil, i[4] end
    end,
    GetItemIconByID = function(id) return info[id] and info[id][4] end,
}
_G.ITEM_QUALITY_COLORS = { [0] = { r = 0.6, g = 0.6, b = 0.6 }, [1] = { r = 1, g = 1, b = 1 }, [2] = { r = 0.12, g = 1, b = 0 } }
local modified, linked = false, nil
_G.IsModifiedClick = function() return modified end
_G.HandleModifiedItemClick = function(link) linked = link; return true end
local shown
local showItem = ns.UI.ShowItemTooltip
ns.UI.ShowItemTooltip = function(owner, id, extra) shown = { owner, id, extra } end
local greyHex = ns.UI.HexCode(ns.UI.Style.Color("grey"))
local UNKNOWN = "1/|cff" .. greyHex .. "?|r"
local function anchor(frame, point)
    for _, pt in ipairs(frame.points) do
        if pt[1] == point then return pt end
    end
end

local entry = ns.RepFinder.UI.ItemEntry(UIParent)
eq(entry.width, 147); eq(entry.height, 41, "the large item button's own size")
eq(entry.slot.width, 39); eq(entry.slot.height, 39, "a 39 px icon"); eq(anchor(entry.slot, "TOPLEFT")[2], entry)
eq(anchor(entry.nameFrame, "LEFT")[2], entry.slot); eq(anchor(entry.nameFrame, "LEFT")[3], "RIGHT"); eq(anchor(entry.nameFrame, "LEFT")[4], -10)
eq(entry.nameFrame.width, 118); eq(entry.nameFrame.height, 41)
eq(entry.nameFrame.fill.shown, false, "no flat fill in the Blizzard look"); eq(entry.nameFrame.art.shown ~= false, true)
eq(entry.nameFrame.art.file, "Interface\\QuestFrame\\UI-QuestItemNameFrame"); eq(entry.nameFrame.art.width, 128); eq(entry.nameFrame.art.height, 64)
eq(entry.label.width, 90); eq(entry.label.height, 36); eq(entry.label.maxLines, 2, "the name takes up to two lines")
eq(anchor(entry.label, "LEFT")[2], entry.nameFrame); eq(anchor(entry.label, "LEFT")[4], 15)
local cp = anchor(entry.count, "BOTTOMRIGHT"); eq(cp[2], entry.slot); eq(cp[4], -2); eq(cp[5], 2, "the count sits on the icon")

local text = entry:Set({ id = 5, name = "item 5", have = 1 })
eq(text, "Deadwood Key 1/?", "an unknown need reads have/? for screen readers too")
eq(entry.label.text, "Deadwood Key", "the live item name replaces the placeholder")
eq(entry.label.textColor[1], 0.12); eq(entry.label.textColor[2], 1, "the name is in its quality colour")
eq(entry.icon.file, 135); eq(entry.placeholder.shown, false)
eq(entry.count.text, UNKNOWN, "without a known need: have, then a grey ?"); eq(entry.count.shown, true)
eq(entry.count.textColor[1], 1); eq(entry.count.textColor[2], 1, "the have part stays white")
eq(entry.quality.shown, true, "an uncommon item gets the quality border"); eq(entry.quality.file, "Interface\\Common\\WhiteIconFrame")
eq(entry.quality.vertexColor[2], 1); eq(entry.quality.vertexColor[1], 0.12)
eq(entry.quality.layer, "OVERLAY")
eq(entry.euiOuter.shown, false); eq(entry.euiInner.shown, false, "no EUI borders without EUI")
local iw
for _, c in ipairs(entry.children) do if c.layer == "HIGHLIGHT" and c.colorTexture then iw = c end end
ok(iw and math.abs(iw.colorTexture[4] - ns.UI.HOVER_ALPHA) < 1e-6, "the item entry gets the shared hover wash")
env.Fire(entry, "OnEnter"); eq(shown[1], entry); eq(shown[2], 5, "hovering shows the game's tooltip for the item")
eq(shown[3][1][1], "Amount shown once the quest is in your log or you talk to its quest giver.", "an unknown need explains itself")
eq(shown[3][1][2], "grey", "as a grey secondary line"); eq(shown[3][2], nil)
env.Fire(entry, "OnLeave")
env.Fire(entry, "OnClick", "LeftButton"); eq(linked, nil, "a plain click links nothing")
modified = true; env.Fire(entry, "OnClick", "LeftButton")
eq(linked, "|cff1eff00|Hitem:5|h[Deadwood Key]|h|r", "a shift-click hands the item link to the chat")
linked = nil

text = entry:Set({ id = 6, name = "item 6", have = 4, need = 10 })
eq(text, "item 6 4/10")
eq(entry.label.text, "item 6", "an uncached item shows its placeholder name")
eq(entry.label.textColor[1], 1); eq(entry.label.textColor[3], 1, "in white until its quality is known")
eq(entry.quality.shown, false); eq(entry.placeholder.shown, true, "no icon yet, the placeholder shows")
eq(entry.count.text, "4/10", "a needed count shows have/need")
env.Fire(entry, "OnEnter"); eq(shown[3], nil, "a known need adds no line"); env.Fire(entry, "OnLeave")
local rr, rg = ns.RepFinder.UI.Style.Color("red"); eq(entry.count.textColor[1], rr); eq(entry.count.textColor[2], rg, "red when short")
env.Fire(entry, "OnClick", "LeftButton"); eq(linked, nil, "no link before the item is cached")
entry:Set({ id = 6, name = "item 6", have = 10, need = 10 }); eq(entry.count.text, "10/10"); eq(entry.count.textColor[2], 1, "white when met")
info[6] = { "Owlbeast Pelt", "|cffffffff|Hitem:6|h[Owlbeast Pelt]|h|r", 1, 136 }
entry:Set({ id = 6, name = "item 6", have = 0, need = 8 })
eq(entry.label.text, "Owlbeast Pelt", "the name updates once the data arrives"); eq(entry.icon.file, 136)
eq(entry.quality.shown, true, "a common item gets the border too"); eq(entry.quality.vertexColor[1], 1)
info[7] = { "Junk", "|cff9d9d9d|Hitem:7|h[Junk]|h|r", 0, 137 }
entry:Set({ id = 7, name = "item 7", have = 2 }); eq(entry.quality.shown, false, "a poor item has no border")
eq(entry.count.text, "2/|cff" .. greyHex .. "?|r", "a recycled entry drops the old need")
text = entry:Set({ id = 5, name = "item 5", have = 1 }, { count = false })
eq(entry.count.shown, false, "a start item shows no count"); eq(text, "Deadwood Key")
env.Fire(entry, "OnEnter"); eq(shown[3], nil, "and no unknown-amount line"); env.Fire(entry, "OnLeave")
entry:Set({ id = 5, name = "item 5", have = 3 }); eq(entry.count.shown, true, "the count returns when reused"); eq(entry.count.text, "3/|cff" .. greyHex .. "?|r")

local register
local calls = {}
_G.EllesmereUI = { RegisterSkin = function(_, fn) register = fn end }
addon("Core/Skin.lua")
local skinned = ns.RepFinder.UI.ItemEntry(UIParent)
skinned:Set({ id = 5, name = "item 5", have = 1 })
eq(skinned.quality.shown, true, "Blizzard border until EUI registers")
register({ Panel = function(f) calls[#calls + 1] = f end, GetFont = function() return "eui.ttf" end })
eq(#calls, 0, "the name frame is no bordered EUI panel")
eq(skinned.nameFrame.art.shown, false, "EUI hides the name frame art"); eq(skinned.nameFrame.fill.shown, true, "a flat fill instead")
eq(skinned.quality.shown, false, "no Blizzard border while skinned")
eq(skinned.euiOuter.shown, true); eq(skinned.euiInner.shown, true, "a black border and a quality line")
eq((skinned.euiInner:GetRegions()).colorTexture[1], 0.12, "the inner line in the quality colour")
eq((skinned.euiOuter:GetRegions()).colorTexture[1], 0)
eq(anchor(skinned.euiInner, "TOPLEFT")[4], 1, "1 px inside the black border")
skinned:Set({ id = 7, name = "item 7", have = 1 }); eq(skinned.euiInner.shown, false, "a poor item has no quality line")

ns.UI.ShowItemTooltip = showItem
for k, v in pairs(saved) do _G[k] = v end
env.Restore()
