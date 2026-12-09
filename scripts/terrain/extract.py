"""Extracts a continent's WDT and root ADT tiles from the client storage into the cache."""
import struct
import subprocess

BATCH = 200


def chunks(data):
    o = 0
    while o + 8 <= len(data):
        tag = data[o:o + 4][::-1].decode("latin1")
        size = struct.unpack_from("<I", data, o + 4)[0]
        yield tag, o + 8, size
        o += 8 + size


def fetch(cx, storage, folder, ids):
    folder.mkdir(parents=True, exist_ok=True)
    missing = [str(i) for i in ids if not (folder / f"{i}.bin").exists()]
    for k in range(0, len(missing), BATCH):
        r = subprocess.run([str(cx), storage, str(folder), *missing[k:k + BATCH]], capture_output=True, text=True)
        if r.returncode:
            raise SystemExit(f"extract failed: {r.stderr.strip()}")
    return len(missing)


def tiles(cx, storage, folder, wdt):
    fetch(cx, storage, folder, [wdt])
    data = (folder / f"{wdt}.bin").read_bytes()
    found = []
    for tag, o, _ in chunks(data):
        if tag == "MAID":
            for ty in range(64):
                for tx in range(64):
                    root = struct.unpack_from("<I", data, o + (ty * 64 + tx) * 32)[0]
                    if root:
                        found.append((tx, ty, root))
    if not found:
        raise SystemExit(f"WDT {wdt}: no MAID tiles")
    fetched = fetch(cx, storage, folder, [t[2] for t in found])
    return found, fetched
