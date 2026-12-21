local _, ns = ...

local K = ns.MailKeep

K.TSM_MARKER = "Mailing/Internal/Open.lua"
K.FAKE_COD = 1

local TSM_MARKER_BACK = "Mailing\\Internal\\Open.lua"
local COD = 6
local hooked = false

local function FromTsmOpener()
    local stack = _G.debugstack and _G.debugstack(2)
    if type(stack) ~= "string" then return false end
    return stack:find(K.TSM_MARKER, 1, true) ~= nil or stack:find(TSM_MARKER_BACK, 1, true) ~= nil
end

local function Pass(...)
    local _, _, sender, subject = ...
    if not (K.Match(sender, subject) and FromTsmOpener()) then return ... end
    local values = { n = select("#", ...), ... }
    values[COD] = K.FAKE_COD
    K.Skipped()
    return unpack(values, 1, values.n)
end

function K.HookTsm()
    if hooked or not ns.AddonLoaded("TradeSkillMaster") then return end
    local original = _G.GetInboxHeaderInfo
    if type(original) ~= "function" then return end
    hooked = true
    K.InboxHeader = original
    -- Only TSM's bulk opener sees the fake COD, so manual opens and every list show the real mail.
    _G.GetInboxHeaderInfo = function(...)
        return Pass(original(...))
    end
end
