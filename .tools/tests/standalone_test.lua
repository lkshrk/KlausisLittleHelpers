local SKIP = { ["Features/TustUIXPBar/TustUIXPBar.lua"] = true, ["Core/Theme.lua"] = true,
    ["Features/Modules.lua"] = true }
local EXCEPTIONS = {
    ["Core/Guidance/EllesmereUI.lua"] = "names EllesmereUI addon folders for C_AddOns.IsAddOnLoaded only; reads no EUI global",
    ["Features/IconSearch/EUIPicker.lua"] = "adds Icon Search to EllesmereUI's icon picker through its public ShowIconPicker, CloseIconPicker and IconPickerShown, only while EllesmereUI is loaded",
    ["Features/Guidance/Guidance.lua"] = "lists the EllesmereUIQoL addon folder as optional so the options show it; reads no EUI global",
}
local FORBIDDEN = { "EllesmereUI", "EUI.", "EUI_CLIENT_BLOCKED" }

local function Hits(text)
    local found = {}
    for _, word in ipairs(FORBIDDEN) do
        if text:find(word, 1, true) then found[#found + 1] = word end
    end
    return found
end

local function Offenders(path, text)
    if SKIP[path] or EXCEPTIONS[path] then return {} end
    local out = {}
    for _, word in ipairs(Hits(text)) do out[#out + 1] = path .. " (" .. word .. ")" end
    return out
end

local seeded = Offenders("Core/Guidance/Other.lua", 'C_AddOns.IsAddOnLoaded("EllesmereUIQoL")')
ok(#seeded == 1, "an unlisted file naming EllesmereUI is flagged")
ok(#Offenders("Core/Guidance/EllesmereUI.lua", 'C_AddOns.IsAddOnLoaded("EllesmereUIQoL")') == 0, "a listed exception passes")

local toc = assert(loadfile(".tools/tests/toc.lua"))().Open()
ok(toc, "toc readable")
local offenders, used = {}, {}
for line in toc:lines() do
    local path = line:match("^(Core\\%S+%.lua)") or line:match("^(Features\\%S+%.lua)") or line:match("^(Data\\%S+%.lua)")
    if path then
        path = path:gsub("\\", "/")
        if not SKIP[path] then
            local f = io.open(path, "r")
            ok(f, path .. " readable")
            local text = f:read("*a")
            f:close()
            for _, o in ipairs(Offenders(path, text)) do offenders[#offenders + 1] = o end
            if EXCEPTIONS[path] and #Hits(text) > 0 then used[path] = true end
        end
    end
end
toc:close()
ok(#offenders == 0, "EUI references: " .. table.concat(offenders, ", "))
for path in pairs(EXCEPTIONS) do ok(used[path], "stale exception: " .. path) end
