#!/usr/bin/env python3
"""Usage: scripts/rep-quests.py [character]
       scripts/rep-quests.py --list <factionId>

Lists the quests still open for the WoW Forever reputations in Features/RepFinder/Data/Factions.lua
(a faction with a side shows only for that side's characters). Quest data comes
from QuestieDB's baked Forever TOC, completed quests and standings from BtWQuests' SavedVariables,
which the game writes on logout or /reload. Without a name it uses the highest-level character.
WOW_ROOT (wins) or WOW_DIR overrides the game folder; WOW_DIR may be the root or a _forever_/_retail_ folder. --list prints every Questie quest with a non-zero reward for the
faction (negative included), one tab-separated line each: id, name, level, questLevel, requiredMinRep (faction:value or -), giver
npc id, giver zone, start item id, preQuestSingle, preQuestGroup, amount (summed), losses (negative rewards
to other factions, faction:amount,...). The report skips factions marked noQuests and notLive quest ids.
"""
import importlib.util
import sys
from pathlib import Path

_spec = importlib.util.spec_from_file_location("klh_paths", Path(__file__).resolve().parent / "klhdata" / "paths.py")
paths = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(paths)
_spec = importlib.util.spec_from_file_location("rep_quests_readers", Path(__file__).resolve().with_name("rep_quests_readers.py"))
readers = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(readers)
as_list, Baked, LuaReader, zone_names = readers.as_list, readers.Baked, readers.LuaReader, readers.zone_names
faction_table, factions_from_lua, not_live, report_factions = (
    readers.faction_table, readers.factions_from_lua, readers.not_live, readers.report_factions)
side_fixes_from_lua, race_fixes_from_lua, max_rep_fixes_from_lua = (
    readers.side_fixes_from_lua, readers.race_fixes_from_lua, readers.max_rep_fixes_from_lua)
standing_reached, fixed_out = readers.standing_reached, readers.fixed_out

FACTIONS_LUA = Path(__file__).resolve().parents[1] / "Features" / "RepFinder" / "Data" / "Factions.lua"
FIXES_LUA = FACTIONS_LUA.with_name("QuestFixes.lua")
RACE_BITS = {"Human": 1, "Orc": 2, "Dwarf": 4, "NightElf": 8, "Scourge": 16, "Undead": 16,
             "Tauren": 32, "Gnome": 64, "Troll": 128}
SIDE_MASK = {"Alliance": 4294967373, "Horde": 8589934770}
STANDINGS = ["", "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted"]
Q_NAME, Q_STARTED_BY, Q_REQ_LEVEL, Q_LEVEL, Q_RACES, Q_CLASSES, Q_SPECIAL_FLAGS, Q_REPUTATION = 1, 2, 4, 5, 6, 7, 24, 26
Q_PRE_GROUP, Q_PRE_SINGLE, Q_MIN_REP = 12, 13, 19
N_ZONE, O_ZONE = 9, 5


def format_row(qid, row, faction_id, giver):
    amount, losses = 0, []
    for pair in (as_list(p) for p in as_list(row.get(Q_REPUTATION))):
        if len(pair) < 2 or not pair[1]:
            continue
        if pair[0] == faction_id:
            amount += pair[1]
        elif pair[1] < 0:
            losses.append("%d:%d" % (pair[0], pair[1]))
    min_rep = as_list(row.get(Q_MIN_REP))
    npc, zone, item = giver
    ids = lambda key: ",".join(str(p) for p in as_list(row.get(key))) or "-"
    return "\t".join(str(v) for v in (
        qid, row.get(Q_NAME, "?"), row.get(Q_REQ_LEVEL) or 0, row.get(Q_LEVEL) or 0,
        "%d:%d" % (min_rep[0], min_rep[1]) if len(min_rep) > 1 else "-",
        npc or "-", zone or "-", item or "-", ids(Q_PRE_SINGLE), ids(Q_PRE_GROUP), amount,
        ",".join(losses) or "-"))


def list_faction(db, zones, faction_id):
    for qid in db.ids("Quest"):
        if not db.raw("Quest-%d-%d" % (qid, Q_REPUTATION)):
            continue
        rewards = [as_list(p) for p in as_list(db.field("Quest", qid, Q_REPUTATION))]
        if not any(len(p) > 1 and p[0] == faction_id and p[1] for p in rewards):
            continue
        row = dict(db.row("Quest", qid))
        for key in (Q_REPUTATION, Q_PRE_GROUP, Q_PRE_SINGLE, Q_MIN_REP):
            row[key] = db.field("Quest", qid, key)
        starters = db.field("Quest", qid, Q_STARTED_BY) or []
        if isinstance(starters, list):
            starters = {i + 1: v for i, v in enumerate(starters)}
        npcs, items = as_list(starters.get(1)), as_list(starters.get(3))
        zone = zones.get(db.row("Npc", npcs[0]).get(N_ZONE)) if npcs else None
        print(format_row(qid, row, faction_id, (npcs[0] if npcs else None, zone, items[0] if items else None)))


def pick_character(chars, name):
    chars = [c for c in chars.values() if isinstance(c, dict)]
    if name:
        match = [c for c in chars if str(c.get("name", "")).lower() == name.lower()]
        if not match:
            sys.exit("no character %r; known: %s" % (name, ", ".join(sorted(str(c.get("name")) for c in chars))))
        return match[0]
    return max(chars, key=lambda c: c.get("level") or 0)


def standing_text(rep):
    if not isinstance(rep, dict):
        return "not discovered"
    label = STANDINGS[rep.get("standing") or 0] if 0 < (rep.get("standing") or 0) < len(STANDINGS) else "?"
    low, high, value = rep.get("barMin", 0), rep.get("barMax", 0), rep.get("barValue", 0)
    return "%s %d/%d" % (label, value - low, high - low) if high > low else label


def parse_args(argv):
    if argv[:1] == ["--list"]:
        if len(argv) == 2 and argv[1].isdigit():
            return "list", int(argv[1])
    elif len(argv) <= 1 and argv != ["-h"] and argv != ["--help"] and not (argv and argv[0].startswith("--")):
        return "report", argv[0] if argv else None
    sys.exit(__doc__.strip())


def main():
    mode, arg = parse_args(sys.argv[1:])
    listing = mode == "list"
    forever = paths.flavor("wowf")
    addons = paths.addons("wowf")
    toc = paths.questie_toc()
    if not toc.is_file():
        sys.exit("missing %s (install QuestieDB for Forever)" % toc)
    if listing:
        db = Baked(toc, ("Quest", "Npc"))
        list_faction(db, zone_names(addons / "Questie" / "Localization" / "lookups" / "lookupZones.lua"), arg)
        return
    svs = sorted(forever.glob("WTF/Account/*/SavedVariables/BtWQuests.lua"))
    if not svs:
        sys.exit("no BtWQuests SavedVariables under %s (install BtWQuests, then /reload)" % forever)
    chars = {}
    for sv in svs:
        found = LuaReader(sv.read_text(encoding="utf-8", errors="replace")).globals().get("BtWQuests_Characters") or {}
        chars.update({(sv, k): v for k, v in found.items()})
    char = pick_character(chars, arg)
    done = {k for k, v in (char.get("questsCompleted") or {}).items() if v}
    race_bit = RACE_BITS.get(char.get("race"))
    side = SIDE_MASK.get(char.get("faction"), 0)
    class_bit = 1 << (char["class"] - 1) if isinstance(char.get("class"), int) and char["class"] > 0 else 0

    db = Baked(toc, ("Quest", "Npc", "Object", "Item"))
    zones = zone_names(addons / "Questie" / "Localization" / "lookups" / "lookupZones.lua")
    fixes_text = FIXES_LUA.read_text(encoding="utf-8")
    side_fixes = side_fixes_from_lua(fixes_text)
    race_fixes = race_fixes_from_lua(fixes_text)
    max_fixes = max_rep_fixes_from_lua(fixes_text)
    reps = char.get("reputations") or {}
    table = faction_table(FACTIONS_LUA.read_text(encoding="utf-8"))
    factions = report_factions(table, char.get("faction"))
    not_live_ranges = not_live(table)
    wanted = {fid for fid, _, no_quests in factions if not no_quests}
    by_faction = {fid: [] for fid in wanted}
    for qid in db.ids("Quest"):
        if not db.raw("Quest-%d-%d" % (qid, Q_REPUTATION)):
            continue
        rewards = [as_list(p) for p in as_list(db.field("Quest", qid, Q_REPUTATION))]
        hits = [(p[0], p[1]) for p in rewards if len(p) > 1 and p[0] in wanted and p[1] > 0]
        if not hits:
            continue
        row = db.row("Quest", qid)
        races = row.get(Q_RACES) or 0
        if races and not (races & race_bit if race_bit else races & side) and side_fixes.get(qid) not in (char.get("faction"), "both"):
            continue
        if fixed_out(qid, char, reps, race_fixes, max_fixes):
            continue
        classes = row.get(Q_CLASSES) or 0
        if classes and class_bit and not classes & class_bit:
            continue
        for fid, amount in hits:
            if not any(lo <= qid <= hi for lo, hi in not_live_ranges.get(fid, ())):
                by_faction[fid].append((qid, row, amount))

    print("%s, level %s %s %s: %d completed quests" % (
        char.get("name"), char.get("level"), char.get("faction"), char.get("race"), len(done)))
    def giver(qid):
        starters = db.field("Quest", qid, Q_STARTED_BY) or []
        if isinstance(starters, list):
            starters = {i + 1: v for i, v in enumerate(starters)}
        for slot, kind, zone_field, prefix in ((1, "Npc", N_ZONE, ""), (2, "Object", O_ZONE, "object: "),
                                               (3, "Item", None, "item: ")):
            ids = as_list(starters.get(slot))
            if ids:
                row = db.row(kind, ids[0])
                zone = zones.get(row.get(zone_field)) if zone_field else None
                return " - %s%s%s" % (prefix, row.get(1, "?"), ", " + zone if zone else "")
        return ""

    def missing_prereqs(qid):
        group = [p for p in as_list(db.field("Quest", qid, Q_PRE_GROUP)) if p not in done]
        single = as_list(db.field("Quest", qid, Q_PRE_SINGLE))
        if single and not any(p in done for p in single):
            group.append(single[0])
        return group

    def line(qid, row, amount):
        repeat = " (repeatable)" if (row.get(Q_SPECIAL_FLAGS) or 0) & 1 else ""
        return "%6d  +%-5d %s%s" % (qid, amount, row.get(Q_NAME, "?"), repeat)

    for fid, title, no_quests in factions:
        if no_quests:
            print("\n%s (%s): no quests listed" % (title, standing_text(reps.get(fid))))
            continue
        quests = by_faction[fid]
        open_ = {q[0]: q for q in quests if q[0] not in done}
        print("\n%s (%s): %d/%d done, %d open" % (
            title, standing_text(reps.get(fid)), len(quests) - len(open_), len(quests), len(open_)))
        unlocks, roots, external = {}, [], {}
        for qid in open_:
            needs = missing_prereqs(qid)
            inside = [p for p in needs if p in open_]
            if inside:
                unlocks.setdefault(inside[0], []).append(qid)
            elif needs:
                external.setdefault(needs[0], []).append(qid)
            else:
                roots.append(qid)
        order = lambda qid: ((open_[qid][1].get(Q_SPECIAL_FLAGS) or 0) & 1, open_[qid][1].get(Q_LEVEL) or 0, qid)

        def chain(qid, depth):
            for child in sorted(unlocks.get(qid, []), key=order):
                print("  " + "    " * depth + "then " + line(*open_[child]))
                chain(child, depth + 1)

        for qid in sorted(roots, key=order):
            print("  " + line(*open_[qid]) + giver(qid))
            chain(qid, 1)
        for pre in sorted(external):
            name = db.row("Quest", pre).get(Q_NAME, "quest %d" % pre)
            print("  Start with %d %s (no rep)%s" % (pre, name, giver(pre)))
            for qid in sorted(external[pre], key=order):
                print("      then " + line(*open_[qid]))
                chain(qid, 2)


if __name__ == "__main__":
    main()
