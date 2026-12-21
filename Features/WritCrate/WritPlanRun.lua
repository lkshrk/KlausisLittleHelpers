local _, ns = ...

ns.WritPlanner = ns.WritPlanner or {}
local P = ns.WritPlanner

local KEY = "WritCratePlanner"
local TARGET_STANDINGS = { 5, 6, 7, 8 }
local SCAN_TIP = "Auctionator is scanning the auction house. Search unlocks when the scan is done."
local CALC_TIP = "Still adding up AH listings."
local STALE_TIP = "Progress changed - search again."
local PICK_TIP = "Pick an option first: click one of the results."

local CALC = "KLH_WritCalc"
P.CALC_KEY = CALC

local state = { mode = "rep", view = { closed = {} } }
local depth = { ahOpen = false }
local view, last, completed, shown, shownScanning, shownStale
local completedView, completedPick, completedTarget
P.state, P.depth = state, depth

local function TargetText()
    return view and view.TargetText() or nil
end

local function SetTarget(text)
    if view then view.SetTargetText(text) end
end

function P.CurrentTarget()
    return TargetText()
end

function P.SetView(v)
    local old = view
    view = v
    return old
end

function P.InitView()
    SetTarget(P.RestoreState(state, ns.CharData(KEY).plan))
end

function P.Scanning()
    return depth.ahOpen and ns.WritDepth.AuctionatorScanning()
end
local Scanning = P.Scanning

local function Stale(r)
    local stamp = r and r.stamp
    if not stamp then return false end
    local standing = ns.WritState.Standing()
    local cur = standing.total
    if r.mode == "favor" then cur = standing.favor end
    return stamp.cur ~= nil and cur ~= nil and stamp.cur ~= cur
end
P.Stale = Stale

local function StatusLine(standing)
    local parts = {}
    if standing.standingID then
        local s = P.StandingName(standing.standingID)
        if (standing.max or 0) > 0 then
            s = s .. (" %s / %s"):format(P.FormatNumber(standing.current or 0), P.FormatNumber(standing.max))
        end
        parts[1] = s
    else
        parts[1] = "Standing unknown"
    end
    parts[2] = "Favor " .. (standing.favor and P.FormatNumber(standing.favor) or "?")
    return table.concat(parts, "  |  ")
end

function P.DrawState(r)
    local scanning = Scanning()
    local entries, options, picked = {}, {}, false
    if r.target and r.target > 0 and r.options and #r.options > 0 and #r.plan.lines > 0 then
        options = P.OptionRows(r)
        if r.selected then
            entries, picked = P.Entries(r.view or r, state.view), true
        else
            entries = options
        end
    end
    local summary = P.Summary(r)
    if r == completed and r.calculatedAt then
        local text = "Calculated: " .. _G.date("%Y-%m-%d %H:%M", r.calculatedAt)
        if r.pricesStale then text = text .. "\n|cffffd100Prices may have changed - search again to refresh.|r" end
        if Stale(r) then text = text .. "\nProgress changed - search again before shopping." end
        summary = summary or {}
        summary.text = (summary.text and summary.text .. "\n" or "") .. text
        if summary.quests then summary.tail = (summary.tail ~= "" and summary.tail .. "\n" or "") .. text end
    end
    local busy = P.Busy(r)
    local list, noList = P.ListTexts()
    return {
        createLabel = list.label, createHint = list.tip,
        summary = summary, mode = state.mode, status = StatusLine(r.standing),
        createOn = not noList and r.selected ~= nil and not r.progress and not Stale(r),
        createTip = noList or (r.progress and CALC_TIP) or (r.selected and Stale(r) and STALE_TIP) or PICK_TIP,
        searchText = busy and "Cancel" or "Search",
        searchActive = busy or (depth.ahOpen and not scanning),
        searchTip = (not depth.ahOpen and "Search at the auction house.") or ((not busy and scanning) and SCAN_TIP or nil),
        rows = entries, options = options, picked = picked,
    }
end

local function Ready()
    return view ~= nil and view.Ready()
end

function P.Busy(r)
    return r ~= nil and (r.progress ~= nil or r.waiting == true or r.calculating == true)
end

--- Runs fn as the one calculation job; onDone(value) only when it finishes uncancelled, P.Cancel on an error.
function P.RunCalc(fn, onDone)
    ns.Async.Cancel(CALC)
    ns.Async.Run(CALC, fn, function(good, value)
        if good then onDone(value) else P.Cancel() end
    end)
    return ns.Async.Running(CALC)
end

local function Show(r)
    if not Ready() then return end
    shown = r
    shownScanning = Scanning()
    shownStale = r == completed and Stale(r) or false
    view.Draw(r, P.DrawState(r))
end
P.Show = Show

function P.LastResult()
    return last
end

function P.CompletedResult()
    return completed
end

function P.MarkStale()
    if completed then completed.pricesStale = true end
end

function P.ForgetShown()
    shown = nil
end

local Render

function P.SyncScanState()
    if not (view and view.IsShown() and shown) or Scanning() == shownScanning then return false end
    if shown.waiting and not Scanning() then Render() else Show(shown) end
    return true
end

function P.Tick()
    if not P.SyncScanState() and shown == completed and not shownStale and Stale(shown) then Show(shown) end
end

function P.Pick(i)
    if type(i) == "table" and i.group then
        state.view.closed[i.group] = not state.view.closed[i.group] or nil
        if last == completed then completedView, completedPick = state.view, state.pick end
        if last then Show(last) end
        return
    end
    local o = last and last.options and last.options[i]
    if not o then return end
    state.view = { closed = {} }
    state.pick = o.level
    P.SelectOption(last, state.pick)
    if last == completed then completedView, completedPick = state.view, state.pick end
    Show(last)
end

function P.FinishResult(r, calculatedAt)
    r.calculatedAt = calculatedAt
    ns.CharData(KEY).plan = r.savedPlan
    r.savedPlan = nil
    last, completed = r, r
    completedTarget = TargetText() or tostring(r.target or "")
    completedView, completedPick = state.view, state.pick
    Show(r)
end

local function Progress(mode)
    local st = ns.WritState.Standing()
    if mode == "favor" then return st.favor end
    return st.total
end

local function Now()
    local f = _G.GetServerTime
    return type(f) == "function" and f() or nil
end

local function ShowIdle(settingsChanged)
    P.StopDepth()
    last = nil
    Show({ idle = true, offline = not depth.ahOpen, settingsChanged = settingsChanged, mode = state.mode, standing = ns.WritState.Standing(), cands = { unpriced = {} }, input = {},
        target = P.ParseAmount(TargetText()) })
end
P.ShowIdle = ShowIdle

local function RefreshInputs()
    local saved = ns.CharData(KEY).plan
    if not (Ready() and type(saved) == "table" and saved.goal and saved.mode == state.mode) then return end
    if TargetText() ~= (saved.target or "") then return end
    local cur = Progress(state.mode)
    if type(cur) ~= "number" then return end
    local left = saved.goal - cur
    saved.target = left > 0 and tostring(left) or ""
    if left <= 0 then saved.goal = nil end
    SetTarget(saved.target)
end

Render = function()
    if not Ready() then return end
    local text = TargetText() or ""
    local target, cur = P.ParseAmount(text), Progress(state.mode)
    local savedPlan = { mode = state.mode, target = text,
        goal = target and type(cur) == "number" and cur + target or nil }
    local refreshing = false
    local provider = ns.Prices.Provider()
    if depth.ahOpen and provider and provider.history and not Scanning() and ns.WritDepth.ScanOutdated() then
        refreshing = ns.WritDepth.StartScan() and Scanning()
    end
    if Scanning() then
        P.StopDepth()
        last = { waiting = true, refreshing = refreshing, mode = state.mode, standing = ns.WritState.Standing(),
            cands = { unpriced = {} }, input = {} }
        Show(last)
        return
    end
    P.StopDepth()
    local mode, pick, targetText = state.mode, state.pick, TargetText()
    local running = P.RunCalc(function()
        local r = P.Calculate(nil, nil, mode, targetText, pick)
        r.priceCheck = P.PriceCheck(r, ns.GetSettings(KEY))
        return r
    end, function(r)
        r.stamp = { cur = cur }
        r.savedPlan = savedPlan
        last = r
        Show(r)
        P.StartDepth(r)
        if not depth.run then P.FinishResult(r, Now()) end
    end)
    if running then
        last = { calculating = true, mode = mode, standing = ns.WritState.Standing(), cands = { unpriced = {} }, input = {} }
        Show(last)
    end
end

function P.SetMode(mode)
    if not depth.ahOpen and completed then return end
    P.CancelNames()
    if P.SwitchMode(state, mode) then SetTarget("") end
    ShowIdle()
end

function P.Reset()
    if not depth.ahOpen and completed then return end
    P.CancelNames()
    state.pick = nil
    P.StopDepth()
    SetTarget("")
    ns.CharData(KEY).plan = { mode = state.mode, target = "" }
    ShowIdle()
end

function P.StandingItems()
    local items = {}
    local standing = ns.WritState.Standing()
    for _, id in ipairs(TARGET_STANDINGS) do
        local gain = P.GainTo(standing, id)
        local open = gain and gain > 0
        items[#items + 1] = {
            text = P.StandingName(id), right = open and P.FormatNumber(gain) or gain and "reached" or "-",
            disabled = not open,
            onClick = function()
                SetTarget(tostring(gain))
                if depth.ahOpen then P.Search() else Render() end
            end,
        }
    end
    return items
end

function P.SearchClick()
    if P.Busy(last) then P.Cancel() else P.Search() end
end

function P.Search()
    if not depth.ahOpen then return end
    P.CancelNames()
    if last == completed then completedView, completedPick = state.view, state.pick end
    state.pick = nil
    state.view = { closed = {} }
    if depth.queue then depth.queue:Clear() end
    Render()
end

local function RestoreCompleted()
    last = completed
    if not completed then return end
    state.mode = completed.mode
    if completedView then state.view, state.pick = completedView, completedPick end
    SetTarget(completedTarget or tostring(completed.target or ""))
end
P.RestoreCompleted = RestoreCompleted

function P.Cancel()
    P.CancelNames()
    P.StopDepth()
    RestoreCompleted()
    if last then Show(last) else ShowIdle() end
end

function P.StopAll()
    P.StopDepth()
    if P.Busy(last) then
        RestoreCompleted()
    end
    P.CancelNames()
end

function P.Open()
    if not depth.ahOpen and not last and completed then RestoreCompleted() end
    if depth.ahOpen or last ~= completed then RefreshInputs() end
    if last and not last.progress and not last.calculating then Show(last) else ShowIdle() end
end

function P.OnAHOpened()
    depth.ahOpen = true
    P.MarkStale()
    if view and view.IsShown() and shown then
        if last then Show(last) else ShowIdle() end
    end
end

function P.OnAHClosed()
    depth.ahOpen = false
    P.MarkStale()
    if P.Busy(last) then P.Cancel()
    elseif not last and completed then RestoreCompleted() end
    if view and view.IsShown() and shown then
        if last then Show(last) else ShowIdle() end
    end
end

function P.ViewShown()
    return view and view.IsShown() or false
end
