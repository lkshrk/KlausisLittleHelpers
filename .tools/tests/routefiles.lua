local files = {}
local toc = assert(assert(loadfile(".tools/tests/toc.lua"))().Open(), "routefiles: KlausisLittleHelpers.toc not found")
for line in toc:lines() do
    local path = line:match("^(Features\\TurnInRoute\\%S+%.lua)") or line:match("^(Core\\Waypoints%.lua)")
        or line:match("^(Core\\Guidance\\%S+%.lua)")
    if path and path ~= "Features\\TurnInRoute\\TurnInRoute.lua" then files[#files + 1] = (path:gsub("\\", "/")) end
end
toc:close()
if #files == 0 then error("routefiles: no TurnInRoute files in TOC") end
return files
