local ADDON_NAME, ns = ...

local function DetectForever()
    local build = _G.GetBuildInfo and select(4, _G.GetBuildInfo())
    return type(build) == "number" and build >= 16000 and build < 20000
end

local function DeepCopy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = DeepCopy(x) end
    return out
end

ns.ID = ADDON_NAME
ns.LABEL = "Klausi's Little Helpers"
ns.IS_FOREVER = DetectForever()
ns.features = {}
ns.featureOrder = {}
_G.KLH = ns

local db

function ns.StorageSchema()
    local version = 0
    return ns.Schema.New(version), version
end

local function Profile()
    if not db then
        local source = _G.KLH_Store
        if source == nil then source = {} end
        local schema = ns.StorageSchema()
        local migrated, err = schema:Migrate(source)
        if not migrated then error("KLH storage migration failed: " .. tostring(err)) end
        if migrated.database == nil then migrated.database = {} end
        if type(migrated.database) ~= "table" then error("KLH storage migration failed: invalid database") end
        local ace = _G.LibStub("AceDB-3.0")
        local registry, before = ace.db_registry, {}
        if registry then for entry in pairs(registry) do before[entry] = true end end
        local ok, initialized = pcall(function()
            local candidate = ace:New(migrated.database, { profile = { features = {} } }, true)
            local profile = candidate.profile
            assert(type(profile) == "table", "invalid profile")
            return candidate
        end)
        if not ok then
            if registry then
                for entry in pairs(registry) do
                    if not before[entry] then registry[entry] = nil end
                end
            end
            error("KLH storage initialization failed: " .. tostring(initialized))
        end
        _G.KLH_Store = migrated
        db = initialized
    end
    return db.profile
end

function ns.GetDB()
    Profile()
    return db
end

function ns.Print(msg)
    print("|cff0cd29dKLH:|r " .. tostring(msg))
end

function ns.Trim(text)
    if type(text) ~= "string" then return "" end
    return text:match("^%s*(.-)%s*$")
end

-- A feature missing from this table loads on no client.
ns.FEATURE_CLIENTS = {
    TustUIXPBar = "all",
    QuestieRXPSync = "all",
    TurnInRoute = "forever",
    WritCratePlanner = "forever",
    SoulstoneReminder = "all",
    LayerPrompt = "all",
    IconSearch = "all",
    RepFinder = "forever",
    MinimapButton = "all",
    FarmTracker = "all",
    RepTracker = "forever",
    Books = "forever",
    Guidance = "forever",
    Prices = "forever",
    CraftDemand = "forever",
    ConjuredTrade = "forever",
    MailKeep = "all",
    BossNotes = "all",
}

ns.CLIENT_COMMANDS = {
    rep = "RepFinder",
    repfarm = "RepTracker",
    books = "Books",
    writs = "WritCratePlanner",
    demand = "CraftDemand",
}

function ns.ClientAllows(key, isForever)
    local clients = ns.FEATURE_CLIENTS[key]
    if clients == "all" then return true end
    if clients == "forever" then return isForever == true end
    if clients == "retail" then return isForever ~= true end
    return false
end

function ns.MissingAddons(spec, isLoaded)
    local missing = {}
    for _, name in ipairs(spec.requires or {}) do
        if not isLoaded(name) then missing[#missing + 1] = name end
    end
    return missing
end

local function StripColors(s)
    s = s:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return (s:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end
ns.StripColors = StripColors

function ns.RequiresText(missing, title)
    local names = {}
    for i, name in ipairs(missing) do
        local t = title and title(name)
        t = type(t) == "string" and StripColors(t) or ""
        names[i] = t ~= "" and t or name
    end
    return "Requires: " .. table.concat(names, ", ")
end

function ns.AddonTitle(name)
    local get = _G.C_AddOns and _G.C_AddOns.GetAddOnMetadata
    if not get then return nil end
    local good, title = pcall(get, name, "Title")
    return good and title or nil
end

function ns.Relevant(spec)
    return spec.available == nil or spec.available() == true
end

--- Whether turning the feature on or off works without a reload.
function ns.SwitchesLive(spec)
    return spec.disable ~= nil or spec.live == true
end

function ns.ShouldEnable(spec, ctx)
    if not ns.ClientAllows(spec.key, ctx.isForever) or not ns.Relevant(spec) then return false end
    if #ns.MissingAddons(spec, ctx.isLoaded) > 0 then return false end
    return spec.alwaysOn == true or ctx.enabled == true
end

local commandOwner, readThrough, unlistedWarned = {}, {}, {}

local function ReadThrough(defaults)
    return { __index = function(t, k)
        local v = defaults[k]
        if type(v) == "table" then
            v = DeepCopy(v)
            rawset(t, k, v)
        end
        return v
    end }
end

--- Fills the entry Features/Modules.lua registered with what the feature's own folder brings.
local function Complete(entry, spec)
    entry.loaded = true
    if spec.hub and ns.HubContract then assert(ns.HubContract.Validate(spec.hub)) end
    for field, value in pairs(spec) do
        if field ~= "hub" then entry[field] = value end
    end
    for field, value in pairs(spec.hub or {}) do
        if field == "section" then
            for k, v in pairs(value) do entry.hub.section[k] = v end
        else
            entry.hub[field] = value
        end
    end
    if spec.defaults then readThrough[spec.key] = ReadThrough(spec.defaults) end
end

function ns.RegisterFeature(spec)
    assert(type(spec) == "table" and type(spec.key) == "string", "feature needs a key")
    assert(type(spec.enable) == "function" or spec.module, "feature needs enable()")
    local known = ns.features[spec.key]
    if known and known.module and not known.loaded then return Complete(known, spec) end
    assert(not known, "duplicate feature " .. spec.key)
    assert(spec.intro == nil or type(spec.intro.text) == "string", "feature " .. spec.key .. ": intro needs text")
    assert(spec.icon == nil or type(spec.icon) == "string", "feature " .. spec.key .. ": icon must be a UI.Textures name")
    if spec.launcher ~= nil then
        assert(type(spec.launcher) == "table" and type(spec.launcher.text) == "string"
            and type(spec.launcher.onClick) == "function", "feature launcher needs text and onClick()")
    end
    if ns.FEATURE_CLIENTS[spec.key] == nil then
        if not unlistedWarned[spec.key] then
            unlistedWarned[spec.key] = true
            ns.Print("Developer error: feature " .. spec.key .. " is missing from ns.FEATURE_CLIENTS and loads nowhere.")
        end
        return
    end
    if not ns.ClientAllows(spec.key, ns.IS_FOREVER) then
        for _, name in ipairs(spec.commands or {}) do commandOwner[name:lower()] = commandOwner[name:lower()] or spec.key end
        return
    end
    if ns.Hub then ns.Hub.AddFeature(spec) end
    ns.features[spec.key] = spec
    if spec.defaults then readThrough[spec.key] = ReadThrough(spec.defaults) end
    ns.featureOrder[#ns.featureOrder + 1] = spec.key
    for _, name in ipairs(spec.commands or {}) do commandOwner[name:lower()] = spec.key end
end

function ns.GetSettings(key)
    local all = Profile().features
    local s = all[key]
    if type(s) ~= "table" then
        s = {}
        all[key] = s
    end
    local mt = readThrough[key]
    if mt and getmetatable(s) == nil then setmetatable(s, mt) end
    return s
end

function ns.CharData(key)
    local root = ns.GetDB().char
    if type(root[key]) ~= "table" then root[key] = {} end
    return root[key]
end

function ns.IsEnabled(key)
    local spec = ns.features[key]
    if spec and spec.alwaysOn then return true end
    return ns.GetSettings(key).enabled == true
end

function ns.ResetFeature(key)
    Profile().features[key] = nil
end

local enabledAtLoad, enableFailed = {}, {}
function ns.WasEnabledAtLoad(key)
    return enabledAtLoad[key] == true
end
function ns.IsRunning(key)
    return ns.WasEnabledAtLoad(key)
end
function ns.EnableFailed(key)
    return enableFailed[key] == true
end

local function AddonLoaded(name)
    local fn = _G.C_AddOns and _G.C_AddOns.IsAddOnLoaded or _G.IsAddOnLoaded
    return fn and fn(name) == true or false
end
ns.AddonLoaded = AddonLoaded

local function Enable(spec)
    local key = spec.key
    enabledAtLoad[key] = true
    if spec.module and not spec.loaded and not (ns.LoadModule(spec.module) and spec.loaded) then
        enableFailed[key] = true
        return
    end
    enableFailed[key] = not xpcall(spec.enable, _G.geterrorhandler(), ns.GetSettings(key))
end

local function EnableFeatures()
    for _, key in ipairs(ns.featureOrder) do
        local spec = ns.features[key]
        local ctx = { isForever = ns.IS_FOREVER, isLoaded = AddonLoaded, enabled = ns.IsEnabled(key) }
        if ns.ShouldEnable(spec, ctx) then Enable(spec) end
    end
    if ns.HubFeatures then ns.HubFeatures.WatchHints() end
end

function ns.ApplyFeature(key)
    local spec = ns.features[key]
    if not (spec and ns.SwitchesLive(spec)) then return end
    local ctx = { isForever = ns.IS_FOREVER, isLoaded = AddonLoaded, enabled = ns.IsEnabled(key) }
    local should = ns.ShouldEnable(spec, ctx)
    if should and not enabledAtLoad[key] then
        Enable(spec)
    elseif enabledAtLoad[key] and not should then
        enabledAtLoad[key] = nil
        if spec.disable then xpcall(spec.disable, _G.geterrorhandler(), ns.GetSettings(key)) end
    else
        return
    end
    if ns.Hub then ns.Hub.Refresh() end
end

if _G.CreateFrame then
    local loader = _G.CreateFrame("Frame")
    loader:RegisterEvent("ADDON_LOADED")
    loader:RegisterEvent("PLAYER_LOGIN")
    loader:SetScript("OnEvent", function(self, event, name)
        if event == "ADDON_LOADED" then
            if name ~= ADDON_NAME then return end
            self:UnregisterEvent("ADDON_LOADED")
            ns.RegisterOptions()
        else
            self:UnregisterEvent("PLAYER_LOGIN")
            EnableFeatures()
        end
    end)
end

local commands, commandOrder = {}, {}

--- /klh <name> <rest> calls fn(rest).
function ns.RegisterSlashCommand(name, fn)
    assert(type(name) == "string" and type(fn) == "function", "slash command needs a name and a function")
    name = name:lower()
    assert(not commands[name], "duplicate slash command " .. name)
    commands[name] = fn
    commandOrder[#commandOrder + 1] = name
end

local function OpenedFirstTime()
    local ok, store = pcall(ns.GetDB)
    local global = ok and store and store.global
    if type(global) ~= "table" or global.hubIntroShown or not ns.HubFeatures then return false end
    ns.HubFeatures.Store()
    global.hubIntroShown = true
    return not ns.Hub.IsShown() and ns.Hub.Open("features")
end

function ns.PrintOff(key)
    ns.Print(ns.features[key].title .. " is off. Turn it on under /klh settings.")
end

local function OnSlash(msg)
    local name, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    if not name or name == "" then
        if ns.Hub then
            if not OpenedFirstTime() then ns.Hub.Toggle() end
        else
            ns.OpenOptions()
        end
        return
    end
    local fn = commands[name:lower()]
    local ownerKey = commandOwner[name:lower()] or ns.CLIENT_COMMANDS[name:lower()]
    local owner = ns.features[ownerKey or ""]
    local missing = owner and ns.MissingAddons(owner, AddonLoaded) or {}
    if fn then
        fn(rest)
    elseif #missing > 0 then
        ns.Print(owner.title .. ": " .. ns.RequiresText(missing, ns.AddonTitle))
    elseif ownerKey and not ns.ClientAllows(ownerKey, ns.IS_FOREVER) then
        ns.Print("Not available on this client.")
    elseif ns.EnableFailed(ownerKey) then
        ns.Print(owner.title .. " could not be loaded.")
    elseif owner and not ns.IsRunning(ownerKey) then
        ns.PrintOff(ownerKey)
    else
        ns.Print("Unknown command " .. name .. ". Known: " .. table.concat(commandOrder, ", ") .. ". /klh alone opens " .. ns.LABEL .. ".")
    end
end

ns.RegisterSlashCommand("settings", function() ns.OpenOptions() end)

ns.RunCommand = OnSlash

if _G.SlashCmdList then
    _G.SLASH_KLH1 = "/klh"
    _G.SlashCmdList.KLH = OnSlash
end
