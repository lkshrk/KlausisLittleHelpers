import contextlib
import csv
import importlib
import importlib.util
import io
import pathlib
import subprocess
import sys
import tempfile
import unittest

SCRIPTS = pathlib.Path(__file__).resolve().parents[2] / 'scripts'
SCRIPT = SCRIPTS / 'icon-display-names.py'
sys.path.insert(0, str(SCRIPTS))
iconpack = importlib.import_module('klhdata.iconpack')


def load():
    spec = importlib.util.spec_from_file_location('icon_display_names', SCRIPT)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def write(folder, table, columns, rows):
    with open(folder / ('%s.csv' % table), 'w', newline='', encoding='utf-8') as handle:
        out = csv.writer(handle)
        out.writerow(columns)
        out.writerows(rows)


class IconDisplayNamesTest(unittest.TestCase):
    def setUp(self):
        self.module = load()
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.dir = pathlib.Path(self.tmp.name)
        write(self.dir, 'ItemSparse', ['ID', 'Display_lang'], [[1, 'Gold Ring']])
        write(self.dir, 'Item', ['ID', 'IconFileDataID'], [[1, 500]])
        spells = [[i, 'Spell %d' % i] for i in range(1, 16)] + [[99, '']]
        write(self.dir, 'SpellName', ['ID', 'Name_lang'], spells)
        misc = [[i, 600] for i in range(15, 0, -1)] + [[3, 500], [99, 500], [7, 0]]
        write(self.dir, 'SpellMisc', ['SpellID', 'SpellIconFileDataID'], misc)

    def generate(self):
        names, spells = self.dir / 'IconDisplayNamesForever.lua', self.dir / 'IconIDsForever.lua'
        with contextlib.redirect_stdout(io.StringIO()):
            self.module.generate(self.dir, '1.0.0.1', True, names, spells)
        return names, spells

    def test_ids_per_icon(self):
        names, spells = self.generate()
        self.assertIn('\n500=gold ring\\000spell 3\\\n', names.read_text(), 'the display names are escaped')
        self.assertEqual(iconpack.read(names)['display'][500], 'gold ring\x00spell 3')
        self.assertIn('\nif not ns.IS_FOREVER then return end\n', spells.read_text())
        ids = iconpack.read(spells)['ids']
        self.assertEqual(ids[500], '3|1', 'named spells, then items')
        self.assertEqual(ids[600], '1,2,3,4,5,6,7,8,9,10,11,12;15|', 'the lowest twelve, then the total')

    def test_default_spells_path_follows_the_output(self):
        names = self.dir / 'IconDisplayNamesRetail.lua'
        with contextlib.redirect_stdout(io.StringIO()):
            self.module.generate(self.dir, '1.0.0.1', False, names)
        text = (self.dir / 'IconIDsRetail.lua').read_text()
        self.assertIn('\nif ns.IS_FOREVER then return end\n', text)
        self.assertIn('ns.IconPacked.ids = "', text)

    def test_default_output_is_the_icons_folder(self):
        (self.dir / 'Data/Icons').mkdir(parents=True)
        subprocess.run([sys.executable, str(SCRIPT), 'forever', '1.0.0.1', str(self.dir)],
                       cwd=self.dir, check=True, stdout=subprocess.DEVNULL)
        self.assertEqual(sorted(p.name for p in (self.dir / 'Data/Icons').iterdir()),
                         ['IconDisplayNamesForever.lua', 'IconIDsForever.lua'])
        self.assertEqual([p.name for p in (self.dir / 'Data').iterdir()], ['Icons'])

    def test_custom_output_name_needs_an_ids_path(self):
        names = self.dir / 'names.lua'
        with contextlib.redirect_stdout(io.StringIO()), self.assertRaises(SystemExit):
            self.module.generate(self.dir, '1.0.0.1', True, names)
        self.assertFalse(names.exists(), 'nothing is written before the clash is found')
        spells = self.dir / 'ids.lua'
        with contextlib.redirect_stdout(io.StringIO()):
            self.module.generate(self.dir, '1.0.0.1', True, names, spells)
        self.assertIn('display', iconpack.read(names))
        self.assertIn('ids', iconpack.read(spells))


if __name__ == '__main__':
    unittest.main()
