local _, ns = ...

local K = ns.MailKeep

local hooked = setmetatable({}, { __mode = "k" })

function K.HookBlizzard()
    local button = _G.OpenAllMail
    if type(button) ~= "table" or hooked[button] then return end
    local original = button.ShouldSkipCurrentMail
    if type(original) ~= "function" then return end
    hooked[button] = true
    button.ShouldSkipCurrentMail = function(self, ...)
        local skip = original(self, ...)
        if skip then return skip end
        local _, _, sender, subject = K.Header(self.mailIndex)
        if not K.Match(sender, subject) then return skip end
        K.Skipped()
        return true
    end
end
