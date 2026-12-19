# What's new

## Crafting without TradeSkillMaster

- Without TradeSkillMaster the Crafting page still shows in the KLH window and explains what it does, what it needs and how to set it up.

## More factions on the Reputation page

- 18 new factions: Booty Bay, Gadgetzan, Ratchet and Everlook; Stormwind, Ironforge, Darnassus and Gnomeregan Exiles; Orgrimmar, Thunder Bluff, Undercity and Darkspear Trolls; and the battleground factions Stormpike Guard, Frostwolf Clan, Silverwing Sentinels, Warsong Outriders, The League of Arathor and The Defilers. Their hand-in quests, rewards and reward vendors are included.
- A quest that gives more to another city or goblin town sits in a folded "Shared from other cities" (or "towns") group at the end of that faction's list. It is not counted, marked or routed there, only under the faction it gives the most to.
- Totals over all factions (the overview, the rail count and the Dashboard) count each quest once, even when it gives reputation to several factions.
- The Rep Tracker knows the hand-in counts of the new factions' quests.
- The capital cities' racial mounts are on their Rewards pages at Exalted. If they are your own race's mounts, they show as available now with a line saying your race can buy them at any standing.
- Concerted Efforts and For Great Honor now count the Darkspear Islands Mark of Honor they also ask for, in the Rep Tracker, the quest's required items and the route's hand-in items.

## Data for the current game build

- Crafting knows the current recipes: six new ones, and the lower reagent counts of several flasks, potions and elixirs.
- Writ turn-ins: 16 more artisan writs know who takes them, so 147 of the 150 now point at their NPC.
- Reputation rewards: the Watchers' Initiate's Signets show what Nelanna Keeneye sells them for, and the Guardians of Hyjal seed pod and tabard prices are now the prices players saw. Three more reward vendors are listed: Argent Quartermaster Hasana, Kania and Elizabeth Ross.
- The Reputation page picks up the new quests in the current Questie database without an update of its own.

## Settings in one place, and a tidier window

- The settings have a sidebar: General, one page per tool, QoL for the small helpers, Profiles and About.
- General holds what several tools share, each set once: what shows waypoints, how a route treats waypoints already set, where prices come from, and the new "Hide the minimap button". Your "Route Waypoints" choice moved there and is kept.
- The settings pages look like the rest of the window. Each helper is a block of its own with clear space before the next, controls sit on compact rows, and a block's buttons come last. A helper that can be switched off has its switch on its title line.
- `/klh`, the minimap button and the key binding (now "Toggle KLH Window") reopen the page you closed within the last five minutes. After that, or after a login or reload, they open the Dashboard.
- In every list you can drag the scroll bar or click above or below it.
- Ctrl+click marks a place on the map everywhere. To skip a route stop, right-click it.
- Button labels are white in every window, also with EllesmereUI.
- Fixed: with the current Questie, the Reputation page showed quests for the other faction, completed quests and locked quests as available.
- Fixed: marking a place no longer opens the world map, which could cause an "action blocked" error the next time you opened the map in combat. A chat line says what was marked.
- Powderfuse: quests for Booty Bay, Gadgetzan, Ratchet and Everlook count toward it, and its page says so.

## Find the crafts worth making

- New page "Crafting" in the KLH window (`/klh demand`). It ranks every profession recipe by the gold it should earn a day, for three profiles: High volume, Regular and Premium. Filter by profession and by learned or not, search by name, and click a column head to sort.
- Each recipe shows sale rate, sales a day, profit and gold a day, in sections: "Pass", "Fails a gate" (with the failing figure in orange and what it would earn if it passed), "No profit" (the loss in red) and "No data".
- The same figures are on the tooltip of every item a profession makes. "Show on item tooltips" switches that off.
- The last evaluation is kept per character, so the page opens at once. It says when it was scanned and marks a scan older than a day as outdated; the Refresh icon scans again.
- Cooldown recipes (Mooncloth, transmutes) show what one character can make a day. Hover the clock for the cooldown and when you can craft again.
- An unlearned recipe shows the item that teaches it; hover it to see where it comes from, and Ctrl+click to mark that place on the map.
- It needs TradeSkillMaster, which holds the whole formula: you create six custom sources there once and KLH only reads them. The strings to paste are in `docs/4. Deep Dive/Craft Demand.md`, section "TSM setup"; `/klh demand setup` checks them.
- The numbers are estimates. Sale rate and daily sales are TradeSkillMaster's regional averages, not your auction house's.
- New setting "Take prices from" on General: Auctionator or TradeSkillMaster. With only one installed KLH uses that one.
- The Writ & Crate Planner works with either. With TradeSkillMaster its button sits on TradeSkillMaster's auction window, and without Auctionator the list button copies a search for TradeSkillMaster's Shopping tab.
- Writ plans show "You're Hired!" and "Special Deliveries" as quest links, remind you to open sealed writs first, and the Dashboard no longer reports cheap writs to a character who has done them all.
- Not yet tried against other TradeSkillMaster versions than 4.15.12.

## Routes that follow the ground

- Walks between stops are measured along real walkable ground in Kalimdor and the Eastern Kingdoms: around cliffs, lakes and mountains, over bridges, through tunnels and caves, and across zones only at a known road, pass, bridge, tunnel or lift. The route picks a flight or another order more often where the straight line was misleading.
- Swims count as slower than walking, and the open sea is never crossed on foot.
- Stormwind, Ironforge and Undercity are walked on their own floors, through their gates, lifts and Undercity's sewer. Lift rides count the wait and the ride.
- Mount Hyjal is reached through the tunnel at the end of Darkwhisper Gorge, and Thunder Bluff's rises over their rope bridges.
- The route line on the world map follows the ground instead of a bow between two ends, and runs along the road where the game paints one. Desolace, Stonetalon Mountains, Tanaris, Thousand Needles, Badlands, Searing Gorge and Deadwind Pass have no road the addon can read. Routes planned before this update keep the bow until refreshed.
- The Route page is rebuilt around the next stop: the way there, the quests at the stop and the items they need with how many you hold. Every source you can add has its own switch.
- The Quest Route window lists the last stop you finished, the current one and the next two. "Stops in the route window" in the Route settings sets how many.
- New option "Follow walkable terrain", on by default. Switch it off to plan with the older estimate.

## Ready for the first raids

- The Watchers and Guardians of Hyjal: the raid quests, the quartermaster Nelanna Keeneye, the Gray Warden Saber Mount and the new prices are listed, and both pages say where their reputation comes from.
- A quest that starts inside a raid leads you to the raid entrance.
- The Unsullied Owl Statuette says where it drops. Once it is in your bags its quest counts as ready and shows on the Dashboard.
- Rewards you get from a quest, such as Aisarra Nightmeadow's Enchanting and Engineering recipes, are listed with the faction's rewards. Click one to see its quest or mark its giver on the map; it is checked off once the quest is done.
- Quests for a profession you do not have sit in their own collapsed group and no longer count toward a faction's total. With the profession but too little skill, the quest says what it requires.
- Craftsman's Writs follow the December 8 change: each writ counts once and gives 175, 225 or 300 reputation, at any standing; Expert and Artisan writs need level 20 and 35.
- The Writ planner counts the new quests You're Hired! and Special Deliveries toward your target, and adds the three crates or writs they ask for.

## Find icons faster

- Every icon picker (macros, equipment sets, guild bank and bank tabs) now has a search box, on retail and WoW Forever.
- Search by item or ability name, even for things you do not own, or by the icon's file name.
- Search by what the icon shows: try "green potion", "purple skull" or "gold sword". Every word you type has to match.
- The search box follows EllesmereUI's look when it is installed.

## A new home for your helpers

- Open `/klh` or click the minimap button to see the new Dashboard, with your active sessions, ready quests and hand-ins, and the daily reset timer.
- Switch between Route, Tracking, Reputation, Books and Settings in one consistent window. Settings now has tabs and a compact three-column layout.

## WoW Forever

### Quest routes and waypoints

- Combine quest turn-ins, writs, reputation quest givers, reputation hand-ins and library books in one route. Preview stops before planning, add sources to an existing route, and choose which sources to include.
- See the next stop, travel directions, required items and estimated travel times. The small route watcher keeps the current stop in view while you play.
- Routes account for known crossings between zones, and can take the next planned flight when you speak to a flight master. Hold Shift to choose a flight yourself.
- Choose TomTom, Shortest Path Forever, EllesmereUI's waypoint arrow or the built-in game waypoint for guidance. TomTom remains the option for marking many locations at once.
- Skip stops individually, and confirm before clearing a route. Routes remember their planned travel times across reloads.

### Reputation

- Completed quests remain visible, including completed steps in quest chains, while available quests and unfinished requirements are easier to identify.
- Search and filter factions, favourite them from their detail pages, and browse reputation rewards and vendor locations. Tarnished Undermine Real now has its own rewards entry.
- Track reputation gains, hourly rates, held turn-in items and estimated time to your next standing. Start a session from Tracking, or let the tracker select your faction automatically.

### Library Books

- Find and track all 40 library books, with map locations, collection status, hints and milestone rewards.
- Mark missing books or add them to your route for the current continent or all continents. Found books are removed from the route automatically.

### Writ & Crate Planner

- The planner opens beside the auction house, with improved navigation, reputation links and price-check feedback. You can still browse your last result away from the auction house.

## Farming and general improvements

- Farming and reputation tracking share a compact watcher. Switch between running sessions, pause or stop them, and open related pages from the watcher title.
- Improved map-pin tooltips, layout consistency, EllesmereUI integration and reliability when addons or game data are still loading.
