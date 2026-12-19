"""What QuestieDB says about reputation quests; readers are rep_quests_readers.Baked."""
from . import paths, questie

OBJECTIVES, FLAGS, REPUTATION = 10, 24, 26
COUNTS = "Features/RepTracker/Data/TurnInCounts.lua"
MARKER = "ns.Data.RepTurnInCounts ="


def as_list(value):
    if isinstance(value, dict):
        return [value[k] for k in sorted(value)]
    return value if isinstance(value, list) else []


def reward_pairs(value):
    out = {}
    for pair in (as_list(p) for p in as_list(value)):
        if len(pair) > 1 and isinstance(pair[0], int) and isinstance(pair[1], (int, float)) and pair[1]:
            out[pair[0]] = out.get(pair[0], 0) + pair[1]
    return out


def rewards(reader, quest):
    if not reader.raw("Quest-%d-%d" % (quest, REPUTATION)):
        return {}
    return reward_pairs(reader.field("Quest", quest, REPUTATION))


def scan(reader):
    found = {}
    for quest in reader.ids("Quest"):
        pairs = rewards(reader, quest)
        if pairs:
            found[quest] = pairs
    return found


def repeatable(reader, quest):
    flags = reader.row("Quest", quest).get(FLAGS)
    return isinstance(flags, int) and bool(flags & 1)


def objective_items(reader, quest):
    objectives = reader.field("Quest", quest, OBJECTIVES)
    items = objectives.get(3) if isinstance(objectives, dict) else (
        objectives[2] if isinstance(objectives, list) and len(objectives) > 2 else None)
    out = []
    for entry in as_list(items):
        item = entry if isinstance(entry, int) else (as_list(entry) or [None])[0]
        if isinstance(item, int):
            out.append(item)
    return sorted(set(out))


def turnin_counts():
    mod = questie.readers()
    text = (paths.REPO / COUNTS).read_text(encoding="utf-8")
    table = mod.LuaReader(text[text.index("{", text.index(MARKER)):]).value()
    return {q: {k for k in v if isinstance(k, int)} for q, v in table.items() if isinstance(v, dict)}


def is_live(quest, ranges):
    return not any(lo <= quest <= hi for lo, hi in ranges)
