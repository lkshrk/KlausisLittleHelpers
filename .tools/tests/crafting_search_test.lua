local Build = setfenv(assert(loadfile(".tools/tests/crafting_page_fixture.lua")), getfenv(1))()
local List = assert(loadfile(".tools/tests/crafting_list.lua"))()

local function IsRow(frame) return frame.ShowColumn ~= nil end

local function Names(panel)
    local out = {}
    List.Each(panel, function(frame, i)
        out[i] = IsRow(frame) and frame:Cell("name"):GetText() or ("[%s %s]"):format(frame.label:GetText(), frame.count:GetText())
    end)
    return table.concat(out, ",")
end

local function Plain(text) return ((text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

do
    local fx = Build({ state = "passing" })
    local page, D, env = fx.page, fx.D, fx.env
    local UI = fx.ns.UI
    local SEP = UI.Style.SEP
    local panel, box = page.panel, page.search.box
    local V = D.View
    eq(table.concat(V.Words("  Iron  BAR "), "|"), "iron|bar"); eq(#V.Words(nil), 0)
    ok(V.Named("Iron Bar", V.Words("bar ir"))); ok(not V.Named("Iron Bar", V.Words("bar gold")), "every word must match")
    ok(V.Named("Elixir (Lesser)", V.Words("(les")), "plain text, no patterns"); ok(V.Named("x", {})); ok(not V.Named(nil, V.Words("a")))

    local folded = Names(panel)
    ok(folded:find(",[Fails a gate 3],[No profit 3],[No data 3]", 1, true), folded)
    local function Type(text)
        box:SetText(text)
        env.Fire(box, "OnTextChanged", true)
    end
    local asked = fx.Scanned()
    Type("recipe")
    eq(D.Search(), "", "typing waits"); eq(Names(panel), folded)
    env.RunTimers(0.1)
    eq(D.Search(), "")
    Type(" recipe 1 ")
    env.RunTimers(0.1)
    eq(D.Search(), "", "each keystroke starts the wait again")
    env.RunTimers(0.1)
    eq(D.Search(), "recipe 1", "the filter applies after the shared delay, trimmed")
    eq(Names(panel), "[Pass 1],Recipe 1,[Fails a gate 1],Recipe 10,[No profit 1],Recipe 11,[No data 1],Recipe 12",
        "folded sections open for their matches and count them")
    for _, frame in ipairs(List.Frames(panel)) do
        if not IsRow(frame) then ok(frame.locked, "a section cannot be folded while searching") end
    end
    eq(fx.ns.CharData("craftDemand").collapsed, nil, "the saved folds are untouched")
    eq(Plain(page.band.summary:GetText()), "3 pass" .. SEP .. "12 recipes", "the band keeps the profile's totals")
    eq(fx.ns.Hub.CountOf("crafting"), "3", "and so does the rail")
    eq(fx.Scanned(), asked, "a search reads the cached scan only")
    eq(box:GetText(), " recipe 1 ", "a redraw leaves the typed text alone")

    Type("CIPE 1 re")
    env.RunTimers(0.2)
    eq(Names(panel), "[Pass 1],Recipe 1,[Fails a gate 1],Recipe 10,[No profit 1],Recipe 11,[No data 1],Recipe 12", "any case, any word order, substrings")
    Type("recipe 12")
    env.RunTimers(0.2)
    eq(Names(panel), "[No data 1],Recipe 12", "sections without a match are left out")

    D.Page.Update()
    eq(Names(panel), "[No data 1],Recipe 12", "the search survives a redraw")
    for _, fs in ipairs(panel.columnLabels) do
        if fs.columnHead:IsShown() and fs:GetText() == "Profit" then env.Fire(fs.columnHead, "OnClick") end
    end
    eq(Names(panel), "[No data 1],Recipe 12", "a sort")
    env.Fire(page, "OnEvent", "NEW_RECIPE_LEARNED", 1)
    env.RunTimers(3)
    eq(Names(panel), "[No data 1],Recipe 12", "a relearn pass")
    D.SetSort("high"); D.Scan.Start("high"); fx.ns.Hub.Refresh(); D.Page.Update(); env.RunTimers(1)
    eq(D.Search(), "recipe 12", "and a profile change"); eq(box:GetText(), "recipe 12")
    eq(#List.Frames(panel), 2)
    D.SetSort("regular"); D.Page.Update(); env.RunTimers(1)
    fx.ns.Hub.Open("crafting"); env.RunTimers(1)
    eq(D.Search(), "recipe 12", "showing the page again while it is current keeps it")

    Type("zzz")
    env.RunTimers(0.2)
    eq(#List.Frames(panel), 0); ok(panel.empty:IsShown())
    eq(panel.empty.heading:GetText(), "No recipe matches zzz.", "nothing found names the search")
    eq(panel.footerText:GetText():find("Showing", 1, true), nil)

    box:SetFocus()
    env.Fire(box, "OnEscapePressed")
    eq(D.Search(), "", "Escape in the box clears it at once"); eq(box:GetText(), "")
    folded = Names(panel)
    ok(folded:find(",[Fails a gate 3],[No profit 3],[No data 3]", 1, true), "and the folds are back: " .. folded)
    ok(fx.ns.Hub.IsShown(), "the window stays open")
    for _, frame in ipairs(List.Frames(panel)) do
        if not IsRow(frame) then ok(not frame.locked) end
    end
    env.Fire(box, "OnEscapePressed")
    eq(D.Search(), "", "Escape in an empty box changes nothing")

    Type("recipe 5")
    env.RunTimers(0.2)
    eq(Names(panel), "[Pass 1],Recipe 5")
    box:ClearFocus()
    env.Fire(fx.hub, "OnKeyDown", "ESCAPE")
    eq(D.Search(), "", "Escape on the window clears a search first"); eq(box:GetText(), ""); ok(fx.ns.Hub.IsShown(), "and keeps the window open")
    eq(Names(panel), folded)
    env.Fire(fx.hub, "OnKeyDown", "ESCAPE")
    ok(not fx.ns.Hub.IsShown(), "the next Escape closes it")
    fx.ns.Hub.Open("crafting"); env.RunTimers(1)

    Type("recipe 5")
    env.RunTimers(0.2)
    env.Fire(box.clearButton, "PreClick"); env.Fire(box.clearButton, "OnClick")
    eq(D.Search(), "", "the clear button clears"); eq(Names(panel), folded)

    Type("recipe 5")
    env.RunTimers(0.2)
    fx.hub:Hide(); env.RunTimers(1)
    eq(D.Search(), "", "closing the window forgets the search")
    fx.ns.Hub.Open("crafting"); env.RunTimers(1)
    eq(box:GetText(), ""); eq(Names(panel), folded)
    Type("recipe 5")
    env.RunTimers(0.2)
    fx.ns.Hub.Open("other"); env.RunTimers(1)
    eq(D.Search(), "", "and so does another section")
    fx.ns.Hub.Open("crafting"); env.RunTimers(1)
    eq(Names(panel), folded)
    Type("recipe 5")
    fx.hub:Hide(); env.RunTimers(1)
    eq(D.Search(), "", "a search still waiting when the window closes is dropped")
    fx.Done()
end

do
    local fx = Build({ state = "typical" })
    local page, UI = fx.page, fx.ns.UI
    fx.SetG("ITEM_QUALITY_COLORS", { [0] = { r = 0.6, g = 0.6, b = 0.6 }, [1] = { r = 1, g = 1, b = 1 }, [3] = { r = 0, g = 0.4, b = 0.9 }, [4] = { r = 0.6, g = 0.2, b = 0.9 } })
    fx.SetState("coloured")
    local function Colour(name)
        local frame = List.Find(page.panel, function(f) return IsRow(f) and f:Cell("name"):GetText() == name end)
        if frame then return frame, table.concat(frame:Cell("name").textColor, ",", 1, 3) end
    end
    local white = table.concat({ UI.Style.Color("white") }, ",", 1, 3)
    local rare, rareColour = Colour("Recipe 5")
    eq(rareColour, "0,0.4,0.9", "a rare item's name is blue"); eq(select(2, Colour("Recipe 9")), "0.6,0.2,0.9", "an epic one purple")
    eq(select(2, Colour("Recipe 2")), "0.6,0.6,0.6", "a poor one grey")
    eq(select(2, Colour("Recipe 1")), white, "a common one white"); eq(select(2, Colour("Recipe 3")), white, "and one without a quality too")
    eq(table.concat(rare:Cell("profession").textColor, ",", 1, 3), table.concat({ UI.Style.Color("grey") }, ",", 1, 3), "other cells keep their colour")
    fx.SetState("typical")
    eq(select(2, Colour("Recipe 5")), white, "a reused row drops the colour")
    local row = Colour("Recipe 7")
    local live = {}
    _G.C_Item.GetItemQualityByID = function(id) return live[id] end
    fx.ns.CraftDemand.Page.Update()
    eq(select(2, Colour("Recipe 7")), white, "an item the data does not rate stays white while the game does not know it")
    live[row.item] = 3
    fx.env.Fire(page, "OnEvent", "GET_ITEM_INFO_RECEIVED", row.item + 1)
    eq(select(2, Colour("Recipe 7")), white)
    fx.env.Fire(page, "OnEvent", "GET_ITEM_INFO_RECEIVED", row.item)
    eq(select(2, Colour("Recipe 7")), "0,0.4,0.9", "and takes the game's quality once it arrives")
    fx.SetState("coloured")
    live = setmetatable({}, { __index = function() return 4 end })
    fx.ns.CraftDemand.Page.Update()
    eq(select(2, Colour("Recipe 5")), "0,0.4,0.9", "the data's quality wins over the game's")
    fx.Done()
end
