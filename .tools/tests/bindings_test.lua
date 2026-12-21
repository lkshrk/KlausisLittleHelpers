addon("Core/Core.lua")
addon("Core/Bindings.lua")

local fh = assert(io.open("Bindings.xml", "r"))
local xml = fh:read("*a")
fh:close()
ok(not xml:find("[\128-\255]"), "Bindings.xml is ASCII")

local stack, bindings, byName, rootCount = {}, {}, {}, 0
for close, tag, attrs, selfClose in xml:gsub("<!%-%-.-%-%->", ""):gmatch("<(/?)([%w_]+)([^>]-)(/?)>") do
    if close == "/" then
        eq(table.remove(stack), tag, "closing tag matches: " .. tag)
    else
        if selfClose ~= "/" then
            if #stack == 0 then rootCount = rootCount + 1 end
            stack[#stack + 1] = tag
        end
        if tag == "Binding" then
            local b = {}
            for k, v in attrs:gmatch('([%w_]+)="([^"]*)"') do b[k] = v end
            b.selfClose = selfClose == "/"
            bindings[#bindings + 1] = b
            if b.name then byName[b.name] = b end
        end
    end
end
eq(#stack, 0, "every tag is closed"); eq(rootCount, 1, "one root element")
ok(xml:find("^%s*<Bindings>"), "the root is Bindings")
eq(#bindings, 4, "four bindings")

local b = bindings[1]
eq(b.name, "KLH_TOGGLE_REPFINDER")
eq(b.category, "BINDING_HEADER_KLH", "its own section in the keybindings")
eq(_G.BINDING_HEADER_KLH, "Klausi's Little Helpers", "section title")
eq(_G["BINDING_NAME_" .. b.name], "Toggle Rep Finder", "binding label")
local books = bindings[2]
eq(books.name, "KLH_TOGGLE_BOOKS")
eq(books.category, "BINDING_HEADER_KLH", "the books binding shares the section")
eq(_G["BINDING_NAME_" .. books.name], "Toggle Library Books", "books binding label")

local hubBinding = bindings[3]
eq(hubBinding.name, "KLH_TOGGLE_HUB")
eq(hubBinding.category, "BINDING_HEADER_KLH", "the hub binding shares the section")
eq(_G["BINDING_NAME_" .. hubBinding.name], "Toggle KLH Window", "hub binding label")
local hubBody = xml:match('<Binding name="KLH_TOGGLE_HUB"[^>]*>(.-)</Binding>')
ok(hubBody ~= nil, "hub binding has a run line")
eq(hubBody and hubBody:match("^%s*(.-)%s*$"), 'KLH.RunCommand("")')
local hubToggles = 0
ns.Hub = { Toggle = function() hubToggles = hubToggles + 1 end }
ns.Print = function() end
assert(loadstring(hubBody or ""))()
eq(hubToggles, 1, "the binding toggles the hub")
ns.Hub = nil

local conjured = byName["CLICK KLHConjuredTradeButton:LeftButton"]
ok(conjured ~= nil, "conjured trade clicks its secure button")
conjured = conjured or {}
eq(conjured.category, "BINDING_HEADER_KLH", "the conjured trade binding shares the section")
eq(_G["BINDING_NAME_CLICK KLHConjuredTradeButton:LeftButton"], "Trade Conjured Items", "conjured trade binding label")
eq(conjured.selfClose, true, "a click binding has no run line")

local body = xml:match('<Binding name="KLH_TOGGLE_REPFINDER"[^>]*>(.-)</Binding>')
ok(body ~= nil, "binding has a run line")
local toggles = 0
ns.RegisterSlashCommand("rep", function() toggles = toggles + 1 end)
local run = assert(loadstring(body))
run()
eq(toggles, 1, "the binding runs /klh rep")
run()
eq(toggles, 2, "each press toggles again")

local booksBody = xml:match('<Binding name="KLH_TOGGLE_BOOKS"[^>]*>(.-)</Binding>')
ok(booksBody ~= nil, "books binding has a run line")
local bookToggles = 0
ns.RegisterSlashCommand("books", function() bookToggles = bookToggles + 1 end)
assert(loadstring(booksBody or ""))()
eq(bookToggles, 1, "the binding runs /klh books")

local printed = {}
ns.Print = function(msg) printed[#printed + 1] = msg end
ns.RunCommand("nope")
ok(printed[1] and printed[1]:find("Unknown command nope", 1, true), "RunCommand reports unknown commands like /klh")

local function Client(forever)
    local savedBuild, savedKLH = _G.GetBuildInfo, _G.KLH
    _G.GetBuildInfo = function() return "1", "2", "3", forever and 16001 or 120001 end
    local fresh = {}
    addonInto("Core/Core.lua", fresh)
    addonInto("Core/Bindings.lua", fresh)
    _G.GetBuildInfo, _G.KLH = savedBuild, savedKLH
    fresh.printed = {}
    fresh.Print = function(msg) fresh.printed[#fresh.printed + 1] = msg end
    for _, spec in ipairs({ { key = "RepFinder", command = "rep" }, { key = "Books", command = "books" } }) do
        fresh.RegisterFeature({ key = spec.key, title = spec.key, commands = { spec.command }, enable = function() end })
        if fresh.features[spec.key] then fresh.RegisterSlashCommand(spec.command, function() fresh.ran = spec.command end) end
    end
    return fresh
end
for _, forever in ipairs({ true, false }) do
    local client = Client(forever)
    eq(client.IS_FOREVER, forever)
    ok(_G.BINDING_NAME_KLH_TOGGLE_BOOKS and _G.BINDING_NAME_KLH_TOGGLE_REPFINDER, "a nil name would show the raw action, so both clients keep the labels")
    for _, command in ipairs({ "rep", "books" }) do
        client.ran, client.printed = nil, {}
        client.RunCommand(command)
        if forever then
            eq(client.ran, command, "Forever runs /klh " .. command)
        else
            eq(client.ran, nil); eq(client.printed[1], "Not available on this client.", "retail says /klh " .. command .. " is not on this client")
        end
    end
    client.printed = {}
    client.RunCommand("nope")
    ok(client.printed[1] and client.printed[1]:find("Unknown command nope", 1, true), "an unknown command stays unknown")
end
