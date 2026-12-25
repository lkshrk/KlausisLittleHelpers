local _, ns = ...

local K = ns.MailKeep
local Plain = ns.Plain

K.RUN_WINDOW = 2
K.RECOUNT = 0.25

local frame
local reported = false
local running = false
local pending = false
local lastSkip, countedAt = 0, 0
local kept = 0
local printed

function K.Header(i)
    return (K.InboxHeader or _G.GetInboxHeaderInfo)(i)
end

function K.Match(sender, subject)
    local good, result = pcall(K.Keep, Plain.Text(sender), Plain.Text(subject))
    if good then return result == true end
    if not reported then
        reported = true
        local handler = geterrorhandler and geterrorhandler()
        if handler then handler(result) end
    end
    return false
end

local function Count()
    local count = 0
    for i = 1, Plain.Number(_G.GetInboxNumItems()) or 0 do
        local _, _, sender, subject = K.Header(i)
        if K.Match(sender, subject) then count = count + 1 end
    end
    kept, countedAt = count, GetTime()
end

local function Finish()
    if not running then return end
    running = false
    if kept > 0 and kept ~= printed then
        printed = kept
        ns.Print("Mail Keep: kept " .. ns.Numbers.Plural(kept, "1 mail", "%d mails") .. ".")
    end
end

local function RunEnd()
    pending = false
    if not running then return end
    local left = K.RUN_WINDOW - (GetTime() - lastSkip)
    if left > 0 then
        pending = true
        return C_Timer.After(left, RunEnd)
    end
    Count()
    Finish()
end

function K.Skipped()
    local now = GetTime()
    if not running or now - countedAt >= K.RECOUNT then Count() end
    running, lastSkip = true, now
    if not pending then
        pending = true
        C_Timer.After(K.RUN_WINDOW, RunEnd)
    end
end

local function OnEvent(_, event, name)
    if event == "MAIL_CLOSED" then
        Finish()
        printed = nil
    elseif event == "ADDON_LOADED" and (name == "Blizzard_MailFrame" or name == "TradeSkillMaster") then
        K.Hook()
    end
end

local function Frame()
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", OnEvent)
    end
    return frame
end

--- Hooks nothing while the lists are empty; adding the first entry calls it again.
function K.Hook()
    local store = K.Store()
    if #store.senders == 0 and #store.subjects == 0 then return end
    local f = Frame()
    f:RegisterEvent("ADDON_LOADED")
    f:RegisterEvent("MAIL_CLOSED")
    K.HookBlizzard()
    K.HookTsm()
end
