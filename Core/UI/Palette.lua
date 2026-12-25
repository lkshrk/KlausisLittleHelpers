local _, ns = ...
local UI = ns.UI

function UI.Hex(hex)
    if type(hex) ~= "string" then return nil end
    local r, g, b = hex:match("^#(%x%x)(%x%x)(%x%x)$")
    if not r then return nil end
    return tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255
end

UI.Palette = {
    bg = { UI.Hex("#0e1116") },
    panel = { UI.Hex("#13171d") },
    raise = { UI.Hex("#181d25") },
    line = { UI.Hex("#262d38") },
    edge = { UI.Hex("#38414f") },
    lineSoft = { UI.Hex("#1c222b") },
    text = { UI.Hex("#e7eaef") },
    text2 = { UI.Hex("#a2abb8") },
    text3 = { UI.Hex("#687282") },
    good = { UI.Hex("#57d16a") },
    red = { UI.Hex("#ff2020") },
    warn = { UI.Hex("#ff8700") },
    gold = { UI.Hex("#c79a2e") },
    repeatable = { UI.Hex("#66b3ff") },
}
