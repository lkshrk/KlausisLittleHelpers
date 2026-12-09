local Build = setfenv(assert(loadfile('.tools/tests/today_page_fixture.lua')), getfenv(1))()
local fx = Build({ state = 'typical' })
local page = fx.page
eq(page.band.title:GetText(), 'Dashboard')
eq(#page.panels, 2)
eq(page.panels[1].title:GetText(), 'Active')
eq(page.panels[2].title:GetText(), 'Ready now')
eq(page.panels[1].gridSlot[2], 12)
eq(page.panels[2].gridSlot[2], 12)
local active, ready = page.byName.running, page.byName.ready
fx.SetState('full')
eq(page.byName.running, active, 'active panel reused')
eq(page.byName.ready, ready, 'ready panel reused')
eq(page.byName.running.gridSlot[4], 3, 'Active leaves three tracks for Ready now')
eq(page.byName.ready.gridSlot[4], 3, 'Ready now keeps useful space')
page.byName.ready.area:SetScroll(30)
fx.data.full.running.Shelf = nil
fx.data.full.running.Farm = nil
fx.ns.Hub.Refresh(); fx.env.RunTimers()
eq(page.byName.ready.area:GetScroll(), 30, 'ready scroll survives resizing')
fx.SetState('sparse')
eq(#page.panels[1].rows, 0)
fx.Done()
