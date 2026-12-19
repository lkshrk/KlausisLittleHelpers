"""The commands skills run between group runs: settle, decide, store and look up."""
import json
import sys
from pathlib import Path

from . import builds, checks, client, iconfetch, paths, questions, settled
from . import report as reports

USAGE = {
    "settle": "settle <group> <id> --report DIR",
    "decide": "decide <item.json|-> --report DIR",
    "tried": "tried <id> <source and date> [--report DIR]",
    "store": "store <item.json|-> [--report DIR]",
    "unstore": "unstore <id>",
    "settle-known": "settle-known <%s> <id>... --verdict TEXT --source TEXT [--date YYYY-MM-DD]"
                    % "|".join(sorted(settled.KINDS)),
    "counts": "counts",
    "paths": "paths",
}
ARITY = {"settle": (2, 2), "decide": (1, 1), "tried": (2, 2), "store": (1, 1), "unstore": (1, 1),
         "settle-known": (2, None), "counts": (0, 0), "paths": (0, 0)}
NEEDS_REPORT = ("settle", "decide")


class Failed(Exception):
    code = 1


def usage_error(args):
    lo, hi = ARITY[args.command]
    n = len(args.rest)
    if n < lo or (hi is not None and n > hi):
        return "usage: update.py " + USAGE[args.command]
    if args.command in NEEDS_REPORT and not args.report:
        return "usage: update.py " + USAGE[args.command]
    if args.command == "settle-known" and not (args.verdict and args.source):
        return "usage: update.py " + USAGE[args.command]
    return None


def read_item(name):
    text = sys.stdin.read() if name == "-" else Path(name).read_text(encoding="utf-8")
    try:
        item = json.loads(text)
    except ValueError as e:
        raise Failed("%s is not JSON: %s" % (name, e))
    try:
        reports.validate(item)
    except ValueError as e:
        raise Failed("%s: %s" % (name, e))
    return item


def open_report(args):
    path = Path(args.report) / "report.json"
    if not path.is_file():
        raise Failed("no report at %s" % path)
    return reports.load(path)


def put(rep, item, stored):
    g = rep.group(item["group"])
    g.items = [i for i in g.items if i["id"] != item["id"]]
    g.items.append(item)
    if stored:
        g.stored.add(item["id"])
    else:
        g.stored.discard(item["id"])


def without(items, key):
    kept = [i for i in items if i["id"] != key]
    return kept, len(kept) != len(items)


def unstore_id(key):
    kept, gone = without(questions.load(), key)
    if gone:
        questions.save(kept)
    return gone


def settle(args):
    name, key = args.rest
    rep = open_report(args)
    g = rep.groups.get(name)
    if g is None or not any(i["id"] == key for i in g.items):
        raise Failed("no item %s in group %s of %s" % (key, name, args.report))
    kept, gone = without(questions.load(), key)
    g.items = [i for i in g.items if i["id"] != key]
    g.stored.discard(key)
    rep.write()
    if gone:
        questions.save(kept)
    print("settled %s%s" % (key, "; removed from open-questions.json" if gone else ""))


def decide(args):
    item = read_item(args.rest[0])
    if item["kind"] != "decision":
        raise Failed("a decision needs kind \"decision\", not %r" % item["kind"])
    rep = open_report(args)
    g = rep.groups.get(item["group"])
    if g is None or not any(i["id"] == item["id"] for i in g.items):
        raise Failed("no item %s in group %s of %s; a decision replaces an open item"
                     % (item["id"], item["group"], args.report))
    stored = item["id"] in g.stored
    put(rep, item, stored)
    rep.write()
    print("decision %s recorded in %s" % (item["id"], args.report))


def add_try(items, key, text):
    found = False
    for i in items:
        if i["id"] == key:
            found = True
            if text not in i["tried"]:
                i["tried"].append(text)
    return found


def tried(args):
    key, text = args.rest
    text = text.strip()
    if not text:
        raise Failed("tried needs the source and date, e.g. \"Wowhead Forever 2026-12-19\"")
    items = questions.load()
    rep = open_report(args) if args.report else None
    hits = ["open-questions.json"] if add_try(items, key, text) else []
    if rep is not None:
        hits += ["report group %s" % g.name for g in rep.groups.values() if add_try(g.items, key, text)]
    if not hits:
        raise Failed("no item %s in open-questions.json%s" % (key, " or the report" if args.report else ""))
    if hits[0] == "open-questions.json":
        questions.save(items)
    if rep is not None:
        rep.write()
    print("tried %s: added to %s" % (key, ", ".join(hits)))


def store(args):
    item = read_item(args.rest[0])
    if item["kind"] != "research":
        raise Failed("a stored question is kind \"research\", not %r" % item["kind"])
    wrong = questions.problems([item], questions.read_docs())
    if wrong:
        raise Failed("; ".join(wrong))
    items, _ = without(questions.load(), item["id"])
    rep = open_report(args) if args.report else None
    questions.save(items + [item])
    where = "open-questions.json"
    if rep is not None:
        put(rep, item, True)
        rep.write()
        where += " and the report"
    print("stored %s in %s" % (item["id"], where))


def unstore(args):
    if not unstore_id(args.rest[0]):
        raise Failed("open-questions.json holds no %s" % args.rest[0])
    print("removed %s from open-questions.json" % args.rest[0])


def settle_known(args):
    kind, ids = args.rest[0], args.rest[1:]
    try:
        keys = settled.add(kind, ids, args.verdict, args.source, args.date)
    except ValueError as e:
        raise Failed(str(e))
    print("settled %s %s in %s" % (kind, ", ".join(str(k) for k in keys), settled.FILE))


def counts(args):
    for name, fn in sorted(checks.COUNTERS.items()):
        print("%s: %d" % (name, fn()))


def show_paths(args):
    toc = paths.questie_toc()
    listfile = iconfetch.listfile_path()
    for label, p in (("questie toc", toc), ("listfile", listfile)):
        print("%s: %s%s" % (label, p, "" if p.is_file() else " (missing)"))
    print("tooltip cache: %s" % paths.cache("wowhead-tooltips"))
    recorded = builds.load_sources()
    scratch = reports.Group("paths")
    for label, product in (("forever", "wowf"), ("retail", "wow")):
        got = builds.installed(product)
        use = client.effective(scratch, label, got, recorded.get(label))
        print("%s build: %s (installed %s, recorded %s)" % (label, use, got, recorded.get(label)))


COMMANDS = {"settle": settle, "decide": decide, "tried": tried, "store": store, "unstore": unstore,
            "settle-known": settle_known, "counts": counts, "paths": show_paths}


def run(args):
    try:
        COMMANDS[args.command](args)
    except (Failed, OSError, ValueError) as e:
        print("update.py %s: %s" % (args.command, e), file=sys.stderr)
        return e.code if isinstance(e, Failed) else 1
    return 0
