-- Test helper: { [id] = value } in the packed format of Data/Icons/Icon*.lua.
return function(rows)
    local ids = {}
    for id in pairs(rows) do ids[#ids + 1] = id end
    table.sort(ids)
    local lines = { "" }
    for _, id in ipairs(ids) do lines[#lines + 1] = id .. "=" .. rows[id] end
    lines[#lines + 1] = ""
    return table.concat(lines, "\n")
end
