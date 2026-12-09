#!/usr/bin/env python3
import re
import sys
from pathlib import Path
from urllib.parse import quote

ROOT = Path(__file__).resolve().parent.parent
README = ROOT / "README.md"
OUTPUT = ROOT / "docs" / "curseforge.md"
REPO = "https://github.com/lkshrk/KlausisLittleHelpers"
USAGE = """Usage: scripts/curseforge.py [--check]
Writes docs/curseforge.md, the CurseForge project description, from README.md.
--check exits 1 when docs/curseforge.md does not match the README."""
SKIP_START = "<!-- curseforge:skip -->"
SKIP_END = "<!-- /curseforge:skip -->"
LINK = re.compile(r"(\]\()([^)\s]+)(\))")


def absolute(target, root=ROOT):
    if re.match(r"^[a-z][a-z0-9+.-]*:", target, re.I) or target.startswith("#"):
        return target
    path, _, anchor = target.partition("#")
    kind = "tree" if path.endswith("/") or (root / path).is_dir() else "blob"
    url = "%s/%s/main/%s" % (REPO, kind, quote(path.rstrip("/")))
    return url + ("#" + anchor if anchor else "")


def convert(text, root=ROOT):
    out, skipping = [], False
    for number, line in enumerate(text.splitlines(), 1):
        marker = line.strip()
        if marker == SKIP_START:
            if skipping:
                raise ValueError("line %d: nested %s" % (number, SKIP_START))
            skipping = True
        elif marker == SKIP_END:
            if not skipping:
                raise ValueError("line %d: %s without a start" % (number, SKIP_END))
            skipping = False
        elif not skipping:
            out.append(LINK.sub(lambda m: m.group(1) + absolute(m.group(2), root) + m.group(3), line))
    if skipping:
        raise ValueError("%s is never closed" % SKIP_START)
    body = re.sub(r"\n{3,}", "\n\n", "\n".join(out)).strip()
    return body + "\n"


def main(argv):
    if argv not in ([], ["--check"]):
        print(USAGE, file=sys.stderr)
        return 2
    try:
        text = convert(README.read_text(encoding="utf-8"))
    except ValueError as err:
        print("curseforge.py: README.md: %s" % err, file=sys.stderr)
        return 1
    if argv == ["--check"]:
        current = OUTPUT.read_text(encoding="utf-8") if OUTPUT.exists() else None
        if current != text:
            print("docs/curseforge.md is out of date; run scripts/curseforge.py", file=sys.stderr)
            return 1
        return 0
    OUTPUT.write_text(text, encoding="utf-8")
    print("wrote %s" % OUTPUT.relative_to(ROOT))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
