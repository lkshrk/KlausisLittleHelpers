local Build = setfenv(assert(loadfile(".tools/tests/icon_page_fixture.lua")), getfenv(1))()
local FOOTER = "Click for the icon ID to copy; right-click for more."
local ALL, SPELLS = 125, 123

local function Line(fx, id)
    for _, line in ipairs(fx.hub.rail.lines) do
        if line:IsShown() and line.id == id then return line end
    end
end

local function Pick(fx, value)
    local UI, items = fx.ns.UI, nil
    local menu = UI.DropdownMenu
    UI.DropdownMenu = function(_, list) items = list end
    fx.page.band.filter:Open(fx.page.band.filter)
    UI.DropdownMenu = menu
    for _, item in ipairs(items or {}) do
        if item.text == value then return item.onClick() end
    end
    error("no filter choice " .. value)
end

do
    local fx = Build({ open = false })
    local IP = fx.IP
    local section = fx.spec.hub.section
    eq(section, IP.HubSection, "the feature registers the page's section")
    eq(section.id, "icons"); eq(section.group, "tools"); eq(section.order, 10); eq(section.title, "Icon Search"); eq(section.icon, "hubIcons")
    eq(section.count, nil, "no rail count")
    eq(#IP.FILTERS, 3)
    eq(IP.FILTERS[1].value, "all"); eq(IP.FILTERS[1].text, "All icons")
    eq(IP.FILTERS[2].value, "spell"); eq(IP.FILTERS[2].text, "Spell icons")
    eq(IP.FILTERS[3].value, "item"); eq(IP.FILTERS[3].text, "Item icons")
    ok(fx.spec.help:find("Open Icon Search in the KLH window to browse every icon and copy its IDs.", 1, true), "help names the page")
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetSize(800, 600)
    section.build(host, 800, 600)
    eq(#fx.inits, 0, "build creates no provider")
    fx.Done()
end

do
    local fx = Build({})
    local page, Hub = fx.page, fx.ns.Hub
    eq(#fx.inits, 1, "the first show creates one provider")
    eq(fx.inits[1].extra, _G.IconDataProviderExtraType.None, "Init(_G.IconDataProviderExtraType.None)")
    eq(Hub.Current(), "icons")
    local line = Line(fx, "icons")
    ok(line ~= nil, "the rail lists Icons")
    eq(line and line.title:GetText(), "Icon Search")
    ok(line and not line.count:IsShown(), "no rail count")
    eq(Hub.CountOf("icons"), nil)
    local tools
    for _, s in ipairs(Hub.Sections()) do
        if s.id == "icons" then tools = s.group end
    end
    eq(tools, "tools", "Icons sits in the Tools group")

    eq(page.band.summary:GetText(), ALL .. " icons", "summary counts every unique icon")
    eq(page.grid:Count(), ALL, "the grid holds every unique icon without the question mark")
    local first = fx.Cells()[1]
    eq(first.klhIcon, 136225, "the question mark at index 1 is left out")
    local actions = page.band:Actions()
    eq(#actions, 2)
    eq(actions[1], page.band.filter, "the filter sits at the right edge")
    eq(actions[2], page.search, "the search box sits beside it")
    page.band.filter:SetWidth(page.band.filter:GetWidth() + 30)
    fx.env.Fire(page.band.filter, "OnSizeChanged", page.band.filter:GetWidth(), page.band.filter:GetHeight())
    eq(page.search:GetWidth(), page.band.filter:GetWidth(), "the search box follows the filter's width")
    eq(page.search:GetWidth(), page.band.filter:GetWidth(), "both the same width")
    eq(page.search:GetHeight(), page.band.filter:GetHeight())
    eq(page.panel.footerText:GetText(), FOOTER)
    eq(#fx.popups, 0, "no popup before a click")

    local S = fx.ns.IconSearch
    local results, asked = S.Results, {}
    S.Results = function(provider, query, names)
        asked[#asked + 1] = query
        return results(provider, query, names)
    end
    fx.Type("ab")
    fx.Type("abc")
    eq(#asked, 0, "nothing filters before the delay")
    fx.env.RunTimers()
    eq(#asked, 1, "two quick keystrokes filter once")
    eq(asked[1], "abc", "only the last query applies")
    S.Results = results
    fx.Type("heal")
    fx.env.RunTimers()
    eq(page.grid:Count(), 1, "a search narrows the grid")
    eq(page.band.summary:GetText(), "1 of " .. ALL .. " icons")
    fx.Type("green")
    fx.env.RunTimers()
    eq(fx.Cells()[1].klhIcon, 136225, "visual tags match")
    fx.Type("")
    eq(page.grid:Count(), ALL, "clearing the search shows every icon at once")

    Pick(fx, "Spell icons")
    local last = fx.typeCalls[#fx.typeCalls]
    eq(#last, 1); eq(last[1], _G.IconDataProviderIconType.Spell, "SetIconTypes({ Spell })")
    eq(fx.charData.icons.filter, "spell", "the filter is saved per character")
    eq(page.grid:Count(), SPELLS, "spell icons only")
    eq(page.band.summary:GetText(), SPELLS .. " of " .. ALL .. " icons")
    eq(page.band.filter:GetText(), "Show: Spell icons")
    Pick(fx, "Item icons")
    eq(page.grid:Count(), 3, "item icons only")
    Pick(fx, "All icons")
    last = fx.typeCalls[#fx.typeCalls]
    eq(#last, 2, "All asks for both types"); eq(last[1], _G.IconDataProviderIconType.Spell); eq(last[2], _G.IconDataProviderIconType.Item)
    eq(page.grid:Count(), ALL)

    fx.Type("zzzz")
    fx.env.RunTimers()
    ok(page.panel.empty:IsShown(), "an empty result shows the empty state")
    eq(page.panel.empty.heading:GetText(), "No icons match")
    eq(page.band.summary:GetText(), "0 of " .. ALL .. " icons")
    fx.Type("")
    ok(not page.panel.empty:IsShown(), "the empty state goes with the search")

    local cells = fx.Cells()
    fx.env.Fire(cells[1], "OnClick", "LeftButton")
    local popup = fx.Popup()
    eq(popup and popup.key, "KLH_ICON_COPY", "a left-click opens the copy popup")
    eq(popup and popup.value, "136225", "with the icon ID selected")
    eq(popup and popup.text, "Icon ID 136225\nPress Ctrl+C to copy.")
    ok(cells[1].mark:IsShown(), "the copied cell is marked")
    ok(not cells[2].mark:IsShown())
    eq(page.panel.footerText:GetText(), FOOTER)

    fx.Type("custom")
    fx.env.RunTimers()
    eq(page.grid:Count(), 1)
    local custom = fx.Cells()[1]
    fx.env.Fire(custom, "OnClick", "LeftButton")
    eq(fx.Popup().value, "my_custom_icon", "a string-key icon copies its file name")
    eq(fx.Popup().text, "File name\nPress Ctrl+C to copy.")
    ok(custom.mark:IsShown())

    fx.Type("")
    fx.env.Fire(fx.Cells()[1], "OnClick", "LeftButton")
    Pick(fx, "Spell icons")
    fx.Type("inv extra")
    fx.env.RunTimers()
    page.grid.box:SetScrollPercentage(0.5)
    local provider = fx.providers[1]
    ok(fx.hubFx.Open(fx.hubFx.Other()), "switch to another page")
    fx.env.RunTimers()
    eq(fx.releases, 0, "switching pages keeps the provider")
    ok(fx.hubFx.Open("icons"))
    fx.env.RunTimers()
    eq(#fx.inits, 1, "no new provider on the way back")
    eq(fx.page.grid.box:GetScrollPercentage(), 0.5, "the scroll position is kept")
    eq(fx.Box():GetText(), "inv extra", "the search text is kept")
    eq(page.grid:Count(), 120, "the filtered list is kept")
    eq(page.band.filter:GetText(), "Show: Spell icons", "the filter is kept")
    ok(fx.Cells()[1].mark ~= nil, "cells keep their mark after the switch")

    fx.hub:Hide()
    eq(fx.releases, 0, "closing the hub keeps the provider for the session")
    eq(provider.released, nil)
    eq(page.grid:Count(), 120, "and the grid keeps its list")
    fx.Open()
    eq(#fx.inits, 1, "reopening creates no provider")
    eq(page.grid.box:GetScrollPercentage(), 0.5, "the scroll position survives a close")
    fx.Type("inv extra 1")
    fx.env.RunTimers()
    eq(page.grid:Count(), 32, "a later search filters the kept list")
    eq(page.band.summary:GetText(), "32 of " .. ALL .. " icons")
    fx.hub:Hide()
    eq(fx.releases, 0)
    fx.Done()
end

do
    local fx = Build({ charData = { icons = { filter = "spell" } } })
    local page = fx.page
    eq(page.band.filter:GetText(), "Show: Spell icons", "a saved filter is the first choice")
    local last = fx.typeCalls[#fx.typeCalls]
    eq(last and last[1], _G.IconDataProviderIconType.Spell)
    eq(page.grid:Count(), SPELLS)
    eq(page.band.summary:GetText(), SPELLS .. " of " .. ALL .. " icons")
    fx.Done()
end

do
    local fx = Build({})
    local section = fx.spec.hub.section
    eq(section.onEscape(fx.page), false, "Escape passes on with an empty search")
    fx.Type("heal")
    fx.env.RunTimers()
    eq(section.onEscape(fx.page), true, "Escape clears the search first")
    eq(fx.Box():GetText(), "")
    eq(fx.page.grid:Count(), ALL, "and shows every icon again")
    fx.Done()
end

do
    local fx = Build({})
    local page, S = fx.page, fx.ns.IconSearch
    fx.Type("heal")
    fx.env.RunTimers()
    local results, asked = S.Results, {}
    S.Results = function(provider, query, names)
        asked[#asked + 1] = query
        return results(provider, query, names)
    end
    Pick(fx, "Item icons")
    eq(#asked, 1, "a filter switch during a search filters once")
    eq(asked[1], "heal", "and does not list every icon for nothing")
    S.Results = results
    Pick(fx, "All icons")

    fx.Type("Zzzz")
    fx.env.RunTimers()
    eq(page.panel.empty.detail:GetText(), '"Zzzz"')
    fx.Type("zzzz")
    eq(page.panel.empty.detail:GetText(), '"zzzz"', "the empty state quotes the current spelling")
    fx.Type("Heal")
    fx.env.RunTimers()
    fx.Type("heal")
    eq(page.text, "heal", "the same query in another spelling keeps the new text")
    eq(page.grid:Count(), 1)

    fx.Type("")
    page.grid.box:SetScrollPercentage(0.5)
    fx.hub:Hide()
    fx.Open()
    eq(page.grid.box:GetScrollPercentage(), 0.5, "the reopen keeps the scroll")
    fx.Done()
end

do
    local fx = Build({ open = false })
    fx.Open()
    fx.Type("heal")
    fx.hub:Hide()
    fx.env.RunTimers()
    eq(#fx.errors, 0, "a stale search timer after a close is harmless")
    fx.Open()
    eq(fx.page.grid:Count(), 1, "the pending search applies on the next open")
    ok(fx.page.panel.empty:IsShown() == false)
    fx.Done()
end

do
    local now = 0
    _G.debugprofilestop = function() now = now + 5; return now end
    local fx = Build({ open = false })
    local yield, yields = fx.ns.Async.Yield, 0
    fx.ns.Async.Yield = function(...) yields = yields + 1; return yield(...) end
    local after, slices = _G.C_Timer.After, 0
    _G.C_Timer.After = function(delay, fn)
        if delay == 0 then slices = slices + 1 end
        return after(delay, fn)
    end
    local headings = {}
    local hooked
    local set = fx.ns.UI.Panel
    fx.ns.UI.Panel = function(...)
        local panel = set(...)
        local empty = panel.SetEmpty
        panel.SetEmpty = function(self, spec)
            if spec then headings[#headings + 1] = spec.heading end
            return empty(self, spec)
        end
        hooked = true
        return panel
    end
    fx.Open()
    _G.C_Timer.After = after
    fx.ns.UI.Panel = set
    ok(hooked, "the page built its panel")
    ok(yields >= ALL, "the first open lists the icons as a job: " .. yields)
    ok(slices > 1, "over several frames: " .. slices)
    eq(headings[1], "Loading icons...", "meanwhile the page says so")
    eq(fx.page.grid:Count(), ALL, "then the grid fills")
    ok(not fx.page.panel.empty:IsShown())
    eq(fx.page.band.summary:GetText(), ALL .. " icons")
    fx.ns.Async.Yield = yield
    _G.debugprofilestop = nil
    fx.Done()
end

do
    local fx = Build({ open = false })
    local combat, waits = true, {}
    local savedCombat, defer = _G.InCombatLockdown, fx.ns.UI.Defer
    _G.InCombatLockdown = function() return combat end
    fx.ns.UI.Defer = function(key, fn) waits[#waits + 1] = { key, fn } end
    local function EndCombat()
        combat = false
        local list = waits
        waits = {}
        for _, w in ipairs(list) do w[2]() end
        fx.env.RunTimers()
    end
    fx.Open()
    local page = fx.page
    ok(page.panel.empty:IsShown(), "opened in combat the page lists nothing yet")
    eq(page.panel.empty.heading:GetText(), "Icons load after combat", "and says when it will")
    EndCombat()
    eq(page.grid:Count(), ALL, "after combat the icons load")
    combat = true
    fx.Type("heal")
    fx.env.RunTimers()
    eq(page.grid:Count(), ALL, "a search in combat keeps the current icons")
    eq(page.band.summary:GetText(), "Search updates after combat", "and says it waits")
    EndCombat()
    eq(page.grid:Count(), 1, "then it applies")
    eq(page.band.summary:GetText(), "1 of " .. ALL .. " icons")
    _G.InCombatLockdown, fx.ns.UI.Defer = savedCombat, defer
    fx.Done()
end
