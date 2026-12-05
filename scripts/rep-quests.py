#!/usr/bin/env python3
"""Usage: scripts/rep-quests.py [character]

Lists the quests still open for the WoW Forever endgame reputations (Guardians of Hyjal, Barkskin
Burrow, The Watchers, Theramore Expeditionary Force or Darkspear Raiders by side, Timbermaw Hold,
Shen'dralar, Argent Dawn), the same set as Features/RepFinder/Data/Factions.lua. Quest data comes
from QuestieDB's baked Forever TOC, completed quests and standings from BtWQuests' SavedVariables,
which the game writes on logout or /reload. Without a name it uses the highest-level character.
WOW_DIR overrides the game folder.
"""
import base64
import os
import re
import struct
import sys
from pathlib import Path

FACTIONS = [
    (2765, "Guardians of Hyjal", None),
    (2747, "Barkskin Burrow", None),
    (2819, "The Watchers", None),
    (2799, "Theramore Expeditionary Force", "Alliance"),
    (2798, "Darkspear Raiders", "Horde"),
    (576, "Timbermaw Hold", None),
    (809, "Shen'dralar", None),
    (529, "Argent Dawn", None),
]
NOT_LIVE = {529: [(8859, 8859), (9033, 9378)]}
RACE_BITS = {"Human": 1, "Orc": 2, "Dwarf": 4, "NightElf": 8, "Scourge": 16, "Undead": 16,
             "Tauren": 32, "Gnome": 64, "Troll": 128}
SIDE_MASK = {"Alliance": 4294967373, "Horde": 8589934770}
STANDINGS = ["", "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted"]
Q_NAME, Q_STARTED_BY, Q_LEVEL, Q_RACES, Q_CLASSES, Q_SPECIAL_FLAGS, Q_REPUTATION = 1, 2, 5, 6, 7, 24, 26
Q_PRE_GROUP, Q_PRE_SINGLE = 12, 13
N_ZONE, O_ZONE = 9, 5


def cbor(b, i=0):
    head = b[i]
    major, info = head >> 5, head & 31
    i += 1
    if major == 7:
        if info in (20, 21, 22):
            return (False, True, None)[info - 20], i
        size, fmt = {25: (2, ">e"), 26: (4, ">f"), 27: (8, ">d")}[info]
        return struct.unpack(fmt, b[i:i + size])[0], i + size
    if info >= 24:
        size = {24: 1, 25: 2, 26: 4, 27: 8}[info]
        n, i = int.from_bytes(b[i:i + size], "big"), i + size
    else:
        n = info
    if major == 0:
        return n, i
    if major == 1:
        return -1 - n, i
    if major in (2, 3):
        raw = b[i:i + n]
        return raw.decode("utf-8", "replace"), i + n
    if major == 4:
        out = []
        for _ in range(n):
            value, i = cbor(b, i)
            out.append(value)
        return out, i
    if major == 5:
        out = {}
        for _ in range(n):
            key, i = cbor(b, i)
            out[key], i = cbor(b, i)
        return out, i
    return cbor(b, i)


def as_list(value):
    if isinstance(value, dict):
        return [value[k] for k in sorted(value)]
    return value or []


class Baked:
    def __init__(self, toc, kinds):
        self.kv = {}
        prefixes = tuple("## X-%s-" % k for k in kinds)
        with open(toc, encoding="utf-8", errors="replace") as f:
            for line in f:
                if line.startswith(prefixes):
                    key, _, value = line[5:].partition(": ")
                    self.kv[key] = value.strip()

    def raw(self, key):
        value = self.kv.get(key)
        chunks = re.fullmatch(r"~(\d+)~", value or "")
        if chunks:
            value = "".join(self.kv["%s-%d" % (key, i)] for i in range(1, int(chunks.group(1)) + 1))
        return value

    def row(self, kind, id_):
        value = self.raw("%s-%d-S" % (kind, id_))
        row = cbor(base64.b64decode(value))[0] if value else {}
        return {i + 1: v for i, v in enumerate(row)} if isinstance(row, list) else row

    def field(self, kind, id_, index):
        value = self.raw("%s-%d-%d" % (kind, id_, index))
        return cbor(base64.b64decode(value))[0] if value else None

    def ids(self, kind):
        pattern = re.compile(r"%s-(\d+)-S$" % kind)
        return sorted(int(m.group(1)) for m in map(pattern.match, self.kv) if m)


class LuaReader:
    TOKEN = re.compile(r'\s*(?:(--[^\n]*)|("(?:\\.|[^"\\])*")|(-?\d+(?:\.\d+)?(?:[eE][-+]?\d+)?)|(\w+)|(\S))', re.S)

    def __init__(self, text):
        self.tokens = [m for m in self.TOKEN.finditer(text) if not m.group(1)]
        self.pos = 0

    def next(self):
        m = self.tokens[self.pos]
        self.pos += 1
        return m

    def peek(self):
        return self.tokens[self.pos].group(0).strip() if self.pos < len(self.tokens) else None

    def value(self):
        m = self.next()
        if m.group(2):
            return m.group(2)[1:-1].encode().decode("unicode_escape")
        if m.group(3):
            return float(m.group(3)) if re.search(r"[.eE]", m.group(3)) else int(m.group(3))
        if m.group(4):
            return {"true": True, "false": False, "nil": None}[m.group(4)]
        table, index = {}, 1
        while self.peek() != "}":
            if self.peek() == "[":
                self.next()
                key = self.value()
                self.next()
                self.next()
                table[key] = self.value()
            else:
                value = self.value()
                if value is not None:
                    table[index] = value
                index += 1
            if self.peek() == ",":
                self.next()
        self.next()
        return table

    def globals(self):
        out = {}
        while self.pos < len(self.tokens):
            name = self.next().group(0).strip()
            self.next()
            out[name] = self.value()
        return out


def zone_names(path):
    if not path.is_file():
        return {}
    return {int(k): v for k, v in re.findall(r'\[(\d+)\]="([^"]*)"', path.read_text(encoding="utf-8", errors="replace"))}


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


def main():
    if len(sys.argv) > 2 or (len(sys.argv) == 2 and sys.argv[1] in ("-h", "--help")):
        sys.exit(__doc__.strip())
    forever = Path(os.environ.get("WOW_DIR", "/mnt/stuff/Games/World of Warcraft")) / "_forever_"
    addons = forever / "Interface" / "AddOns"
    toc = addons / "QuestieDB" / "QuestieDB_Forever.toc"
    if not toc.is_file():
        sys.exit("missing %s (install QuestieDB for Forever)" % toc)
    svs = sorted(forever.glob("WTF/Account/*/SavedVariables/BtWQuests.lua"))
    if not svs:
        sys.exit("no BtWQuests SavedVariables under %s (install BtWQuests, then /reload)" % forever)
    chars = {}
    for sv in svs:
        found = LuaReader(sv.read_text(encoding="utf-8", errors="replace")).globals().get("BtWQuests_Characters") or {}
        chars.update({(sv, k): v for k, v in found.items()})
    char = pick_character(chars, sys.argv[1] if len(sys.argv) == 2 else None)
    done = {k for k, v in (char.get("questsCompleted") or {}).items() if v}
    race_bit = RACE_BITS.get(char.get("race"))
    side = SIDE_MASK.get(char.get("faction"), 0)
    class_bit = 1 << (char["class"] - 1) if isinstance(char.get("class"), int) and char["class"] > 0 else 0

    db = Baked(toc, ("Quest", "Npc", "Object", "Item"))
    zones = zone_names(addons / "Questie" / "Localization" / "lookups" / "lookupZones.lua")
    factions = [(fid, title) for fid, title, only in FACTIONS if only is None or only == char.get("faction")]
    wanted = {fid for fid, _ in factions}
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
        if races and not (races & race_bit if race_bit else races & side):
            continue
        classes = row.get(Q_CLASSES) or 0
        if classes and class_bit and not classes & class_bit:
            continue
        for fid, amount in hits:
            if not any(lo <= qid <= hi for lo, hi in NOT_LIVE.get(fid, ())):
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

    reps = char.get("reputations") or {}
    for fid, title in factions:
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
