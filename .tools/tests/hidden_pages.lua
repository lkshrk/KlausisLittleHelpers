-- Hides the hidden hub pages' children from a frame walk; returns the function that restores them.
return function(hub)
    local saved = {}
    for _, page in ipairs(hub.pageHost.children) do
        if page.shown == false then
            saved[#saved + 1] = { page, page.children }
            page.children = {}
        end
    end
    return function()
        for _, s in ipairs(saved) do s[1].children = s[2] end
    end
end
