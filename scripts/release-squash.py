"""Squash the commits since the last tag into one commit per topic: python3 -I scripts/release-squash.py <plan.json> [--apply]."""
import argparse
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from klhrelease import gitx, squash  # noqa: E402
from klhrelease import plan as plans  # noqa: E402


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("plan")
    ap.add_argument("--apply", action="store_true")
    args = ap.parse_args(argv)
    cwd = os.getcwd()
    try:
        plan = plans.load(args.plan)
        found = squash.refusals(plan, cwd) if args.apply else squash.problems(plan, cwd)
    except (OSError, ValueError, KeyError, TypeError, AttributeError, gitx.GitError) as e:
        found = ["cannot read plan %s: %s" % (args.plan, e)]
    if found:
        print("\n".join(found))
        return 2
    try:
        res = squash.apply(plan, cwd) if args.apply else squash.build(plan, cwd)
    except (gitx.GitError, OSError) as e:
        print("error: %s" % str(e).replace("\n", " "))
        return 1
    for t in res["topics"]:
        print("ok %s" % t["subject"] if t["ok"] else "FAILED %s: %s" % (t["subject"], t["error"]))
    if res["head"]:
        print("tree: identical" if res["tree_match"] else "tree: differs")
    if res.get("backup"):
        print("backup: %s" % res["backup"])
    for sha in res.get("commits", []):
        print("commit %s %s" % (sha, gitx.run(["log", "-1", "--format=%s", sha], cwd)))
    if not res["ok"] and res["error"]:
        print("error: %s" % res["error"].replace("\n", " "))
    return 0 if res["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
