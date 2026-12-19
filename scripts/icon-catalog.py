#!/usr/bin/env python3
import argparse
import csv
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from klhdata import iconlists, paths  # noqa: E402

QUESTION_MARK = 134400

parser = argparse.ArgumentParser(
    description='Generate icon filename aliases from the wowdev community-listfile CSV, '
                'for the icons the given builds offer in the icon picker.')
parser.add_argument('listfile', type=Path)
parser.add_argument('--build', action='append', required=True,
                    help='a client build whose cached wago.tools tables list the picker icons; repeat per client')
parser.add_argument('--output', type=Path, default=Path('Data/IconNames.lua'))
args = parser.parse_args()
picker = {QUESTION_MARK}
for build in args.build:
    try:
        ids, source = iconlists.one(build, iconlists.cached_table)
    except ValueError as e:
        sys.exit('icon-catalog.py: %s' % e)
    picker |= ids
    print('%s: %d icons from %s' % (build, len(ids), source))
icons = {}
with args.listfile.open(encoding='utf-8-sig', newline='') as source:
    for row in csv.reader(source, delimiter=';'):
        if len(row) != 2 or not row[0].isdigit() or int(row[0]) not in picker:
            continue
        match = re.fullmatch(r'interface/icons/([a-z0-9_-]+)\.blp', row[1].lower())
        if match:
            icons[int(row[0])] = match[1].replace('_', ' ')
print('picker icons %d, named %d' % (len(picker), len(icons)))
lines = [f'[{i}]="{name}",' for i, name in sorted(icons.items())]
chunks = [''.join(lines[start:start + 100]) + '\n' for start in range(0, len(lines), 100)]
paths.write_text(args.output, ('local _, ns = ...\nns.IconNames = {\n' + ''.join(chunks) + '}\n'))
