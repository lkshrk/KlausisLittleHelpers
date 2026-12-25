local _, ns = ...

local Contract = ns.HubContract

local Hub = { UI = {} }
ns.Hub = Hub

local entries = {}
local sections = {}
local byId = {}

local groupRank = {}
for i, g in ipairs(Contract.GROUPS) do groupRank[g.id] = i end

function Hub.RegisterSection(section, featureKey)
    local good, err = Contract.Validate({ section = section })
    assert(good, err)
    local first = byId[section.id]
    assert(not first, "hub: duplicate section " .. section.id .. " (already registered by " .. (first and first.owner or "the core") .. ")")
    local row = { section = section, owner = featureKey }
    byId[section.id] = row
    sections[#sections + 1] = row
end

function Hub.AddFeature(spec)
    local good, err = Contract.Validate(spec.hub)
    local id = spec.hub and type(spec.hub.section) == "table" and spec.hub.section.id
    assert(good, "feature " .. tostring(spec.key) .. (id and (" section " .. tostring(id)) or "") .. ": " .. tostring(err))
    local claimsSettings = id and spec.hub.section.group == "settings"
    assert(not claimsSettings, "feature " .. tostring(spec.key) .. " section " .. tostring(id) .. ": the settings group is for the core only")
    if spec.hub and spec.hub.section then Hub.RegisterSection(spec.hub.section, spec.key) end
    entries[#entries + 1] = { key = spec.key, spec = spec, hub = spec.hub or {} }
end

function Hub.Entries()
    local copy = {}
    for i, e in ipairs(entries) do copy[i] = e end
    return copy
end

local function Running(row)
    return not row.owner or (ns.IsRunning(row.owner) and not ns.EnableFailed(row.owner))
end

local function AnyLoaded() return true end

local function OnlyMissing(key)
    local spec = ns.features[key]
    if not spec or ns.IsRunning(key) or #ns.MissingAddons(spec, ns.AddonLoaded) == 0 then return false end
    return ns.ShouldEnable(spec, { isForever = ns.IS_FOREVER, isLoaded = AnyLoaded, enabled = ns.IsEnabled(key) })
end

local function Listed(row)
    return Running(row) or (row.section.listMissing == true and OnlyMissing(row.owner))
end

function Hub.HasSection(id)
    local row = byId[id]
    return row ~= nil and Listed(row)
end

function Hub.OwnerOf(id)
    local row = byId[id]
    return row and row.owner or nil
end

function Hub.Sections()
    local list = {}
    for _, row in ipairs(sections) do
        if Listed(row) then list[#list + 1] = row.section end
    end
    table.sort(list, function(a, b)
        if a.group ~= b.group then return groupRank[a.group] < groupRank[b.group] end
        if a.order ~= b.order then return a.order < b.order end
        return a.id < b.id
    end)
    return list
end

function Hub.Call(fn, ...)
    if type(fn) ~= "function" then return false end
    local args, n = { ... }, select("#", ...)
    return xpcall(function() return fn(unpack(args, 1, n)) end, geterrorhandler())
end

local win, ready, currentId, refreshQueued, drawnId

local pages = {}
local passDepth, memo = 0, {}

function Hub.Pass(fn, ...)
    passDepth = passDepth + 1
    local good, err = pcall(fn, ...)
    passDepth = passDepth - 1
    if passDepth == 0 then memo = {} end
    if not good then error(err, 0) end
end

function Hub.Memo(key, compute)
    if passDepth == 0 then return compute() end
    if memo[key] == nil then memo[key] = compute() end
    return memo[key]
end

local function Find(list, id)
    for _, s in ipairs(list) do
        if s.id == id then return s end
    end
end

function Hub.CountOf(id)
    local got = Hub.Memo("count." .. tostring(id), function()
        local row = byId[id]
        if not (row and Running(row) and row.section.count) then return false end
        local good, text, style = Hub.Call(row.section.count)
        text, style = Contract.Count(text, style)
        if good and text then return { text = text, style = style } end
        return false
    end)
    if got then return got.text, got.style end
end

local function Counts(list)
    local counts = {}
    for _, s in ipairs(list) do
        local text, style = Hub.CountOf(s.id)
        if text then counts[s.id] = { text = text, style = style } end
    end
    return counts
end

function Hub.Running()
    return Hub.Memo("hub.running", function()
        local list = {}
        for _, e in ipairs(entries) do
            if e.hub.running and ns.IsRunning(e.key) and not ns.EnableFailed(e.key) then
                local good, entry = Hub.Call(e.hub.running)
                entry = good and Contract.Entry(entry)
                if entry then list[#list + 1] = entry end
            end
        end
        return list
    end)
end

local function RailRunning(list)
    local titles, out = {}, {}
    for _, s in ipairs(list) do titles[s.id] = s.title end
    for _, entry in ipairs(Hub.Running()) do
        if not (entry.section and titles[entry.section] == entry.text) then out[#out + 1] = entry end
    end
    return out
end
Hub.RailRunning = RailRunning

local function DrawRail(list)
    list = list or Hub.Sections()
    win.rail:Update(list, currentId, Counts(list), RailRunning(list))
    win.settings:SetShown(currentId ~= "settings")
end

function Hub.OpenSettings()
    local row = byId[currentId]
    if row and row.owner then return ns.OpenFeatureOptions(row.owner) end
    ns.OpenOptions(row and row.section.settingsPage or "general")
end

local function Escape()
    local row = byId[currentId]
    local page = pages[currentId]
    if not (row and page and row.section.onEscape) then return false end
    local good, handled = Hub.Call(row.section.onEscape, page)
    return good and handled == true
end

local function Reshow()
    if not Hub.IsShown() then return end
    local page, row = pages[currentId], byId[currentId]
    if not page or page:IsShown() then return end
    page:Show()
    Hub.Pass(function()
        Hub.Call(row.section.show, page, nil)
        DrawRail()
    end)
end

local function Window()
    if not win then
        -- Deferred: showing the page inside the window's OnShow would fire the page's OnShow twice.
        win = Hub.UI.CreateWindow({ onEscape = Escape, onShow = function() C_Timer.After(0, Reshow) end })
    end
    return win
end

local function Build(section)
    local host = Window().pageHost
    local good, page = Hub.Call(section.build, host, host:GetWidth(), host:GetHeight())
    if not good then return nil end
    if type(page) ~= "table" or not page.Hide then
        geterrorhandler()("hub: section " .. section.id .. " build returned no frame")
        return nil
    end
    local own = page:GetScript("OnHide")
    -- An ancestor hide marks the page hidden too, before its own handler can error.
    page:SetScript("OnHide", function(self, ...)
        self:Hide()
        if own then return own(self, ...) end
    end)
    page:Hide()
    pages[section.id] = page
    return page
end

local function BuildHidden(section, old)
    local host = Window().pageHost
    host:Hide()
    local page = Build(section)
    if page and old then old:Hide() end
    host:Show()
    if not page and old then Reshow() end
    return page
end

function Hub.Open(sectionId, target)
    local list = Hub.Sections()
    local section
    if sectionId == nil then
        section = Find(list, ns.CharData("hub").section)
        -- Up to 0.8.0 the saved page could be Settings.
        if not section or section.group == "settings" then section = list[1] end
    else
        section = Find(list, sectionId)
    end
    if not section then
        local row = sectionId ~= nil and byId[sectionId]
        if row then ns.Print(row.section.title .. " is not available.") end
        return false
    end
    local old = Hub.IsShown() and pages[currentId] or nil
    local page = pages[section.id] or BuildHidden(section, old)
    if not page then
        return sectionId == nil and section ~= list[1] and Hub.Open(list[1].id) or false
    end
    ready = true
    currentId = section.id
    if old and old ~= page then old:Hide() end
    if section.group ~= "settings" then ns.CharData("hub").section = section.id end
    Hub.Pass(function()
        page:Show()
        win:Show()
        Hub.Call(section.show, page, target)
        DrawRail(list)
    end)
    return true
end

function Hub.IsShown()
    return (ready and win:IsShown()) and true or false
end

function Hub.Current()
    return Hub.IsShown() and currentId or nil
end

function Hub.Toggle(sectionId)
    if Hub.IsShown() and (sectionId == nil or sectionId == currentId) then
        win:Hide()
    else
        Hub.Open(sectionId)
    end
end

function Hub.Drawn(id)
    if id == currentId then drawnId = id end
end

function Hub.Refresh()
    drawnId = nil
    if refreshQueued or not Hub.IsShown() then return end
    refreshQueued = true
    C_Timer.After(0, function()
        refreshQueued = false
        local drawn = drawnId
        drawnId = nil
        if not Hub.IsShown() then return end
        local list = Hub.Sections()
        if not Find(list, currentId) then
            if not Hub.Open() then win:Hide() end
            return
        end
        Hub.Pass(function()
            DrawRail(list)
            local row = byId[currentId]
            if row and row.section.refresh and drawn ~= currentId then Hub.Call(row.section.refresh, pages[currentId]) end
        end)
    end)
end

function Hub.RestorePosition()
    if win then win:RestorePosition() end
end

function Hub.Frame()
    return ready and win or nil
end
