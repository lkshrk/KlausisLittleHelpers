Small helpers for questing, routes and professions. Runs on **retail** and **WoW Forever**. Open it with `/klh` or the minimap button.

## The window

`/klh`, the minimap button (left-click) or the key binding "Toggle Klausi's Little Helpers" opens one window with a rail of pages. `/klh settings`, a right-click on the minimap button or the gear in the window opens the settings.

- **Today** lists what is ready now (reputation quests to pick up, quests ready to turn in, books to hand in) and what is running (a farm or rep session, a route). Click a line to open its page.
- **Helpers** lists every helper with its state, Start and Stop for the ones that run, Open and a gear for its settings. A helper that needs an addon says which; one that is off says "Off".
- **Route** shows the route you are following: every stop in order, what you can add to it, and Refresh and Stop (see Turn-in Route below). The rail shows how many stops are left.
- **Reputation** is the Rep Finder, below.
- **Writs** is the Writ & Crate Planner, below. Its rail line shows the writ market's change against the usual price once you have opened the auction house.

## Rep Finder (WoW Forever)

Every reputation quest you can still do, on the Reputation page of the Klausi's Little Helpers window.

- **32 factions**: the new WoW Forever factions, every Classic reputation faction (Cenarion Circle, Timbermaw Hold, Argent Dawn, Thorium Brotherhood, the centaur clans, Bloodsail Buccaneers, Darkmoon Faire and more), the battleground factions and the two Merchant's Favor factions.
- **Faction overview**: factions sorted into groups, favourites on top, a search box, and a filter for all factions, the ones you have met, or only those with a quest to pick up now. One click hides Exalted and finished factions.
- **See at a glance** whether you can pick up a quest, have one in progress, are still locked out, or are done.
- **Quest chains** show as one entry with every step (chain names from BtWQuests when installed).
- **What blocks a quest**: level, standing, earlier quests or a start item, and where that item drops.
- **Warnings** for quests that lower another faction's reputation.
- **Map marking**: mark one quest giver, or every giver you can visit now with Mark all (Mark all needs TomTom).
- **Rewards** of each faction by standing, with prices and whether you can afford them, and the vendors that sell them with a pin to mark each on the map.
- **Tarnished Undermine Real** sits in its own Currencies group: its page lists what Pix Xizzix in Booty Bay sells for it, with prices, and how many Reals you hold.
- Quests that are not in WoW Forever, or not for your side or race, are hidden.
- Open it with `/klh rep`, a key binding or the Reputation page of the window. The rail lists the pages; Reputation shows how many quests you can pick up now.
- **Track this faction** on a faction's page starts a rep session for it, or switches the running one (see the Rep Tracker).
- **Add givers to route** on a faction's page adds every quest giver you can pick up from now to your route (see Turn-in Route); **Remove givers from route** takes them off again. It needs Questie and the Turn-in Route.

## Library Books (WoW Forever)

All 40 library books on one page of the KLH window, so you can see what is left to find.

- Open it with `/klh books`, the key binding "Toggle Library Books", the Books page in the window's list or Open on the Helpers page. The list shows how many books you have handed in.
- Books are grouped by continent, yours first, then "Other zones".
- A row's icon shows whether the book is still to find, in your bags or quest log, or handed in. Books that are not in WoW Forever yet are dimmed.
- Click a row and its hint, the path to it, other reported spots, and "Use it from your bags." or "Hand it in at <NPC>." show beside the list.
- The pin on a row marks the book on the map.
- The header counts your books. Hover it for found, handed in and the next reward.
- **Mark all** adds every missing book as a waypoint (needs TomTom).
- **Route** adds the books you still need, on this continent or on all, to your route. It needs Questie and the Turn-in Route. Found books drop off the route by themselves, and in combat it plans once the fight is over.
- The eye hides the books you have handed in.

## Writ & Crate Planner (WoW Forever)

Plans the cheapest Craftsman's Writs, Waylaid Crates and Forged Delivery Receipts that reach a trade camp reputation or Merchant's Favor target, from your Auctionator prices. It needs Auctionator.

- Open it with `/klh writs`, the Writs page in the window's list, Open on the Helpers page, or the "Writ Planner" button beside the auction house. The button shows while the auction house is open and the Writs page is not, and carries a chevron and the change against the usual price for writs and for crates. "Plan writs" on a Merchant's Favor faction page of the Reputation page opens it too.
- The top of the page shows your standing and Favor (click it to open that faction in Reputation), the Rep and Favor buttons, the amount to gain with an arrow that fills in the rep to reach a standing, Search and the settings gear.
- Search plans at the auction house: type an amount and press Search or Enter. It adds up live listings for the items you buy in bulk, and Cancel stops it. Away from the auction house you can browse the last result of the session.
- The left column lists every option, cheapest first, with its cost and zones and a chevron when it is cheap, high or not worth buying against the usual price. Hover an option to see its cost breakdown. Click one to pick it: its groups (fold them by their header) and what to buy follow.
- The right column shows the summary and the plan of the picked option. **Reset** clears the amount and the plan; **Create Auctionator list** makes a shopping list of what you still need to buy and opens it at the auction house.
- `/klh writs macros`, or Create macros in the planner's settings, makes the macros "KLH Receipt" and "KLH Fill Crate": one press per item puts a receipt on an empty crate or fills a crate.
- The planner learns real reputation values from your turn-ins.

## Rep Tracker (WoW Forever)

Follows a reputation farm while you play. Open it with `/klh repfarm` (optionally with a faction name or id), Start on the Helpers page or Track this faction on a Rep Finder faction page.

- It uses the Farm Tracker's watcher. While both run, a switch icon in the header flips between them.
- The summary shows your standing, elapsed time and rep gained as "this session (all time)", rep per hour and the rep in the turn-in items you hold.
- "To <next standing>" and "To Exalted" show the time left. A "with turn-ins" line below counts the rep of the items you hold, and an "items" line shows how many of the main turn-in item you hold and need (or the rep, when every turn-in is capped).
- Item rows show what you looted, hold, still need and what a hand-in gives.
- Left-click the title to open the tracked faction on the Reputation page; right-click it to pick a faction, or leave it on Automatic. The Farm Tracker's title opens the Helpers page.
- Pause and stop icons sit in the header. It pauses by itself after a few idle minutes, and a session survives /reload and relog.
- **Rep hand-ins** is a Turn-in Route source: it adds a stop for each repeatable turn-in you can hand in with the items in your bags (not the bank), at the quest's finisher. It works with or without a running session, once the Rep Finder's quest data is loaded.

## Other helpers

- **Turn-in Route** (Forever): plans the fastest route to your stops, with flights, ships and zeppelins, guided by the waypoint provider you choose (see Waypoints below). At a flight master it flies you to the route's next flight destination (hold Shift to choose yourself).
  - **One route, several sources.** Quests ready to turn in, writs, library books, Rep Finder quest givers and Rep Tracker hand-ins can all be in the same route. Each stop shows the verb of its source ("Turn in", "Pick up", "Hand in") and its icon.
  - **Adding.** The checkmark on the world map adds every ready quest and writ (right-click to add one source, such as Rep givers or Books, or to stop the route); Rep givers and Rep hand-ins join a route only through the Route page or the faction page; Route in Library Books, Add givers to route in the Rep Finder and the Add buttons on the Route page add one source each. Every add goes into the route you already have and plans again from where you stand. Only Refresh starts over from the sources.
  - **The Route page** lists every stop (click one to aim the arrow at it, Ctrl+click to skip it), has a line per source with a switch, the number of stops it would add now (stops already on the route do not count) and an Add button, and Refresh and Stop. A source you switch off is skipped in later plans ("Switched off: ..."); its stops stay until you refresh. The factions you chose for Rep givers are forgotten when the route ends. With no route it says why the last plan added nothing.
  - **The Quest Route window** is a strip with the current stop and a count like "4 stops left - 2 left out". Click its title to open the Route page.
  - **Limit.** A route holds 25 stops. The rest is reported as "N stops left out" in the message, on the strip and on the Route page, and an add looks at them again.
  - **Finished stops leave by themselves**: a turned-in quest, a handed-in or found book, a picked-up quest or a hand-in whose items are gone. A source whose data is not loaded yet keeps its stops and says so ("their stops stay") instead of failing.
- **Waypoints** (Forever): chooses what shows KLH's waypoints and arrow for the Turn-in Route, the Rep Finder and Library Books: Automatic (the first available), TomTom, Shortest Path Forever, the game waypoint or EllesmereUI's arrow. TomTom shows many waypoints at once; the others show one at a time. Unavailable choices say why and are greyed.
- **Writ & Crate Planner** (Forever): the Writs page of the KLH window. It plans the cheapest writs, crates and receipts for a reputation or Merchant's Favor target from your Auctionator prices, with a buy-or-wait price check (see Writ & Crate Planner above).
- **RestedXP Quest Sync** (Forever): keeps your quest tracker on the current RestedXP guide.
- **Soulstone Reminder** (Forever): warns when a soulstone is ready and no healer has one.
- **Layer Change Prompt** (Forever): moves the layer change prompt where you want it (Shift-drag).
- **Farm Tracker** (retail and Forever): tracks fishing and farming sessions with loot and per-area history. A click on its watcher title opens the Helpers page.
- **Rep Tracker** and **Library Books** (Forever): see their sections above.
- **TustUI Enhanced XP Bar** (retail and Forever): session XP and XP/hour on TustUI's XP bar.
- **Minimap Button** (retail and Forever): left-click opens the window, right-click the settings, also in the addon compartment.

## Optional addons

Questie (Rep Finder quest lists, Library Books hand-ins and routes), TomTom (waypoints and Mark all, 4.4.0 or newer), BtWQuests (chain names), Auctionator (writ prices), Shortest Path Forever (guidance), RestedXP (quest sync), TustUI (XP bar). EllesmereUI is supported: KLH windows take on its look and colours, and its Waypoint Arrow shows the game waypoint.

## License

GPL-3.0, see [LICENSE](https://github.com/lkshrk/KlausisLittleHelpers/blob/main/LICENSE). Bundled data and libraries keep their own licenses, listed below.

## Credits and data sources

Bundled data:

- [Data from ForeverDB.net](https://foreverdb.net) (GPL-3.0 with an attribution term): `Features/RepFinder/Data/Rewards.lua` ships the vendor prices ForeverDB players saw at the Powderfuse, Earthen Ring, Kirin Tor and Nightclaw Druids vendors, the Cenarion Circle vendor prices (Mishta and Vargus, seen in Forever, and Kania, from ForeverDB's Classic record) and the Merchant's Favor costs of the Azeroth Commerce Authority and Durotar Supply and Logistics rewards; `Features/RepFinder/Data/Currencies.lua` ships Pix Xizzix's Tarnished Undermine Real prices and location. Rep Finder quest sides, givers and which quests are live in WoW Forever were also checked against ForeverDB; those records are not shipped, only the corrections drawn from them.
- [QuestieDB](https://github.com/Questie/QuestieDB): the writ turn-in data in `Data/Writs.lua` is derived from QuestieDB Forever, used under GPL-3.0 as its [LICENSE.md](https://github.com/Questie/QuestieDB/blob/master/LICENSE.md) allows. The Rep Finder reads the installed Questie addon at runtime. The Library Books ids (quests, items, containers) and the coordinates of the book containers in `Features/Books/Data/Books.lua` come from QuestieDB Forever, under the same GPL-3.0 terms.
- [CMaNGOS classic-db](https://github.com/cmangos/classic-db) (GPL-3.0): the landing points of the six mage city teleports in `Data/Teleports.lua`.
- [Carbonite-Forever](https://github.com/Alexsir-Wolf/Carbonite-Forever) (GPL-3.0): the walkable zone crossings in `Data/ZoneGates.lua` come from its WoW Forever zone connections; [docs/zone-gates.md](https://github.com/lkshrk/KlausisLittleHelpers/blob/main/docs/zone-gates.md) lists each one.
- [wago.tools](https://wago.tools): WoW Forever client tables: taxi paths and spell names behind `Data/TaxiPaths.lua` and `Data/Teleports.lua`, `Faction` (faction identity) behind the Rep Finder factions and `ItemSparse` (reward standings) behind its reward catalog. That game data belongs to Blizzard Entertainment.
- WoW Forever client terrain: `Data/Terrain.lua` (walkable regions and walking distances, not used by the route planner yet) is derived from the installed client's terrain tiles, read with [CascLib](https://github.com/ladislav-zezula/CascLib) (MIT, not bundled) by `scripts/terrain/`, with zones from the wago.tools `AreaTable`, `UiMap` and `UiMapAssignment` tables; [docs/terrain-routing.md](https://github.com/lkshrk/KlausisLittleHelpers/blob/main/docs/terrain-routing.md) describes it. That game data belongs to Blizzard Entertainment.
- [Forever Knowledge Base](https://github.com/gBlaku/wow-forever-kb): its item and item source exports, read by the Rep Finder rewards updater, corroborate the reward standings in `Features/RepFinder/Data/Rewards.lua`.
- [Wowhead Forever](https://www.wowhead.com/forever): item tooltips behind `Data/WaylaidCrates.lua`.
- Library Books placement: the Wowhead Forever, [method.gg](https://www.method.gg/wow-forever/wow-forever-all-library-books-locations-and-rewards) and [mmonster.co](https://mmonster.co/wow-forever/guides/library-books) library book guides, compared for each book in [docs/books.md](https://github.com/lkshrk/KlausisLittleHelpers/blob/main/docs/books.md). The hint texts are our own wording.

References for Rep Finder standing gates, quest fixes and rewards (each value names its source in [docs/rep-finder-gates.md](https://github.com/lkshrk/KlausisLittleHelpers/blob/main/docs/rep-finder-gates.md) and [docs/rep-finder-rewards.md](https://github.com/lkshrk/KlausisLittleHelpers/blob/main/docs/rep-finder-rewards.md)): [AllTheThings](https://github.com/ATTWoWAddon/AllTheThings) (MIT), [Azeroth Pilot Reloaded](https://github.com/Azeroth-Pilot-Reloaded/Azeroth-Pilot-Reloaded) (GPL-3.0), RestedXP guides, Polestar guides, [warcraft.wiki.gg](https://warcraft.wiki.gg), Wowhead Forever, MetaForge, forever.warcraftdb.com, conquestcapped.com, wowcalc.net, wowforever.be, wofwforever.com, outof.games, wowforever.gg, warcraftmaps.com, forg.gg, foreverchanges.pro, gamemaps.net, foreverquestlog.com, kovarel.com, wow-pro.com, wow-rep.com, wow.gg, wow-professions.com, mobalytics.gg, mmonster.co, pcgames.de, endgametools.com, metabot.gg, expcarry.com, seramate.com, wow-boost.com, maxloot.pro, overgear.com, bald.gg and zockify.com.

Libraries: Ace3 ([Libs/LICENSE-Ace3.txt](https://github.com/lkshrk/KlausisLittleHelpers/blob/main/Libs/LICENSE-Ace3.txt)), LibStub (public domain), LibDataBroker-1.1 and LibDBIcon-1.0, each under its authors' terms.

World of Warcraft and Blizzard Entertainment are trademarks or registered trademarks of Blizzard Entertainment, Inc. KLH is not affiliated with Blizzard Entertainment.
