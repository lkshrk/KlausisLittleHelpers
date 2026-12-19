"""Refresh the addon's data: python3 -I scripts/update.py <command> [--report DIR] [--force] [--dry-run].

record <group> --report DIR writes what a worked group was built from into sources.json.
"""
import argparse
import sys
import traceback
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from klhdata import builds, checks, client, icons, maps, quests, record, reputation  # noqa: E402
from klhdata import report as reports  # noqa: E402

GROUPS = {"client": client.run, "quests": quests.run, "reputation": reputation.run,
          "maps": maps.run, "icons": icons.run}


def detect(rep, args):
    rep.groups.pop("detect", None)
    group = rep.group("detect")
    try:
        found = builds.provenance()
        recorded = builds.load_sources()
    except (OSError, ValueError) as e:
        group.check("provenance", False, str(e))
        return
    lines = ["%s: %s" % (k, v) for k, v in found.items()]
    group.check("provenance", True, "\n".join(lines))
    diff = ["%s: recorded %s, installed %s" % (k, recorded.get(k), v)
            for k, v in found.items() if recorded.get(k) != v]
    group.check("differences to sources.json", True, "\n".join(diff) or "none")


def guarded(rep, name, fn, args, fresh=True):
    if fresh:
        rep.groups.pop(name, None)
    try:
        fn(rep, args)
    except Exception:
        tail = "\n".join(traceback.format_exc().splitlines()[-12:])
        rep.group(name).check("group raised", False, tail)


def dispatch(rep, args):
    cmd = args.command
    if cmd == "detect":
        detect(rep, args)
    elif cmd == "all":
        rep.groups.pop("record", None)
        guarded(rep, "detect", detect, args)
        for name, fn in GROUPS.items():
            guarded(rep, name, fn, args)
        guarded(rep, "checks", lambda r, a: checks.run(r), args)
    elif cmd == "record":
        return record.run(rep, args.rest[0])
    elif cmd in GROUPS:
        merge = cmd == "icons" and args.rest[:1] == ["merge"]
        guarded(rep, cmd, GROUPS[cmd], args, fresh=not merge)
    return None


def parse(argv):
    p = argparse.ArgumentParser(prog="update.py")
    p.add_argument("command", choices=("detect", "all", "record") + tuple(GROUPS))
    p.add_argument("rest", nargs="*")
    p.add_argument("--report")
    p.add_argument("--force", action="store_true",
                   help="rerun the slow fingerprinted steps (terrain, cities, icon extraction)")
    p.add_argument("--dry-run", action="store_true", dest="dry_run")
    args = p.parse_args(argv)
    if args.command == "record":
        if len(args.rest) != 1 or args.rest[0] not in GROUPS or not args.report:
            p.error("usage: update.py record <%s> --report DIR" % "|".join(GROUPS))
    elif args.rest and not (args.command == "icons" and len(args.rest) == 2
                            and args.rest[0] == "merge"):
        p.error("unexpected arguments: %s" % " ".join(args.rest))
    return args


def main(argv):
    args = parse(argv)
    if args.report:
        path = Path(args.report) / "report.json"
        rep = reports.load(path) if path.exists() else reports.Report(args.report)
    else:
        rep = reports.new()
    code = dispatch(rep, args)
    _, md = rep.write()
    print("report: %s" % md)
    if code is not None:
        return code
    return 1 if any(g.failed for g in rep.groups.values()) else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
