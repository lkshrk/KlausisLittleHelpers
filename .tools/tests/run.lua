-- Usage: lua5.1 .tools/tests/run.lua <test files...>
local passed = 0
local failures = {}
local current

local function fail(msg, detail)
    local line = "FAIL " .. (current and (current .. ": ") or "") .. (msg or "?") .. (detail and (": " .. detail) or "")
    failures[#failures + 1] = line
end

local function NewEnv()
    local env = setmetatable({}, { __index = _G })
    env.eq = function(a, b, msg)
        if a ~= b then fail(msg or "eq", tostring(a) .. " ~= " .. tostring(b)) end
        passed = passed + 1
    end
    env.ok = function(cond, msg)
        if not cond then fail(msg or "ok") end
        passed = passed + 1
    end
    env.find = function(list, field, value, pred)
        for _, row in ipairs(list) do
            if pred then
                if pred(row) then return row end
            elseif row[field] == value then
                return row
            end
        end
    end
    env.has = function(list, field, value, pred)
        return env.find(list, field, value, pred) ~= nil
    end
    env.ns = { Data = {} }
    -- A feature file loaded without Features/Modules.lua gets its title, texts and page from there.
    local function WithEntry(path, target, load)
        local register = target.RegisterFeature
        if type(register) ~= "function" or not path:find("^Features/") or path == "Features/Modules.lua" then return load() end
        local entries = {}
        local function Entries()
            if next(entries) then return entries end
            local probe = setmetatable({ RegisterFeature = function(e) entries[e.key] = e end }, { __index = target })
            assert(loadfile("Features/Modules.lua"))("KlausisLittleHelpers", probe)
            return entries
        end
        local function Merged(spec)
            local known = target.features and target.features[spec.key]
            local entry = not (known and known.module) and Entries()[spec.key]
            for k, v in pairs(entry or {}) do
                if spec[k] == nil and k ~= "module" and k ~= "hub" then spec[k] = v end
            end
            return register(spec)
        end
        target.RegisterFeature = Merged
        load()
        if target.RegisterFeature == Merged then target.RegisterFeature = register end
    end
    env.addonInto = function(path, target)
        local chunk, err = loadfile(path)
        if not chunk then fail("load " .. path, err) return end
        if path == "Core/Core.lua" then
            assert(loadfile("Core/Schema.lua"))("KlausisLittleHelpers", target)
        end
        if not target.LoadModule and path ~= "Core/Modules.lua" then
            assert(loadfile("Core/Modules.lua"))("KlausisLittleHelpers", target)
        end
        if not target.Async and path ~= "Core/Async.lua" then
            assert(loadfile("Core/Async.lua"))("KlausisLittleHelpers", target)
        end
        if not target.Plain and path ~= "Core/Plain.lua" then
            assert(loadfile("Core/Plain.lua"))("KlausisLittleHelpers", target)
        end
        if not target.Numbers and path ~= "Core/Numbers.lua" then
            assert(loadfile("Core/Numbers.lua"))("KlausisLittleHelpers", target)
        end
        if not target.Reputation and path ~= "Core/Reputation.lua" and path ~= "Core/Plain.lua" then
            assert(loadfile("Core/Reputation.lua"))("KlausisLittleHelpers", target)
        end
        if not target.Bags and path ~= "Core/Bags.lua" and path ~= "Core/Plain.lua" then
            assert(loadfile("Core/Bags.lua"))("KlausisLittleHelpers", target)
        end
        if not target.Tsm and path ~= "Core/Tsm.lua" then
            assert(loadfile("Core/Tsm.lua"))("KlausisLittleHelpers", target)
        end
        if not target.Prices and path:sub(1, 11) ~= "Core/Prices" and path ~= "Core/Tsm.lua" and path ~= "Core/Plain.lua" then
            for _, core in ipairs({ "Core/Prices.lua", "Core/Prices/Auctionator.lua", "Core/Prices/Tsm.lua" }) do
                assert(loadfile(core))("KlausisLittleHelpers", target)
            end
        end
        if not target.QuestieReady and path ~= "Core/Questie.lua" then
            assert(loadfile("Core/Questie.lua"))("KlausisLittleHelpers", target)
        end
        if not target.ItemSources and path ~= "Core/ItemSources.lua" and path ~= "Core/Questie.lua" and path ~= "Core/Plain.lua" then
            assert(loadfile("Core/ItemSources.lua"))("KlausisLittleHelpers", target)
        end
        WithEntry(path, target, function() chunk("KlausisLittleHelpers", target) end)
    end
    env.addon = function(path) env.addonInto(path, env.ns) end
    return env
end

local function Snapshot()
    local copy = {}
    for k, v in pairs(_G) do copy[k] = v end
    return copy
end

local function RestoreGlobals(copy)
    local changed = {}
    for k in pairs(_G) do
        if copy[k] == nil then changed[#changed + 1] = k end
    end
    for _, k in ipairs(changed) do _G[k] = nil end
    for k, v in pairs(copy) do
        if rawget(_G, k) ~= v then _G[k] = v end
    end
end

local baseline = Snapshot()
for _, file in ipairs(arg) do
    current = file
    local env = NewEnv()
    local chunk, err = loadfile(file)
    if not chunk then
        fail("compile", err)
    else
        setfenv(chunk, env)
        local good, problem = pcall(chunk)
        if not good then fail("error", tostring(problem)) end
    end
    local frames = package.loaded["klh.frames"]
    if frames and frames.AfterFile then
        local good, problem = pcall(frames.AfterFile)
        if not good then fail("restore frames", tostring(problem)) end
    end
    RestoreGlobals(baseline)
end
current = nil

if #failures > 0 then
    io.stderr:write(table.concat(failures, "\n") .. "\n")
    io.stderr:write(#failures .. " failure(s), " .. passed .. " assertions passed\n")
    os.exit(1)
end

print("PASS " .. #arg .. " files, " .. passed .. " assertions")
