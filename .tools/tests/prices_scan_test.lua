local EXCEPTIONS = {
    ["Features/WritCrate/WritPlanList.lua"] = "makes and opens Auctionator's shopping list, not a price read",
    ["Features/WritCrate/WritCrateDepth.lua"] = "Auctionator's scan-due check, scan start and search queue, so lookups wait for it",
}

local function Reads(text)
    return text:find("_G%.Auctionator") ~= nil or text:find("%f[%w_]Auctionator%s*[%.:]%s*[%a_]") ~= nil or text:find("%f[%w_]Auctionator%s*%[") ~= nil
end

ok(Reads("local A = _G.Auctionator"), "seeded: the global through _G is found")
ok(Reads("return Auctionator.API.v1.GetAuctionPriceByItemID(c, id)"), "seeded: a bare global read is found")
ok(not Reads('ns.Print("Scan the AH with Auctionator first.")'), "a text naming the addon is no read")
ok(not Reads('requires = { "Auctionator" }'), "nor is an addon name in a list")
ok(not Reads('add("Waiting for Auctionator...")'), "nor an ellipsis after the name")

local toc = assert(assert(loadfile(".tools/tests/toc.lua"))().Open()):read("*a")
local seen, used = 0, {}
for line in toc:gmatch("[^\r\n]+") do
    local path = line:match("^(%S.-%.lua)") and line:match("^(%S.-%.lua)"):gsub("\\", "/")
    if path and not path:find("^Libs/") and not path:find("^Core/Prices/") and not path:find("^Data/") then
        local f = io.open(path)
        if f then
            seen = seen + 1
            local reads = Reads(f:read("*a"))
            f:close()
            if EXCEPTIONS[path] then
                used[path] = reads
            else
                ok(not reads, path .. " reads Auctionator itself: prices go through ns.Prices")
            end
        end
    end
end
ok(seen > 100, "the TOC's files were scanned: " .. seen)
for path, reason in pairs(EXCEPTIONS) do
    ok(used[path] == true, path .. ": stale exception (" .. reason .. ")")
end
ok(Reads(assert(io.open("Core/Prices/Auctionator.lua")):read("*a")), "the provider is where Auctionator is read")
