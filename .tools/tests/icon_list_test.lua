local Pack = setfenv(assert(loadfile(".tools/tests/icon_pack.lua")), getfenv(1))()
ns.IconPacked = {
    names = Pack({ [136225] = "inv misc rune", [132090] = "ability strike", [134400] = "inv misc questionmark", [134399] = "inv misc unknown" }),
    ids = Pack({ [136225] = "704,5102,7658,1,2,3,4,5,6,7,8,9;67|12803", [132090] = "|", [555] = ";5|" }),
}
addon("Features/IconSearch/Data.lua")
addon("Features/IconSearch/Index.lua")
local S = ns.IconSearch
ns.UI = ns.UI or {}
ns.UI.Textures = { Asset = function() return 134399 end }

local icons = { 134400, 136225, 136225, "Interface\\Icons\\Custom_Thing", 132090, 134400, 134399, "Interface\\Icons\\136225" }
local provider = {
    GetNumIcons = function() return #icons end,
    GetIconByIndex = function(_, i) return icons[i] end,
}

eq(S.QuestionMark(), 134399)
eq(S.Key("Interface\\Icons\\136225"), 136225)
local results = S.Results(provider, "", {})
eq(#results, 3)
eq(results[1], 136225)
eq(results[2], "Interface\\Icons\\Custom_Thing")
eq(results[3], 132090)
eq(#S.Results(provider, "strike", {}), 1)

local function Entry(icon, kind)
    for _, entry in ipairs(S.Copies(icon)) do
        if entry.kind == kind then return entry end
    end
end

local kinds = {}
for i, entry in ipairs(S.Copies(136225)) do kinds[i] = entry.kind end
eq(table.concat(kinds, ","), "name,icon,spells,items")
eq(Entry(136225, "name").value, "inv_misc_rune")
eq(Entry(136225, "icon").value, "136225")
eq(Entry(136225, "icon").what, "Icon ID 136225")
eq(Entry(136225, "spells").text, "Copy spell IDs (12 of 67)")
eq(Entry(136225, "spells").what, "Spell IDs")
ok(Entry(136225, "spells").value:find("^704, 5102, 7658"), "spell list joined")
eq(Entry(136225, "items").text, "Copy item IDs")
eq(Entry(136225, "items").what, "Item IDs")
eq(Entry(136225, "items").value, "12803")
eq(S.ClickCopy(136225).kind, "icon")

eq(Entry(132090, "spells").value, nil)
eq(Entry(132090, "items").value, nil)

local custom = "Interface\\Icons\\Custom_Thing"
eq(Entry(custom, "icon").value, nil)
eq(Entry(custom, "icon").what, "Icon ID", "a path-only icon names no id")
eq(Entry(custom, "name").value, "custom_thing")
eq(S.ClickCopy(custom).kind, "name")
eq(S.FileName(custom), "custom_thing")
eq(S.FileName(136225), "inv_misc_rune")
eq(S.FileName(999), nil)
eq(S.Friendly(136225), nil)
local orphan = S.Copies(555)
eq(orphan[3].value, nil)
eq(orphan[3].text, "Copy spell IDs")
