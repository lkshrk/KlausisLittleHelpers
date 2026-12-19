"""Quests of listed factions that AllTheThings does not list as live."""
from . import att, settled

SUBJECT = "Quest not in AllTheThings"
HINT = "docs/rep-finder-gates.md"


def dead(by_faction, root):
    every = {q for ids in by_faction.values() for q in ids}
    hits = att.find_quests(every, root)
    missing = att.missing_quests(root)

    def lacking(quest):
        return quest in missing or all(commented for _, commented in hits.get(quest, []))

    return {f: [q for q in ids if lacking(q)] for f, ids in by_faction.items()}


def run(group, by_faction, names, stored):
    try:
        root, sha = att.ensure()
    except att.AttStale as e:
        group.check("allthethings", False, str(e))
        return
    group.check("allthethings", True, "AllTheThings at %s" % sha)
    group.used["att"] = sha
    if att.last_error:
        group.check("allthethings copy", True,
                    "the AllTheThings copy is stale, the pull failed: %s" % att.last_error)
    known = settled.ids("liveness")
    for faction, ids in sorted(dead(by_faction, root).items()):
        key = "liveness-%d" % faction
        taken = {q for item in stored if item["id"] != key for q in item["ids"]}
        ids = sorted(set(ids) - taken - known)
        if not ids:
            continue
        group.item(id=key, group=group.name, kind="research", subject=SUBJECT, ids=ids,
                   question="%d quests that reward %s have no live AllTheThings entry. "
                            "Are they live in WoW Forever?" % (len(ids), names.get(faction, faction)),
                   tried=["AllTheThings %s" % sha], hint=HINT)
