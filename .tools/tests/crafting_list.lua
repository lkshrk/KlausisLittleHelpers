local List = {}

function List.Frames(panel)
    local out = {}
    if not panel.empty:IsShown() then
        panel.list:ForEachFrame(function(frame) out[#out + 1] = frame.row or frame.header end)
    end
    return out
end

function List.Show(panel, index)
    local list = panel.list
    local item = list.box:GetDataProvider():Find(index)
    list.box:ScrollToElementDataIndex(index)
    local found
    list:ForEachFrame(function(frame, data) if data == item then found = frame.row or frame.header end end)
    return found
end

function List.Each(panel, fn)
    if panel.empty:IsShown() then return end
    for i = 1, panel.list:Count() do
        if fn(List.Show(panel, i), i) == false then break end
    end
    panel.list.box:SetScrollPercentage(0)
end

function List.Find(panel, match)
    for _, frame in ipairs(List.Frames(panel)) do
        if match(frame) then return frame end
    end
    local at
    List.Each(panel, function(frame, i)
        if match(frame) then at = i return false end
    end)
    return at and List.Show(panel, at)
end

return List
