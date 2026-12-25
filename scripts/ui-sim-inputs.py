#!/usr/bin/env python3
"""Usage: ui-sim-inputs.py forever|retail [--list]   a hash of everything that client's simulator test depends on"""
import hashlib
import os
import re
import subprocess
import sys

TOOLS = {".github/workflows/check.yml", ".pkgmeta", "scripts/externals.sh", "scripts/libs.sh", "scripts/sync.sh", "scripts/ui-sim-coverage.py",
         "scripts/ui-sim-inputs.py", "scripts/ui-sim.sh"}
FOLDERS = ("Core/", "Data/", "Features/", "Libs/", "Media/", ".tools/ui-sim/")
GAME_TYPES = {"camelot": "forever", "standard": "retail"}


def tracked():
    out = subprocess.run(["git", "ls-files", "-z"], check=True, capture_output=True).stdout
    return [name for name in out.decode().split("\0") if name and os.path.isfile(name)]


def is_input(name):
    return name in TOOLS or name.startswith(FOLDERS) or ("/" not in name and name.endswith((".toc", ".xml", ".lua")))


def other_client(types, client):
    clients = [GAME_TYPES.get(word) for word in re.split(r"[,\s]+", types.strip())]
    return None not in clients and client not in clients


def read_toc(name, client):
    """The TOC text this client sees, the files only the other client loads, and whether the whole folder is the other's."""
    kept, foreign, folder = [], set(), False
    with open(name, encoding="utf-8") as handle:
        for line in handle:
            whole = re.match(r"##\s*AllowLoadGameType:\s*(.+)", line)
            gate = re.search(r"\[AllowLoadGameType ([^\]]+)\]", line)
            if whole and other_client(whole.group(1), client):
                folder = True
            if gate and not line.startswith("#") and other_client(gate.group(1), client):
                path = line[: gate.start()].strip().replace("\\", "/")
                foreign.add(os.path.normpath(os.path.join(os.path.dirname(name), path)))
            else:
                kept.append(line)
    return "".join(kept), foreign, folder


def inputs(client, untracked=()):
    names = [name for name in [*tracked(), *untracked] if is_input(name)]
    tocs, foreign, folders = {}, set(), []
    for name in names:
        if name.endswith(".toc"):
            tocs[name], files, folder = read_toc(name, client)
            foreign |= files
            if folder:
                folders.append(os.path.dirname(name) + "/")
    result = {}
    for name in names:
        if name in foreign or name.startswith(tuple(folders)):
            continue
        if name in tocs:
            result[name] = tocs[name].encode()
        else:
            with open(name, "rb") as handle:
                result[name] = handle.read()
    return result


def main(argv):
    if len(argv) < 2 or argv[1] not in GAME_TYPES.values():
        sys.exit(__doc__)
    found = inputs(argv[1])
    if "--list" in argv:
        print("\n".join(sorted(found)))
        return
    total = hashlib.sha256()
    for name in sorted(found):
        total.update(f"{name}\0{hashlib.sha256(found[name]).hexdigest()}\n".encode())
    print(total.hexdigest())


if __name__ == "__main__":
    main(sys.argv)
