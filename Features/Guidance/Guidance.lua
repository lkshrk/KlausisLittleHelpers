local _, ns = ...

local KEY, ROUTE = "Guidance", "TurnInRoute"
local Wp = ns.Waypoints

local function Settings()
    return ns.GetSettings(KEY)
end

local function Suffix(row)
    if row.available then return "" end
    return row.missing and " (not installed)" or " (not available)"
end

local function Values()
    local values = { auto = "Automatic" }
    for _, row in ipairs(Wp.Providers()) do values[row.key] = row.label .. Suffix(row) end
    return values
end

local function Sorting()
    local list = { "auto" }
    for _, row in ipairs(Wp.Providers()) do list[#list + 1] = row.key end
    return list
end

local function Selectable(key)
    if key == "auto" then return true end
    for _, row in ipairs(Wp.Providers()) do
        if row.key == key then return row.available end
    end
    return false
end

local function Label(key)
    for _, row in ipairs(Wp.Providers()) do
        if row.key == key then return row.label end
    end
    return key
end

local function Desc()
    local lines = { "What shows the waypoints and the arrow. Automatic takes the first one available, in the order listed." }
    for _, row in ipairs(Wp.Providers()) do
        if not row.available and row.reason then lines[#lines + 1] = row.label .. ": " .. row.reason end
    end
    local key, fellBack = Wp.Chosen()
    if fellBack then
        local using = Wp.Provider()
        lines[#lines + 1] = Label(key) .. " is not available; using " .. (using and using.label or "nothing") .. "."
    end
    return table.concat(lines, "\n")
end

ns.RegisterFeature({
    key = KEY,
    title = "Waypoints",
    description = "Chooses what shows the waypoints and the arrow.",
    help = "What shows KLH's waypoints and arrow for the Route, Reputation and Library Books, and how a route treats the waypoints already set.",
    page = "general",
    pageOrder = 1,
    current = function()
        local using = Wp.Provider()
        return using and using.label
    end,
    alwaysOn = true,
    optional = { "TomTom", "ShortestPathForever", "EllesmereUIQoL" },
    defaults = { provider = "auto" },
    enable = function()
        Wp.ProviderChanged()
        local loads = CreateFrame("Frame")
        loads:RegisterEvent("ADDON_LOADED")
        loads:SetScript("OnEvent", function() Wp.ProviderChanged() end)
    end,
    onReset = function() Wp.ProviderChanged() end,
    options = function()
        return {
            provider = {
                type = "select", order = 1, name = "Show waypoints with", desc = Desc,
                values = Values, sorting = Sorting,
                get = function() return Settings().provider end,
                set = function(_, v)
                    if not Selectable(v) or Settings().provider == v then return end
                    Settings().provider = v
                    Wp.ProviderChanged()
                    if ns.NotifyOptionsChanged then ns.NotifyOptionsChanged() end
                end,
            },
            routeMarks = {
                type = "select", order = 2, name = "Route Waypoints", arg = { feature = ROUTE, key = "waypoints" },
                desc = function()
                    if not Wp.Can("marks") then return Wp.ManyMarksReason() end
                    return "Add keeps the waypoints KLH already set. Replace clears KLH's own waypoints first; waypoints from other addons stay."
                end,
                disabled = function() return not Wp.Can("marks") end,
                values = { add = "Add to KLH's waypoints", replace = "Replace KLH's waypoints" }, sorting = { "add", "replace" },
                get = function() return ns.GetSettings(ROUTE).waypoints or "add" end,
                set = function(_, v) ns.GetSettings(ROUTE).waypoints = v end,
            },
        }
    end,
})
