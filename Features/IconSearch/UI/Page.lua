local _, ns = ...
local UI = ns.UI
local S = ns.IconSearch

local Page = {}
ns.IconPage = Page

local FOOTER = "Click for the icon ID to copy; right-click for more."
local EMPTY = "No icons match"
local LISTING = "Loading icons..."
local AFTER_COMBAT = "Icons load after combat"
local UPDATE_LATER = "Search updates after combat"
local JOB = "KLH_IconList"
local POPUP = "KLH_ICON_COPY"

Page.FILTERS = { { value = "all", text = "All icons" }, { value = "spell", text = "Spell icons" }, { value = "item", text = "Item icons" } }
local CHOICES = {}
for i, f in ipairs(Page.FILTERS) do CHOICES[i] = { key = f.value, text = f.text } end

local function Filter()
    local value = ns.CharData("icons").filter
    for _, f in ipairs(Page.FILTERS) do
        if f.value == value then return value end
    end
    return "all"
end

local function Types(filter)
    local T = _G.IconDataProviderIconType
    if filter == "spell" then return { T.Spell } end
    if filter == "item" then return { T.Item } end
    return { T.Spell, T.Item }
end

local function UseTypes(owner, filter)
    if owner.typesFor == filter then return end
    owner.provider:SetIconTypes(Types(filter))
    owner.typesFor = filter
end

local function Unique(owner, filter)
    owner.uniques[filter] = owner.uniques[filter] or S.Unique(owner.provider)
    return owner.uniques[filter]
end

local function Results(owner)
    local filter = Filter()
    UseTypes(owner, filter)
    local unique = Unique(owner, filter)
    if owner.query == "" then
        owner.lists[filter] = owner.lists[filter] or S.Results(owner.provider, "", nil, unique)
        return owner.lists[filter]
    end
    owner.names = owner.names or S.Names()
    return S.Results(owner.provider, owner.query, owner.names, unique)
end

local function Listing()
    return ns.Async.Running(JOB)
end

local function Summary(owner)
    if ns.Async.Waiting(JOB) and owner.total then return UPDATE_LATER end
    if not owner.total then return nil end
    local n = #owner.results
    if owner.query == "" and Filter() == "all" then return UI.Plural(n, "1 icon", "%d icons") end
    return ("%s of %s icons"):format(UI.FormatNumber(n), UI.FormatNumber(owner.total))
end

local function Draw(owner)
    local band, panel = owner.band, owner.panel
    band.filter:SetState(Filter())
    band:SetSummary(Summary(owner))
    local empty = #owner.results == 0 and owner.provider ~= nil
    if empty and (Listing() or not owner.total) then
        panel:SetEmpty({ heading = ns.Async.Waiting(JOB) and AFTER_COMBAT or LISTING })
    else
        panel:SetEmpty(empty and { heading = EMPTY, text = owner.text ~= "" and ('"' .. owner.text .. '"') or nil } or nil)
    end
    panel:Stack({ owner.grid })
    panel:SetFooter(FOOTER)
    ns.Hub.Drawn(Page.HubSection.id)
end

local function Compute(owner)
    if not owner.total then
        UseTypes(owner, "all")
        owner.lists.all = S.Results(owner.provider, "", nil, Unique(owner, "all"))
        owner.total = #owner.lists.all
    end
    return Results(owner)
end

local function Fill(owner)
    ns.Async.Run(JOB, function() return Compute(owner) end, function(good, results)
        owner.results = good and results or {}
        owner.grid:SetIcons(owner.results)
        Draw(owner)
    end)
    if Listing() then Draw(owner) end
end

-- Kept for the session: Blizzard's Release runs a full garbage collection.
local function Create(owner)
    owner.provider = _G.CreateAndInitFromMixin(_G.IconDataProviderMixin, _G.IconDataProviderExtraType.None)
    owner.lists, owner.uniques, owner.typesFor, owner.names = {}, {}, nil, nil
    Fill(owner)
end

local function Search(owner, text)
    local query = S.Query(text or "")
    owner.text = text or ""
    if query == owner.wanted then
        if owner.provider and query == owner.query then Draw(owner) end
        return
    end
    owner.wanted = query
    owner.serial = owner.serial + 1
    local serial = owner.serial
    local function Apply()
        if serial ~= owner.serial then return end
        owner.query = query
        if owner.provider then Fill(owner) end
    end
    if query == "" then return Apply() end
    _G.C_Timer.After(UI.SEARCH_DELAY, Apply)
end

function Page.Copy(entry)
    if not entry or entry.value == nil then return false end
    return UI.CopyText(POPUP, { text = (entry.what or "Value") .. "\nPress Ctrl+C to copy.", value = tostring(entry.value) })
end

local function Pick(owner, value)
    ns.CharData("icons").filter = value
    if owner.provider then Fill(owner) end
end

local function Build(host, width, height)
    local owner = CreateFrame("Frame", nil, host)
    owner:SetAllPoints(host)
    owner:SetSize(width, height)
    owner.query, owner.wanted, owner.text, owner.serial, owner.results, owner.lists = "", "", "", 0, {}, {}
    local band = UI.TitleBand(owner)
    owner.band = band
    band:SetTitle("Icon Search")
    band.filter = UI.FilterButton(band, { label = "Show", arrow = true, choices = CHOICES,
        onPick = function(key) Pick(owner, key) end })
    band.filter:SetState(Filter())
    owner.search = UI.SearchBox(band, band.filter:GetWidth(), band.filter:GetHeight(), "Search icons")
    band:SetActions({ band.filter, owner.search })
    band.filter:HookScript("OnSizeChanged", function(f)
        owner.search:SetWidth(f:GetWidth())
        band:Layout()
    end)
    local panel = UI.Panel(owner, { slot = { 0, UI.Grid.COLS, 0, UI.Grid.TRACKS }, header = false, footer = true })
    panel.gridName = "icons"
    owner.panel, owner.panels = panel, { panel }
    local box = owner.search.box
    box:HookScript("OnTextChanged", function(self) Search(owner, self:GetText()) end)
    owner.grid = ns.IconGrid(panel:Body(), panel:BodyWidth(), panel:BodyHeight(), function(entry, icon)
        Page.Copy(entry)
        owner.grid:Selected(icon)
    end)
    panel:Stack({ owner.grid })
    panel:SetFooter(FOOTER)
    owner:SetScript("OnHide", function()
        box:ClearFocus()
        if UI.IsMenuOpen() then UI.CloseMenus() end
    end)
    return owner
end

local function Show(owner)
    owner.names = nil
    if owner.provider then return Draw(owner) end
    Create(owner)
end

Page.HubSection = {
    id = "icons", group = "tools", order = 30, title = "Icon Search", icon = "hubIcons",
    build = Build,
    show = Show,
    onEscape = function(owner)
        local box = owner.search.box
        if (box:GetText() or "") == "" then return false end
        box:SetText("")
        Search(owner, "")
        return true
    end,
}
