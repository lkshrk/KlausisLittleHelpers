local _, ns = ...

local KEY = "Prices"
local Pr = ns.Prices

local function Settings()
    return ns.GetSettings(KEY)
end

local function Suffix(row)
    if row.available then return "" end
    return row.missing and " (not installed)" or " (not available)"
end

local function Values()
    local values = { auto = "Automatic" }
    for _, row in ipairs(Pr.Providers()) do values[row.key] = row.label .. Suffix(row) end
    return values
end

local function Sorting()
    local list = { "auto" }
    for _, row in ipairs(Pr.Providers()) do list[#list + 1] = row.key end
    return list
end

local function Selectable(key)
    if key == "auto" then return true end
    for _, row in ipairs(Pr.Providers()) do
        if row.key == key then return row.available end
    end
    return false
end

local function Desc()
    local lines = { "Where KLH takes item prices from. Automatic takes the first one available, in the order listed." }
    for _, row in ipairs(Pr.Providers()) do
        if not row.available and row.reason then lines[#lines + 1] = row.label .. ": " .. row.reason end
    end
    local key, fellBack = Pr.Chosen()
    local using = Pr.Provider()
    if fellBack then
        local chosen = Pr.Get(key)
        lines[#lines + 1] = (chosen and chosen.label or key) .. " is not available; using " .. (using and using.label or "nothing") .. "."
    elseif using then
        lines[#lines + 1] = "In use: " .. using.label .. "."
    end
    return table.concat(lines, "\n")
end

local function Stored(key, default)
    local text = Settings()[key]
    return type(text) == "string" and text ~= "" and text or default
end

local TSM_OFF = "TradeSkillMaster is not loaded."

local function SourceInput(order, name, key, default, desc)
    return {
        type = "input", order = order, name = name,
        desc = function() return ns.Tsm.Available() and desc .. " Default: " .. default .. "." or TSM_OFF end,
        disabled = function() return not ns.Tsm.Available() end,
        get = function() return Stored(key, default) end,
        set = function(_, v)
            local text = type(v) == "string" and v:match("^%s*(.-)%s*$") or ""
            if text == "" then text = default end
            if not ns.Tsm.Valid(text) then
                ns.Print(("%s: TradeSkillMaster does not accept \"%s\". The old value is kept."):format(name, text))
                if ns.NotifyOptionsChanged then ns.NotifyOptionsChanged() end
                return
            end
            if Stored(key, default) == text then return end
            Settings()[key] = text
            Pr.ProviderChanged(true)
        end,
    }
end

ns.RegisterFeature({
    key = KEY,
    title = "Prices",
    description = "Chooses where KLH takes item prices from.",
    help = "Chooses where KLH takes item prices from: Auctionator or TradeSkillMaster. The Writ & Crate Planner uses it. With only one of the two installed, Automatic uses that one.",
    page = "general",
    pageOrder = 2,
    current = function()
        local using = Pr.Provider()
        return using and using.label
    end,
    alwaysOn = true,
    optional = { "Auctionator", "TradeSkillMaster" },
    defaults = { provider = "auto", tsmPrice = Pr.DEFAULT_PRICE, tsmUsual = Pr.DEFAULT_USUAL },
    enable = function()
        Pr.ProviderChanged()
        local loads = CreateFrame("Frame")
        loads:RegisterEvent("ADDON_LOADED")
        loads:SetScript("OnEvent", function() Pr.ProviderChanged() end)
    end,
    onReset = function() Pr.ProviderChanged(true) end,
    options = function()
        return {
            provider = {
                type = "select", order = 1, name = "Take prices from", desc = Desc,
                values = Values, sorting = Sorting,
                get = function()
                    local key = Settings().provider
                    return Pr.Get(key) and key or "auto"
                end,
                set = function(_, v)
                    if not Selectable(v) or Settings().provider == v then return end
                    Settings().provider = v
                    Pr.ProviderChanged()
                    if ns.NotifyOptionsChanged then ns.NotifyOptionsChanged() end
                end,
            },
            tsmPrice = SourceInput(2, "TSM price source", "tsmPrice", Pr.DEFAULT_PRICE,
                "The TradeSkillMaster price source or custom price that says what an item costs now."),
            tsmUsual = SourceInput(3, "TSM usual price source", "tsmUsual", Pr.DEFAULT_USUAL,
                "The TradeSkillMaster price source or custom price that today's prices are compared against."),
        }
    end,
})
