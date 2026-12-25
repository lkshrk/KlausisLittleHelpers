local _, ns = ...

local RR = {}
ns.RouteRows = RR

function RR.StepText(step)
    if step.kind == "flight" then return "Fly " .. step.from.name .. " to " .. step.to.name end
    if step.kind == "boat" then return "Sail " .. step.from.name .. " to " .. step.to.name end
    if step.kind == "hearth" then return "Hearth to " .. step.to.name end
    if step.kind == "teleport" then return "Teleport to " .. step.to.name end
    if step.kind == "entrance" then return "Enter via " .. step.from.name end
end

function RR.StepIcon(step)
    if step.kind == "flight" then return { atlas = "flightmaster" } end
    if step.kind == "boat" then return { atlas = "flightmasterferry" } end
    if step.kind == "hearth" then return { item = 6948 } end
    if step.kind == "teleport" and step.spellID then return { spell = step.spellID } end
    if step.kind == "entrance" then return { atlas = step.from.raid and "raid" or "dungeon" } end
end

function RR.Count(n)
    return n == 1 and "1 stop left" or ("%d stops left"):format(n)
end

function RR.ZoneInline(stopWidth, zoneWidth)
    return stopWidth + 8 + zoneWidth <= 232
end

function RR.BlockHeight(steps, zoneOwnLine, quests, hintHeight)
    return 4 + 18 * steps + 18 + (zoneOwnLine and 14 or 0) + 14 * quests
        + (hintHeight > 0 and 2 + hintHeight or 0) + 4
end

RR.FOOTER_H = 38

function RR.WindowHeight(content, screenHeight)
    local height, cap = 26 + 4 + content + 4 + RR.FOOTER_H, math.floor(screenHeight * 0.6)
    return math.min(height, cap), height > cap
end

function RR.ScrollTo(top, bottom, offset, viewHeight)
    if top < offset or bottom - top > viewHeight then return top end
    if bottom > offset + viewHeight then return bottom - viewHeight end
    return offset
end

local function Word(words, field)
    return words and words[field] or ns.RouteSources.Words()[field]
end

local function questTitle(stop, k)
    return stop.quests[k] or ("Quest " .. stop.questIds[k])
end

local function QuestSource(stop, k, sourceOf)
    local key = stop.sourceKeys and stop.sourceKeys[k]
    return key and sourceOf and sourceOf(key) or nil
end

function RR.Tooltip(leg, opts)
    local stop = leg.stop
    local lines = { { left = leg.number .. ". " .. stop.name }, { left = stop.zone, grey = true } }
    for k in ipairs(stop.questIds) do
        local source = QuestSource(stop, k, opts.sourceOf)
        lines[#lines + 1] = { left = ((source and source.verb) or Word(opts.words, "verb")) .. ": " .. questTitle(stop, k) }
    end
    if stop.hint then
        lines[#lines + 1] = { left = " " }
        lines[#lines + 1] = { left = stop.hint }
    end
    lines[#lines + 1] = { left = " " }
    local guidance = opts.guidance
    if guidance and not opts.paused then
        local click = guidance.arrow and ("Click: point the " .. guidance.arrowName .. " arrow here.") or "Click: set the map waypoint here."
        lines[#lines + 1] = { left = click, green = true }
    end
    lines[#lines + 1] = { left = "Right-click: skip this stop.", green = true }
    return lines
end

RR.STOP_TIP = "Ends it and clears its waypoints."

function RR.ActionTip(verb, detail)
    return { { left = verb, gold = true }, { left = detail, grey = true } }
end

RR.STRIP_STOPS, RR.STRIP_MAX = 4, 8

local function Compact(block)
    return { leg = block.leg, stop = block.stop, steps = {}, quests = {}, compact = true }
end

function RR.Strip(view)
    local at
    for i, block in ipairs(view.blocks) do
        if block.current then at = i end
    end
    if not at then return view.blocks end
    local count = math.max(1, math.min(RR.STRIP_MAX, math.floor(tonumber(view.stripStops) or RR.STRIP_STOPS)))
    local list = {}
    if count >= 3 and view.lastDone then list[1] = view.lastDone end
    list[#list + 1] = view.blocks[at]
    for i = at + 1, #view.blocks do
        if #list >= count then break end
        list[#list + 1] = Compact(view.blocks[i])
    end
    return list
end

RR.PLANNING = "Planning the route..."

function RR.View(legs, ctx)
    local blocks, current = {}, nil
    for _, leg in ipairs(legs) do
        if not leg.done then
            blocks[#blocks + 1] = { leg = leg }
            if leg == ctx.arrowLeg then current = leg end
        end
    end
    current = current or (blocks[1] and blocks[1].leg)
    local doneBlocks = {}
    if not ctx.strip then
        for _, leg in ipairs(legs) do
            if leg.done then
                local stop = leg.stop
                local first = QuestSource(stop, 1, ctx.sourceOf)
                doneBlocks[#doneBlocks + 1] = { leg = leg, done = true, stop = {
                    number = leg.number, name = stop.name, zone = stop.zone, icon = first and first.stopIcon or Word(ctx.words, "stopIcon"),
                } }
            end
        end
    end
    local view = { blocks = blocks, paused = ctx.paused, guidance = ctx.guidance, sourceOf = ctx.sourceOf, planning = ctx.planning or nil }
    if not ctx.strip then view.doneBlocks = doneBlocks end
    view.words, view.refreshTip = ctx.words, Word(ctx.words, "refreshTip")
    if #blocks == 0 then
        view.state = ctx.finished and "finished" or "empty"
        if ctx.finished then
            view.message = { title = "Route complete.", text = Word(ctx.words, "finishedText") }
        else
            view.message = { text = Word(ctx.words, "empty") }
        end
        if ctx.planning then view.message = { text = RR.PLANNING } end
        return view
    end
    view.state, view.count, view.stopTip = "active", RR.Count(#blocks), RR.STOP_TIP
    if ctx.strip then
        if (ctx.leftOut or 0) > 0 then
            view.leftOutText = ctx.leftOut .. " left out"
            view.shortCount = #blocks .. " left - " .. view.leftOutText
            view.count = view.count .. " - " .. view.leftOutText
        end
        view.strip, view.stripStops = true, ctx.stripStops
        local last
        for _, leg in ipairs(legs) do
            if leg == current then break end
            if leg.done then last = leg end
        end
        if last then
            local first = QuestSource(last.stop, 1, ctx.sourceOf)
            view.lastDone = { leg = last, done = true, steps = {}, quests = {}, stop = { number = last.number, name = last.stop.name,
                zone = last.stop.zone, icon = first and first.stopIcon or Word(ctx.words, "stopIcon") } }
        end
    end
    if ctx.paused then view.banner = "Paused until you leave the instance" end
    if ctx.planning then view.banner = RR.PLANNING end
    for _, block in ipairs(blocks) do
        local leg, stop = block.leg, block.leg.stop
        block.current = leg == current
        block.steps, block.quests = {}, {}
        local first = QuestSource(stop, 1, ctx.sourceOf)
        block.stop = { number = leg.number, name = stop.name, zone = stop.zone, icon = first and first.stopIcon or Word(ctx.words, "stopIcon") }
        local marked = false
        for _, step in ipairs(leg.steps) do
            local text = RR.StepText(step)
            if text then
                local row = { text = text, icon = RR.StepIcon(step), passed = step.passed,
                    kind = step.kind, from = step.from and step.from.name, to = step.to and step.to.name }
                if block.current and not marked and step.passed ~= true then row.mark, marked = true, true end
                block.steps[#block.steps + 1] = row
            end
        end
        if block.current then
            block.hint = stop.hint
            if not marked then block.stop.mark = true end
        end
        for k in ipairs(stop.questIds) do
            local source = QuestSource(stop, k, ctx.sourceOf)
            block.quests[#block.quests + 1] = {
                title = questTitle(stop, k), level = stop.levels and stop.levels[k] or false,
                verb = (source and source.verb) or Word(ctx.words, "verb"),
                icon = (source and source.stopIcon) or Word(ctx.words, "stopIcon"),
            }
        end
    end
    return view
end
