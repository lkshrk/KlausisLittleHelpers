# Klausi's Little Helpers

Small helpers for questing, routes and professions. Runs on retail and WoW Forever.

## Features

- Farm Tracker: tracks fishing and farming sessions with loot and per-area history (retail and Forever).
- TustUI Enhanced XP Bar: session XP and XP/hour on TustUI's XP bar (retail and Forever).
- RestedXP Quest Sync: keeps your quest tracker on the current RestedXP guide (Forever).
- Turn-in Route: plans the fastest route to every ready turn-in, guided by Shortest Path Forever when installed (Forever).
- Rep Finder: 32 reputation factions (WoW Forever, Classic, battleground and Merchant's Favor) with the quests you can still do, grouped into chains, what blocks each, quest givers marked on the map, and each faction's rewards by standing (Forever).
- Writ & Crate Planner: cheapest writs, crates and receipts for a rep or Favor target from Auctionator prices, with a buy-or-wait price check (Forever).
- Soulstone Reminder: warns when a soulstone is ready and no healer has one (Forever).
- Layer Change Prompt: moves the layer change prompt where you want it; Shift-drag to move (Forever).
- Minimap Button: opens the settings (left-click) and the helpers menu (right-click) from the minimap or the addon compartment (retail and Forever).

Open it with `/klh` or the minimap button.

Documentation is in [docs/](docs/). To build, test or release, see [CONTRIBUTING.md](CONTRIBUTING.md).

## Saved settings

Version 0.2.0 does not import settings from older versions; they start fresh.

## License

GPL-3.0, see [LICENSE](LICENSE). Bundled data and libraries keep their own licenses, listed below.

## Credits and data sources

Bundled data:

- [Data from ForeverDB.net](https://foreverdb.net) (GPL-3.0 with an attribution term): `Features/RepFinder/Data/Rewards.lua` ships the vendor prices ForeverDB players saw at the Powderfuse, Earthen Ring, Kirin Tor and Nightclaw Druids vendors, the Cenarion Circle vendor prices (Mishta and Vargus, seen in Forever, and Kania, from ForeverDB's Classic record) and the Merchant's Favor costs of the Azeroth Commerce Authority and Durotar Supply and Logistics rewards. Rep Finder quest sides, givers and which quests are live in WoW Forever were also checked against ForeverDB; those records are not shipped, only the corrections drawn from them.
- [QuestieDB](https://github.com/Questie/QuestieDB): the writ turn-in data in `Data/Writs.lua` is derived from QuestieDB Forever, used under GPL-3.0 as its [LICENSE.md](https://github.com/Questie/QuestieDB/blob/master/LICENSE.md) allows. The Rep Finder reads the installed Questie addon at runtime.
- [CMaNGOS classic-db](https://github.com/cmangos/classic-db) (GPL-3.0): the landing points of the six mage city teleports in `Data/Teleports.lua`.
- [wago.tools](https://wago.tools): WoW Forever client tables: taxi paths and spell names behind `Data/TaxiPaths.lua` and `Data/Teleports.lua`, `Faction` (faction identity) behind the Rep Finder factions and `ItemSparse` (reward standings) behind its reward catalog. That game data belongs to Blizzard Entertainment.
- [Forever Knowledge Base](https://github.com/gBlaku/wow-forever-kb): its item and item source exports, read by the Rep Finder rewards updater, corroborate the reward standings in `Features/RepFinder/Data/Rewards.lua`.
- [Wowhead Forever](https://www.wowhead.com/forever): item tooltips behind `Data/WaylaidCrates.lua`.

References for Rep Finder standing gates, quest fixes and rewards (each value names its source in [docs/rep-finder-gates.md](docs/rep-finder-gates.md) and [docs/rep-finder-rewards.md](docs/rep-finder-rewards.md)): [AllTheThings](https://github.com/ATTWoWAddon/AllTheThings) (MIT), [Azeroth Pilot Reloaded](https://github.com/Azeroth-Pilot-Reloaded/Azeroth-Pilot-Reloaded) (GPL-3.0), RestedXP guides, Polestar guides, [warcraft.wiki.gg](https://warcraft.wiki.gg), Wowhead Forever, MetaForge, forever.warcraftdb.com, conquestcapped.com, wowcalc.net, wowforever.be, wofwforever.com, outof.games, wowforever.gg, warcraftmaps.com, forg.gg, foreverchanges.pro, gamemaps.net, foreverquestlog.com, kovarel.com, wow-pro.com, wow-rep.com, wow.gg, wow-professions.com, mobalytics.gg, mmonster.co, pcgames.de, endgametools.com, metabot.gg, expcarry.com, seramate.com, wow-boost.com, maxloot.pro, overgear.com, bald.gg and zockify.com.

Libraries: Ace3 ([Libs/LICENSE-Ace3.txt](Libs/LICENSE-Ace3.txt)), LibStub (public domain), LibDataBroker-1.1 and LibDBIcon-1.0, each under its authors' terms.

World of Warcraft and Blizzard Entertainment are trademarks or registered trademarks of Blizzard Entertainment, Inc. KLH is not affiliated with Blizzard Entertainment.
