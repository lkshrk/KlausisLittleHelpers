# Deep Dive: Boss Notes

## Overview

`Features/BossNotes/` (key `BossNotes`, retail and Forever, off by default, switched live on its own settings page) keeps one private note per raid boss and shows the note of the next boss in a small window inside a raid. Notes are written on the hub's Boss Notes page. `/klh notes` opens the page and `/klh notes show` brings a closed window back in a raid and starts the preview anywhere else. Nothing is sent or shared.

The target is never read. Unit names and ids are hidden in Forever instances, in and out of combat, so targeting cannot pick the boss. The place the player is in, the pull, the kill and the raid lockout do. The window's title is always the boss name, so a wrong guess shows.

## Files

- **`Data/Bosses.lua`** (`ns.Data.RaidBosses`, the only file gated to Forever): the three Forever raids with their bosses in order, wings, area ids and room names, written by hand. Sources in [boss-notes.md](../boss-notes.md). Forever has no Adventure Guide tables, so a raid added later needs a data edit.
- **`BossNotesLogic.lua`** (`ns.BossNotesLogic`): the pure visit and next-boss rules.
- **`BossNotesState.lua`** (`ns.BossNotes`): notes, per-character storage and change listeners.
- **`BossNotesSettings.lua`**: the defaults, `BN.Setting(key)` and the options.
- **`BossNotesRaids.lua`**: which raids there are and where the player is, from the shipped list or the Adventure Guide.
- **`BossNotesRaid.lua`**: the game events, the lockout read, `BN.Current()`.
- **`BossNotesPreview.lua`**: the preview of the window outside a raid (`BN.Preview()`, `StartPreview`, `StopPreview`, `StepPreview`).
- **`UI/NoteWindow.lua`**, **`UI/Page.lua`**: the window and the hub page (section `bossnotes`, group `tools`, after Icon Search). The page's text box is `UI.TextArea` (`Core/UI/TextArea.lua`).
- **`BossNotes.lua`**: registration and `/klh notes`.

## Next-boss rule

A boss is dead when the lockout says so or the visit saw it killed. The window shows, in this order:

1. The picked boss (pulled, or chosen with the arrows). A pulled pick is passed over when the lockout reports it dead; an arrow pick is shown even when dead.
2. The first living boss at the current place.
3. The first living boss in the wing of the last kill.
4. The first living boss of the list.

With none, the window hides.

- A pull (`ENCOUNTER_START`) picks that boss. A wipe keeps the pick.
- A kill (`ENCOUNTER_END` with success) marks it dead and clears the pick. A hidden encounter id means the pulled boss; a hidden result is settled by the lockout.
- The arrows step through the whole list, dead bosses included, and wrap. The pick holds until a pull, a kill or a move to another place with living bosses, unless it is one of them.
- A place counts only when it has a living boss. Any other place, named or not, changes nothing, so running back does not move the note. Places are read one second after a zone event or a kill, never during a fight or after a wipe.

### Places

On Forever the subzone and minimap zone texts are compared with the bosses' room names, then with their area names (`C_Map.GetAreaInfo`), then with the raid's extra room names. Room names are English, so on other clients list order decides between bosses of one area. On retail the place is the player's map: `C_EncounterJournal.GetEncountersOnMap` says which bosses are on it. A raid on one map follows the guide's order.

### Lockout

The lockout is `C_RaidLocks.IsEncounterComplete` for the current difficulty, requested with `RequestRaidInfo` on entering a raid, after a difficulty change, after each encounter and after combat, and read again on `UPDATE_INSTANCE_INFO`.

- A read with any failed, hidden or non-boolean answer is ignored as a whole, so missing data never looks like a reset.
- An update during a fight is ignored.
- A picked boss (not an arrow pick) that the lockout reports dead counts as killed.
- A pull of a boss that counts as dead disproves the lockout, which can be from another run or from before a reset: the visit's kills and the last kill are dropped, and every boss the lockout lists at that moment counts as alive, also when it is read again. A boss counts again once the lockout has stopped listing it. Kills seen in this visit always count.

## Visits

A visit is one raid run, saved per character, so zoning out, a corpse run and `/reload` continue it. It starts over when:

- another listed raid is entered,
- the raid difficulty changes, on entering or inside the raid (`PLAYER_DIFFICULTY_CHANGED`); an unreadable difficulty changes nothing,
- 12 hours have passed since its last change (a new place, a pull, a kill, an arrow or the first lockout report), checked on entering, or
- the lockout, having reported a dead boss earlier in this visit, reports none.

An empty lockout that never reported anything clears nothing, so a reset it never reported is noticed late; a pull or the arrows correct the note.

## Retail raids

Retail ships no boss list. `EJ_GetInstanceByIndex` and `EJ_GetEncounterInfoByIndex` give the raids, their bosses and the encounter ids that `ENCOUNTER_START` and the lockout use. World boss entries have no difficulty and are left out. A retail raid is one wing, and one note serves every difficulty.

The page lists the current expansion's raids, the raid the player is in, and every raid with a note. Tiers above the expansion's own are seasons, which list only some of its raids, so they are read first and the expansion's tier after them, without duplicates. The guide's selected tier is put back after reading. An answer with anything hidden or missing is never kept: the page asks again on its next draw, and in a raid later events do. A pull seen before the raid is known is applied once it is. The window works in any raid the guide knows, old ones included.

## Window and page

The window is movable, not protected, and stays visible in combat. Its title is the boss name and position in the list, with the arrows directly beside it; background opacity, font and font size are settings (see-through and the game's own font at 12 by default). Until the player resizes it, the window is 300 px wide and grows with the note up to 240 px of text. The grip at the bottom right sets width and height (200 x 80 to 900 x 800), kept for every boss. A note that does not fit scrolls, from the top for each boss. A boss without a note hides the window, or shows the title bar only with `hideEmpty` off or when the arrows picked it. A press on the grip without a drag saves no size. The edit icon opens the page on that boss; the close button hides the window for the rest of the visit. The preview below changes what the arrows and the close button do.

The page saves as you type; a blank note is deleted. It opens on the next boss inside a raid, else on the last selected one. Showing it again while it is open keeps the selected boss, unless it comes with a target (the window's edit icon). Two dropdowns of one fixed width (`UI.FilterButton`) at the top right choose the raid and the boss; the raid menu counts the notes per raid beside a note icon, the boss menu marks bosses with a note with that icon and draws a line between wings. Another raid starts on the next boss when the player is in it, else on its first boss. Only the dropdowns name the raid and the boss. Below them is one text box over the whole page, without a panel, heading or button row. Its bottom edge holds flat 20 px icons (`foot` of `UI.TextArea`): markers, player and group at the left, the raid window at the right. An empty box shows what to write in grey.

### Icons and names in a note

A note is stored as typed; the window shows these codes drawn (`BossNotesText.lua`, pure; `BossNotesRefs.lua` reads the game):

| Typed | Shown |
|---|---|
| `{star}` `{circle}` `{diamond}` `{triangle}` `{moon}` `{square}` `{cross}` or `{x}` `{skull}`, `{rt1}` to `{rt8}` | the raid marker |
| `{spell:17}` | the ability's icon and name |
| `{item:19019}` | the item's icon and name in its quality colour |
| `@Name`, `@Name-Realm` (on Forever `@Name-Surname`) | the player in their class colour; you in green; grey when not in the raid, white outside one |
| `@group1` or `@g1`, to 8 | "Group 1" in gold; your own group in green |

Anything else stays as typed. The marker and spell codes are those of Method Raid Tools. A name still loading reads "Spell 17" and is asked for once per session. The roster is read again after `GROUP_ROSTER_UPDATE`; unreadable names keep the last one.

The icons at the bottom left of the text box (`UI/InsertBar.lua`) insert markers, players and groups at the cursor, with a space on each side. While the box has the focus, a shift-clicked link (`ChatFrameUtil.InsertLink`, post-hooked) becomes a code: items, spells and Adventure Guide abilities (`journal:2`, whose section gives the spell). Items and spells can be dragged in too.

### Preview

The window icon at the bottom right of the text box, or `/klh notes show` outside a raid, shows the real window with the note of the boss selected on the page, so it can be read and moved. The command uses the last selected boss, else the first one. There is no copy of the window: a drag saves `windowPoint` as in a raid.

- While no place is saved, a preview that would cover the main window starts beside it (right, left, below, above; `ClearOfHub`), and that place is saved, so the raid window opens there too.
- The icon is lit while the preview is on and its tooltip says how to move and resize the window; the window itself has no mark.
- It follows typing and the dropdowns. The window's arrows change the previewed boss, and the page follows them; the raid visit is not touched. A boss without a note shows an example text.
- The X, the icon, entering a raid the addon knows, or any pull ends it. The X then leaves the visit's closed state alone. Closing the hub does not end it; a reload does, since nothing but the position and the selected boss is saved.
- Inside a raid there is no preview. The icon's tooltip reads "Show window" and it brings a closed window back; while the window is on screen, or with no boss left, it is disabled and its tooltip says why.
- The reset icon beside it shows while the window is on screen, in a raid too, and clears `windowPoint` and `windowSize`.

## Settings

The feature is off until its "Enabled" switch is on. `BN.Stop` and `BN.StopRefs` unregister every event and end the preview; `BN.Start` reads the instance at once when the player is already in the world. While it is off the hub has no Boss Notes page and `/klh notes` says it is off; notes are kept.

| Setting | Default | Effect |
|---|---|---|
| `autoOpen` | on | Off: a visit starts closed. `visit.closed` is nil until the player opens (`false`) or closes (`true`) the window; switching the setting never closes an open window. |
| `follow` | on | Off: `visit.pinned` holds the shown boss, set about a second after entering, once the lockout is read. Only the arrows change it. The tracking runs on, so switching it on jumps to the real next boss. |
| `hideEmpty` | on | Hides the window for a boss without a note, unless the arrows picked that boss (`visit.stepped`, kept over a reload; a pull or a kill ends it). |
| `combatLock` | on | From `PLAYER_REGEN_DISABLED` to `PLAYER_REGEN_ENABLED`: no mouse on the title bar and no grip, and a running drag ends; buttons and the mouse wheel keep working. |
| `fight` | `show` | `fade` draws the window at `UI.DISABLED_ALPHA`, `hide` hides it, from `ENCOUNTER_START` to `ENCOUNTER_END`. A reload during a fight forgets it. |
| `font`, `fontSize` | `game`, 12 | `UI.Style.SetSized` with role `plain` or `body` (the interface's font), 10 to 20. |
| `opacity` | 0.3 | `frame:SetGlass(alpha)` of `UI.Window`, title bar included. |

The preview always shows the window and applies every other setting at once. `BN.Window.Reason()` is why the raid window cannot be brought back; the page's icon and `/klh notes show` use it.

## Storage

| Where | What |
|---|---|
| `global.BossNotes.notes[encounterID]` | the note, account-wide |
| `global.BossNotes.raids[map]` | retail: the journal id of each raid that got a note, so it stays listed while it has one |
| `ns.CharData("bossNotes")` | `visit` (map, difficulty, time, kills, disproved lockout ids, last kill, pick, pinned boss, place, closed), `selected` |
| profile `BossNotes.windowPoint` | the window position |
| profile `BossNotes.windowSize` | `{ width, height }` once resized; damaged values are ignored |
| profile `BossNotes.<setting>` | the settings above |

A damaged table or a note that is not a string reads as empty.

## Not checked in game

- The subzone text at each boss, above all at Old Gloomlurker, whose recorded pull had none.
- The map returned inside each retail raid.
- Whether changing the difficulty inside a retail raid comes with a loading screen.
- Raid Finder, whose wings hold only some of the listed bosses.
- The season tier.
- The note's height the very first time the window shows.
- Shift-clicked links and drags into the text box, and whether raid names are readable inside every instance.
- Resizing by the grip, and reading the note over a bright scene.
- The sizing of the text box.
- The preview in front of the hub.

## Tests

`bossnotes_logic_test.lua`, `bossnotes_raid_test.lua`, `bossnotes_retail_test.lua`, `bossnotes_window_test.lua`, `bossnotes_settings_test.lua`, `bossnotes_text_test.lua`, `bossnotes_page_test.lua` (on `bossnotes_page_fixture.lua`, guards in `bossnotes_page_guards.lua`), `ui_textarea_test.lua`.
