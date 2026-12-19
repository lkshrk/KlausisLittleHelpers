"""Where the repository, the cache and the game folders are."""
import os
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
DEFAULT_ROOT = "/mnt/stuff/Games/World of Warcraft"
FLAVORS = {"wowf": "_forever_", "wow": "_retail_"}
GIT_REPO_VARS = ("GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_COMMON_DIR", "GIT_OBJECT_DIRECTORY",
                 "GIT_ALTERNATE_OBJECT_DIRECTORIES", "GIT_PREFIX")


def git_env(extra=None, env=None):
    out = {k: v for k, v in (os.environ if env is None else env).items() if k not in GIT_REPO_VARS}
    out.update(extra or {})
    return out


def cache(*parts):
    base = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache")
    return base.joinpath("klh", *parts)


def write_text(path, text):
    """Write through a temp file, so a killed run never leaves half a file."""
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + ".tmp")
    tmp.write_text(text, encoding="utf-8")
    os.replace(tmp, path)


def game_root(env=os.environ):
    root = Path(env.get("WOW_ROOT") or env.get("WOW_DIR") or DEFAULT_ROOT)
    return root.parent if root.name in FLAVORS.values() else root


def flavor(product, env=os.environ):
    if product not in FLAVORS:
        raise ValueError("unknown product %r" % (product,))
    return game_root(env) / FLAVORS[product]


def addons(product, env=os.environ):
    return flavor(product, env) / "Interface" / "AddOns"


def questie_toc(env=os.environ):
    return addons("wowf", env) / "QuestieDB" / "QuestieDB_Forever.toc"
