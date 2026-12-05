local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "ScrollArea" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Features/RepFinder/Logic/Standing.lua"); addon("Features/RepFinder/Logic/Grouping.lua")
for _, f in ipairs({ "Style", "Crest", "TopFrame", "FactionCard", "Overview" }) do addon("Features/RepFinder/UI/" .. f .. ".lua") end
local saved = { FACTION_BAR_COLORS = rawget(_G, "FACTION_BAR_COLORS"), NORMAL_FONT_COLOR = rawget(_G, "NORMAL_FONT_COLOR"),
    SOUNDKIT = rawget(_G, "SOUNDKIT"), PlaySound = rawget(_G, "PlaySound"), CooldownFrame_SetDisplayAsPercentage = rawget(_G, "CooldownFrame_SetDisplayAsPercentage") }
_G.FACTION_BAR_COLORS = { [4] = { r = 0.9, g = 0.7, b = 0 }, [5] = { r = 0, g = 0.6, b = 0.1 }, [8] = { r = 0, g = 0.6, b = 0.1 } }
_G.NORMAL_FONT_COLOR = { r = 1, g = 0.82, b = 0 }
local sounds = {}
_G.SOUNDKIT = { IG_SPELLBOOK_OPEN = 829 }
_G.PlaySound = function(id) sounds[#sounds + 1] = id end
local shownPct
_G.CooldownFrame_SetDisplayAsPercentage = function(_, pct) shownPct = pct end
local function near(a, b, msg) ok(math.abs(a - b) < 1e-3, (msg or "") .. ": " .. tostring(a) .. " ~= " .. tostring(b)) end

local function FM(id, name, extra)
    local fm = { faction = { id = id, name = name, icon = "Interface\\Icons\\INV_Misc_Book_11" },
        standing = { label = "Neutral", reaction = 4, cur = 220, max = 3000 }, total = 9, done = 1, available = 0, open = 0 }
    for k, v in pairs(extra or {}) do fm[k] = v end
    return fm
end
local opened, hideClicks = nil, 0
local view = ns.RepFinder.UI.Overview(UIParent, { onOpen = function(id) opened = id end, onHideFinished = function() hideClicks = hideClicks + 1 end })
local tm = FM(576, "Timbermaw Hold", { available = 2, open = 14, total = 37, done = 23 })
local gh = FM(2765, "Guardians of Hyjal", { total = 5, done = 5, allDone = true })
local wa = FM(2819, "The Watchers", { total = 0, done = 0, standing = { label = "Neutral", reaction = 4, cur = 0, max = 3000, start = true } })
local rp = FM(809, "Shen'dralar", { open = 8, exalted = true, available = 3, standing = { label = "Exalted", reaction = 8, cur = 1, max = 1, capped = true } })
local model = { factions = { tm, rp, wa, gh }, byId = {}, available = 2 }
view:Update(model, { hideFinished = false })
eq(view.headline.text, "2 quests available now", "headline is one plain line")
eq(#view.headers, 3, "three category headers")
eq(view.headers[1].label.text, "Quests available"); eq(view.headers[1].count.text, "1")
eq(view.headers[2].label.text, "Nothing to pick up right now"); eq(view.headers[2].count.text, "2")
eq(view.headers[3].label.text, "Completed"); eq(view.headers[3].count.text, "1")
local cards = view.cards
eq(#cards, 4)
eq(cards[1].fm, tm); eq(cards[2].fm, wa); eq(cards[3].fm, gh); eq(cards[4].fm, rp, "Exalted goes last, in Completed")
local function Y(f) return f.points[1][5] end
local function X(f) return f.points[1][4] end
eq(Y(view.headers[1]), 0); eq(Y(cards[1]), -28, "cards start 4 below the 24 px header"); eq(X(cards[1]), 0)
eq(view.headers[1].height, 24); eq(view.headers[1].divider, nil, "no divider per group")
eq(Y(view.headers[2]), -(28 + 116 + 4), "next header 8 px below a 112 px card")
eq(X(cards[2]), 0); eq(X(cards[3]), 378, "second column 4 px right"); eq(Y(cards[3]), Y(cards[2]))
eq(Y(view.headers[3]), Y(cards[2]) - 120)
eq(view.grid.contentHeight, -Y(cards[4]) + 116, "content height ends after the last row")
for _, c in ipairs(cards) do eq(c.width, 374); eq(c.height, 112, "native card size") end

eq(cards[1].meta.text, "23 of 37 quests done"); eq(cards[1].badgeCount.text, "2"); eq(cards[1].questIcon.shown, true)
eq(cards[1].check.shown, false); eq(cards[1].desaturation, 0)
eq(cards[1].questIcon.file, "Interface\\GossipFrame\\AvailableQuestIcon"); eq(cards[1].questIcon.width, 16, "quest icon at native 16")
env.Fire(cards[1], "OnEnter"); eq(env.tooltip.text, "2 quests you can pick up now"); env.Fire(cards[1], "OnLeave")
eq(cards[2].meta.text, "None right now", "a faction without quests"); eq(cards[2].badgeCount.shown, false); eq(cards[2].questIcon.shown, false)
eq(cards[2].count.text, "0 / 3,000 \194\183 not met yet")
env.Fire(cards[2], "OnEnter"); eq(env.tooltip.shown, false, "no tooltip without quests to pick up")
eq(cards[3].meta.text, "All quests done"); eq(cards[3].check.shown, false, "all done but not Exalted gets no check")
eq(cards[4].check.shown, true); eq(cards[4].desaturation, 1, "a completed card is desaturated"); eq(cards[4].alpha, 1, "never dimmed by alpha")
eq(cards[4].badgeCount.shown, false, "completed shows no count"); eq(cards[4].count.shown, false, "capped shows the standing only")
eq(cards[4].check.width, 20); eq(cards[4].check.height, 19)

env.Fire(cards[1], "OnClick"); eq(opened, 576); eq(sounds[1], 829, "opening plays the Journal sound")
view:Update(model, { hideFinished = true })
eq(#view.headers, 2, "Hide completed drops the Completed group"); eq(#view.cards, 3)
eq(cards[4].shown, false, "the Exalted card is released")
eq(view.hide.pressed, true); eq(view.hide.highlightLocked, true, "pressed state when on")
eq(view.hide.text, "Hide completed"); eq(view.hide.template, "UIMenuButtonStretchTemplate"); eq(view.hide.width, 120)
env.Fire(view.hide, "OnClick"); eq(hideClicks, 1)
view:Update({ factions = { gh }, byId = {}, available = 0 }, {})
eq(view.headline.text, "No quests available now")
view:Update({ factions = { tm }, byId = {}, available = 1 }, {})
eq(view.headline.text, "1 quest available now")
eq(view.hide.pressed, false); eq(view.hide.highlightLocked, false)
view:Update({ loading = true }, {}); eq(view.message.text, "Loading quests from Questie..."); eq(view.headline.shown, false)
eq(view.hide.shown, false, "no Hide completed while loading"); eq(#view.cards, 0)
view:Update({ notice = "Questie is not loaded." }, {})
eq(view.message.text, "Questie is not loaded."); eq(view.message.shown, true); eq(view.hide.shown, false)
local any = false; for _, c in ipairs(cards) do if c.shown then any = true end end
eq(any, false, "no cards with a notice")
local up = FM(2765, "Guardians of Hyjal", { total = 0, done = 0, upcoming = "A future event." })
view:Update({ factions = { up, tm }, byId = {}, available = 2 }, {})
local upCard = view.cards[2]
eq(upCard.fm, up); eq(upCard.upcoming.shown, true, "nothing to pick up shows what is coming")
eq(upCard.upcoming.text, "A future event."); eq(upCard.upcoming.maxLines, 2)
eq(upCard.upcoming.points[1][2], upCard.meta, "below the meta line"); eq(upCard.upcoming.points[1][3], "BOTTOMLEFT")
ok(upCard.upcoming.points[1][5] < 0)
tm.upcoming = "Later."; view:Update({ factions = { up, tm }, byId = {}, available = 2 }, {})
eq(view.cards[1].fm, tm); eq(view.cards[1].upcoming.shown, false, "hidden while quests can be picked up")
tm.upcoming = nil; up.allDone, up.exalted = true, true
view:Update({ factions = { up }, byId = {}, available = 0 }, {}); eq(view.cards[1].upcoming.shown, false, "hidden on a completed card")

local card = ns.RepFinder.UI.FactionCard(UIParent)
eq(card.art.atlas, nil, "no Blizzard card art when the atlas is missing"); ok(card.art.colorTexture, "a plain fill instead")
env.atlases["ui-journeys-renown-button"] = {}; env.atlases["ui-journeys-renown-button-pressed"] = {}
env.atlases["ui-journeys-renown-radial-bar"] = {}
env.atlases["ui-journeys-renown-radial-fill"] = { file = 12345, leftTexCoord = 0.1, rightTexCoord = 0.2, topTexCoord = 0.3, bottomTexCoord = 0.4 }
card = ns.RepFinder.UI.FactionCard(UIParent, function(id) opened = id end)
env.Fire(card, "OnClick"); eq(opened, 576, "no faction yet, no open")
eq(card.art.atlas, "ui-journeys-renown-button", "Blizzard renown card art"); eq(card.hl.atlas, "ui-journeys-renown-button")
eq(card.hl.layer, "HIGHLIGHT"); eq(card.hl.blendMode, "ADD"); eq(card.hl.alpha, 0.25)
env.Fire(card, "OnMouseDown"); eq(card.art.atlas, "ui-journeys-renown-button-pressed"); env.Fire(card, "OnMouseUp")
eq(card.art.atlas, "ui-journeys-renown-button")
card:Update(tm)
eq(card.name.text, "Timbermaw Hold"); eq(card.name.width, 222); eq(card.name.wordWrap, false)
eq(card.standing.text, "Neutral"); near(card.standing.textColor[1], 0.9, "standing in FACTION_BAR_COLORS"); near(card.standing.textColor[2], 0.7)
eq(card.count.text, "220 / 3,000"); eq(card.count.alpha, 0.72)
local crest = card.crest
eq(crest.width, 60); eq(crest.icon.width, 40, "crest drawn at 40 of its 64"); eq(crest.icon.file, "Interface\\Icons\\INV_Misc_Book_11")
eq(crest.ring.atlas, "ui-journeys-renown-radial-bar"); eq(crest.ring.width, 60, "ring 96 native drawn at 60")
eq(crest.swipe.swipeTexture, 12345); near(crest.swipe.swipeColor[1], 0.9, "swipe in the standing colour")
eq(crest.swipe.texCoordRange[1].x, 0.1); eq(crest.swipe.texCoordRange[2].y, 0.4)
near(shownPct, 220 / 3000, "swipe shows standing progress"); eq(crest.swipe.reverse, true); near(crest.swipe.rotation, math.pi)
card:Update(rp, true); near(shownPct, 1, "capped fills the ring"); eq(card.desaturation, 1)
near(crest.swipe.swipeColor[1], 0.5, "a completed card greys the swipe"); near(crest.swipe.swipeColor[3], 0.5)
card:Update(tm); near(crest.swipe.swipeColor[1], 0.9, "an open card keeps the standing colour")
card:Update(rp, true)
card:Update(gh); eq(card.desaturation, 0, "desaturation clears on reuse"); eq(card.check.shown, false)
env.atlases["ui-journeys-renown-radial-fill"] = nil
card:Update(tm); eq(crest.swipe.shown, false, "no swipe without the fill atlas")

local register
_G.EllesmereUI = { RegisterSkin = function(_, fn) register = fn end }
addon("Core/Skin.lua")
local skinned = ns.RepFinder.UI.FactionCard(UIParent)
local panels = {}
register({ Panel = function(f) panels[#panels + 1] = f end })
eq(panels[1], skinned, "EUI skins the card as a panel")
eq(skinned.art.shown, false, "EUI hides the Blizzard art"); eq(skinned.hl.colorTexture[4], 0.06, "EUI hover is a faint white fill")
eq(skinned.blizzard, false)
_G.EllesmereUI = nil

for k, v in pairs(saved) do _G[k] = v end
env.Restore()
