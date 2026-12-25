Small helpers for questing, routes and professions. Runs on **retail** and **WoW Forever**. Open it with `/klh` or the minimap button.

## The window

`/klh`, the minimap button (left-click) or the key binding "Toggle KLH Window" opens Dashboard in a shared window. The first time it opens Features, which lists everything KLH can do and what still needs a key or a setting. Each page has a monochrome icon on the rail, with an accent bar on the current page. Settings is at the bottom; `/klh settings` and right-clicking the minimap button open it directly. Settings pages use tabs and three equally sized columns of controls.

The rail shows counts where available. Active lists up to two ongoing sessions or routes above Settings; hover for details or click to open the relevant page. Additional entries appear under "+N more", which opens Dashboard.

- **Dashboard** has compact Active and Ready now panels, with the daily reset time and counts in its header. Active shows ongoing sessions and routes, with elapsed time and available pause/stop actions. Ready now lists quest turn-ins, reputation quests and hand-ins, books ready to hand in and cheap writ markets, with relevant actions.
- **Tracking** starts and stops the Reputation and Farm Trackers. Starting reputation tracking opens a faction selection menu; fishing starts automatically.
- **Route** previews ready stops and lets you choose sources or plan a route. When active, it shows the current stop, available sources and ordered stops.
- **Reputation** is the Rep Finder, below.
- **Crafting** (Forever, needs TradeSkillMaster) ranks every profession recipe by the gold it should earn a day; see TradeSkillMaster Craft Demand below. Without TradeSkillMaster the page explains what it needs.
- **Books** shows the book collection, selected book details and milestone rewards.
- **Settings** has a sidebar with General (what shows waypoints, where prices come from, the minimap button), one page per tool, QoL for the small helpers, Profiles and About. Each shared choice is set once, on General.

## Rep Finder (WoW Forever)

Every reputation quest you can still do, on the Reputation page of the Klausi's Little Helpers window.

- **50 factions**: the new WoW Forever factions, every Classic reputation faction (Cenarion Circle, Timbermaw Hold, Argent Dawn, Thorium Brotherhood, the centaur clans, Bloodsail Buccaneers, Darkmoon Faire and more), the capital cities, the goblin towns, the battleground factions and the two Merchant's Favor factions.
- **Shared quests**: a quest that gives more to another city or goblin town sits in a folded "Shared from other cities" (or "towns") group and counts only under the faction it gives the most to.
- **Faction overview**: factions sorted into groups, favourites on top, a search box, and a filter for all factions, the ones you have met, or only those with a quest to pick up now. One click hides Exalted and finished factions.
- **See at a glance** whether you can pick up a quest, have one in progress, are still locked out, or are done.
- **Quest chains** show as one entry with every step (chain names from BtWQuests when installed).
- **What blocks a quest**: level, standing, earlier quests or a start item, and where that item drops.
- **Warnings** for quests that lower another faction's reputation.
- **Map marking**: mark one quest giver, or every giver you can visit now with Mark all (Mark all needs TomTom).
- **Rewards** of each faction by standing, with prices and whether you can afford them, and the vendors that sell them with a pin to mark each on the map. A city's racial mounts show as available at any standing to its own race.
- **Tarnished Undermine Real** sits in its own Currencies group: its page lists what Pix Xizzix in Booty Bay sells for it, with prices, and how many Reals you hold.
- Quests that are not in WoW Forever, or not for your side or race, are hidden.
- Open it with `/klh rep`, a key binding or the Reputation page of the window. The rail lists the pages; Reputation shows how many quests you can pick up now.
- Start faction tracking from Tracking, or use the Rep Tracker watcher menu.
- Choose factions using the Rep givers add button on Route to include their available quest givers. It needs Questie and the Turn-in Route.

## Library Books (WoW Forever)

All 40 library books on one page of the KLH window, so you can see what is left to find.

- Open it with `/klh books`, the key binding "Toggle Library Books", or the Books page in the window's list. The list shows how many books you have handed in.
- Books are grouped by continent, yours first, then "Other zones".
- A row's icon shows whether the book is still to find, in your bags or quest log, or handed in. Books that are not in WoW Forever yet are dimmed.
- Click a row and its hint, the path to it, other reported spots, and "Use it from your bags." or "Hand it in at <NPC>." show beside the list.
- The pin on a row marks the book on the map.
- The header counts your books. Hover it for found, handed in and the next reward.
- **Mark all** adds every missing book as a waypoint (needs TomTom).
- **Route** adds the books you still need, on this continent or on all, to your route. It needs Questie and the Turn-in Route. Found books drop off the route by themselves, and in combat it plans once the fight is over.
- The eye hides the books you have handed in.

## Writ & Crate Planner (WoW Forever)

Plans the cheapest Craftsman's Writs, Waylaid Crates and Forged Delivery Receipts that reach a trade camp reputation or Merchant's Favor target, from your Auctionator or TradeSkillMaster prices. It needs one of the two; with only one installed KLH uses that one, and with both it uses Auctionator unless you pick TradeSkillMaster under **Prices** in the KLH options.

- Open it with `/klh writs`, or the "Writ Planner" button beside the auction house. The button shows while the auction house is open and the planner is not visible (with TradeSkillMaster's auction window in front it sits above that window's top right corner, and the planner opens beside it, or over its right part when the window fills the screen), and carries a chevron and the change against the usual price for writs and for crates. "Plan writs" on a Merchant's Favor faction page of the Reputation page opens it too.
- The top of the page shows your standing and Favor (click it to open that faction in Reputation), the Rep and Favor buttons, the amount to gain with an arrow that fills in the rep to reach a standing, Search and the settings gear.
- Search plans at the auction house: type an amount and press Search or Enter. It adds up live listings for the items you buy in bulk, and Cancel stops it. Away from the auction house you can browse the last result of the session.
- The left column lists every option, cheapest first, with its cost and zones and a chevron when it is cheap, high or not worth buying against the usual price. Hover an option to see its cost breakdown. Click one to pick it: its groups (fold them by their header) and what to buy follow.
- The right column shows the summary and the plan of the picked option. **Reset** clears the amount and the plan; **Create Auctionator list** makes a shopping list of what you still need to buy and opens it at the auction house. Without Auctionator the button reads **Copy TSM search** and shows the plan as a search you copy into TradeSkillMaster's Shopping tab.
- With TradeSkillMaster as the price source, prices come from the price source you name under Prices on the General settings page (default `dbminbuyout`) and the price check compares against a second one (default `dbmarket`) instead of a price history.
- `/klh writs macros`, or Create macros in the planner's settings, makes the macros "KLH Receipt" and "KLH Fill Crate": one press per item puts a receipt on an empty crate or fills a crate.
- The planner learns real reputation values from your turn-ins.

## Rep Tracker (WoW Forever)

Follows a reputation farm while you play. Open it with `/klh repfarm` (optionally with a faction name or id), Start on the Tracking page.

- It uses the Farm Tracker's watcher. While both run, a switch icon in the header flips between them.
- The summary shows your standing, elapsed time and rep gained as "this session (all time)", rep per hour and the rep in the turn-in items you hold.
- "To <next standing>" and "To Exalted" show the time left. A "with turn-ins" line below counts the rep of the items you hold, and an "items" line shows how many of the main turn-in item you hold and need (or the rep, when every turn-in is capped).
- Item rows show what you looted, hold, still need and what a hand-in gives.
- Left-click the title to open the tracked faction on the Reputation page; right-click it to pick a faction, or leave it on Automatic. The Farm Tracker's title opens Dashboard.
- Pause and stop icons sit in the header. It pauses by itself after a few idle minutes, and a session survives /reload and relog.
- **Rep hand-ins** is a Turn-in Route source: it adds a stop for each repeatable turn-in you can hand in with the items in your bags (not the bank), at the quest's finisher. It works with or without a running session, once the Rep Finder's quest data is loaded.

## Other helpers

- **Turn-in Route** (Forever): plans the fastest route to your stops, with flights, ships and zeppelins and walks measured along the walkable ground (around cliffs and lakes, over bridges, through tunnels, and on the cities' own floors), guided by the waypoint provider you choose (see Waypoints below). At a flight master it flies you to the route's next flight destination (hold Shift to choose yourself).
  - **One route, several sources.** Quests ready to turn in, writs, library books, Rep Finder quest givers and Rep Tracker hand-ins can all be in the same route. Each stop shows the verb of its source ("Turn in", "Pick up", "Hand in") and its icon.
  - **Adding.** The checkmark on the world map adds every ready quest and writ (right-click to add one source, such as Rep givers or Books, or to stop the route); Choose Rep givers on the Route page. Route in Library Books and the Add buttons on the Route page add sources. Every add goes into the route you already have and plans again from where you stand. Only Refresh starts over from the sources.
  - **The Route page** has three panels: Next stop shows the directions on the left and the quests and needed items (with how many you hold) on the right; Add to route lists sources with switches, counts of new stops and Add buttons; Stops lists the route in order, with travel estimates where known. Click a stop to aim the arrow, or right-click to skip it. With no route, Plan route orders ready stops from your position and the list previews what is available. A switched-off source is skipped in later plans; its stops stay until Refresh. Stopping asks for confirmation, and the Rep givers selections are forgotten when the route ends. The Route page reports the last plan message.
  - **The Quest Route window** lists the last stop you finished, the current stop and the next two, with a count like "4 stops left - 2 left out". "Stops in the route window" in the Route settings sets how many (1 to 8). Click its title to open the Route page.
  - **On the world map** each walk is drawn along the ground it uses, and along the road where the game paints one.
  - **Limit.** A route holds 25 stops. The rest is reported as "N stops left out" in the message, on the strip and on the Route page, and an add looks at them again.
  - **Finished stops leave by themselves**: a turned-in quest, a handed-in or found book, a picked-up quest or a hand-in whose items are gone. A source whose data is not loaded yet keeps its stops and says so ("their stops stay") instead of failing.
- **Prices** (Forever): chooses where KLH takes item prices from, Auctionator or TradeSkillMaster. Automatic uses the one that is installed, and Auctionator when both are. For TradeSkillMaster you can name the price source for today's price and the one the price check compares against. The Writ & Crate Planner uses it.
- **Waypoints** (Forever): chooses what shows KLH's waypoints and arrow for the Turn-in Route, the Rep Finder and Library Books: Automatic (the first available), TomTom, Shortest Path Forever, the game waypoint or EllesmereUI's arrow. TomTom shows many waypoints at once; the others show one at a time. Unavailable choices say why and are greyed.
- **Writ & Crate Planner** (Forever): a separate planner window beside the auction house. It plans the cheapest writs, crates and receipts for a reputation or Merchant's Favor target from your Auctionator or TradeSkillMaster prices, with a buy-or-wait price check (see Writ & Crate Planner above).
- **RestedXP Quest Sync** (retail and Forever): keeps your quest tracker on the current RestedXP guide: Questie's, or the game's own (also when another addon restyles it) while Questie's tracker is off.
- **Soulstone Reminder** (retail and Forever): warns when no healer has a soulstone (on Forever also in dungeons), and can post in group chat when a soulstone lands on a healer (yours only, or any warlock's).
- **Conjured Trade** (Forever): one key binding, "Trade Conjured Items" (or `/click KLHConjuredTradeButton`), for warlocks and mages: each press does the next step, conjure, open a trade with your mouseover or target (or click a player), put the healthstone or the water and food in, accept. Mages set how many stacks of water and food go into one trade on the QoL settings page. Trades a group member opens with you are filled too; other trades are left alone.
- **Mail Keep**: keeps mail from listed senders, or whose subject contains listed text or is exactly a listed subject (upper and lower case ignored), out of Open All Mail and TradeSkillMaster's bulk opening. Manage the lists on the Mail settings page or with `/klh mailkeep`.
- **Layer Change Prompt** (retail and Forever): moves the layer change prompt where you want it (Shift-drag).
- **Farm Tracker** (retail and Forever): tracks fishing and farming sessions with loot and per-area history. A click on its watcher title opens Dashboard.
- **Rep Tracker** and **Library Books** (Forever): see their sections above.
- **TustUI Enhanced XP Bar** (retail and Forever): session XP and XP/hour on TustUI's XP bar.
- **Minimap Button** (retail and Forever): left-click opens the window, right-click the settings, also in the addon compartment. It can be hidden on the General settings page.
- **TradeSkillMaster Craft Demand** (Forever): a Crafting page in the KLH window that lists every profession recipe as a table (sale rate, sales a day, profit, gold a day) in the sections Pass, Fails a gate, No profit and No data, kept between sessions with its scan time, searchable by name, sortable by column and ranked by the gold it should earn a day (profiles High volume, Regular, Premium; your professions, all or one; all, learned or not learned recipes, with the item that teaches an unlearned one), and a "KLH Demand" block with the same figures on the tooltip of every item a profession makes. TradeSkillMaster holds the formula: you create six custom sources there once (checks on sale rate, daily sales, return and profit, lost deposits, gold a day), KLH reads their values, and your TradeSkillMaster operations can use the same sources. `/klh demand` opens the page; `/klh demand setup` checks the sources.
- **Icon Search** (retail and Forever): search the game's icon pickers (and EllesmereUI's) by item or ability name, texture filename or appearance, such as "green potion" or "purple skull". Works even for items and spells you do not own. Hover an icon to see its name, icon ID, and the spell and item IDs that use it. The Icon Search page in the KLH window browses every icon, filters spell or item icons, and opens a copy popup for an icon's ID, file name or spell and item IDs on click.
- **Boss Notes**: write a note per raid boss; in a raid a small window shows the one for the next boss. Off until you turn it on in the settings. `/klh notes`

## Optional addons

Questie (Rep Finder quest lists, Library Books hand-ins and routes), TomTom (waypoints and Mark all, 4.4.0 or newer), BtWQuests (chain names), Auctionator or TradeSkillMaster (writ prices), Shortest Path Forever (guidance), RestedXP (quest sync), TustUI (XP bar). EllesmereUI is supported: KLH windows take on its look and colours, and its Waypoint Arrow shows the game waypoint.

## License

GPL-3.0, see [LICENSE](https://github.com/lkshrk/KlausisLittleHelpers/blob/main/LICENSE). Bundled data and libraries keep their own licenses, listed below.

## Credits and data sources

Bundled data:

- [Data from ForeverDB.net](https://foreverdb.net) (GPL-3.0 with an attribution term): `Features/RepFinder/Data/Rewards.lua` ships the vendor prices ForeverDB players saw at the Powderfuse, Earthen Ring, Kirin Tor and Nightclaw Druids vendors, the Cenarion Circle vendor prices (Mishta and Vargus, seen in Forever, and Kania, from ForeverDB's Classic record) and the Merchant's Favor costs of the Azeroth Commerce Authority and Durotar Supply and Logistics rewards; `Features/RepFinder/Data/Currencies.lua` ships Pix Xizzix's Tarnished Undermine Real prices and location; `Data/Recipes.lua` marks the crafted items ForeverDB lists as binding on pickup where the game client's own item table has no row for them. Rep Finder quest sides, givers and which quests are live in WoW Forever were also checked against ForeverDB; those records are not shipped, only the corrections drawn from them.
- [QuestieDB](https://github.com/Questie/QuestieDB): the writ turn-in data in `Data/Writs.lua` is derived from QuestieDB Forever, used under GPL-3.0 as its [LICENSE.md](https://github.com/Questie/QuestieDB/blob/master/LICENSE.md) allows. The Rep Finder reads the installed Questie addon at runtime. The Library Books ids (quests, items, containers) and the coordinates of the book containers in `Features/Books/Data/Books.lua` come from QuestieDB Forever, under the same GPL-3.0 terms.
- [CMaNGOS classic-db](https://github.com/cmangos/classic-db) (GPL-3.0): the landing points of the six mage city teleports in `Data/Teleports.lua`.
- [Carbonite-Forever](https://github.com/Alexsir-Wolf/Carbonite-Forever) (GPL-3.0): the walkable zone crossings in `Data/ZoneGates.lua` come from its WoW Forever zone connections; [docs/zone-gates.md](https://github.com/lkshrk/KlausisLittleHelpers/blob/main/docs/zone-gates.md) lists each one.
- [wago.tools](https://wago.tools): WoW Forever client tables: taxi paths and spell names behind `Data/TaxiPaths.lua` and `Data/Teleports.lua`, `Faction` (faction identity) behind the Rep Finder factions and `ItemSparse` (reward standings) behind its reward catalog. That game data belongs to Blizzard Entertainment.
- WoW Forever client terrain: `Data/Terrain.lua` (walkable regions and walking distances, which the route planner walks by) is derived from the installed client's terrain tiles, read with [CascLib](https://github.com/ladislav-zezula/CascLib) (MIT, not bundled) by `scripts/terrain/`, with zones from the wago.tools `AreaTable`, `UiMap` and `UiMapAssignment` tables; [docs/terrain-routing.md](https://github.com/lkshrk/KlausisLittleHelpers/blob/main/docs/terrain-routing.md) describes it. That game data belongs to Blizzard Entertainment.
- [Forever Knowledge Base](https://github.com/gBlaku/wow-forever-kb): its item and item source exports, read by the Rep Finder rewards updater, corroborate the reward standings in `Features/RepFinder/Data/Rewards.lua`.
- [Wowhead Forever](https://www.wowhead.com/forever): item tooltips behind `Data/WaylaidCrates.lua`.
- Library Books placement: the Wowhead Forever, [method.gg](https://www.method.gg/wow-forever/wow-forever-all-library-books-locations-and-rewards) and [mmonster.co](https://mmonster.co/wow-forever/guides/library-books) library book guides, compared for each book in [docs/books.md](https://github.com/lkshrk/KlausisLittleHelpers/blob/main/docs/books.md). The hint texts are our own wording.

References for Rep Finder standing gates, quest fixes and rewards (each value names its source in [docs/rep-finder-gates.md](https://github.com/lkshrk/KlausisLittleHelpers/blob/main/docs/rep-finder-gates.md) and [docs/rep-finder-rewards.md](https://github.com/lkshrk/KlausisLittleHelpers/blob/main/docs/rep-finder-rewards.md)): [AllTheThings](https://github.com/ATTWoWAddon/AllTheThings) (MIT), [Azeroth Pilot Reloaded](https://github.com/Azeroth-Pilot-Reloaded/Azeroth-Pilot-Reloaded) (GPL-3.0), RestedXP guides, Polestar guides, [warcraft.wiki.gg](https://warcraft.wiki.gg), Wowhead Forever, MetaForge, forever.warcraftdb.com, conquestcapped.com, wowcalc.net, wowforever.be, wofwforever.com, outof.games, wowforever.gg, warcraftmaps.com, forg.gg, foreverchanges.pro, gamemaps.net, foreverquestlog.com, kovarel.com, wow-pro.com, wow-rep.com, wow.gg, wow-professions.com, mobalytics.gg, mmonster.co, pcgames.de, endgametools.com, metabot.gg, expcarry.com, seramate.com, wow-boost.com, maxloot.pro, overgear.com, bald.gg and zockify.com.

Libraries: Ace3 ([Libs/LICENSE-Ace3.txt](https://github.com/lkshrk/KlausisLittleHelpers/blob/main/Libs/LICENSE-Ace3.txt)), LibStub (public domain), LibDataBroker-1.1 and LibDBIcon-1.0, each under its authors' terms.

World of Warcraft and Blizzard Entertainment are trademarks or registered trademarks of Blizzard Entertainment, Inc. KLH is not affiliated with Blizzard Entertainment.
