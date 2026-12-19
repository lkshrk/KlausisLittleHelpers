"""Write CHANGELOG.md from the commits since the last tag: python3 -I scripts/release-notes.py [--check]."""
import argparse
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from klhrelease import gitx, notes  # noqa: E402


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args(argv)
    cwd = os.getcwd()
    try:
        root = gitx.run(["rev-parse", "--show-toplevel"], cwd)
        path = Path(root) / "CHANGELOG.md"
        if args.check:
            if notes.stale(path, cwd):
                print("CHANGELOG.md is stale; run python3 -I scripts/release-notes.py")
                return 1
            return 0
        path.write_text(notes.current(cwd), encoding="utf-8")
    except gitx.GitError as e:
        print("error: %s" % e)
        return 2
    print("wrote %s" % path)
    return 0


if __name__ == "__main__":
    sys.exit(main())
