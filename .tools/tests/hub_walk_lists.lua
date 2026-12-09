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
        { "runLines[]", "hub rail running line, 149x26" },
        { "settings", "hub title-bar gear, the shared 24 px UI.SettingsButton" },
        { "close", "hub title-bar close button" },
    },
    plain = {
        { "lines[]", "hub rail section title cut, shown in full" },
        { "runLines[]", "hub rail running entry cut, shown in full" },
        { "settings", "the shared gear's one-word Settings tooltip" },
    },
}
