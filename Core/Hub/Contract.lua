local _, ns = ...

local GROUPS = {
    { id = "go", label = "Go" },
    { id = "track", label = "Track" },
    { id = "tools", label = "Tools" },
    { id = "settings" },
}

local SECTION_KEYS = {
    { "id", "string" }, { "group", "group" }, { "order", "number" }, { "title", "string" },
    { "build", "function" }, { "show", "function" },
    { "count", "function?" }, { "onEscape", "function?" }, { "refresh", "function?" }, { "icon", "string?" },
    { "listMissing", "boolean?" },
}

local HELPER_KEYS = {
    { "state", "function?" }, { "running", "function?" }, { "toggle", "function?" }, { "open", "function?" }, { "hint", "string?" },
}

local HUB_KEYS = { section = true, today = true, helper = true, running = true, progress = true }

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
    if hub.progress ~= nil and type(hub.progress) ~= "function" then return false, "hub.progress must be a function" end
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

local function Str(v)
    local s = ns.Plain.Text(v)
    if s and s ~= "" then return s end
end

local function Num(v)
    local n = ns.Plain.Number(v)
    if n and n == n and n ~= math.huge and n ~= -math.huge then return n end
end

local function Text(v)
    local n = not Str(v) and Num(v)
    if n and n == math.floor(n) then return ns.Numbers.Format(n) end
    return Str(v) or (n and tostring(n)) or nil
end

local function Tbl(v)
    if type(v) == "table" then return v end
end

local function Fn(v)
    if type(v) == "function" then return v end
end

local function IconFile(v)
    return Num(v) or Str(v)
end

local function Pick(t, out, strings)
    for _, key in ipairs(strings) do out[key] = Str(t[key]) end
    out.target = Tbl(t.target)
    out.icon = Str(t.icon)
    out.iconFile = IconFile(t.iconFile)
    out.detail = Str(t.detail)
    out.value = Text(t.value)
end

local function Action(a)
    if type(a) ~= "table" then return nil end
    local icon, verb, run = Str(a.icon), Str(a.verb), Fn(a.run)
    if icon and verb and run then return { icon = icon, verb = verb, detail = Str(a.detail), run = run } end
end

local function Bar(b)
    if type(b) ~= "table" then return nil end
    local cur, max = Num(b.cur), Num(b.max)
    if cur and max and max > 0 then return { cur = cur, max = max, reaction = Num(b.reaction) } end
end

local function Line(t)
    if type(t) ~= "table" or not Str(t.text) then return nil end
    local out = { text = t.text }
    Pick(t, out, { "color", "section", "valueColor" })
    out.action = Action(t.action)
    return out
end

local function Entry(t)
    if type(t) ~= "table" or not Str(t.text) then return nil end
    local out = { text = t.text }
    Pick(t, out, { "section" })
    out.bar = Bar(t.bar)
    local paused = ns.Plain.Value(t.paused)
    if type(paused) == "boolean" then out.paused = paused end
    out.pause, out.stop = Fn(t.pause), Fn(t.stop)
    return out
end

local function Ticks(list)
    if type(list) ~= "table" then return nil end
    local out = {}
    for _, v in ipairs(list) do
        if Num(v) and v >= 0 and v <= 1 then out[#out + 1] = v end
    end
    if out[1] then return out end
end

local function Cell(t)
    if type(t) ~= "table" then return nil end
    local title, value = Str(t.title), Text(t.value)
    if not title or not value then return nil end
    local out = { title = title, value = value, valueColor = Str(t.valueColor), detail = Str(t.detail), detail2 = Str(t.detail2),
        tip = Str(t.tip), section = Str(t.section), target = Tbl(t.target), ticks = Ticks(t.ticks) }
    local cur, max = Num(t.cur), Num(t.max)
    if cur and max and max > 0 then out.cur, out.max = cur, max end
    return out
end

local function Count(text, style)
    text = Str(text)
    if text then return text, Str(style) end
end

local function CountColor(style)
    if style == "done" then return "green" end
    return style or "grey"
end

ns.HubContract = { GROUPS = GROUPS, CountColor = CountColor, Validate = Validate, Line = Line, Entry = Entry, Cell = Cell, Count = Count }
