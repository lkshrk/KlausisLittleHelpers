"""wago.tools downloads: DB2 CSV tables and CASC files, politely and validated."""
import os
import time
import urllib.error
import urllib.request

from . import paths

BASE = "https://wago.tools"
GAP = 0.5
WAIT = 20
TRIES = 3

_last = None
RETRY = (429, 500, 502, 503, 504)


class RateLimited(Exception):
    pass


def default_fetch(url):
    req = urllib.request.Request(url, headers={"User-Agent": "klh-data-update"})
    try:
        with urllib.request.urlopen(req, timeout=120) as resp:
            return resp.status, resp.read()
    except urllib.error.HTTPError as err:
        return err.code, err.read()


def reset():
    global _last
    _last = None


def limited(status, body):
    return status in RETRY or (len(body) < 100 and b"error code: 1015" in body)


def get(url, fetch, sleep, clock):
    global _last
    fetch = fetch or default_fetch
    for attempt in range(TRIES):
        if _last is not None:
            rest = GAP - (clock() - _last)
            if rest > 0:
                sleep(rest)
        status, body = fetch(url)
        _last = clock()
        if not limited(status, body):
            if status == 404 or (status == 400 and b"File unavailable" in body):
                raise FileNotFoundError(url)
            if status != 200:
                raise RuntimeError("%s answered HTTP %d" % (url, status))
            return body
        if attempt < TRIES - 1:
            sleep(WAIT)
            _last = None
    raise RateLimited(url)


def store(path, body):
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + ".part")
    tmp.write_bytes(body)
    os.replace(tmp, path)
    return path


def missing_mark(build, name):
    """Present while wago.tools answered 404 for the table, so cached readers skip it the same way."""
    return paths.cache("wago", build) / (name + ".404")


def table(build, name, fetch=None, sleep=time.sleep, clock=time.monotonic):
    url = "%s/db2/%s/csv?build=%s" % (BASE, name, build)
    path = paths.cache("wago", build) / (name + ".csv")
    try:
        body = get(url, fetch, sleep, clock)
    except FileNotFoundError:
        path.unlink(missing_ok=True)
        store(missing_mark(build, name), b"")
        raise
    first = body.split(b"\n", 1)[0]
    if not body.strip() or b"ID" not in first:
        raise ValueError("%s is not a DB2 CSV" % url)
    missing_mark(build, name).unlink(missing_ok=True)
    return store(path, body)


def tables(build, names, **kw):
    for name in names:
        table(build, name, **kw)
    return paths.cache("wago", build)


def casc(file_id, fetch=None, sleep=time.sleep, clock=time.monotonic):
    """Cached path, or None for an encrypted file; a 404 raises FileNotFoundError."""
    url = "%s/api/casc/%d?download" % (BASE, file_id)
    body = get(url, fetch, sleep, clock)
    if not body.strip(b"\x00"):
        return None
    if not body.startswith(b"BLP2"):
        raise ValueError("%s is not a BLP file" % url)
    return store(paths.cache("wago", "casc") / ("%d.bin" % file_id), body)
