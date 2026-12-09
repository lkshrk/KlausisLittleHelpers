local CAP = 400
local EXCEPTIONS = {
    ["Features/WritCrate/WritCrateState.lua"] = "pure state, not touched by the hub",
}

local function Count(text)
    local n = 0
    for _ in text:gmatch("\n") do n = n + 1 end
    if #text > 0 and text:sub(-1) ~= "\n" then n = n + 1 end
    return n
end

local function Over(path, text)
    return Count(text) > CAP and not EXCEPTIONS[path]
end

eq(Over("Features/WritCrate/Seed.lua", ("x\n"):rep(401)), true, "a 401-line file is over the cap")
eq(Over("Features/WritCrate/Seed.lua", ("x\n"):rep(400)), false, "400 lines fit")

local used = {}
local toc = assert(io.open("KlausisLittleHelpers.toc", "r"))
for line in toc:lines() do
    local rel = line:match("^(Features\\WritCrate\\[%w_\\]+%.lua)%s*$")
    if rel then
        local path = rel:gsub("\\", "/")
        local f = assert(io.open(path, "rb"), path)
        local text = f:read("*a")
        f:close()
        local n = Count(text)
        if EXCEPTIONS[path] then
            used[path] = true
            ok(n > CAP, path .. ": listed exception is under the cap now (" .. n .. "), remove it")
        else
            eq(n <= CAP, true, path .. " has " .. n .. " lines")
        end
    end
end
toc:close()
for path in pairs(EXCEPTIONS) do ok(used[path], path .. ": stale exception, not in the TOC") end
