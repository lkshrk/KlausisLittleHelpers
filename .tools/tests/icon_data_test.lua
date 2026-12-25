local Pack = setfenv(assert(loadfile(".tools/tests/icon_pack.lua")), getfenv(1))()

local function Fresh(forever, packed)
    ns.IS_FOREVER = forever
    ns.IconPacked = packed
    addon("Features/IconSearch/Data.lua")
    return ns.IconData
end

local function Small()
    return {
        names = Pack({ [1] = "inv sword 01", [2] = "spell fire", [13] = "ability 13", [20] = "name 20" }),
        display = Pack({ [1] = "first\000second", [5] = "only display" }),
        tags = Pack({ [1] = "red", [2] = "blue", [13] = "dark red tattered", [14] = "x=red  cloth" }),
        tagsForever = Pack({ [2] = "green", [3] = "gold" }),
        ids = Pack({ [1] = "53,96;2|", [2] = "|7,8", [3] = "4|5", [4] = "|", [6] = "9", [7] = "1,2;|;9" }),
    }
end

local function OldIds(raw)
    local function List(text)
        local list, total = text:match("^([%d,]*);?(%d*)$")
        local out = {}
        for id in (list or ""):gmatch("%d+") do out[#out + 1] = id end
        return table.concat(out, ","), tonumber(total) or #out
    end
    if not raw then return "/0//0" end
    local spells, items = raw:match("^([^|]*)|(.*)$")
    if not spells then spells, items = raw, "" end
    local a, b = List(spells)
    local c, d = List(items)
    return a .. "/" .. b .. "/" .. c .. "/" .. d
end

local function Ids(D, key)
    local spells, spellTotal, items, itemTotal = D.IDs(key)
    return table.concat(spells, ",") .. "/" .. spellTotal .. "/" .. table.concat(items, ",") .. "/" .. itemTotal
end

local function Set(hits)
    local ids = {}
    for id in pairs(hits) do ids[#ids + 1] = id end
    table.sort(ids)
    return table.concat(ids, ",")
end

for _, forever in ipairs({ false, true }) do
    local D = Fresh(forever, Small())
    eq(D.Name(1), "inv sword 01"); eq(D.Name(2), "spell fire", "an id is not read as the start of a longer one")
    eq(D.Name(20), "name 20"); eq(D.Name(200), nil); eq(D.Name("1"), nil, "only numeric keys")
    eq(D.Name(0), nil); eq(D.Name(15), nil, "an id between two others"); eq(D.Name(13), "ability 13")
    eq(D.Display(1), "first\000second", "display names keep the NUL separator"); eq(D.Display(2), nil)
    eq(D.Tags(1), "red")
    eq(D.Tags(2), forever and "green" or "blue", "Forever overrides only on Forever")
    eq(D.Tags(3), forever and "gold" or nil)
    eq(Ids(D, 1), "53,96/2//0", "ids parsed in place, the total after the semicolon")
    eq(Ids(D, 2), "/0/7,8/2", "an empty spell side"); eq(Ids(D, 3), "4/1/5/1"); eq(Ids(D, 4), "/0//0")
    eq(Ids(D, 6), "9/1//0", "no bar: spells only"); eq(Ids(D, 5), "/0//0", "no row")
    eq(Ids(D, 7), "1,2/2//9", "an empty total counts the list")
    for key, raw in pairs({ "53,96;2|", "|7,8", "4|5", "|", false, "9", "1,2;|;9" }) do
        eq(Ids(D, key), OldIds(raw or nil), "the same lists as splitting the value: " .. key)
    end
    ok(ns.IconPacked.names and ns.IconPacked.ids, "the packed strings are kept")
    eq(ns.IconNames, nil, "nothing is unpacked into tables")
end

do
    local D = Fresh(false, Small())
    eq(Set(D.Hits("sword")), "1")
    eq(Set(D.Hits("second")), "1", "display names")
    eq(Set(D.Hits("firstsecond")), "", "the NUL separator splits display names")
    eq(Set(D.Hits("1")), "1,13", "digits match inside a value")
    eq(Set(D.Hits("5")), "", "never the id")
    eq(Set(D.Hits("=")), "", "nor the separator")
    eq(Set(D.Hits("13=a")), "", "nor across it")
    eq(Set(D.Hits("e")), "1,2,20")
    eq(Set(D.Hits("")), "1,2,5,13,20", "an empty query matches every named icon")
    eq(Set(D.TagHits("red")), "1,13", "whole tags")
    eq(Set(D.TagHits("tattered red")), "13", "every word, in any order")
    eq(Set(D.TagHits("red  blue")), "", "on one icon")
    eq(Set(D.TagHits("tatter")), "", "not part of a tag")
    eq(Set(D.TagHits("dark")), "13", "the first tag of a line")
    eq(Set(D.TagHits("13")), "", "not the id")
    eq(Set(D.TagHits("=red")), "")
    eq(Set(D.TagHits("cloth")), "14", "after a double space")
    eq(Set(D.TagHits("x=red")), "14")
    eq(Set(D.TagHits("")), "")
    eq(Set(D.TagHits("green")), "", "retail ignores the Forever overrides"); eq(Set(D.TagHits("blue")), "2")
    eq(D.FileID("inv_sword_01"), 1); eq(D.FileID("spell_fire"), 2)
    eq(D.FileID("spell"), nil, "whole file names only"); eq(D.FileID("fire"), nil)
    eq(D.FileID("inv sword 01"), nil, "a name with spaces is no file name")
    D = Fresh(true, Small())
    eq(Set(D.TagHits("blue")), "", "Forever: an override replaces the base tags")
    eq(Set(D.TagHits("green")), "2"); eq(Set(D.TagHits("gold")), "3"); eq(Set(D.TagHits("red")), "1,13")
    D = Fresh(false, nil)
    eq(D.Name(1), nil, "no packed data: nothing found"); eq(Set(D.Hits("a")), ""); eq(Set(D.TagHits("a")), "")
end

do
    local queue, now = {}, 0
    _G.C_Timer = { After = function(_, fn) queue[#queue + 1] = fn end }
    _G.debugprofilestop = function() now = now + 1; return now end
    local rows, tags = {}, {}
    for i = 1, 400 do rows[i], tags[i] = "name " .. i, i % 2 == 0 and "red" or "blue" end
    local D = Fresh(false, { names = Pack(rows), tags = Pack(tags) })
    local function Count(hits)
        local n = 0
        for _ in pairs(hits) do n = n + 1 end
        return n
    end
    local result
    ns.Async.Run("icon_data_test", function() return Count(D.Hits("e")) .. "/" .. Count(D.TagHits("red")) end,
        function(_, value) result = value end)
    eq(result, nil, "a search inside a job yields")
    local slices = 0
    while queue[1] do table.remove(queue, 1)(); slices = slices + 1 end
    ok(slices > 1, "over several frames: " .. slices)
    eq(result, "400/200", "with the same result")
    _G.debugprofilestop = nil
end

local function Direct(text)
    local out = {}
    for id, value in (text or ""):gmatch("\n(%d+)=([^\n]*)") do out[tonumber(id)] = value end
    return out
end

local function Visual(tags, query)
    if not tags then return false end
    local padded = " " .. tags .. " "
    for word in query:gmatch("%S+") do
        if not padded:find(" " .. word .. " ", 1, true) then return false end
    end
    return query ~= ""
end

for _, forever in ipairs({ false, true }) do
    ns.IS_FOREVER = forever
    ns.IconPacked = {}
    for _, file in ipairs({ "Data/Icons/IconNames.lua", "Data/Icons/IconVisualTags.lua", "Data/Icons/IconDisplayNamesRetail.lua",
        "Data/Icons/IconDisplayNamesForever.lua", "Data/Icons/IconIDsRetail.lua", "Data/Icons/IconIDsForever.lua" }) do
        addon(file)
    end
    local P = ns.IconPacked
    local D = Fresh(forever, P)
    local edition = forever and "forever " or "retail "
    local names, display, ids, tags = Direct(P.names), Direct(P.display), Direct(P.ids), Direct(P.tags)
    if forever then
        for k, v in pairs(Direct(P.tagsForever)) do tags[k] = v end
    end
    local all, aliases, clean = {}, {}, true
    for _, t in ipairs({ names, display, tags }) do
        for id in pairs(t) do all[id] = true end
    end
    for id, alias in pairs(names) do
        if alias:find("_", 1, true) or aliases[alias] then clean = false end
        aliases[alias] = id
    end
    ok(clean, edition .. "file names hold no underscore and none repeats, so a path finds one id")
    for key, text in pairs(P) do
        local last, sorted = -1, text:sub(-1) == "\n"
        for id in text:gmatch("\n(%d+)=") do
            id = tonumber(id)
            if id <= last then sorted = false end
            last = id
        end
        ok(sorted, edition .. key .. ": ids ascend and the text ends with a newline, as the lookups need")
    end
    local n, same = 0, true
    for id in pairs(all) do
        n = n + 1
        if n % 37 == 0 and (D.Name(id) ~= names[id] or D.Display(id) ~= display[id] or D.Tags(id) ~= tags[id] or Ids(D, id) ~= OldIds(ids[id])) then
            same = false
        end
    end
    ok(same, edition .. "lookups equal a direct parse")
    ok(n > 30000, edition .. "the catalog has its icons: " .. n)
    eq(D.FileID("inv_misc_questionmark"), 134400)
    for _, query in ipairs({ "s", "13", "sword", "red wolf", "potion green", "hearthstone", "zzzq" }) do
        local hits, tagHits = D.Hits(query), D.TagHits(query)
        local agree = true
        for id in pairs(all) do
            local want = (names[id] and names[id]:find(query, 1, true) or display[id] and display[id]:find(query, 1, true)
                or Visual(tags[id], query)) and true or false
            if want ~= ((hits[id] or tagHits[id]) and true or false) then agree = false end
        end
        for id in pairs(hits) do if not all[id] then agree = false end end
        ok(agree, edition .. "the packed search matches the table search for " .. query)
    end
end
