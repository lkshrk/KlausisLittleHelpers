"""Cache layout, the client build, the CascLib reader and the two helper binaries."""
import csv
import hashlib
import importlib.util
import os
import shutil
import subprocess
import tempfile
import urllib.request
from pathlib import Path

_spec = importlib.util.spec_from_file_location("klh_paths", Path(__file__).resolve().parents[1] / "klhdata" / "paths.py")
paths = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(paths)

CASCLIB_URL = "https://github.com/ladislav-zezula/CascLib"
CASCLIB_COMMIT = "6b889ec8f421cbc9baccec296c582362ab917887"
PRODUCT = "wowf"
HERE = Path(__file__).resolve().parent
CACHE = paths.cache("terrain")
TABLES = ("AreaTable", "UiMap", "UiMapAssignment")


def wow_dir():
    return paths.game_root()


def client_build():
    info = wow_dir() / ".build.info"
    lines = info.read_text(encoding="utf-8").splitlines()
    head = [h.split("!")[0] for h in lines[0].split("|")]
    for line in lines[1:]:
        row = dict(zip(head, line.split("|")))
        if row.get("Product") == PRODUCT:
            return row["Version"]
    raise SystemExit(f"{info}: no {PRODUCT} build")


def storage():
    return f"{wow_dir()}*{PRODUCT}"


def run(cmd, quiet=False):
    r = subprocess.run(cmd, capture_output=quiet, text=True, env=paths.git_env())
    if r.returncode:
        raise SystemExit(f"{cmd[0]} failed ({r.returncode}):\n{r.stdout or ''}{r.stderr or ''}")


def casclib():
    root = CACHE / f"casclib-{CASCLIB_COMMIT[:12]}"
    lib = root / "build" / "libcasc.so"
    if lib.exists():
        return root
    CACHE.mkdir(parents=True, exist_ok=True)
    fresh = Path(tempfile.mkdtemp(prefix="casclib-", dir=CACHE))
    try:
        src = fresh / "src"
        run(["git", "clone", "--quiet", CASCLIB_URL, str(src)])
        run(["git", "-C", str(src), "checkout", "--quiet", CASCLIB_COMMIT])
        build = fresh / "build"
        run(["cmake", "-S", str(src), "-B", str(build), "-DCMAKE_BUILD_TYPE=Release",
             "-DCASC_BUILD_SHARED_LIB=ON", "-DCASC_BUILD_STATIC_LIB=OFF", "-DCASC_BUILD_TESTS=OFF", "-DCMAKE_POLICY_VERSION_MINIMUM=3.5"], quiet=True)
        run(["cmake", "--build", str(build), "-j", str(os.cpu_count() or 1)], quiet=True)
        if root.exists():
            shutil.rmtree(root)
        fresh.rename(root)
    finally:
        if fresh.exists():
            shutil.rmtree(fresh)
    return root


def fingerprint(*parts):
    h = hashlib.sha256()
    for part in parts:
        h.update(part if isinstance(part, bytes) else str(part).encode())
        h.update(b"\0")
    return h.hexdigest()[:12]


def source_hash(*names):
    return fingerprint(*((HERE / n).read_bytes() for n in names))


def binary(name, source, extra=(), salt=""):
    src = HERE / source
    out = CACHE / "bin" / f"{name}-{fingerprint(src.read_bytes(), salt, *extra)}"
    if out.exists():
        return out
    out.parent.mkdir(parents=True, exist_ok=True)
    run(["g++", "-O2", "-std=c++17", "-pthread", "-o", str(out), str(src), *extra])
    return out


def extractor():
    root = casclib()
    lib = root / "build"
    return binary("cx", "cx.cpp", ["-I", str(root / "src" / "src"), "-L", str(lib), "-lcasc", f"-Wl,-rpath,{lib}"],
                  CASCLIB_COMMIT)


def gridtool():
    return binary("grid", "grid.cpp")


def table(build, name):
    path = CACHE / build / "csv" / f"{name}.csv"
    if not path.exists():
        path.parent.mkdir(parents=True, exist_ok=True)
        url = f"https://wago.tools/db2/{name}/csv?build={build}"
        req = urllib.request.Request(url, headers={"User-Agent": "terrain-data"})
        with urllib.request.urlopen(req, timeout=120) as r:
            data = r.read()
        path.with_suffix(".part").write_bytes(data)
        path.with_suffix(".part").rename(path)
    with open(path, newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))
