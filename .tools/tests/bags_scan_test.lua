local function Reads(text)
    for _, name in ipairs({ "GetItemCount", "GetContainerItemInfo", "GetContainerNumSlots", "GetContainerItemID" }) do
        if text:find("%f[%w_]" .. name .. "%f[^%w_]") then return true end
    end
    return false
end

ok(Reads("local n = C_Item.GetItemCount(id)"), "seeded: an item count read is found")
ok(Reads("for slot = 1, C.GetContainerNumSlots(bag) do"), "seeded: a bag walk is found")
ok(not Reads("C_Container.PickupContainerItem(bag, slot)"), "picking an item up is no read")
ok(not Reads("local function GetItemCountText() end"), "nor a longer name")

local toc = assert(assert(loadfile(".tools/tests/toc.lua"))().Open()):read("*a")
local seen = 0
for line in toc:gmatch("[^\r\n]+") do
    local path = line:match("^(%S.-%.lua)") and line:match("^(%S.-%.lua)"):gsub("\\", "/")
    if path and not path:find("^Libs/") and path ~= "Core/Bags.lua" then
        local f = io.open(path)
        if f then
            seen = seen + 1
            ok(not Reads(f:read("*a")), path .. " counts items or walks bags itself: use ns.Bags")
            f:close()
        end
    end
end
ok(seen > 100, "the TOC's files were scanned: " .. seen)
ok(Reads(assert(io.open("Core/Bags.lua")):read("*a")), "Core/Bags.lua is where bags are read")
