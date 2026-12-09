-- Runs in the calling test's environment (setfenv): wraps a spec's hub today/running to compare cleaner output with the raw output.
local function Same(raw, clean, what)
    ok(clean ~= nil, what .. " survives the cleaner")
    if not clean then return end
    for key, want in pairs(raw) do
        local got = clean[key]
        if key == "value" and type(want) == "number" then want = tostring(want) end
        if type(want) == "table" then
            ok(type(got) == "table", what .. "." .. key .. " is kept")
            for k, v in pairs(want) do eq(got and got[k], v, what .. "." .. key .. "." .. tostring(k)) end
        else
            eq(got, want, what .. "." .. key)
        end
    end
    for key in pairs(clean) do ok(raw[key] ~= nil, what .. "." .. key .. " was set by the provider") end
end

return function(hub)
    if not ns.HubContract then addon("Core/Hub/Contract.lua") end
    local today, running = hub.today, hub.running
    if today then
        hub.today = function(...)
            local lines = today(...)
            for i, line in ipairs(lines or {}) do Same(line, ns.HubContract.Line(line), "line " .. i) end
            return lines
        end
    end
    if running then
        hub.running = function(...)
            local entry = running(...)
            if entry then Same(entry, ns.HubContract.Entry(entry), "entry") end
            return entry
        end
    end
end
