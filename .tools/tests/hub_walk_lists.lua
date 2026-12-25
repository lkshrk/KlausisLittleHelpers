local function Join(...)
    local out = {}
    for _, list in ipairs({ ... }) do
        for _, entry in ipairs(list) do out[#out + 1] = entry end
    end
    return out
end

return {
    Join = Join,
    controls = {
        { "lines[]", "hub rail section line, 149x26" },
        { "railRunning", "hub rail running entry, 149x36" },
        { "railMore", "hub rail +N more slot, 149x26" },
        { "close", "hub title-bar close button" },
        { "settings", "hub title-bar settings gear, left of the close button" },
    },
    plain = {
        { "lines[]", "hub rail section title cut, shown in full" },
    },
}
