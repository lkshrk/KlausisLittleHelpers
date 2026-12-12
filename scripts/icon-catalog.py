#!/usr/bin/env python3
import argparse
import csv
import re
from pathlib import Path

parser = argparse.ArgumentParser(description='Generate icon filename aliases from the wowdev community-listfile CSV.')
parser.add_argument('listfile', type=Path)
parser.add_argument('--output', type=Path, default=Path('Data/IconNames.lua'))
args = parser.parse_args()
icons = {}
with args.listfile.open(encoding='utf-8-sig', newline='') as source:
    for row in csv.reader(source, delimiter=';'):
        if len(row) != 2 or not row[0].isdigit():
            continue
        match = re.fullmatch(r'interface/icons/([a-z0-9_-]+)\.blp', row[1].lower())
        if match:
            icons[int(row[0])] = match[1].replace('_', ' ')
lines = [f'[{i}]="{name}",' for i, name in sorted(icons.items())]
with args.output.open('w', encoding='ascii') as output:
    output.write('local _, ns = ...\nns.IconNames = {\n')
    for start in range(0, len(lines), 100):
        output.write(''.join(lines[start:start + 100]) + '\n')
    output.write('}\n')
