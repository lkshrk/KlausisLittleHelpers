local _, ns = ...

ns.Hub.RegisterSection({
    id = "settings", group = "settings", order = 10, title = "Settings", icon = "hubSettings",
    build = function(host, width, height) return ns.OptionsWindow.Build(host, width, height) end,
    show = function(page, target) ns.OptionsWindow.Show(page, target) end,
}, nil)
