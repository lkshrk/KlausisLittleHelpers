local Pack = setfenv(assert(loadfile(".tools/tests/icon_pack.lua")), getfenv(1))()
ns.IS_FOREVER = false
addon("Data/Icons/IconNames.lua")
addon("Data/Icons/IconSearchLower.lua")
addon("Data/Icons/IconVisualTags.lua")
addon("Features/IconSearch/Data.lua")
addon("Features/IconSearch/Index.lua")
local S, D, P = ns.IconSearch, ns.IconData, ns.IconPacked
local function Rows(text)
    local n = 0
    for _ in (text or ""):gmatch("\n%d+=") do n = n + 1 end
    return n
end
local icons = { 132089, 132090, 132089, "INTERFACE\\ICONS\\ABILITY_AMBUSH", "INTERFACE\\ICONS\\INV_MISC_QUESTIONMARK", 123 }
local provider = {
    GetNumIcons = function() return #icons end,
    GetIconByIndex = function(_, i) return icons[i] end,
}
local names = {}
S.Add(names, 132089, "Hidden Strike")
S.Add(names, 132090, "Strike")
eq(S.Query("  STRIKE  "), "strike")
eq(S.Query("\195\129BC"), "\195\161bc")
S.Add(names, 132089, "\195\129rbol")
eq(#S.Filter(provider, "\195\161rbol", names), 1)
local tags = P.tags
P.tags = tags .. "123=green tattered cloth\n"
eq(#S.Filter(provider, "red green", {}), 0)
P.tags = tags
eq(#S.Filter(provider, "strike", names), 2)
eq(#S.Filter(provider, "ambush", names), 1)
eq(#S.Filter(provider, "questionmark", names), 1)
eq(#S.Filter(provider, "[", names), 0)
local tagged, named = Rows(P.tags), Rows(P.names)
eq(tagged, 33220, "visual catalog coverage")
eq(named, 33316, "picker icon catalog")
ok(D.Name(134400) ~= nil, "question mark named")
local retailTags = D.Tags(135794)
ns.IS_FOREVER = true
addon("Data/Icons/IconVisualTags.lua")
ok(D.Tags(135794) ~= retailTags, "edition-specific visual tags")
ns.IS_FOREVER = false
addon("Data/Icons/IconVisualTags.lua")
eq(D.Tags(135794), retailTags)
eq(S.Filter(provider, "purple mask", {})[1], 132089)
eq(S.Filter(provider, "mask purple", {})[1], 132089)
eq(#S.Filter(provider, "purple nonexistent", {}), 0)
eq(S.Key("132089"), 132089)
eq(S.Key("INTERFACE\\ICONS\\ABILITY_AMBUSH"), 132089)
local catalogIcons = { 134414, 135349, 135812, 135846 }
local catalogProvider = {
    GetNumIcons = function() return #catalogIcons end,
    GetIconByIndex = function(_, i) return catalogIcons[i] end,
}
for _, forever in ipairs({ false, true }) do
    ns.IS_FOREVER = forever
    P.display = nil
    addon("Data/Icons/IconDisplayNamesRetail.lua")
    local retail = P.display
    addon("Data/Icons/IconDisplayNamesForever.lua")
    if forever then ok(retail == nil and P.display ~= nil)
    else eq(P.display, retail) end
    ok(Rows(P.display) > (forever and 4000 or 25000))
    eq(S.Filter(catalogProvider, "hearthstone", {})[1], 134414)
    eq(S.Filter(catalogProvider, "thunderfury, blessed blade", {})[1], 135349)
    eq(S.Filter(catalogProvider, "fireball", {})[1], 135812)
    eq(S.Filter(catalogProvider, "frostbolt", {})[1], 135846)
end
ns.IS_FOREVER = false
addon("Data/Icons/IconVisualTags.lua")
local display = P.display
P.display = Pack({ [132089] = "first\000second" })
eq(#S.Filter(provider, "firstsecond", {}), 0)
eq(#S.Filter(provider, "second", {}), 1)
P.display = nil
local spec
ns.RegisterFeature = function(s) spec = s end
ns.IconPage = { HubSection = { id = "icons" } }
addon("Features/IconSearch/PickerHooks.lua")
addon("Features/IconSearch/EUIPicker.lua")
addon("Features/IconSearch/IconSearch.lua")
ok(spec.alwaysOn)
eq(spec.hub.section, ns.IconPage.HubSection, "the feature registers the Icon Search page")
local mixin = { OnShow = function() end, OnHide = function() end }
_G.IconSelectorPopupFrameTemplateMixin = mixin
_G.hooksecurefunc = function(obj, key, fn)
    local old = obj[key]
    obj[key] = function(...) old(...); fn(...) end
end
local box, host, skinned, replaced
local function noop() end
ns.UI = {
    SkinButton = function(f) skinned = f end,
    SkinReplaces = function(f, ...) eq(f, host); replaced = { ... } end,
    SkinFont = noop,
    Style = { SetText = noop },
    Textures = { Asset = function() return 134400 end },
}
addon("Core/UI/SearchBox.lua")
_G.CreateFrame = function(kind)
    if kind == "Button" then
        host = { SetSize = noop, SetPoint = noop, SetScript = noop, SetShown = noop, Show = noop, Hide = noop }
        return host
    end
    local scripts = {}
    box = { Left = {}, Middle = {}, Right = {}, SetSize = noop, SetPoint = noop, SetAutoFocus = noop, ClearFocus = noop,
        SetShown = noop, Show = noop, Hide = noop, HookScript = function(_, k, fn) scripts[k] = fn end,
        GetText = function(self) return self.text end,
        SetText = function(self, text) self.text = text; scripts.OnTextChanged() end,
    }
    return box
end
icons = { "INTERFACE\\ICONS\\INV_MISC_QUESTIONMARK", 132089, 132090, 123 }
provider.SetIconTypes = function() end
provider.GetIndexOfIcon = function(_, icon) for i, v in ipairs(icons) do if v == icon then return i end end end
local native = provider.GetNumIcons
local frame = { BorderBox = { IconTypeDropdown = { GetHeight = function() return 24 end } }, IconSelector = { HookScript = noop, IsShown = function() return true end,
    SetSelectionsDataProvider = noop, UpdateSelections = noop, ScrollToSelectedIndex = noop }, iconDataProvider = provider, ReevaluateSelectedIcon = noop,
    GetSelectedIndex = function() return nil end }
_G.C_Timer = { After = function(_, fn) fn() end }
spec.enable()
mixin.OnShow(frame)
eq(skinned, host)
eq(#replaced, 3)
eq(replaced[1], box.Left)
box:SetText("ambush")
eq(provider:GetNumIcons(), 2)
eq(provider:GetIconByIndex(1), icons[1])
eq(provider:GetIconByIndex(2), 132089)
eq(provider:GetIndexOfIcon(132089), 2)
eq(provider:GetIndexOfIcon(132090), nil)
box:SetText("")
eq(provider.GetNumIcons, native)
box:SetText("ambush")
mixin.OnHide(frame)
eq(provider.GetNumIcons, native)
mixin.OnShow(frame)
eq(box:GetText(), "")
eq(provider:GetNumIcons(), #icons)

do
    local ids = P.ids
    P.ids = Pack({ [132090] = "53,96,2589;40|232455", [132091] = "|7,8" })
    local spellIds, spellTotal, itemIds, itemTotal = S.IDs(132090)
    eq(table.concat(spellIds, ","), "53,96,2589"); eq(spellTotal, 40, "the generator's total after the semicolon")
    eq(table.concat(itemIds, ","), "232455"); eq(itemTotal, 1)
    local lines
    local api, items = _G.C_Spell, _G.C_Item
    local style, hex = ns.UI.Style, ns.UI.HexCode
    ns.UI.Style, ns.UI.HexCode = { Color = function() return 0.5, 0.5, 0.5 end }, function() return "808080" end
    _G.C_Spell = { GetSpellName = function(id) return ({ [96] = "Backstab" })[id] end }
    _G.C_Item = { GetItemNameByID = function(id) return ({ [8] = "Gold Ring" })[id] end }
    local function Flat(list)
        local out = {}
        for _, l in ipairs(list) do
            local right = l.right and " = " .. l.right:gsub("|cff%x%x%x%x%x%x(.-)|r", "<%1>") or ""
            out[#out + 1] = (l.gold and "gold " or l.grey and "grey " or l.label and "label " or "") .. l.left .. right
        end
        return table.concat(out, "|")
    end
    eq(Flat(S.TipLines(132090)), "gold Backstab|grey ability_backstab|label Icon ID = 132090|label Spell IDs = 53, 96, 2589< +37>"
        .. "|label Item ID = 232455", "the first named spell names the icon; icon id first; at most three ids, the rest as +N; one id is singular")
    eq(Flat(S.TipLines(132091)), "gold Gold Ring|grey ability_bullrush|label Icon ID = 132091|label Item IDs = 7, 8",
        "an item names it when no spell does; no spell row without spell ids")
    _G.C_Spell, _G.C_Item = nil, nil
    eq(Flat(S.TipLines(132090)):match("^[^|]*|[^|]*"), "gold ability_backstab|label Icon ID = 132090",
        "no friendly name: the file name is the title, not repeated, nothing made up")
    lines = S.TipLines("INTERFACE\\ICONS\\ABILITY_BACKSTAB")
    eq(lines[1].left, "ability_backstab", "a path finds its file id"); eq(lines[2].right, "132090")
    P.ids = nil
    eq(Flat(S.TipLines(132090)), "gold ability_backstab|label Icon ID = 132090", "no id table: the file name and the icon id")
    eq(Flat(S.TipLines("some_custom_icon")), "gold some_custom_icon", "a path without a file id: only its name")
    eq(S.TipLines(nil), nil)
    _G.C_Spell, _G.C_Item = api, items
    ns.UI.Style, ns.UI.HexCode = style, hex
    P.ids = ids
end

do
    local ids, client = P.ids, ns.IS_FOREVER
    local function Load(forever, file)
        P.ids, ns.IS_FOREVER = nil, forever
        addon(file)
        return P.ids
    end
    local forever = Load(true, "Data/Icons/IconIDsForever.lua")
    local retail = Load(false, "Data/Icons/IconIDsRetail.lua")
    eq(Load(false, "Data/Icons/IconIDsForever.lua"), nil, "each client loads only its own table")
    local pattern = "^[%d,]*;?%d*$"
    for _, text in ipairs({ forever, retail }) do
        local rows, bad = 0, 0
        for _, row in text:gmatch("\n(%d+)=([^\n]*)") do
            rows = rows + 1
            local spells, items = row:match("^([^|]*)|(.*)$")
            if not spells or not spells:match(pattern) or not items:match(pattern) or spells .. items == "" then bad = bad + 1 end
        end
        ok(rows > 4000, "ids for thousands of icons"); eq(bad, 0, "every row is spell ids and item ids, each with an optional total")
    end
    for _, text in ipairs({ forever, retail }) do
        P.ids = text
        eq(S.IDs(132090)[1], "53", "Backstab's icon starts with Backstab 53 on both clients")
    end
    P.ids, ns.IS_FOREVER = ids, client
end

do
    local all = {}
    for id in P.names:gmatch("\n(%d+)=") do all[#all + 1] = tonumber(id) end
    P.display = display
    local big = { GetNumIcons = function() return #all end, GetIconByIndex = function(_, i) return all[i] end }
    local unique = S.Unique(big)
    eq(#unique.icons, #all, "each icon once")
    for _, query in ipairs({ "zzzq", "sword" }) do
        collectgarbage("collect")
        collectgarbage("stop")
        local before = collectgarbage("count")
        local found = S.Filter(big, query, {}, unique)
        local used = collectgarbage("count") - before
        collectgarbage("restart")
        ok(used < 512, ("a search over the whole catalog makes little garbage: %s %d KB"):format(query, used))
        eq(#found, #S.Filter(big, query, {}), "the same result without the cached list")
    end
    P.display = nil
end

do
    local queue, now, many = {}, 0, {}
    for i = 1, 400 do many[i] = 140000 + i end
    local big = { GetNumIcons = function() return #many end, GetIconByIndex = function(_, i) return many[i] end }
    local unique = S.Unique(big)
    local savedTimer, savedClock = _G.C_Timer, _G.debugprofilestop
    _G.C_Timer = { After = function(_, fn) queue[#queue + 1] = fn end }
    _G.debugprofilestop = function() now = now + 1; return now end
    local result
    ns.Async.Run("icon_search_results", function() return S.Results(big, "", {}, unique) end, function(_, value) result = value end)
    eq(result, nil, "listing a known unique set yields inside a job")
    while queue[1] do table.remove(queue, 1)() end
    eq(result and #result, 399, "and lists every icon but the first")
    _G.C_Timer, _G.debugprofilestop = savedTimer, savedClock
end

do
    local queue, now, paths, lookups = {}, 0, {}, 0
    for i = 1, 40 do paths[i] = "Interface\\Icons\\klh_missing_" .. i end
    local loose = { GetNumIcons = function() return #paths end, GetIconByIndex = function(_, i) return paths[i] end }
    local savedTimer, savedClock, savedFileID = _G.C_Timer, _G.debugprofilestop, D.FileID
    _G.C_Timer = { After = function(_, fn) queue[#queue + 1] = fn end }
    _G.debugprofilestop = function() return now end
    D.FileID = function(name) lookups = lookups + 1; now = now + 1; return savedFileID(name) end
    local result
    ns.Async.Run("icon_search_misses", function() return S.Unique(loose) end, function(_, value) result = value end)
    ok(lookups <= ns.Async.BUDGET + 1, "a slice stops soon after its missed file names use the budget: " .. lookups)
    while queue[1] do table.remove(queue, 1)() end
    eq(result and #result.keys, 40, "and every path is still listed")
    _G.C_Timer, _G.debugprofilestop, D.FileID = savedTimer, savedClock, savedFileID
end
