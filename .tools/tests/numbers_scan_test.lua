local PATTERNS = {
    { name = "raw progress pair", find = '"[^"\n]-%%d of %%d' },
    { name = "raw count through tostring", find = "tostring%(([^()\n]-)%)", words = {
        count = true, total = true, have = true, need = true, held = true, amount = true, available = true, passed = true, gain = true } },
    { name = "raw count joined to text", find = '([%a_][%w_%.]*) %.%. " %a', words = {
        count = true, total = true, passed = true, matched = true, gain = true, done = true } },
}
local EXCEPTIONS = {
    ["Features/WritCrate/WritPlanRun.lua|tostring(gain)"] = "the target edit box, parsed back as a number",
    ["Features/CraftDemand/DemandMaterials.lua|tostring(count)"] = "a TSM price expression, never shown as text",
    ["Features/RepFinder/UI/Overview.lua|count .. \" t"] = "already text, formatted above",
    ["Core/UI/ZoneHeader.lua|tostring(count)"] = "a count passed as text is shown as given",
}

local function Read(path)
    local f = io.open(path, "r")
    if not f then return nil end
    local text = f:read("*a")
    f:close()
    return text
end

local function Problems(path, text)
    local out = {}
    for _, p in ipairs(PATTERNS) do
        local start = 1
        while true do
            local s, e, arg = text:find(p.find, start)
            if not s then break end
            start = e + 1
            local word = arg and arg:match("([%a_]+)$")
            if not p.words or p.words[word] then
                local hit = p.words and p.find:find("^tostring") and ("tostring(" .. word .. ")") or text:sub(s, e)
                out[#out + 1] = { key = path .. "|" .. hit, name = p.name }
            end
        end
    end
    return out
end

local seeded = Problems("seed.lua", 'x:SetText(("%d of %d icons"):format(a, b)) y:SetText(tostring(m.total)) z(tostring(level)) w(m.passed .. " pass")')
eq(#seeded, 3, "the scan catches a raw progress pair, a raw count and one joined to text")
eq(seeded[2].key, "seed.lua|tostring(total)")

local used, files = {}, 0
local toc = assert(assert(loadfile(".tools/tests/toc.lua"))().Open())
for line in toc:lines() do
    local path = line:match("^(Core\\%S+%.lua)") or line:match("^(Features\\%S+%.lua)")
    if path and not path:find("\\Data\\") then
        path = path:gsub("\\", "/")
        local text = Read(path)
        ok(text, path .. " readable")
        files = files + 1
        for _, problem in ipairs(Problems(path, text or "")) do
            if EXCEPTIONS[problem.key] then
                used[problem.key] = true
            else
                ok(false, problem.name .. ": " .. problem.key .. " (use ns.Numbers.Format or UI.FormatNumber)")
            end
        end
    end
end
toc:close()
ok(files > 100, "the scan covers Core and Features")
for key in pairs(EXCEPTIONS) do ok(used[key], "stale number exception " .. key) end
