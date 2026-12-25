local SHARED = "^Core/UI/"
local RAW_BUTTONS = {
    ["Core/Options.lua"] = { 1, "Blizzard AddOns panel entry, native settings look" },
    ["Core/Widgets/Checkbox.lua"] = { 1, "the checkbox hit area over its whole cell" },
    ["Core/Widgets.lua"] = { 1, "K.DropdownFace: the dropdown field face over the surface (settings dropdowns, list mode picker)" },
    ["Core/OptionsSidebar.lua"] = { 1, "settings category rows" },
    ["Features/RepFinder/UI/Style.lua"] = { 1, "page arrows, skinned as buttons" },
    ["Features/RepFinder/UI/QuestRow.lua"] = { 3, "quest rows, rep hover box, loss icon hover" },
    ["Features/RepFinder/UI/StepRow.lua"] = { 1, "chain step rows" },
    ["Features/RepFinder/UI/FactionRow.lua"] = { 1, "overview faction row" },
    ["Features/RepFinder/UI/ItemEntry.lua"] = { 1, "item entry with tooltip and link click" },
    ["Features/RepFinder/UI/DetailPage.lua"] = { 1, "loss icon hover" },
    ["Features/RepFinder/UI/RewardsPage.lua"] = { 2, "reward rows and price hover" },
    ["Features/Books/UI/BookRow.lua"] = { 1, "book rows" },
    ["Features/TurnInRoute/RouteStopRow.lua"] = { 1, "route stop rows" },
    ["Core/Hub/Rail.lua"] = { 2, "rail lines (section and running) and the +N more slot" },
    ["Features/WritCrate/UI/OptionRow.lua"] = { 1, "plan option rows" },
    ["Features/WritCrate/UI/Controls.lua"] = { 3, "target host skinned as a button, standing arrow inside it, the standing line click area" },
}
local TEMPLATED_RAW = { ["Core/Options.lua"] = true }
local SECURE = 'CreateFrame%("Button",[^\n]-"SecureActionButtonTemplate"%)'

local function Unsecured(text)
    return (text:gsub(SECURE, ""))
end
local SKIN_API = "Core/Skin.lua"

local function Sources()
    local out = {}
    local toc = assert(assert(loadfile(".tools/tests/toc.lua"))().Open())
    for line in toc:lines() do
        local path = line:match("^(Core\\%S+%.lua)") or line:match("^(Features\\%S+%.lua)")
        if path then out[#out + 1] = (path:gsub("\\", "/")) end
    end
    toc:close()
    return out
end

local function Count(text, pattern)
    local n = 0
    for _ in text:gmatch(pattern) do n = n + 1 end
    return n
end

local function RawFinding(path, text)
    text = Unsecured(text)
    local raw = Count(text, 'CreateFrame%("Button"') + Count(text, 'CreateFrame%("CheckButton"')
    local allowed = RAW_BUTTONS[path]
    return raw ~= (allowed and allowed[1] or 0)
end
ok(RawFinding("Core/Hub/Seed.lua", 'local b = CreateFrame("Button", nil, p)'), "seeded: an unlisted raw button in a Hub file is flagged")
ok(not RawFinding("Core/Hub/Seed.lua", "local b = 1"), "and a clean one is not")
ok(not RawFinding("Features/Seed.lua", 'local b = CreateFrame("Button", NAME, UIParent, "SecureActionButtonTemplate")'), "a secure action button is exempt by category")
ok(RawFinding("Features/Seed.lua", 'local s = CreateFrame("Button", NAME, UIParent, "SecureActionButtonTemplate")\nlocal b = CreateFrame("Button", nil, p)'), "seeded: a raw button beside a secure one is still flagged")

local seen = {}
for _, path in ipairs(Sources()) do
    local f = io.open(path, "r")
    ok(f, path .. " readable")
    if f and not path:find(SHARED) then
        local text = Unsecured(f:read("*a"))
        local raw = Count(text, 'CreateFrame%("Button"') + Count(text, 'CreateFrame%("CheckButton"')
        local allowed = RAW_BUTTONS[path]
        if raw > 0 or allowed then
            seen[path] = true
            eq(raw, allowed and allowed[1] or 0, path .. ": raw buttons must use UI.Style.Button or be listed with a reason")
        end
        ok(path == SKIN_API or not text:find("SkinPageButton", 1, true), path .. ": buttons share the Button skin, not EUI's page button")
        if not TEMPLATED_RAW[path] then
            ok(not text:find('CreateFrame%("Button",[^\n]*Button[%w]*Template"'), path .. ": templated buttons go through UI.Style.Button")
        end
    end
    if f then f:close() end
end
for path in pairs(RAW_BUTTONS) do ok(seen[path], path .. " is listed but has no raw buttons") end

local STRETCH = "UIMenuButtonStretchTemplate"

local function Args(call)
    local out, depth, start, quote = {}, 0, 2, nil
    for i = 2, #call - 1 do
        local c = call:sub(i, i)
        if quote then
            if c == quote then quote = nil end
        elseif c == "\"" or c == "'" then quote = c
        elseif c == "(" or c == "{" then depth = depth + 1
        elseif c == ")" or c == "}" then depth = depth - 1
        elseif c == "," and depth == 0 then
            out[#out + 1] = call:sub(start, i - 1):match("^%s*(.-)%s*$")
            start = i + 1
        end
    end
    out[#out + 1] = call:sub(start, #call - 1):match("^%s*(.-)%s*$")
    return out
end

local function Locals(text)
    local map = {}
    for names, values in ("\n" .. text):gmatch("\nlocal ([%w_, ]+) = ([^\n]+)") do
        local list = Args("(" .. values:gsub("%s*%-%-.*$", "") .. ")")
        local i = 0
        for name in names:gmatch("[%w_]+") do
            i = i + 1
            map[name] = list[i]
        end
    end
    return map
end

local function Field(opts, name, locals)
    local raw = opts:match("[{,]%s*" .. name .. "%s*=%s*([^,}\n]+)")
    if not raw then return nil end
    raw = raw:match("^(.-)%s*$")
    local hops = 0
    while locals[raw] and hops < 4 do raw, hops = locals[raw], hops + 1 end
    return raw:match('^"(.*)"$') or tonumber(raw) or raw
end

local function Contract(text)
    local bad, locals = {}, Locals(text)
    for call in text:gmatch("[%.:]Button(%b())") do
        local opts = Args(call)[2] or ""
        local template, height = Field(opts, "template", locals), Field(opts, "height", locals)
        if template ~= STRETCH then bad[#bad + 1] = "template " .. tostring(template) end
        if height ~= nil and height ~= 22 then bad[#bad + 1] = "height " .. tostring(height) end
        if opts:find("tab%s*=%s*true") then bad[#bad + 1] = "tab = true" end
    end
    for call in text:gmatch("UI%.IconButton(%b())") do
        local opts = Args(call)[2] or ""
        local size, icon = Field(opts, "size", locals), Field(opts, "iconSize", locals)
        if size ~= 16 and size ~= 20 then bad[#bad + 1] = "icon button size " .. tostring(size) end
        if icon ~= nil and (type(icon) ~= "number" or type(size) ~= "number" or icon > size) then bad[#bad + 1] = "icon size " .. tostring(icon) end
    end
    return bad
end

local seed = table.concat(Contract(table.concat({
    'local TALL = 24',
    'local ok = S.Button(p, { text = "a", template = "UIMenuButtonStretchTemplate" })',
    'local b1 = S.Button(p, { text = "b", template = "UIPanelButtonTemplate" })',
    'local b2 = R.UI.Style.Button(p, { text = "c", height = TALL, template = "UIMenuButtonStretchTemplate" })',
    'local b3 = S.Button(p, { text = "d", tab = true, template = "UIMenuButtonStretchTemplate" })',
    'local i1 = UI.IconButton(p, { icon = "gear", size = 24 })',
    'local i2 = UI.IconButton(p, { icon = "gear", size = 16, iconSize = 18 })',
}, "\n")), "; ")
eq(seed, "template UIPanelButtonTemplate; height 24; tab = true; icon button size 24; icon size 18",
    "seeded: a panel template, a tall button, a tab, an odd icon button size and an oversized icon are flagged")

local function InContractScope(path)
    return path:find("^Features/RepFinder/") or path:find("^Features/Books/") or path:find("^Features/WritCrate/UI/%a+%.lua$") or path:find("^Features/CraftDemand/UI/%a+%.lua$") or path:find("^Core/Hub/") or path == "Features/TurnInRoute/RoutePage.lua" or path == "Features/TurnInRoute/RouteStopRow.lua" or path == "Features/TurnInRoute/RouteSourcesPanel.lua" or path == "Features/TurnInRoute/RouteStopItems.lua" or path == "Features/TurnInRoute/RouteCurrentStop.lua" or path == "Features/TurnInRoute/RouteStopColumns.lua" or path == "Features/TurnInRoute/RouteStart.lua" or path == "Features/TurnInRoute/RouteStopsPanel.lua" or path == "Core/UI/HideToggle.lua" or path == "Core/UI/MarkButton.lua" or path == "Core/Widgets.lua" or path:find("^Core/Widgets/[^/]+%.lua$") or path == "Core/OptionsWindow.lua" or path == "Core/OptionsSidebar.lua"
        or path:find("^Core/UI/Grid%.lua$") or path:find("^Core/UI/TitleBand%.lua$") or path:find("^Core/UI/Panel%.lua$") or path:find("^Core/UI/TwoLineRow%.lua$") or path:find("^Core/UI/TableRow%.lua$") or path:find("^Core/UI/ColumnHeader%.lua$") or path:find("^Core/UI/FilterButton%.lua$") or path:find("^Core/UI/StatCell%.lua$") or path:find("^Core/UI/FactLine%.lua$")
end
ok(InContractScope("Core/UI/Panel.lua"), "the board parts are in the contract scan")
ok(InContractScope("Core/Hub/Seed.lua"), "seeded: a Core/Hub file is in the contract scan")
ok(InContractScope("Core/Widgets/Seed.lua") and InContractScope("Core/Widgets.lua") and InContractScope("Core/OptionsWindow.lua") and InContractScope("Core/OptionsSidebar.lua"), "the settings widgets and page are in the contract scan")
ok(InContractScope("Features/WritCrate/UI/Controls.lua") and InContractScope("Features/WritCrate/UI/AHButton.lua"), "the Writ page files and the AH button are in the contract scan")
ok(#Contract('local b = UI.IconButton(p, { icon = "gear", size = 24 })') > 0, "seeded: a Hub icon button of 24 px is flagged")
local scanned, books, hubFiles = 0, 0, {}
for _, path in ipairs(Sources()) do
    if InContractScope(path) then
        local f = assert(io.open(path, "r"))
        local text = f:read("*a")
        f:close()
        local _, calls = text:gsub("[%.:]Button%(", "")
        local _, icons = text:gsub("UI%.IconButton%(", "")
        scanned = scanned + calls + icons
        local bad = Contract(text)
        ok(#bad == 0, path .. ": Rep Finder and book window buttons are 22 px stretch buttons, icon buttons 16 or 20: " .. table.concat(bad, "; "))
        if path:find("^Features/Books/") then books = books + calls + icons end
        if path:find("^Core/Hub/") then hubFiles[#hubFiles + 1] = path end
    end
end
ok(scanned >= 8, "the contract scan found the Rep Finder button calls: " .. scanned)
eq(table.concat(hubFiles, ","), "Core/Hub/Contract.lua,Core/Hub/Hub.lua,Core/Hub/Rail.lua,Core/Hub/Window.lua,Core/Hub/Settings.lua,Core/Hub/Today.lua,Core/Hub/TodayReady.lua,Core/Hub/TodayRunning.lua,Core/Hub/Helpers.lua,Core/Hub/Features.lua,Core/Hub/FeatureHints.lua", "the contract scan covers the hub files")
ok(books >= 2, "the contract scan found the book window's Route button and row pin: " .. books)
