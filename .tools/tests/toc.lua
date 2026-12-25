-- The load order of the main TOC followed by every load-on-demand folder's, with repository paths.
local FOLDERS = { "Features/BossNotes", "Features/Soulstone", "Features/QuestSync", "Features/TustUIXPBar", "Features/CraftDemand",
    "Features/ConjuredTrade", "Data/Icons", "Data/Maps" }
local TOC = { MAIN = "KlausisLittleHelpers.toc", modules = {} }

for _, folder in ipairs(FOLDERS) do
    local pipe = io.popen("ls " .. folder .. "/KlausisLittleHelpers_*.toc")
    local path = pipe:read("*l")
    pipe:close()
    TOC.modules[#TOC.modules + 1] = { folder = folder, path = assert(path, folder .. " has no TOC"), name = path:match("Helpers_(%w+)%.toc$") }
end

function TOC.Text()
    local out = {}
    for line in io.lines(TOC.MAIN) do out[#out + 1] = line end
    for _, m in ipairs(TOC.modules) do
        local forever = false
        for line in io.lines(m.path) do
            if line:find("^## AllowLoadGameType: camelot") then forever = true end
            if line:find("%.lua") and not line:find("^Module%.lua") then
                line = (m.folder .. "/"):gsub("/", "\\") .. line
                if forever then line = line .. " [AllowLoadGameType camelot]" end
                out[#out + 1] = line
            end
        end
    end
    return table.concat(out, "\n") .. "\n"
end

function TOC.Lines() return TOC.Text():gmatch("([^\n]*)\n") end

function TOC.Open()
    return { read = function() return TOC.Text() end, lines = TOC.Lines, close = function() end }
end

return TOC
