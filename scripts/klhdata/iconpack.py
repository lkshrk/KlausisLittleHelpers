"""Packed icon data files: one Lua string per table, one `id=value` line per entry."""
import os
import re
from pathlib import Path

START = re.compile(r'^ns\.IconPacked\.(\w+) = "\\$')
ENTRY = re.compile(r'^(\d+)=(.*)\\$')
ESCAPE = re.compile(rb'\\(\d{3}|.)')


def escape(value):
    if '\n' in value:
        raise ValueError('a packed value cannot hold a newline: %r' % value)
    return ''.join(chr(b) if 32 <= b <= 126 and b not in (34, 92) else '\\%03d' % b
                   for b in value.encode('utf-8'))


def unescape(text):
    def one(m):
        code = m.group(1)
        return bytes([int(code)]) if code.isdigit() else code
    return ESCAPE.sub(one, text.encode('ascii')).decode('utf-8')


def text(entries_by_key, header_lines=()):
    lines = ['local _, ns = ...', *header_lines, 'ns.IconPacked = ns.IconPacked or {}']
    for key, entries in entries_by_key.items():
        lines.append('ns.IconPacked.%s = "\\' % key)
        lines += ['%d=%s\\' % (int(i), escape(entries[i])) for i in sorted(entries, key=int)]
        lines.append('"')
    return '\n'.join(lines) + '\n'


def write(path, entries_by_key, header_lines=()):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + '.tmp')
    tmp.write_text(text(entries_by_key, header_lines), encoding='ascii')
    os.replace(tmp, path)


def read(path):
    tables, current = {}, None
    for line in Path(path).read_text(encoding='ascii').splitlines():
        start = START.match(line)
        if start:
            current = tables.setdefault(start.group(1), {})
        elif current is not None and line == '"':
            current = None
        elif current is not None:
            entry = ENTRY.match(line)
            if not entry:
                raise ValueError('%s: not an id=value line: %r' % (path, line))
            current[int(entry.group(1))] = unescape(entry.group(2))
    return tables
