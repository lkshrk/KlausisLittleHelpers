from pathlib import Path


def escaped(text):
    return '"' + ''.join(f'\\{b:03}' for b in text.encode('utf-8')) + '"'


def main():
    rows = [f'[{escaped(c)}]={escaped(c.lower())},'
            for c in map(chr, range(128, 0x110000)) if c != c.lower()]
    lines = ['local _, ns = ...', 'ns.IconLowercase = {']
    lines.extend(''.join(rows[i:i + 8]) for i in range(0, len(rows), 8))
    lines.append('}')
    path = Path(__file__).resolve().parents[1] / 'Data/Icons/IconSearchLower.lua'
    path.write_text('\n'.join(lines) + '\n', encoding='ascii')


if __name__ == '__main__':
    main()
