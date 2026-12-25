import os
import re
import subprocess
import sys
import tempfile

SCRIPT = os.path.abspath("scripts/ui-sim-inputs.py")
CLIENTS = ("forever", "retail")


def run(client, *args, cwd=None):
    return subprocess.run([sys.executable, "-I", SCRIPT, client, *args], check=True, capture_output=True, text=True, cwd=cwd).stdout.strip()


def write(root, name, text):
    path = os.path.join(root, name)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as handle:
        handle.write(text)


def changed(root, name, text):
    before = {client: run(client, cwd=root) for client in CLIENTS}
    path = os.path.join(root, name)
    old = open(path, encoding="utf-8").read() if os.path.exists(path) else None
    write(root, name, text)
    subprocess.run(["git", "add", "-A"], check=True, cwd=root)
    after = {client: run(client, cwd=root) for client in CLIENTS}
    if old is None:
        os.remove(path)
    else:
        write(root, name, old)
    subprocess.run(["git", "add", "-A"], check=True, cwd=root)
    return [client for client in CLIENTS if before[client] != after[client]]


# Git sets these in hooks, and they would point the temporary repository at this one.
for key in [key for key in os.environ if key.startswith("GIT_")]:
    del os.environ[key]

TOC = "Core/A.lua\nCore\\F.lua [AllowLoadGameType camelot]\nCore/R.lua [AllowLoadGameType standard]\nCore/N.lua [AllowLoadGameType newgame]\n"
with tempfile.TemporaryDirectory() as root:
    subprocess.run(["git", "init", "-q"], check=True, cwd=root)
    write(root, "Main.toc", TOC)
    write(root, "Features/F/F.toc", "## AllowLoadGameType: camelot\nF.lua\n")
    for name in ("Core/A.lua", "Core/F.lua", "Core/R.lua", "Core/N.lua", "Core/Unlisted.lua", "Features/F/F.lua", "README.md",
                 "docs/x.md", ".tools/tests/x.lua", ".tools/ui-sim/kit.lua", "scripts/ui-sim.sh", ".github/workflows/check.yml"):
        write(root, name, "old")
    subprocess.run(["git", "add", "-A"], check=True, cwd=root)
    both = list(CLIENTS)
    cases = {
        "Core/A.lua": both, "Core/F.lua": ["forever"], "Core/R.lua": ["retail"], "Core/N.lua": both, "Core/Unlisted.lua": both,
        "Features/F/F.lua": ["forever"], "README.md": [], "docs/x.md": [], ".tools/tests/x.lua": [],
        ".tools/ui-sim/kit.lua": both, "scripts/ui-sim.sh": both, ".github/workflows/check.yml": both,
    }
    for name, expected in cases.items():
        assert changed(root, name, "new") == expected, (name, changed(root, name, "new"), expected)
    assert changed(root, "Main.toc", TOC + "Core/F2.lua [AllowLoadGameType camelot]\n") == ["forever"]
    assert changed(root, "Main.toc", TOC.replace("Core/A.lua\n", "")) == both

for client, foreign in (("forever", "standard"), ("retail", "camelot")):
    found = set(run(client, "--list").split("\n"))
    assert len(found) > 100
    for toc in [name for name in found if name.endswith(".toc") and not name.startswith("Libs/")]:
        with open(toc, encoding="utf-8") as handle:
            for line in handle:
                if line.startswith("#") or not line.strip() or f"AllowLoadGameType {foreign}" in line:
                    continue
                name = re.sub(r"\s*\[.*", "", line.strip()).replace("\\", "/")
                name = os.path.normpath(os.path.join(os.path.dirname(toc), name))
                assert name in found or name.startswith("Libs/"), (client, name)

print("ui_sim_inputs_test: ok")
