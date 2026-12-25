local Build = setfenv(assert(loadfile(".tools/tests/crafting_page_fixture.lua")), getfenv(1))()
local List = assert(loadfile(".tools/tests/crafting_list.lua"))()

local function IsRow(frame) return frame.ShowColumn ~= nil end

local function Names(panel)
    local out = {}
    List.Each(panel, function(frame, i)
        if IsRow(frame) then
            out[i] = frame:Cell("name"):GetText()
        else
            out[i] = ("[%s %s]"):format(frame.label:GetText(), frame.count:GetText())
        end
    end)
    return table.concat(out, ",")
end

local function RowOf(panel, name)
    return List.Find(panel, function(frame) return IsRow(frame) and frame:Cell("name"):GetText() == name end)
end

local function Header(panel, key)
    return List.Find(panel, function(frame) return not IsRow(frame) and frame.key == key end)
end

local function Head(panel, text)
    for _, fs in ipairs(panel.columnLabels) do
        if fs.columnHead:IsShown() and fs:GetText() == text then return fs.columnHead end
    end
end

local function Cells(row)
    local out = {}
    for _, key in ipairs({ "rate", "sold", "profit", "gold" }) do out[#out + 1] = row:Cell(key):GetText() end
    return table.concat(out, " ")
end

local function Is(fs, UI, name)
    local r, g, b = UI.Style.Color(name)
    local c = fs.textColor
    return c and math.abs(c[1] - r) < 1e-6 and math.abs(c[2] - g) < 1e-6 and math.abs(c[3] - b) < 1e-6
end

local function Plain(text) return ((text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function Menu(fx, button)
    local UI, items = fx.ns.UI, nil
    local real = UI.DropdownMenu
    UI.DropdownMenu = function(_, list) items = list end
    fx.env.Fire(button, "OnClick")
    UI.DropdownMenu = real
    return items
end

local ALL = "[Pass 3],Recipe 9,Recipe 1,Recipe 5,[Fails a gate 3],Recipe 10,Recipe 2,Recipe 6,[No profit 3],Recipe 11,Recipe 3,Recipe 7,"
    .. "[No data 3],Recipe 12,Recipe 4,Recipe 8"

do
    local fx = Build({ state = "typical" })
    local page, D, env = fx.page, fx.D, fx.env
    local UI = fx.ns.UI
    local SEP = UI.Style.SEP
    local band, panel = page.band, page.panel
    eq(band.title:GetText(), "Crafting"); eq(Plain(band.summary:GetText()), "3 pass" .. SEP .. "12 recipes")
    eq(panel.title:GetText(), "", "the Recipe label is a column head"); eq(panel.count:GetText() or "", "", "the band holds the only count"); eq(panel.list:Count(), 16)
    eq(Names(panel), ALL, "sections in order, each by gold a day, profit, name")
    local labels = {}
    for i, fs in ipairs(panel.columnLabels) do
        if i == 1 then
            ok(not fs.columnHead:IsShown(), "the Recipe column has no sorting head")
        else
            labels[#labels + 1] = fs:GetText()
            ok(fs.columnHead:IsShown() and fs.columnHead.mouse, "every other column head sorts")
            ok(Is(fs, UI, fs:GetText() == "Gold/day" and "white" or "grey"), "only the sorted column's label is white")
            eq(fs.columnHead.arrow:IsShown(), fs:GetText() == "Gold/day", "and only it shows an arrow")
        end
    end
    eq(table.concat(labels, ","), "Profession,Sale rate,Sold/day,Profit,Gold/day", "the column labels live once in the panel header")
    ok(page.search:IsShown() and page.search.parent == panel.header, "the Recipe head is the search box")
    eq(page.search.box.Instructions:GetText(), "Search recipes"); eq(page.search:GetWidth(), 200); eq(page.search:GetHeight(), 22)
    ok(not page.search.box:HasFocus(), "showing the page does not take the keyboard")
    eq(Head(panel, "Gold/day").arrow.iconName, "sortDesc", "the default order is Gold/day, descending")
    do
        local asked = fx.Scanned()
        local info = D.Scan.Info(D.Sort())
        local PASS = D.Logic.TIER.PASS
        local raw = {
            rate = function(e) return e.saleRate end, sold = function(e) return e.soldPerDay end, profit = function(e) return e.profit end,
            gold = function(e) return e.tier == PASS and e.gold or nil end,
        }
        local function Sorted(key, dir)
            local last, gone, any, bad
            List.Each(panel, function(frame)
                if not IsRow(frame) then
                    last, gone = nil, false
                else
                    local v = raw[key](info.byItem[frame.item])
                    if v == nil then
                        gone = true
                    else
                        any = true
                        if gone or last and ((dir == "desc" and v > last) or (dir == "asc" and v < last)) then bad = true return false end
                        last = v
                    end
                end
            end)
            return any == true and not bad
        end
        for _, col in ipairs({ { "rate", "Sale rate" }, { "sold", "Sold/day" }, { "profit", "Profit" } }) do
            local head = Head(panel, col[2])
            env.Fire(head, "OnClick")
            local key, dir = D.Order()
            eq(key, col[1]); eq(dir, "desc", "a numeric column sorts descending first")
            head = Head(panel, col[2])
            ok(head.arrow:IsShown() and head.arrow.iconName == "sortDesc", col[2] .. " shows the down arrow")
            ok(Is(head.label, UI, "white")); eq(Head(panel, "Gold/day").arrow:IsShown(), false, "the old column loses its arrow")
            ok(Is(Head(panel, "Gold/day").label, UI, "grey"))
            ok(Sorted(col[1], "desc"), col[2] .. " descending inside each section, missing values last")
            eq(panel.list:Count(), 16, "sections stay")
            env.Fire(head, "OnClick")
            eq(select(2, D.Order()), "asc", "a second click reverses")
            eq(Head(panel, col[2]).arrow.iconName, "sortAsc")
            ok(Sorted(col[1], "asc"), col[2] .. " ascending, missing values still last")
        end
        eq(Head(panel, "Recipe"), nil, "names are searched, not sorted")
        fx.ns.CharData("craftDemand").order = { key = "name", dir = "asc" }
        eq((D.Order()), "gold", "a saved name order falls back to the default")
        D.SetOrder("name"); eq(fx.ns.CharData("craftDemand").order.key, "name", "and cannot be set")
        env.Fire(Head(panel, "Profession"), "OnClick")
        local key, dir = D.Order()
        eq(key, "profession"); eq(dir, "asc")
        local prev
        List.Each(panel, function(frame)
            if not IsRow(frame) then
                prev = nil
            else
                local name = frame:Cell("profession"):GetText()
                ok(not prev or prev <= name, "professions ascending inside a section")
                prev = name
            end
        end)
        eq(fx.ns.CharData("craftDemand").order.key, "profession", "the choice is kept per character")
        fx.ns.CharData("craftDemand").order = { key = "nope", dir = "up" }
        eq((D.Order()), "gold", "an unknown saved column falls back to the default")
        fx.ns.CharData("craftDemand").order = { key = "rate", dir = 3 }
        eq(select(2, D.Order()), "desc", "an unknown direction takes the column's first direction")
        fx.ns.CharData("craftDemand").order = "x"
        eq((D.Order()), "gold")
        fx.ns.CharData("craftDemand").order = { key = "rate", dir = "asc" }
        env.Fire(Head(panel, "Gold/day"), "OnClick")
        eq(Names(panel), ALL, "Gold/day descending is the default order again"); eq(select(2, D.Order()), "desc")
        eq(fx.Scanned(), asked, "sorting reads the cached scan only")
        local head = Head(panel, "Gold/day")
        env.Fire(head, "OnEnter")
        eq(env.tooltip.lines[1].left, "Sort by Gold/day"); eq(env.tooltip.lines[2].left, "Click to reverse.")
        env.Fire(head, "OnLeave")
        head = Head(panel, "Profit")
        env.Fire(head, "OnEnter")
        eq(env.tooltip.lines[2].left, "Click again to reverse.")
        env.Fire(head, "OnLeave")
    end
    local unknown = RowOf(panel, "Recipe 4")
    eq(Cells(unknown), "- - - -"); ok(Is(unknown:Cell("rate"), UI, "grey")); eq(unknown:Cell("learned"):IsShown(), false)
    local cooled, fail, loss = RowOf(panel, "Recipe 5"), RowOf(panel, "Recipe 2"), RowOf(panel, "Recipe 3")
    local first = RowOf(panel, "Recipe 9")
    eq(first:GetHeight(), 26); eq(Cells(first), "50% 20 4.5g 18.0g"); ok(Is(first:Cell("gold"), UI, "green")); ok(Is(first:Cell("rate"), UI, "white"))
    eq(first:Cell("profession"):GetText(), "Alchemy"); ok(Is(first:Cell("profession"), UI, "grey"))
    eq(first.icon:GetTexture(), 1009, "the item's icon"); ok(first:Cell("learned"):IsShown(), "the done check of a learned recipe")
    eq(Cells(cooled), "50% 20 2.5g 63s", "a 95 hour cooldown caps TSM's 10g a day at one craft per cooldown, and sorts by it")
    local _, nameCol = cooled:Cell("name")
    ok(nameCol.mark:IsShown(), "a cooldown recipe carries the clock after its name"); eq(cooled:Cell("name"):GetText(), "Recipe 5", "and no [CD]")
    eq(select(2, first:Cell("name")).mark:IsShown(), false)
    eq(Cells(fail), "10% 1,234 50s -"); ok(Is(fail:Cell("gold"), UI, "grey"), "a failing row has no gold a day")
    eq(Cells(loss), "100% 0.5 none -"); ok(Is(loss:Cell("profit"), UI, "red"))
    eq(panel.footerText:GetText(), "Prices and sales come from TradeSkillMaster.", "no TSM data time: the plain source line")
    eq(band.profile:GetText(), "Profile: Regular"); eq(band.profession:GetText(), "All professions"); eq(band.learned:GetText(), "Recipes: All")
    for _, b in ipairs({ band.profile, band.profession, band.learned }) do
        eq(b.bandDropdown, true); ok(b.arrow, "a dropdown arrow")
    end
    ok(band.refresh:IsShown(), "Refresh shows once there is a scan"); eq(band.hide, nil, "no hide toggle")
    ok(band:Actions()[1] == band.refresh, "Refresh is the rightmost action")
    local text, style = fx.ns.Hub.CountOf("crafting")
    eq(text, "3"); eq(style, "green"); eq(fx.spec.hub.helper.state(), "3 recipes pass")

    local shown = {}
    local realTip = UI.ShowItemTooltip
    UI.ShowItemTooltip = function(owner, item, extra) shown[#shown + 1] = { owner, item, extra } end
    env.Fire(first, "OnEnter")
    eq(#shown, 1); eq(shown[1][2], 1009, "hovering a row shows the item it makes"); eq(shown[1][3], nil, "nothing added while the name fits")
    ok(first.hl:IsShown(), "with the wash"); eq(env.tooltip.shown, false, "and no tooltip of the row's own")
    fx.ns.Hub.Refresh(); env.RunTimers()
    eq(#shown, 2, "a redraw under the mouse shows it again"); ok(shown[2][1] == first)
    env.Fire(first, "OnLeave")
    fx.ns.Hub.Refresh(); env.RunTimers()
    eq(#shown, 2)
    UI.ShowItemTooltip = realTip

    local linked, modified = {}, false
    local restore = {}
    for name, value in pairs({ IsModifiedClick = function() return modified end, HandleModifiedItemClick = function(link) linked[#linked + 1] = link end }) do
        restore[name] = rawget(_G, name)
        _G[name] = value
    end
    _G.C_Item.GetItemInfo = function(id) return "Item " .. id, "link:" .. id end
    env.Fire(first, "OnClick", "LeftButton")
    eq(#linked, 0, "a plain click does nothing")
    modified = true
    env.Fire(first, "OnClick", "LeftButton")
    eq(table.concat(linked, ","), "link:1009", "a modified click hands the item link to the game")
    _G.C_Item.GetItemInfo = function() error("x") end
    env.Fire(first, "OnClick", "LeftButton")
    eq(#linked, 1, "no link, no call")
    _G.C_Item.GetItemInfo = nil
    for name in pairs({ IsModifiedClick = true, HandleModifiedItemClick = true }) do _G[name] = restore[name] end

    local asked = fx.Scanned()
    fx.Open()
    eq(fx.Scanned(), asked, "opening the page again keeps the finished scan")
    env.Fire(Header(panel, "fail"), "OnClick")
    eq(fx.ns.CharData("craftDemand").collapsed.fail, true, "a section's fold is kept per character"); eq(D.Collapsed("fail"), true)
    eq(Names(panel), (ALL:gsub("Recipe 10,Recipe 2,Recipe 6,", "")), "a folded section keeps its header and count"); eq(Header(panel, "fail").collapsed, true)
    eq(Plain(band.summary:GetText()), "3 pass" .. SEP .. "12 recipes", "the summary counts the filters, not the folded rows")
    eq(fx.Scanned(), asked, "a fold is a view of the cached scan")
    env.Fire(Header(panel, "pass"), "OnClick")
    eq(D.Collapsed("pass"), true); eq(RowOf(panel, "Recipe 9"), nil)
    env.Fire(Header(panel, "pass"), "OnClick"); env.Fire(Header(panel, "fail"), "OnClick")
    eq(Names(panel), ALL)

    local items = Menu(fx, band.profession)
    eq(items[1].text, "My professions"); eq(items[2].text, "All professions"); eq(items[2].isActive, true); eq(items[3].divider, true)
    eq(items[4].text, "Alchemy"); eq(items[5].text, "Leatherworking"); eq(items[6].text, "Tailoring"); eq(#items, 6)
    ok(RowOf(panel, "Recipe 9"):Cell("profession"):IsShown(), "the Profession column shows while several are listed")
    local wide = select(2, RowOf(panel, "Recipe 9"):Cell("name")).w
    items[1].onClick()
    eq(D.Profession(), "mine"); eq(band.profession:GetText(), "My professions"); eq(Plain(band.summary:GetText()), "2 pass" .. SEP .. "8 recipes")
    eq(fx.ns.Hub.CountOf("crafting"), "2", "the rail counts what the page lists")
    items = Menu(fx, band.profession)
    eq(items[1].isActive, true)
    items[5].onClick()
    eq(band.profession:GetText(), "Leatherworking", "one profession is named alone"); eq(Plain(band.summary:GetText()), "1 pass" .. SEP .. "4 recipes")
    eq(Names(panel), "[Pass 1],Recipe 5,[Fails a gate 1],Recipe 2,[No profit 1],Recipe 11,[No data 1],Recipe 8")
    local only = RowOf(panel, "Recipe 5")
    eq(only:Cell("profession"):IsShown(), false, "one profession filtered: its column goes")
    eq(Head(panel, "Profession"), nil, "and so does its head")
    fx.ns.CharData("craftDemand").order = { key = "profession", dir = "desc" }
    D.Page.Update()
    eq(Names(panel), "[Pass 1],Recipe 5,[Fails a gate 1],Recipe 2,[No profit 1],Recipe 11,[No data 1],Recipe 8")
    eq(Head(panel, "Gold/day").arrow:IsShown(), true, "a hidden sorted column shows the default order's arrow")
    fx.ns.CharData("craftDemand").order = nil
    eq(select(2, only:Cell("name")).w, wide + 90 + 8, "and the name takes the width")
    local width = band.profession:GetWidth()
    Menu(fx, band.profession)[2].onClick()
    eq(band.profession:GetWidth(), width, "a button keeps one width, fitting its widest choice")
    eq(band.profile:GetWidth(), width); eq(band.learned:GetWidth(), width, "the three buttons share one width")
    Menu(fx, band.profession)[5].onClick()

    items = Menu(fx, band.profile)
    eq(#items, 3); eq(items[1].text, "High volume"); eq(items[2].text, "Regular"); eq(items[2].isActive, true); eq(items[3].text, "Premium")
    items[1].onClick()
    eq(D.Sort(), "high"); eq(band.summary:GetText(), "", "nothing counted yet: an empty band")
    eq(panel.footerText:GetText(), "Evaluating 0 of 12 recipes" .. SEP .. "Prices and sales come from TradeSkillMaster.", "the footer shows the progress"); eq(band.profile:GetText(), "Profile: High volume")
    ok(panel.empty:IsShown(), "no rows yet"); eq(panel.empty.heading:GetText(), "Evaluating 0 of 12 recipes.")
    eq(fx.ns.Hub.CountOf("crafting"), nil, "no count while the chosen profile is evaluated")
    env.RunTimers()
    eq(Plain(band.summary:GetText()), "1 pass" .. SEP .. "4 recipes"); ok(fx.Scanned() > asked, "another profile is its own scan")
    asked = fx.Scanned()
    Menu(fx, band.profile)[2].onClick(); env.RunTimers()
    eq(fx.Scanned(), asked, "and the first one is still cached")

    env.Fire(band.refresh, "OnClick")
    eq(band.summary:GetText(), ""); ok(panel.footerText:GetText():find("Evaluating 0 of 12 recipes", 1, true))
    env.RunTimers()
    ok(fx.Scanned() > asked, "Refresh reads TSM again"); eq(Plain(band.summary:GetText()), "1 pass" .. SEP .. "4 recipes")

    local closed = 0
    local isOpen, close = UI.IsMenuOpen, UI.CloseMenus
    UI.IsMenuOpen = function(owner) return owner == band.learned end
    UI.CloseMenus = function() closed = closed + 1 end
    fx.hubFx.Open(fx.hubFx.Other())
    UI.IsMenuOpen, UI.CloseMenus = isOpen, close
    eq(closed, 1, "leaving the page closes its menu")
    fx.Done()
end

do
    local fx = Build({ state = "passing" })
    local D, panel = fx.D, fx.page.panel
    local char = fx.ns.CharData("craftDemand")
    eq(Names(panel), "[Pass 3],Recipe 9,Recipe 1,Recipe 5,[Fails a gate 3],[No profit 3],[No data 3]", "only Pass is open at first")
    eq(D.Collapsed("pass"), false); eq(D.Collapsed("fail"), true); eq(D.Collapsed("loss"), true); eq(D.Collapsed("nodata"), true)
    char.passOnly = false
    eq(D.Collapsed("fail"), false, "a character who had failing recipes shown finds Fails a gate open"); eq(D.Collapsed("loss"), true)
    char.passOnly = nil
    fx.ns.GetSettings("CraftDemand").passOnly = false
    eq(D.Collapsed("fail"), false, "and so does a profile that had the old option off")
    char.passOnly = true
    eq(D.Collapsed("fail"), true, "the character's own old choice wins over the profile")
    D.SetCollapsed("fail", false)
    eq(D.Collapsed("fail"), false, "a fold made on the page wins over both")
    fx.ns.GetSettings("CraftDemand").passOnly = nil
    char.collapsed = "junk"
    eq(D.Collapsed("fail"), true, "a broken saved table is ignored"); eq(D.Collapsed("pass"), false)
    D.SetCollapsed("loss", false)
    eq(char.collapsed.loss, false)
    fx.Done()
end

do
    local fx = Build({ state = "scanning" })
    local page = fx.page
    local band, panel = page.band, page.panel
    local first = band.summary:GetText()
    ok(Plain(first):find(" pass" .. fx.ns.UI.Style.SEP, 1, true), "the band counts what is evaluated so far"); eq(panel.list:Count(), 14, "the first step draws its sections and rows")
    eq(panel.footerText:GetText(), "Evaluating 10 of 40 recipes" .. fx.ns.UI.Style.SEP .. "Prices and sales come from TradeSkillMaster.", "the footer says the scan still runs")
    ok(band.refresh:IsShown())
    fx.StepScan()
    eq(panel.footerText:GetText(), "Evaluating 20 of 40 recipes" .. fx.ns.UI.Style.SEP .. "Prices and sales come from TradeSkillMaster.")
    eq(band.summary:GetText(), first, "between redraws only the footer moves"); eq(panel.list:Count(), 14)
    local D, models = fx.D, 0
    local model = D.View.Model
    D.View.Model = function(...) models = models + 1 return model(...) end
    D.SetSearch("nothing matches this")
    D.Page.Update()
    models = 0
    fx.StepScan()
    eq(models, 0, "while no row matches, a step only moves the footer")
    ok(panel.footerText:GetText():find("Evaluating 30 of 40 recipes", 1, true))
    D.View.Model = model
    D.SetSearch("")
    D.Page.Update()
    fx.hold = false
    fx.StepScan()
    eq(Plain(band.summary:GetText()), "10 pass" .. fx.ns.UI.Style.SEP .. "40 recipes"); eq(panel.list:Count(), 44)
    eq(fx.ns.Hub.CountOf("crafting"), "10", "the rail follows the finished scan")
    eq(panel.footerText:GetText(), "Prices and sales come from TradeSkillMaster.", "no capped note: every row is reachable by scrolling")
    ok(Is(panel.footerText, fx.ns.UI, "grey"), "the footer is never a warning")
    eq(Names(panel):match("%[No profit 10%],(.*)"), "Recipe 11,Recipe 15,Recipe 19,Recipe 23,Recipe 27,Recipe 3,Recipe 31,Recipe 35,Recipe 39,Recipe 7,"
        .. "[No data 10],Recipe 12,Recipe 16,Recipe 20,Recipe 24,Recipe 28,Recipe 32,Recipe 36,Recipe 4,Recipe 40,Recipe 8", "every row of an open section is listed")
    fx.SetState("folded")
    eq(Names(panel), "[Fails a gate 2],[No profit 1],[No data 1]", "empty sections are left out"); eq(panel.empty:IsShown(), false)
    eq(panel.footerText:GetText(), "Prices and sales come from TradeSkillMaster.")
    fx.SetState("none")
    ok(panel.empty:IsShown()); eq(panel.empty.heading:GetText(), "No recipe matches these filters.")
    eq(#List.Frames(panel), 0, "rows of the earlier state are gone")
    fx.SetState("setup")
    eq(Plain(band.summary:GetText()), "TSM setup needed" .. fx.ns.UI.Style.SEP .. "regprofit, reggold")
    eq(panel.empty.heading:GetText(), "Create the TSM custom sources first: regprofit, reggold."); ok(not band.refresh:IsShown())
    eq(#band:Actions(), 3, "the dropdowns stay"); eq(fx.ns.Hub.CountOf("crafting"), nil)
    fx.SetState("notsm")
    eq(band.summary:GetText(), "No TradeSkillMaster prices"); eq(panel.empty.heading:GetText(), "TradeSkillMaster gives no prices.")
    local detail = panel.empty.detail
    ok(detail:IsShown()); eq(detail:GetText(), "TradeSkillMaster is loaded but does not answer. Update it, then type /reload.")
    ok(detail:GetWidth() <= panel:BodyWidth(), "the explanation stays inside the body")
    eq(panel.empty:GetHeight(), panel.empty.heading:GetStringHeight() + 8 + detail:GetStringHeight(), "the block spans heading and explanation, so it centres")
    eq(#band:Actions(), 0, "no dropdowns and no Refresh without TradeSkillMaster")
    ok(not fx.page.search:IsShown(), "no search box"); eq(#panel.columnSpecs, 0, "no column heads")
    eq(fx.ns.Hub.CountOf("crafting"), nil)
    fx.SetState("typical")
    eq(#band:Actions(), 4, "the controls come back with TradeSkillMaster"); ok(fx.page.search:IsShown()); ok(not panel.empty:IsShown())
    fx.SetState("long")
    local long = List.Frames(panel)[2]
    ok(long:Cell("name"):GetText():find("far longer", 1, true)); ok(long:IsCut("name"))
    local shown = {}
    local UI = fx.ns.UI
    local realTip = UI.ShowItemTooltip
    UI.ShowItemTooltip = function(_, item, extra) shown[#shown + 1] = { item, extra } end
    fx.env.Fire(long, "OnEnter")
    eq(shown[1][2], long:Cell("name"):GetText(), "a cut recipe name is added to the item tooltip in full")
    fx.env.Fire(long, "OnLeave")
    UI.ShowItemTooltip = realTip
    fx.Done()
end

do
    local fx = Build({ state = "typical" })
    local poisoned = 0
    local real = _G.TSM_API
    _G.TSM_API = setmetatable({}, { __index = function()
        poisoned = poisoned + 1
        return function() end
    end })
    local hub = fx.spec.hub
    eq(hub.section.count(), "3"); eq(hub.helper.state(), "3 recipes pass"); eq(hub.today, nil); eq(hub.running, nil)
    fx.hubFx.Open(fx.hubFx.Other())
    fx.ns.Hub.Refresh(); fx.env.RunTimers()
    eq(poisoned, 0, "the rail count and the helper state read only the cached scan")
    local seeded = fx.D.View.Passed
    fx.D.View.Passed = function() return fx.D.Tsm.Valid("reggold") and 1 or 0 end
    hub.section.count()
    ok(poisoned > 0, "seeded: a count that asks TSM trips the spy")
    fx.D.View.Passed = seeded
    _G.TSM_API = real
    fx.Done()
end

do
    local fx = Build({ state = "typical" })
    local page, D, env, UI = fx.page, fx.D, fx.env, fx.ns.UI
    local SEP = UI.Style.SEP
    local band, panel = page.band, page.panel
    local function ToolOf(name)
        local row = RowOf(panel, name)
        return row.teachTool, row
    end
    local tool, row = ToolOf("Recipe 4")
    ok(tool:IsShown(), "an unlearned recipe with a teaching item shows it"); eq(tool.item, 7004, "the first of several teaching items")
    eq(tool.icon:GetTexture(), 7004, "its icon"); eq(tool:GetWidth(), 16); eq(row:Cell("learned"):IsShown(), false)
    eq(tool.icon:GetAlpha(), UI.IDLE_ALPHA, "idle until hovered")
    local _, slot = row:Cell("learned")
    eq(slot.w, 20, "in the fixed Learned slot"); ok(slot.tool == tool)
    local learnedTool, learnedRow = ToolOf("Recipe 2")
    eq(learnedTool:IsShown(), false, "a learned recipe shows the done check instead"); eq(learnedTool.item, nil)
    ok(learnedRow:Cell("learned"):IsShown())
    eq(ToolOf("Recipe 9"):IsShown(), false, "a trainer recipe has none")
    tool = ToolOf("Recipe 4")
    local shown = {}
    local realTip = UI.ShowItemTooltip
    UI.ShowItemTooltip = function(owner, item, extra) shown[#shown + 1] = { owner, item, extra } end
    env.Fire(tool, "OnEnter")
    eq(#shown, 1); ok(shown[1][1] == tool); eq(shown[1][2], 7004, "hovering the tool shows the teaching item")
    eq(#shown[1][3], 1); eq(shown[1][3][1][1], "Install Questie to see where it comes from.", "followed by where it comes from")
    eq(shown[1][3][1][2], "grey")
    fx.ns.Hub.Refresh(); env.RunTimers()
    eq(#shown, 2, "a redraw under the mouse shows the teaching item again, not the row's item"); eq(shown[2][2], 7004)
    env.Fire(tool, "OnLeave")
    UI.ShowItemTooltip = realTip

    local icon = _G.C_Item.GetItemIconByID
    _G.C_Item.GetItemIconByID = function(id) if id < 7000 then return id end end
    fx.ns.Hub.Refresh(); env.RunTimers()
    tool = ToolOf("Recipe 4")
    eq(tool.iconName, "itemUnknown", "the question mark until the item is known")
    _G.C_Item.GetItemIconByID = icon
    env.Fire(page, "OnEvent", "GET_ITEM_INFO_RECEIVED", 7008)
    eq(tool.iconName, "itemUnknown", "another item's arrival leaves it")
    env.Fire(page, "OnEvent", "GET_ITEM_INFO_RECEIVED", 7004)
    eq(tool.iconName, nil); eq(tool.icon:GetTexture(), 7004, "the item's arrival draws its icon")
    ok(page.events and page.events.GET_ITEM_INFO_RECEIVED, "listens while shown")

    local items = Menu(fx, band.learned)
    eq(#items, 3); eq(items[1].text, "All recipes"); eq(items[1].isActive, true); eq(items[2].text, "Learned"); eq(items[3].text, "Not learned")
    local asked = fx.Scanned()
    items[3].onClick()
    eq(D.Learned(), "unlearned"); eq(fx.ns.CharData("craftDemand").learned, "unlearned"); eq(band.learned:GetText(), "Recipes: Not learned")
    eq(Plain(band.summary:GetText()), "0 pass" .. SEP .. "3 recipes"); eq(Names(panel), "[No data 3],Recipe 12,Recipe 4,Recipe 8")
    eq(fx.ns.Hub.CountOf("crafting"), "0", "the rail follows the learned filter"); eq(fx.Scanned(), asked, "a view of the cached scan")
    for _, r in ipairs(List.Frames(panel)) do
        if IsRow(r) then ok(r.teachTool:IsShown()) end
    end
    Menu(fx, band.learned)[2].onClick()
    eq(Plain(band.summary:GetText()), "3 pass" .. SEP .. "9 recipes"); eq(#List.Frames(panel), 12); eq(Menu(fx, band.learned)[2].isActive, true)
    eq(band.learned:GetText(), "Recipes: Learned"); eq(fx.ns.Hub.CountOf("crafting"), "3")
    for _, r in ipairs(List.Frames(panel)) do
        if IsRow(r) then eq(r.teachTool:IsShown(), false) end
    end
    Menu(fx, band.profession)[1].onClick()
    eq(Plain(band.summary:GetText()), "2 pass" .. SEP .. "6 recipes", "both filters apply")
    fx.ns.CharData("craftDemand").learned = "bogus"
    eq(D.Learned(), "all")
    fx.ns.Hub.Refresh(); env.RunTimers()
    eq(band.learned:GetText(), "Recipes: All", "an unknown saved choice shows everything")

    local tips = {}
    local realLines = UI.ShowLinesTooltip
    UI.ShowLinesTooltip = function(_, lines) tips[#tips + 1] = lines end
    env.Fire(band.profile, "OnEnter"); env.Fire(band.profession, "OnEnter"); env.Fire(band.learned, "OnEnter")
    UI.ShowLinesTooltip = realLines
    eq(tips[1][1].left, "Profile"); eq(tips[1][1].gold, true); eq(tips[1][2].left, "Regular"); eq(tips[1][2].grey, true)
    eq(tips[1][3].left, "Judged by your TSM sources regprofit and reggold.")
    eq(tips[2][1].left, "Profession"); eq(tips[2][2].left, "My professions", "the full choice, not the short button text")
    eq(tips[3][1].left, "Recipes"); eq(tips[3][2].left, "All recipes")
    page:Hide()
    eq(page.events and page.events.GET_ITEM_INFO_RECEIVED, nil, "and not while hidden")
    fx.Done()
end

do
    local fx = Build({ state = "notsm", enable = false })
    local D, panel = fx.D, fx.page.panel
    eq(D.running, nil, "the page builds and shows while Enable never ran")
    eq(fx.page.model.state, "notsm"); eq(panel.empty.heading:GetText(), "TradeSkillMaster gives no prices.")
    ok(panel.empty.detail:IsShown()); eq(#fx.page.band:Actions(), 0); eq(panel.footerText:GetText(), "", "no footer on the info screen")
    eq(fx.ns.Hub.CountOf("crafting"), nil, "no rail count"); eq(#fx.tsm.asked, 0, "nothing asks TradeSkillMaster")
    eq(fx.spec.hub.section.listMissing, true, "listed in the hub while TradeSkillMaster is missing")
    eq(table.concat(fx.spec.requires, ","), "TradeSkillMaster", "and nothing else runs without it")
    fx.Done()
end

do
    local fx = Build({ state = "huge" })
    local page, D, env = fx.page, fx.D, fx.env
    local panel, list = page.panel, page.panel.list
    local L = fx.ns.UI.Layout
    eq(page.model.state, "ready"); eq(page.model.found, 2300); eq(page.model.listed, 2300, "every row of the open sections is listed")
    eq(list:Count(), 2304, "all rows plus the four headers are list items")
    local visible = math.floor(list.box:GetHeight() / (L.HEADER_H + L.ROW_GAP)) + 1
    local frames, rows = 0, 0
    for _, frame in ipairs(List.Frames(panel)) do
        frames = frames + 1
        if IsRow(frame) then rows = rows + 1 end
    end
    ok(frames <= visible + 2 and rows > 0, "only the visible rows have frames: " .. frames .. " for " .. visible .. " slots")
    local made = 0
    for _, spare in pairs(list.spare) do made = made + #spare end
    ok(made + frames <= visible + 2, "and no spare frames beyond them: " .. made)
    eq(panel.footerText:GetText(), "Prices and sales come from TradeSkillMaster.", "no capped note")

    local lastRef = page.model.sections[#page.model.sections].rows[page.model.sections[#page.model.sections].count]
    list.box:SetScrollPercentage(1)
    local seen
    for _, frame in ipairs(List.Frames(panel)) do
        if IsRow(frame) and frame:Cell("name"):GetText() == lastRef.entry.name then seen = frame end
    end
    ok(seen, "scrolled to the end, the last recipe has a row: " .. lastRef.entry.name)

    local orders = 0
    local ordered = D.Logic.Ordered
    D.Logic.Ordered = function(...) orders = orders + 1 return ordered(...) end
    local pct = list.box:GetScrollPercentage()
    local dp = list.box:GetDataProvider()
    local firstItem, lastItem = dp:Find(1), dp:Find(list:Count())
    local framesBefore = List.Frames(panel)
    D.Page.Update()
    eq(orders, 0, "a redraw with nothing changed reuses the ordering")
    ok(list.box:GetDataProvider() == dp and dp:Find(1) == firstItem and dp:Find(list:Count()) == lastItem, "and refills the same item tables in place")
    local framesAfter = List.Frames(panel)
    for i, frame in ipairs(framesAfter) do ok(frame == framesBefore[i], "the frames in view stay") end
    eq(list.box:GetScrollPercentage(), pct, "and keeps the scroll position")
    env.Fire(page, "OnEvent", "GET_ITEM_INFO_RECEIVED", 1001)
    eq(list.box:GetScrollPercentage(), pct, "item info keeps it too")
    eq(orders, 0)
    env.Fire(Head(panel, "Sale rate"), "OnClick")
    eq(orders, 1, "a new order key sorts once")
    eq(list.box:GetScrollPercentage(), 0, "and starts at the top")
    D.Page.Update()
    eq(orders, 1)
    list.box:SetScrollPercentage(0.5)
    D.SetSearch("recipe 1"); D.Page.Update()
    eq(orders, 2, "a search sorts once"); eq(list.box:GetScrollPercentage(), 0, "and starts at the top")
    D.SetSearch(""); D.Page.Update()
    eq(orders, 3, "clearing the search sorts once")
    env.Fire(Head(panel, "Sale rate"), "OnClick")
    eq(select(2, D.Order()), "asc"); eq(orders, 4, "a direction toggle sorts once")
    list.box:SetScrollPercentage(0.5)
    D.SetLearned("learned"); D.Page.Update()
    eq(list.box:GetScrollPercentage(), 0, "a filter starts at the top"); eq(orders, 5, "a learned change sorts once")
    D.SetProfession(171); D.Page.Update()
    eq(orders, 6, "a profession change sorts once")
    D.Page.Update()
    eq(orders, 6)
    local info = D.Scan.Info(D.Sort())
    local listed = page.model.listed
    local learnedEval
    for i = 1, info.done do
        local e = info.evals[info.rows[i]]
        if e.learned and info.rows[i].profession == 171 then learnedEval = e break end
    end
    ok(learnedEval, "a learned Alchemy recipe to unlearn")
    learnedEval.learned = false
    D.Page.Update()
    eq(orders, 6, "an eval changed without a flags bump keeps the cached order")
    info.flags = (info.flags or 0) + 1
    D.Page.Update()
    eq(orders, 7, "a flags change sorts once"); eq(page.model.listed, listed - 1, "and the learned filter drops the unlearned recipe")
    info.flags = info.flags + 1
    D.Page.Update()
    eq(orders, 8, "a flags bump with the same rows sorts once")
    local function HoldsRefs()
        local at = 0
        for _, section in ipairs(page.model.sections) do
            at = at + 1
            for _, ref in ipairs(section.rows) do
                at = at + 1
                if list.box:GetDataProvider():Find(at) ~= ref then return false end
            end
        end
        return at == list:Count()
    end
    ok(HoldsRefs(), "after a same-count memo miss the list holds the memo's new refs, not copies in old tables")
    local provider = list.box:GetDataProvider()
    D.Page.Update()
    ok(list.box:GetDataProvider() == provider and HoldsRefs(), "and the next unchanged redraw refills those refs in place")
    D.Logic.Ordered = ordered
    fx.Done()
end

do
    local fx = Build({ state = "scanning" })
    local list = fx.page.panel.list
    fx.hold = false
    list.box:SetScrollPercentage(0.5)
    local pct = list.box:GetScrollPercentage()
    ok(pct > 0, "the first step's rows scroll")
    local orders = 0
    local ordered = fx.D.Logic.Ordered
    fx.D.Logic.Ordered = function(...) orders = orders + 1 return ordered(...) end
    fx.StepScan()
    ok(orders > 0, "a redraw during the scan sorts the new rows")
    ok(list.box:GetScrollPercentage() > 0, "and keeps the reader's place")
    fx.D.Logic.Ordered = ordered
    fx.Done()
end

do
    local fx = Build({ state = "scanning" })
    local panel, UI = fx.page.panel, fx.ns.UI
    local row
    for _, frame in ipairs(List.Frames(panel)) do
        if IsRow(frame) and not row then row = frame end
    end
    local shown = {}
    local realTip = UI.ShowItemTooltip
    UI.ShowItemTooltip = function(owner, item) shown[#shown + 1] = { owner, item } end
    row.mouseOver = true
    fx.env.Fire(row, "OnEnter")
    eq(#shown, 1)
    local count = panel.list:Count()
    fx.hold = false
    fx.StepScan()
    ok(panel.list:Count() ~= count, "the finished scan changes the item count")
    ok(row:IsShown() and row.hover, "the row under the mouse is hovered again after the full redraw")
    ok(#shown > 1 and shown[#shown][1] == row and shown[#shown][2] == row.item, "and shows the tooltip of the item it now holds")
    row.mouseOver = false
    fx.env.Fire(row, "OnLeave")
    UI.ShowItemTooltip = realTip
    fx.Done()
end

do
    local fx = Build({ state = "typical" })
    local entry
    addonInto("Features/Modules.lua", setmetatable({
        RegisterFeature = function(spec) if spec.key == "CraftDemand" then entry = spec end end,
        LoadModule = function(name) error("opening the page loads " .. name) end,
    }, { __index = fx.ns }))
    local page = entry.hub.section.build(fx.page:GetParent(), fx.page:GetWidth(), fx.page:GetHeight())
    eq(page.band.summary:GetText(), "Needs TradeSkillMaster")
    eq(page.panel.empty.heading:GetText(), "Crafting needs TradeSkillMaster.", "without TradeSkillMaster the page says so and loads nothing")
    local detail = page.panel.empty.detail
    ok(detail:IsShown()); eq(detail:GetText(), "This page ranks every profession recipe by the gold it should earn a day. It reads TradeSkillMaster's regional sales data. "
        .. "After you install TradeSkillMaster, create the six custom sources that /klh demand setup lists.")
    ok(detail:GetWidth() <= page.panel:BodyWidth() and detail:GetStringHeight() > 12, "the explanation wraps inside the body")
    fx.Done()
end
