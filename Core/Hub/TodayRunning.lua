local _, ns = ...
local Today = ns.HubToday

local function Act(row, field)
    local entry = row.entry
    if entry and entry[field] then
        ns.Hub.Call(entry[field])
        ns.Hub.Refresh()
    end
end

local function StopTip(row)
    return { { left = "Stop", gold = true }, { left = row.entry and row.entry.text or "", grey = true } }
end

local function PauseTip(row)
    local entry = row.entry
    return { { left = entry and entry.paused and "Resume" or "Pause", gold = true }, { left = entry and entry.text or "", grey = true } }
end

local function Draw(panel, i, entry, titles)
    local row = Today.Pooled(panel, i)
    row.entry = entry
    local text, detail, value = entry.text, entry.detail, entry.value
    local click, sectionTitle = Today.Link(row, entry.section, entry.target, titles)
    row:Set({
        icon = entry.icon, iconFile = entry.iconFile,
        title = text,
        detail = detail, value = value, bar = entry.bar,
        tooltip = click and Today.Tip(text, detail, value, click, sectionTitle) or nil,
    })
    local tools = {}
    if entry.stop then tools[#tools + 1] = Today.Tool(row, "stopTool", "stopSquare", StopTip, function(r) Act(r, "stop") end) end
    if entry.pause then
        tools[#tools + 1] = Today.Tool(row, "pauseTool", entry.paused and "play" or "pause", PauseTip, function(r) Act(r, "pause") end)
    end
    row:SetTools(tools)
    Today.Retip(row)
    return row
end

function Today.FillRunning(panel, entries)
    local titles = Today.Titles()
    panel:SetCount(tostring(#entries))
    local rows = {}
    for i, entry in ipairs(entries) do rows[i] = Draw(panel, i, entry, titles) end
    panel:Stack(rows)
end
