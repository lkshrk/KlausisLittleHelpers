import os
import subprocess
import tempfile

FAKE = """#!/bin/bash
echo "Running 1 test file(s) from x"
%s
"""


def run(body):
    """scripts/ui-sim.sh test retail as CI runs it, with a stand-in for the simulator and a limit of one second."""
    with tempfile.TemporaryDirectory() as root:
        source = open("scripts/ui-sim.sh", encoding="utf-8").read()
        version = source.split("\nVERSION=", 1)[1].split("\n", 1)[0]
        program = os.path.join(root, f"wow-ui-sim-v{version}-linux-x86_64")
        interface = os.path.join(root, "home/.cache/wow-ui-sim/blizzard-ui/retail/AddOns")
        os.makedirs(program)
        os.makedirs(interface)
        open(os.path.join(interface, ".wow-ui-sim-blizzard-ui-complete"), "w", encoding="utf-8").close()
        with open(os.path.join(program, "wow-sim"), "w", encoding="utf-8") as handle:
            handle.write(FAKE % body)
        os.chmod(os.path.join(program, "wow-sim"), 0o755)
        env = {key: value for key, value in os.environ.items() if key != "KLH_UI_SIM_PROGRAM"}
        env.update(CI="1", KLH_UI_SIM_DIR=root, KLH_UI_SIM_LIMIT="1")
        return subprocess.run(["bash", "scripts/ui-sim.sh", "test", "retail"], env=env, capture_output=True, text=True, timeout=60)


cut = run("exec sleep 20")
assert cut.returncode == 1, cut
assert "test-retail: stopped after 1 s" in cut.stdout, cut.stdout
assert "not checked, a run did not finish" in cut.stdout and "of its functions" not in cut.stdout, cut.stdout

ended = run('echo "1 tests, 1 passed, 0 failed"')
assert "stopped after" not in ended.stdout, ended.stdout
assert "names no KLH function" in ended.stderr, (ended.stdout, ended.stderr)

print("ui_sim_limit_test: ok")
