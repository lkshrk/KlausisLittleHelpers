local Build = setfenv(assert(loadfile(".tools/tests/crafting_page_fixture.lua")), getfenv(1))()

local function RowOf(panel, name)
    for _, frame in ipairs(panel.rows) do
        if frame.ShowColumn and frame:Cell("name"):GetText() == name then return frame end
    end
end

local function Is(fs, UI, name)
    local r, g, b = UI.Style.Color(name)
    local c = fs.textColor
    return c and math.abs(c[1] - r) < 1e-6 and math.abs(c[2] - g) < 1e-6 and math.abs(c[3] - b) < 1e-6
end

do
    local fx = Build({ state = "typical" })
    local page, D, env, UI = fx.page, fx.D, fx.env, fx.ns.UI
    local panel = page.panel
    eq(RowOf(panel, "Recipe 2"):Cell("gold"):GetText(), "-", "without a readable gold chain a failing row keeps the dash")
    fx.SetG("TradeSkillMasterDB", { ["g@ @userData@customPriceSources"] = { reggold = "ifgte(dbregionsalerate, 0.3, regprofit * 4)", regprofit = "x" } })
    fx.tsm.eval = function(source, id)
        if source == "regprofit * 4" then return (id - 1000) * 10000 end
    end
    env.Fire(page.band.refresh, "OnClick"); env.RunTimers()
    local row = RowOf(panel, "Recipe 2")
    eq(row:Cell("gold"):GetText(), "2.0g", "a failing row shows what TSM gives for the chain's result")
    ok(Is(row:Cell("gold"), UI, "grey"), "in grey"); ok(Is(RowOf(panel, "Recipe 9"):Cell("gold"), UI, "green"), "green stays for passing rows")
    eq(RowOf(panel, "Recipe 10"):Cell("gold"):GetText(), "13s", "capped by the cooldown like a passing row")
    eq(RowOf(panel, "Recipe 3"):Cell("gold"):GetText(), "-", "no profit keeps the dash")
    local order = {}
    for _, frame in ipairs(panel.rows) do
        if frame.ShowColumn then order[#order + 1] = frame:Cell("name"):GetText() end
    end
    eq(table.concat(order, ","):match("Recipe 5,(.-),Recipe 11"), "Recipe 6,Recipe 2,Recipe 10", "failing rows order by it by default")
    eq(page.model.passed, 3, "the pass count does not change"); eq(page.model.sections[2].count, 3)
    env.Fire(panel.columnLabels[6].columnHead, "OnClick")
    order = {}
    for _, frame in ipairs(panel.rows) do
        if frame.ShowColumn then order[#order + 1] = frame:Cell("name"):GetText() end
    end
    eq(table.concat(order, ","):match("Recipe 9,(.-),Recipe 11"), "Recipe 10,Recipe 2,Recipe 6", "and Gold/day ascending reverses them")
    local e = D.Store.Unpack(fx.charData.craftDemand.scans.regular, D.Catalog.Entries(), "regular").byItem[1002]
    eq(e.potential, 20000, "the value is stored with the scan")
    fx.Done()
end

do
    local fx = Build({ state = "typical" })
    local page, env, UI = fx.page, fx.env, fx.ns.UI
    local tool = RowOf(page.panel, "Recipe 4").teachTool
    local shown, shows, adds, menu = {}, {}, {}, nil
    local realTip, realMenu = UI.ShowItemTooltip, UI.DropdownMenu
    UI.ShowItemTooltip = function(_, item, extra) shown[#shown + 1] = { item = item, extra = extra } end
    UI.DropdownMenu = function(owner, items) menu = { owner = owner, items = items } end
    local function Last()
        local out = {}
        for i, l in ipairs(shown[#shown].extra) do out[i] = l[1] .. "[" .. l[2] .. "]" end
        return table.concat(out, "|")
    end
    fx.SetG("IsControlKeyDown", function() return true end)
    env.Fire(tool, "OnClick")
    eq(#shows, 0, "without Questie a click does nothing"); eq(menu, nil)

    local NPCS = {
        [1] = { name = "Anna", zoneID = 10, spawns = { [10] = { { 25, 75 } } } },
        [2] = { name = "Bert", zoneID = 20, spawns = { [20] = { { 10, 20 } } } },
        [3] = { name = "Cleo", zoneID = 10 },
    }
    local ITEMS = { [7004] = { vendors = { 3 } }, [7008] = { vendors = { 1 } }, [7012] = { vendors = { 1 }, npcDrops = { 2 } } }
    local db = {
        QueryItemSingle = function(id, key) return ITEMS[id] and ITEMS[id][key] end,
        GetNPC = function(_, id) return NPCS[id] end,
        GetObject = function() return nil end,
    }
    local zones = { GetUiMapIdByAreaId = function(_, area) return ({ [10] = 1410, [20] = 1420 })[area] end }
    fx.SetG("Questie", { started = true })
    fx.SetG("QuestieLoader", { ImportModule = function(_, name) return ({ QuestieDB = db, ZoneDB = zones })[name] end })
    fx.SetG("C_Map", { GetMapInfo = function(id) return ({ [1410] = { name = "Elwynn" }, [1420] = { name = "Westfall" } })[id] end })
    local marks = true
    fx.ns.Waypoints = {
        MapKnown = function() return true end,
        Can = function(cap) return cap == "marks" and marks end,
        Show = function(point, title, opts) shows[#shows + 1] = { point = point, title = title, key = opts.deferKey } end,
        AddAll = function(targets, key) adds[#adds + 1] = { targets = targets, key = key } end,
    }

    env.Fire(tool, "OnEnter")
    eq(Last(), "Sold by Cleo (Elwynn)[white]|No map location known.[grey]", "no located source says so")
    env.Fire(tool, "OnClick")
    eq(#shows, 0, "and has no click"); eq(menu, nil)
    env.Fire(tool, "OnLeave")

    tool = RowOf(page.panel, "Recipe 8").teachTool
    env.Fire(tool, "OnEnter")
    eq(Last(), "Sold by Anna (Elwynn)[white]|Ctrl+click: mark on the map.[grey]")
    fx.SetG("InCombatLockdown", function() return true end)
    env.Fire(tool, "OnEnter")
    eq(Last(), "Sold by Anna (Elwynn)[white]|Ctrl+click: mark on the map.[grey]|Runs after combat.[grey]")
    fx.SetG("InCombatLockdown", function() return false end)
    fx.SetG("IsControlKeyDown", function() return false end)
    env.Fire(tool, "OnClick")
    eq(#shows, 0, "a plain click marks nothing")
    fx.SetG("IsControlKeyDown", function() return true end)
    env.Fire(RowOf(page.panel, "Recipe 8"), "OnClick", "LeftButton")
    eq(#shows, 1, "Ctrl+click on the row marks its one located source"); eq(shows[1].title, "Anna (Item 7008)"); shows[1] = nil
    env.Fire(tool, "OnClick")
    eq(#shows, 1, "one located source is marked at once"); eq(shows[1].title, "Anna (Item 7008)"); eq(shows[1].key, "KLH_CraftSource")
    eq(shows[1].point.mapID, 1410); eq(shows[1].point.x, 0.25); eq(shows[1].point.y, 0.75); eq(menu, nil)
    env.Fire(tool, "OnLeave")

    local linked, modified = {}, true
    fx.SetG("IsModifiedClick", function() return modified end)
    fx.SetG("HandleModifiedItemClick", function(link) linked[#linked + 1] = link end)
    fx.ns.CraftDemand.Tsm.ItemLink = function(item) return "link:" .. item end
    local row8, row4 = RowOf(page.panel, "Recipe 8"), RowOf(page.panel, "Recipe 4")
    env.Fire(row8, "OnEnter")
    eq(shown[#shown].item, row8.item, "the row shows its own item"); eq(Last(), "Ctrl+click: mark on the map.[grey]", "with the hint")
    env.Fire(row8, "OnClick", "LeftButton")
    eq(#shows, 2, "Ctrl+click on the row marks"); eq(#linked, 0, "and is not passed on as a dress-up click"); shows[2] = nil
    fx.SetG("IsControlKeyDown", function() return false end)
    env.Fire(row8, "OnClick", "LeftButton")
    eq(#shows, 1); eq(linked[1], "link:" .. row8.item, "Shift+click still links the item")
    env.Fire(row8, "OnLeave")
    fx.SetG("IsControlKeyDown", function() return true end)
    env.Fire(row4, "OnEnter")
    eq(Last(), "No map location known.[grey]")
    env.Fire(row4, "OnClick", "LeftButton")
    eq(#shows, 1); eq(linked[2], "link:" .. row4.item, "Ctrl+click without a located source keeps the game's modified click")
    env.Fire(row4, "OnLeave")
    local plain
    for _, row in ipairs(page.panel.pool) do
        if row:IsShown() and not row.teachTool:IsShown() then plain = row break end
    end
    ok(plain, "a learned or trainer recipe row")
    env.Fire(plain, "OnEnter")
    eq(shown[#shown].item, plain.item); eq(shown[#shown].extra, nil, "has no hint")
    env.Fire(plain, "OnClick", "LeftButton")
    eq(#shows, 1); eq(linked[3], "link:" .. plain.item)
    env.Fire(plain, "OnLeave")
    modified = false

    tool = RowOf(page.panel, "Recipe 12").teachTool
    env.Fire(tool, "OnEnter")
    eq(Last(), "Sold by Anna (Elwynn)[white]|Dropped by Bert (Westfall)[white]|Ctrl+click: choose a source to mark.[grey]")
    env.Fire(tool, "OnClick")
    eq(#shows, 1); ok(menu and menu.owner == tool, "several located sources open a menu on the tool")
    eq(#menu.items, 4); eq(menu.items[1].text, "Sold by Anna (Elwynn)"); eq(menu.items[2].text, "Dropped by Bert (Westfall)")
    eq(menu.items[3].divider, true); eq(menu.items[4].text, "Mark all")
    menu.items[2].onClick()
    eq(#shows, 2); eq(shows[2].title, "Bert (Item 7012)"); eq(shows[2].point.mapID, 1420)
    menu.items[4].onClick()
    eq(#adds, 1); eq(adds[1].key, "KLH_CraftSources"); eq(#adds[1].targets, 2); eq(adds[1].targets[1].title, "Anna (Item 7012)")
    eq(adds[1].targets[2].mapID, 1420)
    marks, menu = false, nil
    env.Fire(tool, "OnClick")
    eq(#menu.items, 2, "a provider that shows one waypoint offers no Mark all")
    local closed = 0
    local realOpen, realClose = UI.IsMenuOpen, UI.CloseMenus
    UI.IsMenuOpen = function(owner) return owner == tool end
    UI.CloseMenus = function() closed = closed + 1 end
    fx.hubFx.Open("other"); env.RunTimers()
    eq(closed, 1, "leaving the page closes the open source menu")
    UI.IsMenuOpen, UI.CloseMenus = realOpen, realClose
    UI.ShowItemTooltip, UI.DropdownMenu = realTip, realMenu
    fx.ns.Waypoints = nil
    fx.Done()
end

do
    local fx = Build({ state = "typical" })
    local page, D, env, UI = fx.page, fx.D, fx.env, fx.ns.UI
    local panel = page.panel
    local function LossRows()
        local out, on = {}, false
        for _, frame in ipairs(panel.rows) do
            if not frame.ShowColumn then
                on = frame.label:GetText() == "No profit"
            elseif on then
                out[#out + 1] = frame:Cell("name"):GetText() .. " " .. frame:Cell("profit"):GetText()
            end
        end
        return table.concat(out, ",")
    end
    eq(LossRows(), "Recipe 11 none,Recipe 3 none,Recipe 7 none", "without TSM's saved text the loss is unknown")
    fx.SetG("TradeSkillMasterDB", { ["g@ @userData@customPriceSources"] = { regprofit = "ifgt(income - crafting, 0, income - crafting)", reggold = "regprofit * 4" } })
    local loss = { [1003] = 12000, [1007] = 300 }
    fx.tsm.eval = function(source, id)
        if source == "0 - (income - crafting)" then return loss[id] end
        if source == "(income - crafting) + 1" and id == 1011 then return 1 end
    end
    env.Fire(page.band.refresh, "OnClick"); env.RunTimers()
    eq(LossRows(), "Recipe 11 0c,Recipe 7 -3s,Recipe 3 -1.2g", "the smallest loss first by default")
    for _, frame in ipairs(panel.rows) do
        if frame.ShowColumn and frame:Cell("name"):GetText() == "Recipe 3" then ok(Is(frame:Cell("profit"), UI, "red"), "in red") end
    end
    env.Fire(panel.columnLabels[5].columnHead, "OnClick")
    eq(panel.columnLabels[5]:GetText(), "Profit"); eq(LossRows(), "Recipe 11 0c,Recipe 7 -3s,Recipe 3 -1.2g", "Profit descending: a loss sorts as a negative number")
    env.Fire(panel.columnLabels[5].columnHead, "OnClick")
    eq(LossRows(), "Recipe 3 -1.2g,Recipe 7 -3s,Recipe 11 0c", "and ascending reverses them")
    local e = D.Store.Unpack(fx.charData.craftDemand.scans.regular, D.Catalog.Entries(), "regular").byItem[1003]
    eq(e.loss, 12000, "the loss is stored with the scan")
    local lines = D.Logic.TipLines(D.Logic.Profile("regular"), e)
    eq(lines[2].right[3].coins, -12000, "and the tooltip block reads it"); eq(lines[2].right[3].color, "red")
    fx.Done()
end
