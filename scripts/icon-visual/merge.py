"""Merge tag sheets into Data/IconVisualTags.lua."""
import json
import os
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from klhdata import fingerprint, paths  # noqa: E402

REPO = Path(__file__).resolve().parents[2]
WORK = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "klh" / "icon-visual" / "work"
OUT = REPO / "Data" / "IconVisualTags.lua"
NAMES = REPO / "Data" / "IconNames.lua"
SHELF = REPO / "scripts" / "icon-visual" / "unlisted-tags.tsv"


def sheet_name(value):
    return value.zfill(4)[-4:]


def results(journal):
    """(sheet objects by name, sheets named twice, unparsed problems)."""
    found, twice, unparsed = {}, set(), []

    def walk(v, where):
        if isinstance(v, dict):
            if isinstance(v.get("sheet"), str) and isinstance(v.get("items"), list):
                name = sheet_name(v["sheet"])
                if name in found:
                    twice.add(name)
                found[name] = v
            else:
                for x in v.values():
                    walk(x, where)
        elif isinstance(v, list):
            for x in v:
                walk(x, where)
        elif isinstance(v, str) and '"items"' in v and '"sheet"' in v:
            try:
                walk(json.loads(v), where)
            except ValueError:
                unparsed.append("unparsed %s: a nested sheet is not JSON" % where)

    with open(journal, encoding="utf-8", errors="replace") as f:
        for n, line in enumerate(f, 1):
            if not line.strip():
                continue
            try:
                data = json.loads(line)
            except ValueError:
                unparsed.append("unparsed line %d: not JSON" % n)
                continue
            walk(data, "line %d" % n)
    return found, twice, unparsed


def clean(tags):
    out = set()
    for t in tags if isinstance(tags, list) else []:
        if isinstance(t, str):
            out.update(w for w in re.split(r"[^a-z0-9]+", t.lower()) if w)
    return " ".join(sorted(out))


def judge(items, size):
    """(tags by number, problems) for one sheet of `size` pictures."""
    got, problems = {}, []
    for it in items:
        n = it.get("n") if isinstance(it, dict) else None
        if type(n) is not int or not 1 <= n <= size:
            problems.append("number %r is not 1 to %d" % (n, size))
            continue
        if n in got:
            problems.append("number %d twice" % n)
            continue
        tags = clean(it.get("tags"))
        if not tags:
            problems.append("number %d has no tags" % n)
            continue
        got[n] = tags
    lacking = [str(n) for n in range(1, size + 1) if n not in got]
    if lacking and not problems:
        problems.append("numbers missing: %s" % ", ".join(lacking))
    elif lacking:
        problems.append("%d numbers not merged" % len(lacking))
    return got, problems


def read_old(fresh):
    if fresh:
        return {}, {}
    text = OUT.read_text()
    main_t = {int(k): v for k, v in re.findall(r"^\[(\d+)\]=\"([^\"]*)\"", text, re.M)}
    forever = {int(k): v for k, v in re.findall(r"^t\[(\d+)\]=\"([^\"]*)\"", text, re.M)}
    if SHELF.is_file():
        for line in SHELF.read_text(encoding="ascii").splitlines():
            i, edition, tags = line.split("\t")
            (forever if edition == "wowf" else main_t).setdefault(int(i), tags)
    return main_t, forever


def layout(main_t, forever):
    """(OUT text, SHELF text, ids written, overrides written, ids shelved)."""
    listed = {int(i) for i in re.findall(r"\[(\d+)\]=", NAMES.read_text())}
    lines = ["local _, ns = ...", "ns.IconVisualTags = {"]
    lines += [f'[{i}]="{main_t[i]}",' for i in sorted(main_t) if i in listed]
    lines += ["}", "if not ns.IS_FOREVER then return end", "local t = ns.IconVisualTags"]
    lines += [f't[{i}]="{forever[i]}"' for i in sorted(forever) if i in listed]
    shelf = sorted([(i, "all", v) for i, v in main_t.items() if i not in listed]
                   + [(i, "wowf", v) for i, v in forever.items() if i not in listed])
    kept = sum(1 for i in main_t if i in listed)
    overrides = sum(1 for i in forever if i in listed)
    return ("\n".join(lines) + "\n", "".join("%d\t%s\t%s\n" % row for row in shelf),
            kept, overrides, len(shelf))


def write(out_text, shelf_text):
    old = set(SHELF.read_text(encoding="ascii").splitlines(keepends=True)) if SHELF.is_file() else set()
    new = set(shelf_text.splitlines(keepends=True))
    # a killed run between the two files must leave every tag in one of them
    if new - old:
        paths.write_text(SHELF, shelf_text if old <= new else "".join(sorted(old | new)))
    paths.write_text(OUT, out_text)
    paths.write_text(SHELF, shelf_text)


def trim():
    out_text, shelf_text, kept, _, shelved = layout(*read_old(False))
    write(out_text, shelf_text)
    print("ids", kept, "shelved", shelved)
    return 0


def main(argv):
    if "--trim" in argv:
        return trim()
    if "--fresh" in argv and "--write" in argv:
        print("merge.py: --fresh ignores the existing tags and cannot be written", file=sys.stderr)
        return 2
    sheets = json.loads((WORK / "sheets.json").read_text())
    groups = json.loads((WORK / "groups.json").read_text())
    conflicts = set(json.loads((WORK / "conflicts.json").read_text()))
    found, twice, problems = results(argv[1])
    by_hash, merged, missing = {}, [], []
    for name in sorted(found):
        if name not in sheets:
            problems.append("bad %s: no such sheet in the extraction" % name)
    for name, hashes in sheets.items():
        if name not in found:
            missing.append(name)
            continue
        got, bad = judge(found[name]["items"], len(hashes))
        if name in twice:
            bad.insert(0, "the sheet is in the file more than once")
        if found[name].get("run") != fingerprint.sheet(hashes):
            bad.insert(0, "written for another extraction (run %r, this sheet is %s); tag it again"
                       % (found[name].get("run"), fingerprint.sheet(hashes)))
        if bad:
            problems.append("bad %s: %s" % (name, "; ".join(bad)))
            continue
        merged.append(name)
        for n, tags in got.items():
            by_hash[hashes[n - 1]] = tags
    main_t, forever = read_old("--fresh" in argv)
    for h, tags in by_hash.items():
        for edition, i in groups[h]["members"]:
            if i in conflicts and edition == "wowf":
                forever[i] = tags
            elif i not in conflicts or edition == "wow":
                main_t[i] = tags
    for group in groups.values():
        ids = [i for _, i in group["members"] if i not in conflicts]
        known = next((main_t[i] for i in ids if i in main_t), None)
        if known:
            for i in ids:
                main_t.setdefault(i, known)
    out_text, shelf_text, kept, overrides, shelved = layout(main_t, forever)
    if "--write" in argv and merged:
        write(out_text, shelf_text)
    total = sum(len(v) for v in sheets.values())
    print("sheets", len(merged), "/", len(sheets), "hashes", len(by_hash), "/", total,
          "ids", kept, "forever-overrides", overrides, "shelved", shelved)
    print("merged", " ".join(merged))
    print("left out", " ".join(missing))
    for line in problems:
        print(line)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
