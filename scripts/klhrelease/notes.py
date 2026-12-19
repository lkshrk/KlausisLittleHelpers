import re
from pathlib import Path

from klhrelease import gitx

TRAILER = re.compile(r"^(Release-Notes|Signed-off-by|Co-authored-by|Reviewed-by|Acked-by|Fixes|Change-Id): ", re.I)
SEPARATOR = "\x1e"
HEADER = "# What's new\n"
FIXED = "Fixed:"


def messages(base, head, cwd):
    out = gitx.run(["log", "--reverse", "--no-merges", "--format=%B" + SEPARATOR, "%s..%s" % (base, head)], cwd)
    return [m.strip("\n") + "\n" for m in out.split(SEPARATOR) if m.strip()]


def split(message):
    subject, _, rest = message.strip("\n").partition("\n")
    lines = rest.split("\n")
    while lines and not lines[0].strip():
        lines.pop(0)
    while lines and not lines[-1].strip():
        lines.pop()
    start = len(lines)
    while start > 0 and lines[start - 1].strip():
        start -= 1
    trailers = []
    if start < len(lines) and all(TRAILER.match(x) for x in lines[start:]):
        trailers = [x.strip() for x in lines[start:]]
        lines = lines[:start]
    while lines and not lines[-1].strip():
        lines.pop()
    return subject, lines, trailers


def render(msgs):
    features, fixes = [], []
    for m in msgs:
        subject, body, trailers = split(m)
        if "Release-Notes: skip" in trailers:
            continue
        for line in body:
            if not line.startswith("- "):
                continue
            text = line[2:]
            if text.startswith(FIXED):
                fixes.append("- " + text[len(FIXED):].lstrip())
            else:
                features.append(line)
    parts = []
    if features:
        parts.append("## Features\n\n" + "\n".join(features) + "\n")
    if fixes:
        parts.append("## Bug fixes\n\n" + "\n".join(fixes) + "\n")
    if not parts:
        return HEADER
    return HEADER + "\n" + "\n".join(parts)


def current(cwd):
    return render(messages(gitx.last_tag(cwd), "HEAD", cwd))


def stale(path, cwd):
    p = Path(path)
    return not p.exists() or p.read_text(encoding="utf-8") != current(cwd)
