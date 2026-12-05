addon("Core/Core.lua")
addon("Core/Bindings.lua")

local fh = assert(io.open("Bindings.xml", "r"))
local xml = fh:read("*a")
fh:close()
ok(not xml:find("[\128-\255]"), "Bindings.xml is ASCII")

local stack, bindings, rootCount = {}, {}, 0
for close, tag, attrs, selfClose in xml:gsub("<!%-%-.-%-%->", ""):gmatch("<(/?)([%w_]+)([^>]-)(/?)>") do
    if close == "/" then
        eq(table.remove(stack), tag, "closing tag matches: " .. tag)
    elseif selfClose ~= "/" then
        if #stack == 0 then rootCount = rootCount + 1 end
        stack[#stack + 1] = tag
        if tag == "Binding" then
            local b = {}
            for k, v in attrs:gmatch('([%w_]+)="([^"]*)"') do b[k] = v end
            bindings[#bindings + 1] = b
        end
    end
end
eq(#stack, 0, "every tag is closed"); eq(rootCount, 1, "one root element")
ok(xml:find("^%s*<Bindings>"), "the root is Bindings")
eq(#bindings, 1, "one binding")

local b = bindings[1]
eq(b.name, "KLH_TOGGLE_REPFINDER")
eq(b.category, "BINDING_HEADER_KLH", "its own section in the keybindings")
eq(_G.BINDING_HEADER_KLH, "Klausi's Little Helpers", "section title")
eq(_G["BINDING_NAME_" .. b.name], "Toggle Rep Finder", "binding label")

local body = xml:match('<Binding name="KLH_TOGGLE_REPFINDER"[^>]*>(.-)</Binding>')
ok(body ~= nil, "binding has a run line")
local toggles = 0
ns.RegisterSlashCommand("rep", function() toggles = toggles + 1 end)
local run = assert(loadstring(body))
run()
eq(toggles, 1, "the binding runs /klh rep")
run()
eq(toggles, 2, "each press toggles again")

local printed = {}
ns.Print = function(msg) printed[#printed + 1] = msg end
ns.RunCommand("nope")
ok(printed[1] and printed[1]:find("Unknown command nope", 1, true), "RunCommand reports unknown commands like /klh")
