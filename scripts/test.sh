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
python3 -I .tools/tests/recipes_data_script_test.py
python3 -I .tools/tests/icon_display_names_script_test.py
python3 -I .tools/tests/update_paths_test.py
python3 -I .tools/tests/update_report_test.py
python3 -I .tools/tests/update_wago_test.py
python3 -I .tools/tests/update_builds_test.py
python3 -I .tools/tests/update_cli_test.py
python3 -I .tools/tests/update_questie_test.py
python3 -I .tools/tests/update_att_test.py
python3 -I .tools/tests/update_reputation_test.py
python3 -I .tools/tests/update_maps_test.py
python3 -I .tools/tests/update_icons_test.py
python3 -I .tools/tests/update_checks_test.py
python3 -I .tools/tests/update_questions_test.py
python3 -I .tools/tests/update_record_test.py
python3 -I .tools/tests/update_merge_test.py
python3 -I .tools/tests/update_settled_test.py
python3 -I .tools/tests/update_tools_test.py
python3 -I .tools/tests/curseforge_test.py
python3 -I .tools/tests/release_plan_test.py
python3 -I .tools/tests/release_squash_test.py
python3 -I .tools/tests/release_notes_test.py
python3 -I .tools/tests/release_script_test.py
python3 -I .tools/tests/git_env_test.py
python3 -I .tools/tests/release_safety_test.py
python3 -I .tools/tests/ui_sim_inputs_test.py
python3 -I .tools/tests/ui_sim_limit_test.py
python3 -I .tools/tests/ui_sim_coverage_test.py
python3 -I .tools/tests/ui_sim_lint_test.py
