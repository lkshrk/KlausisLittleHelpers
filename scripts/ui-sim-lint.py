"""Layout problems in the frame dumps that scripts/ui-sim.sh shots writes. Usage: ui-sim-lint.py [--strict] <log> ...

--strict (store pictures) also fails on missing icons, placeholder names and errors in the log,
and exits 1 when a picture has a problem."""
import re
import sys
from pathlib import Path

ROW = re.compile(r'\[FontString\].*? text="(\d+\\t.*)" font=')


# The Books page shortens its hints on purpose; the row's tooltip has the full text.
SHORTENED = "\u00b7"
QUESTION_MARK = re.compile(r"^(134400|.*inv_misc_questionmark.*)$", re.I)
PLACEHOLDER = re.compile(r"\bUnknown\b|\bItem \d+|\bnil\b|%[ds]\b|(^|\s)\?($|\s)")
KLH_ERROR = re.compile(r"^(?:Lua error: )?\S*(?:Helpers\w*|Libs|\w+-3\.0)/\S+\.lua:.*", re.M)
FOREIGN = re.compile(r"^KLHFOREIGN (.*)", re.M)
SCENE_ERROR = re.compile(r"^(?:Lua error: \(string\):\d+: |KLHERROR ).*", re.M)


def number(text):
    try:
        return float(text)
    except ValueError:
        return 0.0


def load(path):
    text = Path(path).read_text(errors="replace")
    return [row.replace("\\t", "\t").replace('\\"', '"').split("\t") for row in ROW.findall(text)]


def text_box(cells, box):
    left, bottom, width, height, _ = box
    shown = min(number(cells[11]) or width, width or 1e9)
    offset = {"LEFT": 0, "RIGHT": width - shown}.get(cells[4], (width - shown) / 2)
    tall = min(number(cells[13]) or height, height or 1e9)
    return left + offset, bottom + (height - tall) / 2, shown, tall


SQUASHED = 24


def text_problems(texts, frames):
    placed = []
    for cells, box in texts:
        if box[4] <= 0.05:
            continue
        needs = number(cells[12]) or number(cells[11])
        if SHORTENED not in cells[10] and box[2] > 0 and needs > box[2] + 1 and number(cells[13]) <= number(cells[14]) * 1.6:
            yield f"cut-off text: {cells[10][:50]!r} needs {needs:.0f}, has {box[2]:.0f}"
        if 0 < box[2] < SQUASHED and needs > box[2] * 2:
            yield f"squashed text: {cells[10][:50]!r} needs {needs:.0f}, has {box[2]:.0f}"
        x, y, w, h = text_box(cells, box)
        if visible((x, y, w, h), frames.get(int(cells[2]))):
            placed.append((cells, *shown((x, y, w, h), frames.get(int(cells[2])))))
        root = frames.get(1)
        if cells[2] == "0" and root:
            left, bottom, width, height, _ = root
            if cells[15] == "hub" and (x < left - 1 or x + w > left + width + 1 or y < bottom - 1 or y + h > bottom + height + 1):
                yield f"outside the window: {cells[10][:50]!r}"
    for i, (cells, x, y, w, h) in enumerate(placed):
        for other, x2, y2, w2, h2 in placed[i + 1:]:
            across = min(x + w, x2 + w2) - max(x, x2)
            down = min(y + h, y2 + h2) - max(y, y2)
            if across > 2 and down > 3:
                yield f"text overlap: {cells[10][:28]!r} / {other[10][:28]!r} by {across:.0f}x{down:.0f}"


def line_problems(textures):
    lines = []
    for left, bottom, width, height, alpha in textures:
        if alpha <= 0.05:
            continue
        if height <= 2.1 and width > 60:
            lines.append(("horizontal", bottom, left, left + width))
        elif width <= 2.1 and height > 60:
            lines.append(("vertical", left, bottom, bottom + height))
    seen = set()
    for i, (kind, at, start, end) in enumerate(lines):
        for kind2, at2, start2, end2 in lines[i + 1:]:
            gap = abs(at - at2)
            key = (kind, round(min(at, at2)), round(max(at, at2)))
            if kind == kind2 and 0.6 < gap <= 7 and min(end, end2) - max(start, start2) > 60 and key not in seen:
                seen.add(key)
                yield f"two parallel lines {gap:.0f} px apart ({kind} at {min(at, at2):.0f})"


def shown(box, clip):
    """The part of a box its scroll area lets through."""
    if not clip:
        return box
    x, y = max(box[0], clip[0]), max(box[1], clip[1])
    return x, y, min(box[0] + box[2], clip[0] + clip[2]) - x, min(box[1] + box[3], clip[1] + clip[3]) - y


def visible(box, clip):
    if not clip:
        return True
    return box[1] + box[3] > clip[1] and box[1] < clip[1] + clip[3] and box[0] + box[2] > clip[0] and box[0] < clip[0] + clip[2]


def lint(path):
    rows = load(path)
    if not rows:
        return ["no page drawn; read the log"]
    frames, texts, textures, owner = {}, [], [], {}
    problems = [] if Path(path).with_suffix(".png").exists() else ["no picture; read the log"]
    for cells in rows:
        cells += [""] * (16 - len(cells))
        if cells[3] == "E":
            problems.append("Lua error: " + cells[4])
            continue
        box = [number(cell) for cell in cells[5:10]]
        if cells[3] == "F":
            frames[int(cells[0])] = box
            parent = int(cells[1])
            owner[int(cells[0])] = owner.get(parent) or ("hub" if cells[10] == "KLHHubWindow" else cells[10])
        elif cells[3] == "T":
            cells[15] = owner.get(int(cells[1]), "")
            texts.append((cells, box))
        else:
            textures.append((box, int(cells[2])))
    return problems + list(text_problems(texts, frames)) + list(line_problems([box for box, clip in textures if visible(box, frames.get(clip))]))


def content_problems(path):
    log = Path(path).read_text(errors="replace")
    missing = False
    for cells in load(path):
        box = [number(cell) for cell in cells[5:10]] if len(cells) > 10 else [0] * 5
        if box[4] <= 0.05:
            continue
        if cells[3] == "X" and QUESTION_MARK.match(cells[10]):
            missing = True
            yield "missing icon"
        elif cells[3] == "T" and PLACEHOLDER.search(re.sub(r"\|c[0-9a-fA-F]{8}|\|r", "", cells[10])):
            missing = True
            yield f"placeholder text: {cells[10][:50]!r}"
    items = sorted(set(re.findall(r"^KLHITEM (\d+)", log, re.M)), key=int)
    if missing and items:
        yield "one of these is missing from items.lua: " + ", ".join(items)
    for name in sorted(set(FOREIGN.findall(log))):
        yield "another window is on the picture: " + name
    for error in sorted(set(KLH_ERROR.findall(log) + SCENE_ERROR.findall(log))):
        yield "error in the log: " + error[:110]


def store_problems(path):
    return list(dict.fromkeys(lint(path) + list(content_problems(path))))


def main(paths):
    strict = "--strict" in paths
    failed = False
    for path in [path for path in paths if path != "--strict"]:
        problems = store_problems(path) if strict else lint(path)
        failed = failed or bool(problems)
        print(f"== {Path(path).stem}: {'ok' if not problems else len(problems)}")
        for problem in problems[:12]:
            print("  ", problem)
    return 1 if strict and failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
