local _, ns = ...

local GROUPS = {
    { id = "go", label = "Go" },
    { id = "track", label = "Track" },
    { id = "tools", label = "Tools" },
}

local SECTION_KEYS = {
    { "id", "string" }, { "group", "group" }, { "order", "number" }, { "title", "string" },
    { "build", "function" }, { "show", "function" },
    { "count", "function?" }, { "onEscape", "function?" }, { "refresh", "function?" },
}

local HELPER_KEYS = {
    { "state", "function?" }, { "running", "function?" }, { "toggle", "function?" }, { "open", "function?" },
}

local HUB_KEYS = { section = true, today = true, helper = true, running = true }

local function GroupKnown(id)
    for _, g in ipairs(GROUPS) do
        if g.id == id then return true end
    end
    return false
end

local function GroupText()
    local ids = {}
    for i, g in ipairs(GROUPS) do ids[i] = g.id end
    return table.concat(ids, ", ")
end

local function CheckKeys(t, kinds, path)
    local known = {}
    for _, spec in ipairs(kinds) do known[spec[1]] = true end
    local unknown = {}
    for key in pairs(t) do
        if not known[key] then unknown[#unknown + 1] = tostring(key) end
    end
    table.sort(unknown)
    if unknown[1] then return false, path .. "." .. unknown[1] .. " is not a known field" end
    for _, spec in ipairs(kinds) do
        local key, kind = spec[1], spec[2]
        local v = t[key]
        local optional = kind:sub(-1) == "?"
        local base = optional and kind:sub(1, -2) or kind
        local field = path .. "." .. key
        if v == nil then
            if not optional then return false, field .. " is required" end
        elseif base == "group" then
            if not GroupKnown(v) then return false, field .. " must be one of " .. GroupText() end
        elseif base == "string" then
            if type(v) ~= "string" or v == "" then return false, field .. " must be a non-empty string" end
        elseif base == "number" and (type(v) ~= "number" or v ~= v) then
            return false, field .. " must be a number"
        elseif type(v) ~= base then
            return false, field .. " must be a " .. base
        end
    end
    return true
end

local function Validate(hub)
    if hub == nil then return true end
    if type(hub) ~= "table" then return false, "hub must be a table" end
    local unknown = {}
    for key in pairs(hub) do
        if not HUB_KEYS[key] then unknown[#unknown + 1] = tostring(key) end
    end
    table.sort(unknown)
    if unknown[1] then return false, "hub." .. unknown[1] .. " is not a known field" end
    if hub.section ~= nil then
        if type(hub.section) ~= "table" then return false, "hub.section must be a table" end
        local good, err = CheckKeys(hub.section, SECTION_KEYS, "hub.section")
        if not good then return false, err end
    end
    if hub.today ~= nil and type(hub.today) ~= "function" then return false, "hub.today must be a function" end
    if hub.running ~= nil and type(hub.running) ~= "function" then return false, "hub.running must be a function" end
    local helper = hub.helper
    if helper ~= nil and helper ~= false then
        if type(helper) ~= "table" then return false, "hub.helper must be a table or false" end
        local good, err = CheckKeys(helper, HELPER_KEYS, "hub.helper")
        if not good then return false, err end
        if helper.running and not helper.toggle then return false, "hub.helper.toggle is required when hub.helper.running is set" end
        if helper.toggle and not helper.running then return false, "hub.helper.running is required when hub.helper.toggle is set" end
    end
    return true
end

ns.HubContract = { GROUPS = GROUPS, Validate = Validate }
