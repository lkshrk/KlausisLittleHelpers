# Deep Dive: Mail Keep

## Overview

`Features/MailKeep/` (key `MailKeep`, retail and Forever, `alwaysOn`, own settings page "Mail", command `/klh mailkeep`) keeps chosen mail in the mailbox when Blizzard's Open All Mail or TradeSkillMaster's bulk opening runs. Mail from a listed sender, or whose subject contains listed text or is exactly a listed subject, is skipped; opening it by hand works as always. The lists and the on/off switch are account-wide, stored in `ns.GetDB().global.MailKeep = { senders, subjects, on }`, created lazily, nothing in the profile. `senders` is a list of trimmed names; `subjects` is one list of `{ text, exact }` entries, `exact = false` for Contains and `true` for Exact. The same text may be listed once per mode.

## Files

- **`MailKeepLogic.lua`** (`ns.MailKeepLogic`): pure matcher and list edits. A listed bare name matches that sender on any realm; `Name-Realm` matches that realm only, and mail from the player's own realm (sent with a bare name) still matches it; spaces and apostrophes in a realm are ignored. Case folding (`L.Lower`) covers ASCII, Latin-1 letters and Cyrillic, since `string.lower` folds ASCII only; `SubjectKeep(list, subject)` matches case-insensitive plain text, a Contains entry anywhere in the subject and an Exact entry only the whole subject, spaces around the subject ignored. Stored entries are trimmed when added, so the matchers never trim them. `Add`, `Remove` and `SetMode` take the mode for subjects; duplicates are judged on text and mode, and `SetMode` flips `exact` in place and refuses when the other mode already holds the text. A `nil` sender or subject (system mail) matches nothing. Trimming is `ns.Trim`.
- **`MailKeepState.lua`** (`ns.MailKeep`): `K.KINDS` (one table per kind: list, mode, chat words), `Store`, `On`, `SetOn`, `List(kind)` (a copy of the texts), `Add`, `Remove` (both return true on success), `SetMode(text, exact)`, `Keep(sender, subject)`. `kind` is `"sender"`, `"subject"` (Contains) or `"exact"`. `Store()` normalises the saved table once per session: string subjects become Contains entries, the strings of an old `exact` list join as Exact entries unless already listed in that mode, `exact` is removed, and senders are trimmed; empty entries are dropped.
- **`MailKeepCount.lua`**: `K.Match` (values through `ns.Plain`, `pcall`, an error is reported once through `geterrorhandler()` and the mail is not kept), `K.Hook()` (idempotent, runs on `ADDON_LOADED` of `Blizzard_MailFrame` and `TradeSkillMaster`), `K.Header(i)` (the real `GetInboxHeaderInfo`, `K.InboxHeader` when TSM is hooked), and the chat line "Mail Keep: kept N mails." after a run (2 seconds after the last skip, or `MAIL_CLOSED`). One timer runs per run and re-arms for the rest of the window after a later skip. N is counted on the first skip of a run, at most once per `K.RECOUNT` (0.25 s) after that, and once more when the timer ends the run with the mailbox open, never after `MAIL_CLOSED`; within one mailbox session a later run prints only when its N differs from the last one printed (`MAIL_CLOSED` forgets it).
- **`MailKeepBlizzard.lua`** and **`MailKeepTsm.lua`**: the two adapters.
- **`MailKeep.lua`**: registration, the options (`on` toggle, `senders`, and `subjects` as `type = "list"` controls, each with `arg = { feature = "MailKeep", key }`; `subjects` has `modes` Contains/Exact, returns the stored entries as `{ text, mode }` in their stored order and flips one in `setMode`) and `/klh mailkeep add|remove sender|subject|subject exact|subject contains <text>` (`contains` forces a subject that starts with the word exact), `list`, `on`, `off`. Every change calls `ns.NotifyOptionsChanged()`.

## Adapters

**Blizzard.** `Blizzard_MailFrame/MailFrame.lua` decides per mail in `OpenAllMailMixin:ShouldSkipCurrentMail` (Forever line 1554, retail line 1552, the same GM and COD skip on both). The adapter wraps that method on the `OpenAllMail` button: when the original does not skip and the mail at `self.mailIndex` matches, it returns true. Mail the original skips stays skipped.

**TradeSkillMaster.** Checked against TSM v4.15.14: `LibTSMApp/Source/Mailing/Internal/Open.lua` opens a mail only when its COD amount is 0, and `LibTSMWoW/Source/API/Inbox.lua` calls the global `GetInboxHeaderInfo` at call time. The adapter replaces that global: for a matching mail it returns the 13 original values with the COD (sixth) set to 1, but only when `debugstack(2)` contains `Mailing/Internal/Open.lua` (or the same path with backslashes). A call that matches nothing returns the original values as they came, building no table and never reading the stack. Every other caller (Blizzard's frame, TSM's inbox list, KLH itself, which uses the saved original as `K.InboxHeader`) sees the real values. TSM's code is not copied. `AutoLootMailItem` is never wrapped or blocked.

## Fail-open rule

Anything unexpected opens the mail as before. With the switch off, both wrappers return the original values untouched (trailing nils included). A missing target or a matcher error means no skip.

## Recheck after updates

After a TradeSkillMaster update: that `Mailing/Internal/Open.lua` still exists under that path (the marker `K.TSM_MARKER`), still opens only at COD 0, and `Inbox.lua` still calls the global `GetInboxHeaderInfo` at call time. After a client update: that `OpenAllMailMixin:ShouldSkipCurrentMail` and its `mailIndex` field exist (`scripts/ui-source.sh grep 'ShouldSkipCurrentMail' forever`). The text of `debugstack` frames is not yet checked in game; if the marker no longer matches, TSM opens everything again and the kept-mail line stops appearing.

## Limits

- Kept mail takes inbox slots. If kept mails fill all 50 visible slots while more mail waits on the server, TSM's auto-refresh keeps refreshing until the mailbox closes, the same as with real COD mail.
- The `debugstack` marker is not verified on the real client offline: the first in-game check is TSM bulk opening with a subject rule. If it does not match, TSM opens the kept mail.

## Tests

`mailkeep_logic_test.lua`, `mailkeep_state_test.lua`, `mailkeep_adapters_test.lua`, `mailkeep_feature_test.lua` (registration, options, command), `options_test.lua` (inventory, one control per setting, the Mail page in the sidebar).
