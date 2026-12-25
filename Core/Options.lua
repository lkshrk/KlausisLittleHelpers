local _, ns = ...

local RELOAD_POPUP = "KLH_RELOAD"

local function Prefix(text, desc)
    if not text then return desc end
    if type(desc) == "function" then
        return function(...)
            local d = desc(...)
            if d and d ~= "" then return text .. "\n" .. d end
            return text
        end
    end
    if desc and desc ~= "" then return text .. "\n" .. desc end
    return text
end

local function AskReload(key)
    if ns.IsEnabled(key) == ns.WasEnabledAtLoad(key) then return end
    if _G.StaticPopup_Show then _G.StaticPopup_Show(RELOAD_POPUP) end
end

local function ApplyOrAsk(key)
    if ns.SwitchesLive(ns.features[key]) then ns.ApplyFeature(key) else AskReload(key) end
end

local function ApplyChanges()
    for _, key in ipairs(ns.featureOrder) do
        if not ns.features[key].alwaysOn then ApplyOrAsk(key) end
    end
end

local function OnProfileSwap()
    ApplyChanges()
    for _, key in ipairs(ns.featureOrder) do
        local spec = ns.features[key]
        if spec.onReset and ns.IsRunning(key) then spec.onReset() end
    end
    if ns.Hub then ns.Hub.RestorePosition() end
    if ns.OptionsWindow then ns.OptionsWindow.DropPending() end
    ns.NotifyOptionsChanged()
end

local function DisplayName(ctx, name)
    local t = ctx.title and ctx.title(name)
    t = type(t) == "string" and ns.StripColors(t) or ""
    return t ~= "" and t or name
end

local function OptionalReason(reason, name)
    if type(reason) == "table" then reason = reason[name] end
    return type(reason) == "string" and reason ~= "" and reason or nil
end

local function OptionalText(spec, ctx)
    local names, missing = {}, {}
    for i, name in ipairs(spec.optional or {}) do
        names[i] = DisplayName(ctx, name)
        if not ctx.isLoaded(name) then missing[#missing + 1] = names[i] end
    end
    if #names == 0 then return nil end
    if #missing == 0 then return "Uses " .. table.concat(names, ", ") .. " if installed." end
    local reasons, byReason, plain = {}, {}, {}
    for _, name in ipairs(spec.optional) do
        if not ctx.isLoaded(name) then
            local reason = OptionalReason(spec.optionalReason, name)
            if reason then
                if not byReason[reason] then reasons[#reasons + 1] = reason; byReason[reason] = {} end
                local list = byReason[reason]
                list[#list + 1] = DisplayName(ctx, name)
            else
                plain[#plain + 1] = DisplayName(ctx, name)
            end
        end
    end
    if #reasons == 0 then return "Uses " .. table.concat(names, ", ") .. " if installed (not loaded)." end
    local lines = {}
    for _, reason in ipairs(reasons) do
        lines[#lines + 1] = "Install " .. table.concat(byReason[reason], ", ") .. " for " .. reason .. "."
    end
    if #plain > 0 then lines[#lines + 1] = "Uses " .. table.concat(plain, ", ") .. " if installed (not loaded)." end
    return table.concat(lines, " ")
end

local GREY = "|cff808080"

local function UsesLine(target)
    return function()
        return target.title .. ": " .. (target.current() or "none available") .. " (change under General)."
    end
end

local function GateArgs(args, requires)
    for _, arg in pairs(args) do
        if arg.type == "group" then
            GateArgs(arg.args or {}, requires)
        elseif arg.type ~= "description" and arg.type ~= "header" then
            arg.reason = arg.reason or requires
        end
        arg.disabled = true
    end
end

local function FeatureGroup(spec, index, ctx, features)
    local key = spec.key
    local args = spec.options and spec.options(ctx.settings and ctx.settings(key)) or {}
    if not spec.alwaysOn then
        args.enabled = {
            type = "toggle", order = 0.5, width = "normal",
            name = "Enable " .. spec.title, desc = spec.description,
            get = function() return ns.IsEnabled(key) end,
            set = function(_, v)
                ns.GetSettings(key).enabled = v or nil
                ApplyOrAsk(key)
                if ns.SwitchesLive(spec) then ns.NotifyOptionsChanged() end
            end,
        }
    end
    local missing = ns.MissingAddons(spec, ctx.isLoaded)
    local requires = #missing > 0 and ns.RequiresText(missing, ctx.title) or nil
    if requires then
        GateArgs(args, requires)
        args.requires = { type = "description", order = 0.25, name = requires }
    end
    if spec.help then
        args.help = { type = "description", order = 0.2, fontSize = "medium", name = spec.help }
    end
    local optional = OptionalText(spec, ctx)
    if optional then
        args.optional = { type = "description", order = 0.3, name = optional, merge = true }
    end
    for i, used in ipairs(spec.uses or {}) do
        local target = features and features[used]
        if target and type(target.current) == "function" and ns.ClientAllows(used, ctx.isForever) then
            args["uses_" .. used] = { type = "description", order = 0.4 + i / 100, name = UsesLine(target), merge = true }
        end
    end
    local title = spec.page == nil and spec.pageTitle or spec.title
    return {
        type = "group", order = index, inline = true, feature = true, note = requires,
        name = requires and (GREY .. title .. "|r") or title,
        desc = Prefix(requires, spec.description),
        args = args,
    }, requires
end

local function AddToSection(holder, key, index, group)
    local base = index * 1000
    holder.args[key .. "_header"] = { type = "header", order = base, name = group.name, desc = group.desc,
        feature = true, note = group.note }
    for argKey, arg in pairs(group.args) do
        arg.order = base + 1 + (type(arg.order) == "number" and arg.order or 0) * 10
        holder.args[key .. "_" .. argKey] = arg
    end
end

local function AddonVersion()
    local meta = (_G.C_AddOns and _G.C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
    local version = meta and meta(ns.ID, "Version")
    if type(version) ~= "string" or version == "" then return "unknown" end
    return version
end

local function AboutText(ctx)
    local lines = {
        ns.LABEL .. " " .. (ctx.version or AddonVersion()),
        "Small helpers for questing, routes and professions.",
        "",
        "/klh opens Klausi's Little Helpers.",
        "/klh settings opens this window.",
        "/klh <command> runs a feature command; a wrong name lists the known ones.",
        "A feature whose addons are missing stays greyed with a Requires line.",
        "This window is also under Esc > Options > AddOns.",
    }
    return table.concat(lines, "\n")
end

local SHARED = { tracking = { name = "Tracking", order = 5 }, qol = { name = "QoL", order = 900 } }

local function PageKind(spec)
    if spec.page == "general" or SHARED[spec.page or ""] then return spec.page end
    return "own"
end

function ns.OptionsPageId(key, features)
    local spec = (features or ns.features)[key]
    if not spec then return nil end
    local kind = PageKind(spec)
    return kind == "own" and key or kind
end

function ns.OpenFeatureOptions(key)
    local id = ns.OptionsPageId(key)
    ns.OpenOptions(id, id ~= key and key or nil)
end

local UNLISTED, LAST = 100, 9000

function ns.BuildOptionsTable(features, order, ctx)
    local gated = {}
    local general = {}
    local args = { general = { type = "group", order = 1, name = "General", args = general } }
    for index, key in ipairs(order) do
        local spec = features[key]
        if spec and ns.ClientAllows(spec.key, ctx.isForever) and ns.Relevant(spec) then
            local group, requires = FeatureGroup(spec, index, ctx, features)
            local kind = PageKind(spec)
            local rank = type(spec.pageOrder) == "number" and spec.pageOrder or UNLISTED + index
            if kind == "general" then
                group.order = 1 + rank
                general[key] = group
            elseif SHARED[kind] then
                args[kind] = args[kind] or { type = "group", order = SHARED[kind].order, name = SHARED[kind].name, args = {} }
                AddToSection(args[kind], key, rank, group)
            else
                group.order, group.inline = 1 + rank, nil
                args[key] = group
            end
            if requires then gated[#gated + 1] = spec.title .. ": " .. requires end
        end
    end
    if #gated > 0 then
        general.unavailable = { type = "description", order = LAST, fontSize = "medium", name = table.concat(gated, "\n") }
    end
    if ctx.profiles then
        ctx.profiles.order = LAST
        args.profiles = ctx.profiles
    end
    args.about = {
        type = "group", order = LAST + 1, name = "About",
        args = { text = { type = "description", order = 1, fontSize = "medium", name = AboutText(ctx) } },
    }
    return { type = "group", name = ns.LABEL, childGroups = "tab", args = args }
end

local function RegisterReloadPopup()
    if not _G.StaticPopupDialogs then return end
    _G.StaticPopupDialogs[RELOAD_POPUP] = {
        text = "Turning a Klausi's Little Helpers feature on or off takes effect after a reload.",
        button1 = "Reload",
        button2 = "Later",
        OnAccept = function() _G.ReloadUI() end,
        -- A click raises the toplevel DIALOG options window over a DIALOG popup.
        OnShow = function(dialog) dialog:SetFrameStrata("FULLSCREEN_DIALOG") end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
    }
end

-- Leave Blizzard's settings first and open a frame later, once its close has run.
local function OpenFromSettingsNow()
    local panel = _G.SettingsPanel
    if panel and panel:IsShown() then
        if panel.Close then
            panel:Close(true)
        elseif _G.HideUIPanel then
            _G.HideUIPanel(panel)
        else
            panel:Hide()
        end
    end
    if _G.C_Timer and _G.C_Timer.After then
        _G.C_Timer.After(0, ns.OpenOptions)
    else
        ns.OpenOptions()
    end
end

function ns.OpenFromSettings()
    if ns.UI and ns.UI.Defer then
        ns.UI.Defer("KLH_OpenFromSettings", OpenFromSettingsNow)
    else
        OpenFromSettingsNow()
    end
end

local function RegisterBlizzardEntry()
    local settings = _G.Settings
    if not (settings and settings.RegisterCanvasLayoutCategory and settings.RegisterAddOnCategory) then return end
    local panel = _G.CreateFrame("Frame")
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(ns.LABEL)
    local button = _G.CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    button:SetSize(240, 24)
    button:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -12)
    button:SetText("Open " .. ns.LABEL)
    button:SetScript("OnClick", function() ns.OpenFromSettings() end)
    settings.RegisterAddOnCategory(settings.RegisterCanvasLayoutCategory(panel, ns.LABEL))
end

function ns.RegisterOptions()
    local LibStub = _G.LibStub
    local db = ns.GetDB()
    local ctx = {
        isForever = ns.IS_FOREVER,
        isLoaded = ns.AddonLoaded,
        title = ns.AddonTitle,
        settings = ns.GetSettings,
        profiles = LibStub("AceDBOptions-3.0"):GetOptionsTable(db),
    }
    for _, event in ipairs({ "OnProfileChanged", "OnProfileCopied", "OnProfileReset" }) do
        db.RegisterCallback(ns, event, OnProfileSwap)
    end
    function ns.OptionsRoot()
        return ns.BuildOptionsTable(ns.features, ns.featureOrder, ctx)
    end
    RegisterReloadPopup()
    RegisterBlizzardEntry()
end
