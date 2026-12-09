local _, ns = ...
local UI = ns.UI
local Today = ns.HubToday

local ROW = 36
local TOOL = 16

local function Open(row)
    local link = row.link
    if link then ns.Hub.Open(link.section, link.target) end
end

function Today.Titles()
    local titles = {}
    for _, s in ipairs(ns.Hub.Sections()) do titles[s.id] = s.title end
    return titles
end

function Today.Pooled(panel, i)
    panel.pool = panel.pool or {}
    local row = panel.pool[i]
    if not row then
        row = UI.TwoLineRow(panel:Body(), { height = ROW, onClick = Open })
        panel.pool[i] = row
    end
    return row
end

function Today.Link(row, section, target, titles)
    if section and section ~= "today" and titles[section] then
        row.link = { section = section, target = target }
        return "Click: open " .. titles[section] .. ".", titles[section]
    end
    row.link = nil
end

function Today.Tip(title, detail, value, click, sectionTitle)
    if click and not detail and not value then
        return { { left = "Open " .. sectionTitle, gold = true }, { left = title, grey = true } }
    end
    local lines = { { left = title, gold = true } }
    if detail then lines[#lines + 1] = { left = detail } end
    if value then lines[#lines + 1] = { left = value } end
    if click then lines[#lines + 1] = { left = click, grey = true } end
    return lines
end

function Today.Tool(row, key, icon, tooltip, onClick)
    local tool = row[key]
    if not tool then
        tool = UI.IconButton(row, {
            icon = icon, size = TOOL, idleAlpha = UI.IDLE_ALPHA,
            tooltip = function() return tooltip(row) end,
            onClick = function() onClick(row) end,
        })
        row[key] = tool
    end
    tool:SetIcon(icon)
    tool.todayTip = tooltip
    return tool
end

function Today.Retip(row)
    for _, t in ipairs(row.tools) do
        if t.klhHover and t.todayTip then UI.ShowLinesTooltip(t, t.todayTip(row)) end
    end
end

local function ActionTip(row)
    local a = row.action
    local lines = { { left = a.verb, gold = true } }
    if a.detail then lines[2] = { left = a.detail, grey = true } end
    return lines
end

local function RunAction(row)
    if row.action then ns.Hub.Call(row.action.run) end
end

local function OpenTip(row)
    return { { left = "Open " .. (row.linkTitle or ""), gold = true }, { left = row.title:GetText() or "", grey = true } }
end

local function Draw(panel, i, item, titles)
    local row = Today.Pooled(panel, i)
    local click, sectionTitle = Today.Link(row, item.section, item.target, titles)
    row.action, row.linkTitle = item.action, sectionTitle
    row:Set({
        icon = item.icon, iconFile = item.iconFile, done = item.done,
        title = item.title, titleColor = item.titleColor,
        detail = item.detail, detailColor = item.detailColor,
        value = item.value, valueColor = item.valueColor,
        tooltip = click and Today.Tip(item.title, item.detail, item.value, click, sectionTitle) or nil,
    })
    local tools = {}
    if item.action then
        tools[1] = Today.Tool(row, "actionTool", item.action.icon, ActionTip, RunAction)
    elseif row.link then
        tools[1] = Today.Tool(row, "openTool", "pageNext", OpenTip, Open)
    end
    row:SetTools(tools)
    return row
end

local function ReadyItem(line)
    return {
        icon = line.icon, iconFile = line.iconFile, title = line.text, titleColor = "gold",
        detail = line.detail, detailColor = "grey", value = line.value, valueColor = line.valueColor,
        section = line.section, target = line.target, action = line.action,
    }
end

function Today.FillReady(panel, lines)
    local titles = Today.Titles()
    panel:SetCount(tostring(#lines))
    local rows = {}
    for i, line in ipairs(lines) do rows[i] = Draw(panel, i, ReadyItem(line), titles) end
    panel:Stack(rows)
end
