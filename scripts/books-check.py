#!/usr/bin/env python3
"""Compare Features/Books/Data/Books.lua with QuestieDB Forever (read only).

Usage: python3 -I scripts/books-check.py <QuestieDB_Forever.toc>
"""
import base64
import re
import struct
import sys
from pathlib import Path

TOLERANCE = 0.5
DATA = Path(__file__).resolve().parent.parent / "Features/Books/Data/Books.lua"


class DecodeError(Exception):
    pass


def take(b, i, size):
    if i + size > len(b):
        raise DecodeError("truncated CBOR data")
    return b[i:i + size]


def cbor(b, i=0):
    head = take(b, i, 1)[0]
    major, info = head >> 5, head & 31
    i += 1
    if major == 7:
        if info in (20, 21, 22):
            return (False, True, None)[info - 20], i
        if info not in (25, 26, 27):
            raise DecodeError("unsupported CBOR simple value %d" % info)
        size, fmt = {25: (2, ">e"), 26: (4, ">f"), 27: (8, ">d")}[info]
        return struct.unpack(fmt, take(b, i, size))[0], i + size
    if info in (28, 29, 30, 31):
        raise DecodeError("unsupported CBOR length code %d" % info)
    if major == 6:
        raise DecodeError("unsupported CBOR tag")
    if info >= 24:
        size = {24: 1, 25: 2, 26: 4, 27: 8}[info]
        n, i = int.from_bytes(take(b, i, size), "big"), i + size
    else:
        n = info
    if major == 0:
        return n, i
    if major == 1:
        return -1 - n, i
    if major in (2, 3):
        raw = take(b, i, n)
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
            if isinstance(key, (list, dict)):
                raise DecodeError("unsupported CBOR map key")
            out[key], i = cbor(b, i)
        return out, i
    raise DecodeError("unsupported CBOR major type %d" % major)


class Baked:
    def __init__(self, toc):
        self.kv = {}
        with open(toc, encoding="utf-8", errors="replace") as f:
            for line in f:
                if line.startswith(("## X-Item-", "## X-Object-")):
                    key, _, value = line[5:].partition(": ")
                    self.kv[key] = value.strip()

    def field(self, kind, id_, index):
        key = "%s-%d-%d" % (kind, id_, index)
        value = self.kv.get(key)
        try:
            chunks = re.fullmatch(r"~(\d+)~", value or "")
            if chunks:
                value = "".join(self.kv["%s-%d" % (key, i)] for i in range(1, int(chunks.group(1)) + 1))
            return cbor(base64.b64decode(value))[0] if value else None
        except KeyError as e:
            raise DecodeError("X-%s: missing chunk %s" % (key, e))
        except (DecodeError, ValueError, IndexError, struct.error) as e:
            raise DecodeError("X-%s: %s" % (key, e))


def area_map(toc):
    path = Path(toc).resolve().parent / "support/Forever/Zones/areaIdToUiMapId.lua"
    text = path.read_text(encoding="utf-8", errors="replace")
    areas = {}
    for area, map_id in re.findall(r"\[(\d+)\]\s*=\s*(\d+),", text):
        areas.setdefault(int(area), int(map_id))
    return areas


def read_books(text):
    start = text.find("    list = {")
    if start < 0:
        raise ValueError("no list table in the data file")
    books = []
    for block in re.split(r"\n        \{ quest = ", text[start:])[1:]:
        block = "quest = " + block
        head = block.split("spots = ")[0]
        spots_text = block.split("spots = ", 1)[1].split("\n", 1)[0] if "spots = " in block else ""
        found = {}
        for key in ("quest", "item", "object"):
            m = re.search(key + r" = (\d+)", head)
            if not m:
                raise ValueError("a book has no %s: %s" % (key, head[:60].strip()))
            found[key] = int(m.group(1))
        name = re.search(r'name = "([^"]*)"', head)
        if not name:
            raise ValueError("book %d has no name" % found["quest"])
        books.append({
            **found,
            "name": name.group(1),
            "notLive": "notLive = true" in block,
            "spots": [(int(m), float(x) * 100, float(y) * 100)
                      for m, x, y in re.findall(r"mapID = (\d+), x = ([\d.]+), y = ([\d.]+)", spots_text)],
        })
    return books


def as_ids(value):
    if isinstance(value, dict):
        value = list(value.values())
    if isinstance(value, int) and not isinstance(value, bool):
        return [value]
    return list(value) if isinstance(value, list) else []


def main(argv):
    if len(argv) != 2:
        print(__doc__.strip())
        return 2
    baked = Baked(argv[1])
    areas = area_map(argv[1])
    try:
        books = read_books(DATA.read_text(encoding="utf-8"))
    except ValueError as e:
        print("data file: %s" % e)
        return 1
    diffs = []
    for book in books:
        label = "%d %s" % (book["quest"], book["name"])
        try:
            check_book(book, label, baked, areas, diffs)
        except DecodeError as e:
            diffs.append("%s: %s" % (label, e))
    for line in diffs:
        print(line)
    return 1 if diffs else 0


def valid_coords(coords):
    def number(v):
        return isinstance(v, (int, float)) and not isinstance(v, bool)

    return isinstance(coords, list) and all(isinstance(c, list) and len(c) == 2 and all(map(number, c)) for c in coords)


def check_book(book, label, baked, areas, diffs):
    if not book["notLive"]:
        starts = as_ids(baked.field("Item", book["item"], 15))
        if book["quest"] not in starts:
            diffs.append("%s: item %d starts %s, data says %d" % (label, book["item"], starts or "nothing", book["quest"]))
        drops = as_ids(baked.field("Item", book["item"], 3))
        if book["object"] not in drops:
            diffs.append("%s: item %d objectDrops %s, data says %d" % (label, book["item"], drops or "nothing", book["object"]))
    spawns = baked.field("Object", book["object"], 4)
    if spawns is None:
        spawns = {}
    elif not isinstance(spawns, dict):
        diffs.append("%s: object %d spawns are malformed" % (label, book["object"]))
        spawns = {}
    points = []
    for area, coords in spawns.items():
        map_id = areas.get(area)
        if not valid_coords(coords):
            diffs.append("%s: object %d spawns of area %s are malformed" % (label, book["object"], area))
            continue
        for x, y in coords:
            if map_id is None:
                diffs.append("%s: object %d spawn area %s has no map id" % (label, book["object"], area))
            else:
                points.append((map_id, x, y))
    for map_id, x, y in points:
        if not any(m == map_id and abs(sx - x) <= TOLERANCE and abs(sy - y) <= TOLERANCE for m, sx, sy in book["spots"]):
            diffs.append("%s: QuestieDB spawn %d %.2f, %.2f is not in the data" % (label, map_id, x, y))
    for m, sx, sy in book["spots"]:
        if not any(m == pm and abs(sx - px) <= TOLERANCE and abs(sy - py) <= TOLERANCE for pm, px, py in points):
            diffs.append("%s: data spot %d %.2f, %.2f has no QuestieDB spawn" % (label, m, sx, sy))


if __name__ == "__main__":
    sys.exit(main(sys.argv))
