local K = KLHSim

local function Try(what, fn)
    local ok, err = pcall(fn)
    K.True(ok, what .. ": " .. tostring(err))
    K.Pump(0.1)
    K.Clean(what)
end

local function Value(entry, info)
    if type(entry) == "function" then return entry(info) end
    return entry
end

local function Other(option, now)
    if option.type == "toggle" then return not now end
    if option.type == "range" then return now ~= option.min and option.min or option.max end
    if option.type == "select" then
        for key in pairs(Value(option.values) or {}) do
            if key ~= now then return key end
        end
    end
end

local function Sweep(args, path, seen)
    for key, option in pairs(args) do
        local here = path .. key
        if option.args then
            Sweep(option.args, here .. "/", seen)
        elseif type(option.get) == "function" and type(option.set) == "function" and not Value(option.disabled) and not Value(option.hidden) then
            local now = option.get()
            local other = Other(option, now)
            if other ~= nil then
                Try(here, function() option.set(nil, other) end)
                local read = option.get()
                Try(here .. " back", function() option.set(nil, now) end)
                -- The waypoint and price menus refuse tools that are not installed.
                if not (here:find("/provider$") and read == now) then K.Equal(other, read, here .. " after changing it") end
                K.Equal(now, option.get(), here .. " after putting it back")
                seen[#seen + 1] = here
            end
        end
    end
end

K.Test("every setting changes and changes back", function()
    K.EnableBossNotes(true)
    local seen = {}
    Sweep(KLH.OptionsRoot().args, "", seen)
    K.True(#seen >= 10, "only " .. #seen .. " settings tried")
end)

local function Buttons(frame, list)
    for _, child in ipairs({ frame:GetChildren() }) do
        if child:IsVisible() then
            if child:IsObjectType("Button") and child:IsEnabled() then list[#list + 1] = child end
            Buttons(child, list)
        end
    end
    return list
end

K.Test("every button on every page can be clicked", function()
    local clicked = 0
    for _, section in ipairs(KLH.Hub.Sections()) do
        K.EnableBossNotes(true)
        KLH.Hub.Open(section.id)
        K.Pump(0.5)
        local count = #Buttons(KLHHubWindow, {})
        for i = 1, count do
            KLH.Hub.Open(section.id)
            K.Pump(0.1)
            K.Equal(section.id, KLH.Hub.Current(), "page shown")
            local button = Buttons(KLHHubWindow, {})[i]
            if button then
                Try(("page %s, button %d (%s)"):format(section.id, i, button.GetText and button:GetText() or button:GetName() or "icon"),
                    function() button:Click() end)
                clicked = clicked + 1
            end
        end
        KLH.UI.CloseMenus()
    end
    K.True(clicked >= 60, "only " .. clicked .. " buttons")
end)

K.Test("everything on every page can be hovered", function()
    K.Later(function() KLH.Hub.Open("features") end)
    K.EnableBossNotes(true)
    for _, section in ipairs(KLH.Hub.Sections()) do
        KLH.Hub.Open(section.id)
        K.Pump(0.5)
        K.HoverAll(KLHHubWindow, "hover on " .. section.id)
        K.True(K.HoverAll(KLHHubWindow.pageHost, "hover on " .. section.id) > 1, section.id .. ": nothing reacts on the page")
    end
    for _, page in ipairs({ "general", "qol", KLH.OptionsPageId("MailKeep") }) do
        KLH.OpenOptions(page)
        K.Pump(0.3)
        K.HoverAll(KLHHubWindow, "hover on settings " .. page)
    end
end)
