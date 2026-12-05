local SHARED = "^Core/UI/"
local RAW_BUTTONS = {
    ["Core/Options.lua"] = { 1, "Blizzard AddOns panel entry, native settings look" },
    ["Core/Widgets.lua"] = { 3, "checkbox cell, check box and dropdown field" },
    ["Core/UI.lua"] = { 1, "context menu rows" },
    ["Core/ListWindow.lua"] = { 4, "drag header, native and icon close, list rows" },
    ["Core/OptionsWindow.lua"] = { 3, "sidebar entries, drag header, native close" },
    ["Features/RepFinder/UI/ZoneHeader.lua"] = { 1, "Journeys expand header" },
    ["Features/RepFinder/UI/Style.lua"] = { 1, "page arrows, skinned as buttons" },
    ["Features/RepFinder/UI/QuestRow.lua"] = { 3, "chain glyph, quest rows, chain step rows" },
    ["Features/RepFinder/UI/FactionCard.lua"] = { 1, "renown card" },
    ["Features/RepFinder/UI/RewardsPage.lua"] = { 2, "reward rows and price hover" },
    ["Features/WritCrate/WritCrateUse.lua"] = { 1, "secure action button" },
    ["Features/WritCrate/WritCratePlanner.lua"] = { 1, "standing dropdown arrow inside the edit box" },
    ["Features/FarmTracker/FarmTracker.lua"] = { 2, "overlay stop and pause glyphs" },
}
local TEMPLATED_RAW = { ["Core/Options.lua"] = true, ["Features/WritCrate/WritCrateUse.lua"] = true }
local SKIN_API = "Core/Skin.lua"

local function Sources()
    local out = {}
    local toc = assert(io.open("KlausisLittleHelpers.toc", "r"))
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

local seen = {}
for _, path in ipairs(Sources()) do
    local f = io.open(path, "r")
    ok(f, path .. " readable")
    if f and not path:find(SHARED) then
        local text = f:read("*a")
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
