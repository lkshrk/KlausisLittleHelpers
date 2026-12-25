import hashlib
import importlib.util
import json
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("klh_paths", REPO / "scripts" / "klhdata" / "paths.py")
paths = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(paths)
_spec = importlib.util.spec_from_file_location("klh_iconpack", REPO / "scripts" / "klhdata" / "iconpack.py")
iconpack = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(iconpack)
CACHE = paths.cache("icon-visual")
WORK = CACHE / "work"
WOW = paths.game_root()
EDITIONS = ("wow", "wowf")


def ids_of(path, *keys):
    tables = iconpack.read(REPO / path)
    return sorted({i for key, table in tables.items() if not keys or key in keys for i in table})


def extract(edition, ids):
    sys.path.insert(0, str(REPO / "scripts" / "terrain"))
    import tools
    cx = tools.extractor()
    out = CACHE / edition
    out.mkdir(parents=True, exist_ok=True)
    todo = [str(i) for i in ids if not (out / f"{i}.bin").exists()]
    chunks = [todo[i:i + 2000] for i in range(0, len(todo), 2000)]
    for chunk in chunks:
        subprocess.run([str(cx), f"{WOW}*{edition}", str(out), *chunk], capture_output=True)


def digest(path):
    from PIL import Image
    try:
        im = Image.open(path).convert("RGBA")
    except Exception:
        return None
    return hashlib.sha256(im.tobytes() + bytes(str(im.size), "ascii")).hexdigest()


def add_extra(groups, by_id, extra):
    for entry in extra.values():
        h = digest(entry["path"])
        if not h:
            continue
        group = groups.setdefault(h, {"path": entry["path"], "members": []})
        for e, i in entry["members"]:
            if [e, i] not in group["members"]:
                group["members"].append([e, i])
            by_id.setdefault(i, {})[e] = h


def main():
    from PIL import Image, ImageDraw, ImageFont
    (WORK / "sheets").mkdir(parents=True, exist_ok=True)
    ids = ids_of("Data/Icons/IconNames.lua")
    for e in EDITIONS:
        extract(e, ids)
    files = [(e, i, CACHE / e / f"{i}.bin") for e in EDITIONS for i in ids]
    files = [f for f in files if f[2].exists() and f[2].stat().st_size > 0]
    with ThreadPoolExecutor(16) as pool:
        hashes = list(pool.map(lambda f: digest(f[2]), files))
    groups, by_id, bad = {}, {}, 0
    for (e, i, p), h in zip(files, hashes):
        if not h:
            bad += 1
            continue
        groups.setdefault(h, {"path": str(p), "members": []})["members"].append([e, i])
        by_id.setdefault(i, {})[e] = h
    if "--extra" in sys.argv:
        add_extra(groups, by_id, json.loads(Path(sys.argv[sys.argv.index("--extra") + 1]).read_text()))
    conflicts = sorted(i for i, d in by_id.items() if len(set(d.values())) > 1)
    tagged = set(ids_of("Data/Icons/IconVisualTags.lua"))
    overridden = set(ids_of("Data/Icons/IconVisualTags.lua", "tagsForever"))
    done = set()
    for i in tagged:
        if i in by_id and (i not in conflicts or i in overridden):
            done.update(by_id[i].values())
    remaining = sorted((h for h in groups if h not in done), key=lambda h: min(m[1] for m in groups[h]["members"]))
    (WORK / "groups.json").write_text(json.dumps(groups))
    (WORK / "conflicts.json").write_text(json.dumps(conflicts))
    font = ImageFont.load_default(size=16)
    sheets = {}
    for s in range(0, len(remaining), 100):
        batch = remaining[s:s + 100]
        name = f"{s // 100 + 1:04d}"
        sheet = Image.new("RGB", (1000, 1200), (40, 40, 40))
        draw = ImageDraw.Draw(sheet)
        for n, h in enumerate(batch):
            x, y = (n % 10) * 100, (n // 10) * 120
            im = Image.open(groups[h]["path"]).convert("RGBA").resize((88, 88), Image.Resampling.LANCZOS)
            sheet.paste(im, (x + 6, y + 4), im)
            draw.text((x + 50, y + 104), str(n + 1), fill=(255, 255, 255), font=font, anchor="mm")
        sheet.save(WORK / "sheets" / f"{name}.png")
        sheets[name] = batch
    (WORK / "sheets.json").write_text(json.dumps(sheets))
    print("ids", len(ids), "files", len(files), "bad", bad, "unique", len(groups),
          "conflicts", len(conflicts), "tagged", len(done), "remaining", len(remaining), "sheets", len(sheets))
    print("sheets in", WORK / "sheets")


if __name__ == "__main__":
    main()
