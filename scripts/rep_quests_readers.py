"""Readers for scripts/rep-quests.py: QuestieDB's baked TOC, Lua tables and the Rep Finder data files."""
import base64
import re
import struct

SIDE_CALL = re.compile(r'\bside\(\s*["\'](\w+)["\']\s*,\s*\{([^}]*)\}')
RACE_CALL = re.compile(r'\bnotRaces\(\s*\{([^}]*)\}\s*,\s*\{([^}]*)\}')
MAX_REP_CALL = re.compile(r'\bmaxRep\(\s*(\d+)\s*,\s*(-?\d+)\s*,\s*\{([^}]*)\}')
STANDING_FLOORS = [(42000, 8), (21000, 7), (9000, 6), (3000, 5), (0, 4), (-3000, 3), (-6000, 2), (-42000, 1)]
FACTIONS_MARKER = "ns.Data.RepFactions = {"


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

    def peek(self, ahead=0):
        at = self.pos + ahead
        return self.tokens[at].group(0).strip() if at < len(self.tokens) else None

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
            elif self.tokens[self.pos].group(4) and self.peek(1) == "=":
                key = self.next().group(4)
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


def faction_table(text):
    start = text.index(FACTIONS_MARKER) + len(FACTIONS_MARKER) - 1
    table = LuaReader(text[start:]).value()
    if not isinstance(table, (dict, list)):
        raise ValueError("faction table is not a table")
    return [f for f in as_list(table) if isinstance(f, dict) and isinstance(f.get("id"), int) and f.get("name")]


def factions_from_lua(text):
    return [(f["id"], f["name"], f.get("side")) for f in faction_table(text)]


def not_live(factions):
    return {f["id"]: [(r[1], r[2]) for r in as_list(f["notLive"])] for f in factions if f.get("notLive")}


def report_factions(factions, side):
    return [(f["id"], f["name"], bool(f.get("noQuests"))) for f in factions if f.get("side") in (None, side)]


def side_fixes_from_lua(text):
    # only literal side("<side>", { ids }) calls are read; -- comments are dropped
    out = {}
    text = re.sub(r"--[^\n]*", "", text)
    for name, ids in SIDE_CALL.findall(text):
        for qid in re.findall(r"\d+", ids):
            out[int(qid)] = name
    return out


def race_fixes_from_lua(text):
    out = {}
    for races, ids in RACE_CALL.findall(re.sub(r"--[^\n]*", "", text)):
        for qid in re.findall(r"\d+", ids):
            out[int(qid)] = re.findall(r'"(\w+)"', races)
    return out


def max_rep_fixes_from_lua(text):
    out = {}
    for faction, value, ids in MAX_REP_CALL.findall(re.sub(r"--[^\n]*", "", text)):
        for qid in re.findall(r"\d+", ids):
            out[int(qid)] = (int(faction), int(value))
    return out


def standing_reached(rep, value):
    if not isinstance(rep, dict):
        return False
    need = next((idx for floor, idx in STANDING_FLOORS if value >= floor), 1)
    return (rep.get("standing") or 0) >= need


def fixed_out(qid, char, reps, race_fixes, max_fixes):
    if char.get("race") in race_fixes.get(qid, ()):
        return True
    cap = max_fixes.get(qid)
    return bool(cap and standing_reached(reps.get(cap[0]), cap[1]))
