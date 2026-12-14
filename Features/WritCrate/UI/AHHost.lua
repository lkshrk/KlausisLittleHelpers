local _, ns = ...

ns.WritPlanner = ns.WritPlanner or {}
local P = ns.WritPlanner
local Plain = ns.Plain

local MIN_W, MIN_H = 750, 450
local held = setmetatable({}, { __mode = "v" })
local others = setmetatable({}, { __mode = "k" })

function P.AuctionHost()
    return _G.AuctionHouseFrame or _G.AuctionFrame
end

function P.TsmFront()
    return P.depth.ahOpen and ns.Tsm.AuctionVisible()
end

local function Call(frame, method)
    local ok, v = pcall(function() return frame[method](frame) end)
    if not ok then return false end
    return true, Plain.Value(v)
end

function P.FrameRead(frame, method)
    local _, v = Call(frame, method)
    return v
end

local function Is(frame, method)
    local ok, v = Call(frame, method)
    return ok and v == true
end

local function Area(frame)
    if type(frame) ~= "table" then return nil end
    local ok, forbidden = Call(frame, "IsForbidden")
    if not ok or forbidden ~= false then return nil end
    local known, protected = Call(frame, "IsProtected")
    if not known or protected ~= false then return nil end
    local named, name = Call(frame, "GetName")
    if not named or name ~= nil then return nil end
    if P.FrameRead(frame, "GetParent") ~= _G.UIParent then return nil end
    if not (Is(frame, "IsShown") and Is(frame, "IsMouseEnabled") and Is(frame, "IsMovable")
        and Is(frame, "IsToplevel")) then return nil end
    -- TSM registers each of its windows in _G under tostring(frame) to list it in UISpecialFrames.
    if rawget(_G, tostring(frame)) ~= frame then return nil end
    local w, h = P.FrameRead(frame, "GetWidth"), P.FrameRead(frame, "GetHeight")
    local scale = P.FrameRead(frame, "GetEffectiveScale")
    if type(w) ~= "number" or type(h) ~= "number" or type(scale) ~= "number" then return nil end
    if w < MIN_W or h < MIN_H or scale <= 0 then return nil end
    return w * h * scale * scale
end

local function Matching()
    local list = {}
    local root = _G.UIParent
    if not root then return list end
    local kids = { root:GetChildren() }
    for i = 1, #kids do
        local area = Area(kids[i])
        if area then list[#list + 1] = { frame = kids[i], area = area } end
    end
    return list
end

local function Forget()
    for frame in pairs(others) do others[frame] = nil end
end

local function NoteOthers()
    Forget()
    for _, m in ipairs(Matching()) do others[m.frame] = true end
end

local function Scan()
    local fresh, any
    local seen = {}
    for _, m in ipairs(Matching()) do
        seen[m.frame] = true
        if not any or m.area > any.area then any = m end
        if not others[m.frame] and (not fresh or m.area > fresh.area) then fresh = m end
    end
    for frame in pairs(others) do
        if not seen[frame] then others[frame] = nil end
    end
    local pick = fresh or any
    return pick and pick.frame
end

function P.TsmFrame()
    if not P.depth.ahOpen then
        held.frame = nil
        Forget()
        return nil
    end
    if not ns.Tsm.AuctionVisible() then
        held.frame = nil
        NoteOthers()
        return nil
    end
    local frame = held.frame
    if frame and Area(frame) then return frame end
    frame = Scan()
    held.frame = frame
    return frame
end

function P.AttachHost()
    if P.TsmFront() then return P.TsmFrame() end
    local host = P.AuctionHost()
    if host and host:IsShown() then return host end
end

function P.ScreenBox(frame)
    local scale = P.FrameRead(frame, "GetEffectiveScale")
    local ok, base = pcall(function() return UIParent:GetEffectiveScale() end)
    local ratio = type(scale) == "number" and ok and type(base) == "number" and base > 0 and scale / base or 1
    local box = {}
    for key, method in pairs({ left = "GetLeft", right = "GetRight", top = "GetTop", bottom = "GetBottom" }) do
        local v = P.FrameRead(frame, method)
        box[key] = type(v) == "number" and v * ratio or nil
    end
    return box
end
