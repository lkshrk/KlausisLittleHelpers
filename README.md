# Klausi's Little Helpers

Small helpers for questing, routes and professions. Runs on retail and WoW Forever.

## Features

- Farm Tracker: tracks fishing and farming sessions with loot and per-area history (retail and Forever).
- TustUI Enhanced XP Bar: session XP and XP/hour on TustUI's XP bar (retail and Forever).
- RestedXP Quest Sync: keeps your quest tracker on the current RestedXP guide (Forever).
- Turn-in Route: plans the fastest route to every ready turn-in, guided by Shortest Path Forever when installed (Forever).
- Rep Finder: open reputation quests of the endgame factions by chain, with what blocks each, routed to the giver on click (Forever).
- Writ & Crate Planner: cheapest writs, crates and receipts for a rep or Favor target from Auctionator prices, with a buy-or-wait price check (Forever).
- Soulstone Reminder: warns when a soulstone is ready and no healer has one (Forever).
- Layer Change Prompt: moves the layer change prompt where you want it; Shift-drag to move (Forever).

Open it with `/klh` or the minimap button.

Documentation is in [docs/](docs/). To build, test or release, see [CONTRIBUTING.md](CONTRIBUTING.md).

## Saved settings

Version 0.2.0 does not import settings from older versions; they start fresh.

## License

GPL-3.0, see [LICENSE](LICENSE). The turn-in data in `Data/Writs.lua` is derived from [QuestieDB](https://github.com/Questie/QuestieDB) (GPL-3.0). The fetched Ace3 libraries in `Libs/` keep their own license, see [Libs/LICENSE-Ace3.txt](Libs/LICENSE-Ace3.txt); LibStub is public domain.
