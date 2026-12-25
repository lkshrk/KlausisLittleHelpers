-- Usage: lua5.1 .tools/check-toc.lua KlausisLittleHelpers.toc
local toc = assert(arg[1], "usage: check-toc.lua <file.toc>")
local listed, failed = {}, false
local interface

local function Check(file, folder)
    for line in io.lines(file) do
        line = line:gsub("\r$", "")
        local versions = line:match("^## Interface: (.+)$")
        if versions then
            interface = interface or versions
            if versions ~= interface and versions ~= "16001" then
                print(file .. ": Interface differs from " .. toc)
                failed = true
            end
        end
        if line ~= "" and not line:find("^#") then
            local path = folder .. line:gsub("%s+%[AllowLoadGameType [%a, ]+%]$", ""):gsub("\\", "/")
            listed[path] = true
            local fh = io.open(path, "r")
            if fh then
                fh:close()
            else
                print(file .. ": listed file missing: " .. path)
                failed = true
            end
        end
    end
end

Check(toc, "")
for line in io.lines(".pkgmeta") do
    local folder, name = line:match("^  KlausisLittleHelpers/(%S+): (KlausisLittleHelpers_%w+)$")
    if folder then Check(folder .. "/" .. name .. ".toc", folder .. "/") end
end

local embeds = "Libs/embeds.xml"
local efh = io.open(embeds, "r")
if efh then
    local xml = efh:read("*a")
    efh:close()
    for file in xml:gmatch('<%a+%s+file="([^"]+)"') do
        file = file:gsub("\\", "/")
        local fh = io.open("Libs/" .. file, "r")
        if fh then
            fh:close()
        else
            print(embeds .. ": entry missing: " .. file)
            failed = true
        end
    end
end

local pipe = io.popen("git ls-files --cached --others --exclude-standard -- '*.lua' ':!:scripts/**' ':!:tests/**' ':!:Libs/**' ':!:.tools/**'")
for path in pipe:lines() do
    if not listed[path] then
        print(toc .. ": not loaded: " .. path)
        failed = true
    end
end
pipe:close()

if failed then os.exit(1) end
print("toc: OK")
