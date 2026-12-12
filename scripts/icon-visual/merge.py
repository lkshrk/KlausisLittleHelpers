import json
import os
import re
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
WORK = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "klh" / "icon-visual" / "work"
OUT = REPO / "Data" / "IconVisualTags.lua"


def results(journal):
    found = {}

    def walk(v):
        if isinstance(v, dict):
            if isinstance(v.get("sheet"), str) and isinstance(v.get("items"), list):
                found[v["sheet"].zfill(4)[-4:]] = v["items"]
            else:
                for x in v.values():
                    walk(x)
        elif isinstance(v, list):
            for x in v:
                walk(x)
        elif isinstance(v, str) and '"items"' in v and '"sheet"' in v:
            try:
                walk(json.loads(v))
            except ValueError:
                pass

    for line in open(journal):
        try:
            walk(json.loads(line))
        except ValueError:
            pass
    return found


def clean(tags):
    out = set()
    for t in tags:
        if isinstance(t, str):
            out.update(w for w in re.split(r"[^a-z0-9]+", t.lower()) if w)
    return " ".join(sorted(out))


def main():
    sheets = json.loads((WORK / "sheets.json").read_text())
    groups = json.loads((WORK / "groups.json").read_text())
    conflicts = set(json.loads((WORK / "conflicts.json").read_text()))
    found = results(sys.argv[1])
    by_hash, short, missing = {}, [], []
    for name, hashes in sheets.items():
        items = found.get(name)
        if items is None:
            missing.append(name)
            continue
        got = 0
        for it in items:
            n = it.get("n")
            if isinstance(n, int) and 1 <= n <= len(hashes):
                tags = clean(it.get("tags") or [])
                if tags:
                    by_hash[hashes[n - 1]] = tags
                    got += 1
        if got < len(hashes) * 0.9:
            short.append((name, got, len(hashes)))
    old = dict(re.findall(r"^\[(\d+)\]=\"([^\"]*)\"", OUT.read_text(), re.M)) if "--fresh" not in sys.argv else {}
    main_t = {int(k): v for k, v in old.items() if int(k) not in conflicts}
    forever = {int(k): v for k, v in re.findall(r"^t\[(\d+)\]=\"([^\"]*)\"", OUT.read_text(), re.M)} if "--fresh" not in sys.argv else {}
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
    lines = ["local _, ns = ...", "ns.IconVisualTags = {"]
    lines += [f'[{i}]="{main_t[i]}",' for i in sorted(main_t)]
    lines += ["}", "if not ns.IS_FOREVER then return end", "local t = ns.IconVisualTags"]
    lines += [f't[{i}]="{forever[i]}"' for i in sorted(forever)]
    if "--write" in sys.argv:
        OUT.write_text("\n".join(lines) + "\n")
    total = sum(len(v) for v in sheets.values())
    print("sheets", len(found), "/", len(sheets), "hashes", len(by_hash), "/", total,
          "ids", len(main_t), "forever-overrides", len(forever))
    print("missing", missing)
    print("short", short)


main()
