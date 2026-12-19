"""The icons group's downloads: the community listfile and the wago.tools fallback for icons the client lacks."""
import hashlib
import http.client
import json
import os
import re
import shutil
import urllib.request
from datetime import date

from . import iconlists, paths, questions, wago

URL = "https://github.com/wowdev/wow-listfile/releases/latest/download/community-listfile.csv"
MIN_SIZE = 1000000
MAX_CASC = 500
QUESTION = "icons-encrypted"
HINT = "docs/4. Deep Dive/Data and Generators.md#Icon Search catalogs"
EDITIONS = ("wow", "wowf")


def download(url, dest):
    req = urllib.request.Request(url, headers={"User-Agent": "klh-data-update"})
    with urllib.request.urlopen(req, timeout=600) as resp, open(dest, "wb") as out:
        shutil.copyfileobj(resp, out)


def sane(path):
    try:
        if path.stat().st_size < MIN_SIZE:
            return False
        with open(path, "rb") as f:
            first = f.readline().lstrip(b"\xef\xbb\xbf")
    except OSError:
        return False
    return re.match(rb"\d+;\S", first) is not None


def listfile_path():
    return paths.cache("listfile") / "community-listfile.csv"


def listfile(group):
    dest = listfile_path()
    dest.parent.mkdir(parents=True, exist_ok=True)
    tmp = dest.with_name(dest.name + ".part")
    reason = "the download does not look like the listfile"
    try:
        download(URL, tmp)
        ok = sane(tmp)
    except (OSError, ValueError, http.client.HTTPException) as e:
        ok, reason = False, str(e)
    if ok:
        os.replace(tmp, dest)
        group.check("listfile", True, "downloaded %d bytes" % dest.stat().st_size)
        return dest
    tmp.unlink(missing_ok=True)
    if dest.is_file():
        group.check("listfile", True, "download failed (%s); using the older copy" % reason)
        return dest
    group.check("listfile", False, reason)
    return None


def lua_ids(name):
    return {int(m) for m in re.findall(r"\[(\d+)\]=", (paths.REPO / name).read_text(encoding="utf-8"))}


def untagged():
    return sorted(lua_ids("Data/IconNames.lua") - lua_ids("Data/IconVisualTags.lua"))


def held(path):
    return path.is_file() and path.stat().st_size > 0


def local(i):
    base = paths.cache("icon-visual")
    return any(held(base / e / ("%d.bin" % i)) for e in EDITIONS)


class Fallback:
    def __init__(self):
        self.extra, self.encrypted, self.examined = {}, [], set()
        self.missing, self.error, self.capped = [], None, 0
        self.candidates, self.outside = [], 0

    def add(self, i, path, editions):
        key = hashlib.sha256(path.read_bytes()).hexdigest()
        members = self.extra.setdefault(key, {"path": str(path), "members": []})["members"]
        members.extend([e, i] for e in sorted(editions, reverse=True))

    def summary(self):
        text = "%d decodable, %d encrypted, %d not on wago.tools; %d listfile-only icons not fetched" % (
            sum(len(e["members"]) for e in self.extra.values()), len(self.encrypted),
            len(self.missing), self.outside)
        if self.capped:
            text += "; stopped at %d requests, %d ids left for the next run" % (MAX_CASC, self.capped)
        return text + ("; stopped early: %s" % self.error if self.error else "")


def previous():
    return next((i for i in questions.load() if i["id"] == QUESTION), None)


def fallback(ids, listed, key):
    fb = Fallback()
    gone = iconlists.known_missing(key)
    old = previous()
    late = set(old["ids"]) if old else set()
    fb.outside = sum(1 for i in ids if i not in listed)
    wanted = [i for i in ids if i in listed and not local(i)]
    fb.candidates = [i for i in wanted if i not in gone]
    todo = sorted(fb.candidates, key=lambda i: (i in late, i))
    cache = paths.cache("wago", "casc")
    requests = 0
    for n, i in enumerate(todo):
        path = cache / ("%d.bin" % i)
        if not held(path):
            if requests >= MAX_CASC:
                fb.capped = len(todo) - n
                break
            requests += 1
            try:
                path = wago.casc(i)
            except FileNotFoundError:
                fb.examined.add(i)
                fb.missing.append(i)
                continue
            except (wago.RateLimited, RuntimeError, ValueError, OSError) as e:
                fb.error = str(e)
                break
        fb.examined.add(i)
        if path is None:
            fb.encrypted.append(i)
        else:
            fb.add(i, path, listed[i])
    if fb.missing:
        iconlists.remember_missing(key, fb.missing)
    return fb


def update_question(group, fb):
    items = questions.load()
    old = previous()
    held_over = (set(old["ids"]) if old else set()) & set(fb.candidates)
    ids = sorted(set(fb.encrypted) | (held_over - fb.examined))
    rest = [i for i in items if i["id"] != QUESTION]
    if ids:
        casc = "wago.tools casc %s" % date.today()
        tried = list(old["tried"]) if old else []
        if not (old and old["ids"] == ids) and casc not in tried:
            tried.append(casc)
        item = {"id": QUESTION, "group": "icons", "kind": "research", "subject": "Encrypted icons",
                "ids": ids, "tried": tried, "hint": HINT,
                "question": "These icons are not in the installed clients and wago.tools serves "
                            "only zero-filled files for them. Is there another source of their "
                            "pictures, so they can be tagged?"}
        rest.append(item)
        group.items = [i for i in group.items if i["id"] != QUESTION]
        group.item(**item)
    else:
        group.items = [i for i in group.items if i["id"] != QUESTION]
    if sorted(rest, key=lambda i: i["id"]) != sorted(items, key=lambda i: i["id"]):
        questions.save(rest)


def write_extra(fb):
    path = paths.cache("icon-visual") / "extra.json"
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(fb.extra), encoding="utf-8")
    return path
