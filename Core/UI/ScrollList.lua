local _, ns = ...
local UI = ns.UI

local function Spec(list, kind)
    return list.kinds[kind] or error("UI.ScrollList: unknown kind " .. tostring(kind), 3)
end

local function Release(list, host)
    local child = host.klhListChild
    if not child then return end
    host.klhListChild, child.klhListData = nil, nil
    child:Hide()
    local spare = list.spare[child.klhListKind]
    spare[#spare + 1] = child
end

local function Take(list, kind, host)
    local spare = list.spare[kind]
    local child = table.remove(spare)
    if child then
        child:SetParent(host)
        return child
    end
    local spec = Spec(list, kind)
    child = CreateFrame(spec.frameType or "Frame", nil, host)
    child.klhListKind = kind
    spec.setup(child)
    return child
end

-- Kinds share the box's frame pools, so each pooled host carries a child built for one kind.
local function Assign(list, host, data)
    local kind = data.kind
    local spec = list.kinds[kind]
    local child = host.klhListChild
    if not child then
        child = Take(list, kind, host)
        child:ClearAllPoints()
        child:SetAllPoints(host)
        child:Show()
        host.klhListChild = child
    end
    child.klhListData = data
    spec.init(child, data)
end

local Methods = {}

function Methods:SetItems(items, opts)
    for _, item in ipairs(items or {}) do Spec(self, item.kind) end
    self.box:SetDataProvider(_G.CreateDataProvider(items or {}), (opts and opts.keep) == true)
    self.bar:Update()
end

local function CopyInto(target, source)
    for k in pairs(target) do target[k] = nil end
    for k, v in pairs(source) do target[k] = v end
end

function Methods:Refill(items)
    local dp = self.box:GetDataProvider()
    if not dp or self:Count() ~= #items then return false end
    for i, item in ipairs(items) do
        if dp:Find(i).kind ~= item.kind then return false end
    end
    local changed = {}
    for i, item in ipairs(items) do
        local stored = dp:Find(i)
        if stored ~= item then
            local copy = {}
            CopyInto(copy, item)
            changed[#changed + 1] = { stored, copy }
        end
    end
    for _, pair in ipairs(changed) do CopyInto(pair[1], pair[2]) end
    self:ForEachFrame(function(child, data) self.kinds[data.kind].init(child, data) end)
    return true
end

function Methods:SetListHeight(height)
    self:SetHeight(height)
    self.box:SetHeight(height)
    self.bar:Update()
end

function Methods:Count()
    return self.box:GetDataProviderSize()
end

function Methods:ForEachFrame(fn)
    self.box:ForEachFrame(function(host)
        local child = host.klhListChild
        if child then fn(child, child.klhListData) end
    end)
end

function Methods:ContentWidth()
    return self.box:GetWidth()
end

function Methods:SetRowWidth(width)
    self:SetWidth(width)
    self.box:SetWidth(width - UI.ScrollBar.WIDTH)
    self.bar:Update()
end

local function New(parent, width, height, opts)
    local list = CreateFrame("Frame", nil, parent)
    list:SetSize(width, height)
    for k, fn in pairs(Methods) do list[k] = fn end
    list.kinds, list.spare = {}, {}
    for kind, spec in pairs(opts.kinds) do
        assert(type(spec.extent) == "number" and type(spec.setup) == "function" and type(spec.init) == "function",
            "UI.ScrollList: kind " .. tostring(kind) .. " needs extent, setup and init")
        list.kinds[kind], list.spare[kind] = spec, {}
    end
    local box = CreateFrame("Frame", nil, list, "WowScrollBoxList")
    box:SetPoint("TOPLEFT", list, "TOPLEFT", 0, 0)
    box:SetSize(width - UI.ScrollBar.WIDTH, height)
    list.box = box
    local view = _G.CreateScrollBoxListLinearView(0, 0, 0, 0, 0)
    view:SetElementFactory(function(factory)
        factory("Frame", function(host, data) Assign(list, host, data) end)
    end)
    view:SetElementExtentCalculator(function(_, data) return list.kinds[data.kind].extent end)
    view:SetElementResetter(function(host) Release(list, host) end)
    box:Init(view)
    list.bar = UI.ScrollBar(list, box)
    return list
end

UI.ScrollList = New
