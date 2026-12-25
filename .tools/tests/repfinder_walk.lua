local W = {}

local SKIP_FIELDS = { children = true, points = true, scripts = true, events = true, parent = true }

function W.Label(o)
    local p, depth = o.parent, 0
    while p and depth < 5 do
        for k, v in pairs(p) do
            if type(k) == "string" and not SKIP_FIELDS[k] then
                if v == o then return k end
                if type(v) == "table" and rawget(v, 1) ~= nil then
                    for _, x in ipairs(v) do if x == o then return k .. "[]" end end
                end
            end
        end
        p, depth = p.parent, depth + 1
    end
    return "?"
end

function W.Each(root, fn, path)
    path = path or (root.name or "root")
    for _, child in ipairs(root.children or {}) do
        local where = path .. "/" .. W.Label(child)
        fn(child, where)
        W.Each(child, fn, where)
    end
end

function W.Visible(o, root)
    while o and o ~= root do
        if o.shown == false then return false end
        o = o.parent
    end
    return true
end

local KINDS = {
    { "iconCell", function(o) return o.klhKind == "iconCell" end },
    { "columnHeader", function(o) return o.columnHeader end },
    { "cellHit", function(o) return o.cellHit end },
    { "tableRow", function(o) return o.ShowColumn and o.SetRowWidth end },
    { "twoLineRow", function(o) return o.SetTools and o.SetDim end },
    { "statCell", function(o) return o.SetCell end },
    { "panel", function(o) return o.AddTool and o.Body end },
    { "titleBand", function(o) return o.SetActions end },
    { "factLine", function(o) return o.SetFact end },
    { "factionRow", function(o) return o.star and o.content and o.statusIcon end },
    { "questRow", function(o) return o.chainButton and o.repBox end },
    { "stepRow", function(o) return o.mark and o.num and o.Paint end },
    { "alsoLabel", function(o) return o.label and o.SetRowWidth and not o.Update end },
    { "zoneHeader", function(o) return o.SetLocked and o.fold end },
    { "rewardRow", function(o) return o.prices and o.UpdateCosts end },
    { "priceToken", function(o) return o.amount and o.parent and o.parent.prices end },
    { "itemEntry", function(o) return o.nameFrame and o.slot end },
    { "lossButton", function(o) return o.SetLosses end },
    { "searchHost", function(o) return o.box and o.box.template == "SearchBoxTemplate" end },
    { "bookRow", function(o) return o.pin and o.sub and o.SetRowWidth end },
    { "routeStopRow", function(o) return o.doneIcon and o.detail and o.SetRowWidth and not o.pin end },
    { "hintBlock", function(o) return o.texts and o.lines and o.Update end },
    { "optionRow", function(o) return o.SetColumns and o.kind == "Button" end },
    { "lineRow", function(o) return o.SetColumns and o.kind == "Frame" end },
    { "targetHost", function(o) return o.box and o.arrow and o.box.kind == "EditBox" end },
    { "standingArrow", function(o) return o.tex and o.parent and o.parent.arrow == o end },
    { "railRunning", function(o) return o.SetEntry end },
    { "railMore", function(o) return o.isMore end },
    { "textArea", function(o) return o.box and o.area and o.SetRowWidth end },
    { "iconButton", function(o) return o.SetIconSize end },
}

function W.Kind(o)
    if o.kind ~= "Button" and o.kind ~= "CheckButton" and o.kind ~= "Frame" then return nil end
    for _, k in ipairs(KINDS) do
        if k[2](o) then return k[1] end
    end
end

function W.Owner(o)
    local p = o.parent
    while p do
        local k = W.Kind(p)
        if k then return p, k end
        p = p.parent
    end
end

-- Entries are { key, reason }; Unused() names entries nothing matched, so a stale entry fails its test.
function W.Allow(entries)
    local list = { reasons = {}, hits = {} }
    for _, e in ipairs(entries) do
        assert(type(e[2]) == "string" and e[2] ~= "", "allowlist entry " .. tostring(e[1]) .. " needs a reason")
        list.reasons[e[1]] = e[2]
    end
    function list.Match(key)
        if list.reasons[key] then
            list.hits[key] = true
            return true
        end
        return false
    end
    function list.Unused()
        local out = {}
        for key in pairs(list.reasons) do
            if not list.hits[key] then out[#out + 1] = key end
        end
        table.sort(out)
        return out
    end
    return list
end

function W.Near(a, b)
    return type(a) == "number" and type(b) == "number" and math.abs(a - b) < 1e-6
end

return W
