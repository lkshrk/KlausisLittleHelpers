"""Research items of the reputation group, one builder per source."""
import hashlib
import json

from . import questrep, settled

GATES = "docs/rep-finder-gates.md"
REWARDS = "docs/rep-finder-rewards.md"
SUBJECTS = {"added": "New reputation quest", "removed": "Removed reputation quest",
            "minRep": "Gate changed", "maxRep": "Gate changed", "rep": "Reward changed",
            "races": "Races changed", "starts": "Starter changed", "ends": "Ender changed",
            "objectives": "Objectives changed"}


def research(group, key, subject, ids, question, tried, hint):
    group.item(id=key, group=group.name, kind="research", subject=subject, ids=ids,
               question=question, tried=tried, hint=hint)


def conflicts(group, output):
    found = [line[len("Conflict:"):].strip() for line in output.splitlines()
             if line.startswith("Conflict:")]
    for text in found:
        try:
            key = json.loads(text).get("key")
        except (ValueError, AttributeError):
            key = None
        ids = [n for n in key if type(n) is int] if isinstance(key, list) else []
        research(group, "conflict-" + hashlib.sha1(text.encode()).hexdigest()[:8],
                 "Reward conflict", ids,
                 "rep-rewards.py found a conflict with the catalog: %s" % text,
                 ["scripts/rep-rewards.py --dry-run"], REWARDS)
    return len(found)


def unlisted(group, rows):
    known = settled.ids("faction")
    for r in rows:
        if r["id"] in known:
            continue
        research(group, "faction-%d" % r["id"], "Unlisted faction", [r["id"]],
                 "%s (faction %d, parent %d) has QuestieDB reputation quests but is not in the Rep Finder."
                 % (r["name"], r["id"], r["parent"]),
                 ["client Faction table", "QuestieDB quest rewards"], GATES)


def short(value):
    text = json.dumps(value, sort_keys=True)
    return text if len(text) <= 120 else text[:117] + "..."


def factions_of(change, new, old):
    if change["field"] == "rep":
        return set(questrep.reward_pairs(change["old"])) | set(questrep.reward_pairs(change["new"]))
    readers = {"added": [new], "removed": [old]}.get(change["field"], [new, old])
    found = set()
    for reader in readers:
        if reader is not None:
            found |= set(questrep.rewards(reader, change["quest"]))
    return found


def changes(group, diff, new, old, names):
    for c in diff:
        hit = sorted(f for f in factions_of(c, new, old) if f in names)
        if not hit:
            continue
        what = "" if c["field"] in ("added", "removed") else " (%s -> %s)" % (short(c["old"]), short(c["new"]))
        research(group, "rep-%s-%d" % (c["field"], c["quest"]), SUBJECTS[c["field"]], [c["quest"]],
                 "QuestieDB changed quest %d: %s%s. It rewards %s."
                 % (c["quest"], c["field"], what, ", ".join(names[f] for f in hit)),
                 ["QuestieDB release diff"], GATES)


def hand_ins(group, reader, by_faction, counts, names, stored=()):
    seen = set(settled.ids("handin"))
    for faction, quests in by_faction.items():
        key = "handin-%d" % faction
        taken = {q for item in stored if item.get("group") == "reputation" and item["id"] != key for q in item["ids"]}
        missing = {}
        for quest in quests:
            if quest in seen or quest in taken or not questrep.repeatable(reader, quest):
                continue
            seen.add(quest)
            items = [i for i in questrep.objective_items(reader, quest) if i not in counts.get(quest, ())]
            if items:
                missing[quest] = items
        if missing:
            lines = "; ".join("%d: %s" % (q, ",".join(map(str, missing[q]))) for q in sorted(missing))
            research(group, key, "Hand-in count missing", sorted(missing),
                     "Repeatable %s quests with objective items but no count in TurnInCounts.lua "
                     "(quest: items): %s" % (names.get(faction, faction), lines),
                     ["QuestieDB objectives"], "docs/rep-tracker-turnins.md")
