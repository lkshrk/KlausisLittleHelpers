"""Refresh the addon's data: python3 -I scripts/update.py <command> [--report DIR] [--force] [--dry-run].

A group run (all, client, quests, reputation, maps, icons) refuses a dirty tree; --allow-dirty overrides.
A run into an existing report accepts changes to the files that report's groups wrote, and a client rerun
into a report is exempt. all --skip GROUP leaves groups out; checks --report DIR runs the count pins alone.
record <group> --report DIR writes what a worked group was built from into sources.json.
The other commands (klhdata/tools.py) settle, decide and store report items and print counts and paths.
"""
import argparse
import sys
import traceback
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from klhdata import builds, checks, client, icons, maps, quests, record, reputation, tools, tree  # noqa: E402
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
            if name not in args.skip:
                guarded(rep, name, fn, args)
        guarded(rep, "checks", lambda r, a: checks.run(r), args)
    elif cmd == "checks":
        guarded(rep, "checks", lambda r, a: checks.run(r), args)
    elif cmd == "record":
        return record.run(rep, args.rest[0])
    elif cmd in GROUPS:
        merge = cmd == "icons" and args.rest[:1] == ["merge"]
        guarded(rep, cmd, GROUPS[cmd], args, fresh=not merge)
    return None


def parse(argv):
    p = argparse.ArgumentParser(prog="update.py")
    p.add_argument("command", choices=("detect", "all", "checks", "record") + tuple(GROUPS) + tuple(tools.COMMANDS))
    p.add_argument("rest", nargs="*")
    p.add_argument("--report")
    p.add_argument("--force", action="store_true",
                   help="rerun the slow fingerprinted steps (terrain, cities, icon extraction)")
    p.add_argument("--dry-run", action="store_true", dest="dry_run")
    p.add_argument("--allow-dirty", action="store_true", dest="allow_dirty",
                   help="run a group although the working tree has changes")
    p.add_argument("--skip", action="append", default=[], choices=tuple(GROUPS),
                   help="with all: leave this group out (repeatable)")
    p.add_argument("--verdict")
    p.add_argument("--source")
    p.add_argument("--date")
    args = p.parse_intermixed_args(argv)
    if args.skip and args.command != "all":
        p.error("--skip works only with all")
    if args.command in tools.COMMANDS:
        problem = tools.usage_error(args)
        if problem:
            p.error(problem)
    elif args.command == "checks" and not args.report:
        p.error("usage: update.py checks --report DIR")
    elif args.command == "record":
        if len(args.rest) != 1 or args.rest[0] not in GROUPS or not args.report:
            p.error("usage: update.py record <%s> --report DIR" % "|".join(GROUPS))
    elif args.command == "icons" and args.rest[:1] == ["merge"] and len(args.rest) != 2:
        p.error("icons merge needs the tags file: update.py icons merge <tags.jsonl> --report DIR")
    elif args.rest and not (args.command == "icons" and args.rest[:1] == ["merge"]):
        p.error("unexpected arguments: %s" % " ".join(args.rest))
    return args


def status_path(line):
    path = line[3:].split(" -> ")[-1].strip()
    return path[1:-1] if len(path) > 1 and path[0] == path[-1] == '"' else path


def written(args):
    """Paths the groups of an existing --report changed; an `all` run starts its report afresh."""
    path = Path(args.report or "") / "report.json"
    if args.command == "all" or not args.report or not path.is_file():
        return set()
    return {c["path"] for g in reports.load(path).groups.values() for c in g.changes}


def refuses_dirty(args):
    runs = args.command == "all" or (args.command in GROUPS and args.rest[:1] != ["merge"])
    rerun = args.command == "client" and args.report and (Path(args.report) / "report.json").is_file()
    if not runs or rerun or args.dry_run or args.allow_dirty:
        return False
    try:
        changed = tree.dirty()
    except tree.GitFailed as e:
        print("update.py: cannot read the working tree state: %s" % e, file=sys.stderr)
        return True
    own = written(args)
    changed = [line for line in changed if status_path(line) not in own]
    if changed:
        print("update.py: the working tree has %d uncommitted change(s) (first: %s); commit or stash "
              "them, or pass --allow-dirty" % (len(changed), changed[0].strip()), file=sys.stderr)
    return bool(changed)


def main(argv):
    args = parse(argv)
    if args.command in tools.COMMANDS:
        return tools.run(args)
    if refuses_dirty(args):
        return 2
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
