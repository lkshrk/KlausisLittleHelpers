#!/usr/bin/env bash
# Usage: scripts/test.sh   (runs every .tools/tests/*_test.lua)
set -euo pipefail
cd "$(dirname "$0")/.."

shopt -s nullglob
tests=(.tools/tests/*_test.lua)
lua5.1 .tools/tests/run.lua "${tests[@]}"
python3 -I .tools/tests/writ_data_test.py
python3 -I .tools/tests/repfinder_catalog_test.py
python3 -I .tools/tests/repfinder_price_merge_test.py
python3 -I .tools/tests/repfinder_rewards_sources_test.py
python3 -I .tools/tests/repfinder_vendors_script_test.py
python3 -I .tools/tests/repfinder_quests_script_test.py
python3 -I .tools/tests/foreverdb_script_test.py
python3 -I .tools/tests/curseforge_test.py
