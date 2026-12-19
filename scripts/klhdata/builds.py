"""Which builds the data came from; provenance only, never a gate."""
import json
import re
from pathlib import Path

from . import att, paths

SOURCES = paths.REPO / "scripts" / "data" / "sources.json"


def installed(product, build_info=None):
    if product not in paths.FLAVORS:
        raise ValueError("unknown product %r" % (product,))
    info = Path(build_info) if build_info else paths.game_root() / ".build.info"
    lines = info.read_text(encoding="utf-8").splitlines()
    names = [c.split("!")[0] for c in lines[0].split("|")]
    want, got = names.index("Product"), names.index("Version")
    for line in lines[1:]:
        cols = line.split("|")
        if len(cols) == len(names) and cols[want] == product:
            return cols[got]
    raise ValueError("no %s row in %s" % (product, info))


def questie_version(toc=None):
    text = Path(toc or paths.questie_toc()).read_text(encoding="utf-8", errors="replace")
    found = re.search(r"^## Version:\s*(\S+)", text, re.M)
    if not found:
        raise ValueError("no Version line in the QuestieDB TOC")
    return found.group(1)


def foreverdb_build():
    marker = paths.cache("foreverdb") / "current.json"
    try:
        data = json.loads(marker.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None
    if isinstance(data, dict) and data.get("complete") is True:
        return data.get("build")
    return None


def load_sources():
    return json.loads(SOURCES.read_text(encoding="utf-8"))


def save_sources(data):
    paths.write_text(SOURCES, json.dumps(data, indent=2) + "\n")


def provenance():
    return {
        "forever": installed("wowf"),
        "retail": installed("wow"),
        "questie": questie_version(),
        "foreverdb": foreverdb_build(),
        "att": att.commit(),
    }
