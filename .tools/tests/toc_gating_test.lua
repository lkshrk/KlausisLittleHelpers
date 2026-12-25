local TAG = "%[AllowLoadGameType camelot%]"

local FOLDERS = {
    QuestieRXPSync = "QuestSync",
    TurnInRoute = "TurnInRoute",
    WritCratePlanner = "WritCrate",
    SoulstoneReminder = "Soulstone",
    LayerPrompt = "LayerPrompt",
    RepFinder = "RepFinder",
    RepTracker = "RepTracker",
    Books = "Books",
    Guidance = "Guidance",
    Prices = "Prices",
    CraftDemand = "CraftDemand",
    ConjuredTrade = "ConjuredTrade",
}

local KEPT_ON_RETAIL = {
    ["Core/Waypoints.lua"] = "ns.UI.PinTooltip reads ns.Waypoints",
    ["Core/Reputation.lua"] = "the watcher and TwoLineRow standing bars read ns.Reputation",
    ["Core/GlobalPatterns.lua"] = "the Farm Tracker's coin lines",
}

local GATED_PARTS = {
    ["Features/BossNotes/Data/Bosses.lua"] = "retail reads the raids from the Adventure Guide",
}

local function Read(path)
    local f = assert(io.open(path, "rb"), path)
    local text = f:read("*a")
    f:close()
    return text
end

local clients = Read("Core/Core.lua"):match("ns%.FEATURE_CLIENTS = (%b{})")
local foreverKeys = {}
for key, kind in clients:gmatch("(%w+) = \"(%w+)\"") do
    if kind == "forever" then foreverKeys[key] = true end
end
for key in pairs(foreverKeys) do ok(FOLDERS[key], key .. ": Forever feature without a folder in this test") end
for key in pairs(FOLDERS) do ok(foreverKeys[key], key .. ": listed here but not Forever-only in FEATURE_CLIENTS") end

local listed, gated, ungated = {}, {}, {}
for line in assert(loadfile(".tools/tests/toc.lua"))().Lines() do
    line = line:gsub("\r$", "")
    local path = line:match("^(%S+%.lua)")
    if path then
        path = path:gsub("\\", "/")
        listed[#listed + 1] = path
        if line:find(TAG) then gated[path] = true else ungated[#ungated + 1] = path end
    end
end

local folderOf = {}
for _, folder in pairs(FOLDERS) do folderOf["Features/" .. folder .. "/"] = true end
for _, path in ipairs(listed) do
    local dir = path:match("^(Features/[^/]+/)")
    if dir and folderOf[dir] then
        ok(gated[path], path .. ": Forever-only feature file loads on retail, tag it [AllowLoadGameType camelot]")
    end
    if dir and not folderOf[dir] and not GATED_PARTS[path] then
        ok(not gated[path], path .. ": gated but its feature is not Forever-only")
    end
end

for path in pairs(GATED_PARTS) do
    ok(gated[path], path .. ": listed in GATED_PARTS but not gated")
end

for path in pairs(KEPT_ON_RETAIL) do
    ok(not gated[path], path .. ": listed in KEPT_ON_RETAIL but gated")
end

local function Defs(text)
    local names = {}
    for name in ("\n" .. text):gmatch("\nns%.(%w+)%s*=") do names[#names + 1] = name end
    for name in ("\n" .. text):gmatch("\n%s*function%s+ns%.(%w+)") do names[#names + 1] = name end
    return names
end
local seeded = table.concat(Defs("ns.Table = {}\nfunction ns.Helper(x) end\n  function ns.Indented() end\nlocal x = ns.Read"), ",")
eq(seeded, "Table,Helper,Indented", "both ways of defining an ns field are found")

local defined = {}
for path in pairs(gated) do
    for _, name in ipairs(Defs(Read(path))) do defined[name] = defined[name] or path end
end

for _, path in ipairs(ungated) do
    if not path:find("^Libs/") then
        for _, name in ipairs(Defs(Read(path))) do defined[name] = nil end
    end
end

local ALLOWED_READS = {
    ["Core/Hub/Helpers.lua"] = { RepTracker = "guarded by `and ns.RepTracker`" },
    ["Core/Waypoints.lua"] = { RoutePlanner = "guarded by `RP and`" },
    ["Core/Reputation.lua"] = { Data = "guarded by `ns.Data and`" },
    ["Features/BossNotes/BossNotesRaids.lua"] = { Data = "guarded by `ns.Data and`" },
}

local function Offenders()
    local out = {}
    for _, path in ipairs(ungated) do
        if not path:find("^Libs/") then
            local allow = ALLOWED_READS[path] or {}
            local n = 0
            for line in (Read(path) .. "\n"):gmatch("([^\n]*)\n") do
                n = n + 1
                for name in line:gmatch("ns%.(%w+)") do
                    if defined[name] and not allow[name] and not line:find("^%s*ns%." .. name .. "%s*=")
                        and not line:find("^%s*function%s+ns%." .. name .. "[^%w]") then
                        out[#out + 1] = path .. ":" .. n .. " reads ns." .. name .. " from " .. defined[name]
                    end
                end
            end
        end
    end
    return out
end

local offenders = Offenders()
eq(#offenders, 0, "ungated files read ns tables that only gated files define:\n" .. table.concat(offenders, "\n"))

ok(gated["Features/CraftDemand/Data/Recipes.lua"] and gated["Data/Maps/Terrain.lua"] and gated["Features/RepFinder/RepFinder.lua"], "the Forever data and feature files are gated")
ok(not gated["Core/Core.lua"] and not gated["Features/FarmTracker/FarmTracker.lua"], "shared files stay ungated")

local printed, realPrint = {}, _G.print
_G.SlashCmdList = {}
_G.print = function(m) printed[#printed + 1] = tostring(m) end
local loaded, problem = pcall(function()
    addon("Core/Core.lua")
    ns.IS_FOREVER = false
    _G.SlashCmdList.KLH("rep")
    _G.SlashCmdList.KLH("books")
end)
_G.print, _G.SlashCmdList = realPrint, nil
ok(loaded, tostring(problem))
ok((printed[1] or ""):find("Not available on this client.", 1, true), "rep on retail: " .. tostring(printed[1]))
ok((printed[2] or ""):find("Not available on this client.", 1, true), "books on retail: " .. tostring(printed[2]))

local declared = {}
for name, key in pairs(ns.CLIENT_COMMANDS) do
    ok(foreverKeys[key], name .. ": CLIENT_COMMANDS names " .. key .. ", which is not a Forever-only feature")
    declared[key] = declared[key] or {}
    declared[key][name] = true
end
for key in pairs(foreverKeys) do
    local folder = FOLDERS[key]
    for _, path in ipairs(listed) do
        if path:find("^Features/" .. folder .. "/[^/]+%.lua$") then
            local list = Read(path):match("\n    commands = (%b{}),")
            for name in (list or ""):gmatch('"([%w]+)"') do
                ok(declared[key] and declared[key][name], key .. ": command " .. name .. " is missing from ns.CLIENT_COMMANDS")
            end
        end
    end
end
