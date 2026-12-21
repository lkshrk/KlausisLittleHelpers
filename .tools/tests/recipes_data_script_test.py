import contextlib
import csv
import importlib.util
import io
import json
import pathlib
import tempfile
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parents[2] / 'scripts' / 'recipes-data.py'
TAILORING = 197


def load():
    spec = importlib.util.spec_from_file_location('recipes_data', SCRIPT)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def write(folder, table, rows, columns):
    with open(folder / ('%s.csv' % table), 'w', newline='', encoding='utf-8') as handle:
        out = csv.DictWriter(handle, fieldnames=columns)
        out.writeheader()
        for row in rows:
            out.writerow({c: row.get(c, 0) for c in columns})


def tables(folder, spells, sparse):
    write(folder, 'SkillLineAbility', [{'SkillLine': TAILORING, 'Spell': s} for s in spells], ['SkillLine', 'Spell'])
    write(folder, 'SpellEffect', [{'SpellID': s, 'EffectIndex': 0, 'Effect': 24, 'EffectItemType': item, 'DifficultyID': 0,
                                   'EffectBasePointsF': 1, 'EffectTriggerSpell': 0} for s, item in spells.items()],
          ['SpellID', 'EffectIndex', 'Effect', 'EffectItemType', 'DifficultyID', 'EffectBasePointsF', 'EffectTriggerSpell'])
    reagent_columns = ['SpellID'] + ['Reagent_%d' % i for i in range(8)] + ['ReagentCount_%d' % i for i in range(8)]
    write(folder, 'SpellReagents', [{'SpellID': s, 'Reagent_0': 2589, 'ReagentCount_0': 2} for s in spells], reagent_columns)
    write(folder, 'SpellName', [{'ID': s, 'Name_lang': 'Recipe %d' % s} for s in spells], ['ID', 'Name_lang'])
    write(folder, 'SpellCooldowns', [], ['SpellID', 'RecoveryTime', 'CategoryRecoveryTime'])
    write(folder, 'SpellCategories', [], ['SpellID', 'DifficultyID', 'Category'])
    write(folder, 'ItemEffect', [], ['ID', 'SpellID', 'TriggerType'])
    write(folder, 'ItemXItemEffect', [], ['ItemEffectID', 'ItemID'])
    write(folder, 'ItemSparse', [{'ID': item, 'OverallQualityID': 2, 'Bonding': bonding} for item, bonding in sparse.items()],
          ['ID', 'OverallQualityID', 'Bonding'])


class RecipesDataTest(unittest.TestCase):
    def setUp(self):
        self.module = load()
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.csv = pathlib.Path(self.tmp.name) / 'csv'
        self.items = pathlib.Path(self.tmp.name) / 'items-detail'
        self.csv.mkdir()
        self.items.mkdir()
        tables(self.csv, {1: 101, 2: 102, 3: 103, 4: 104, 5: 105, 7: 107}, {101: 1, 102: 2, 107: 4, 2589: 0})
        for item, bonding in ((103, 'Binds when picked up'), (104, 'Binds when equipped'), (106, 'Quest Item')):
            (self.items / ('%d.json' % item)).write_text(json.dumps({'data': {'id': item, 'bonding': bonding}}))
        (self.items / 'missing.json').write_text(json.dumps({'missing': [999]}))

    def rows(self, items=None):
        bonding, _ = self.module.foreverdb_bonding(items)
        return {row[0]: row for row in self.module.recipes(self.csv, bonding)}

    def test_bonding_from_the_client_then_foreverdb(self):
        rows = self.rows(self.items)
        self.assertEqual([rows[s][10] for s in (1, 2, 3, 4, 5, 7)], [True, False, True, False, None, True], 'a quest item cannot be sold either')
        lua = self.module.render('1.0.0.1', list(rows.values()))
        self.assertIn('{ 1, 197, 101, 1, "Recipe 1", { 2589, 2 }, q = 2, bop = true }', lua)
        self.assertIn('{ 2, 197, 102, 1, "Recipe 2", { 2589, 2 }, q = 2 }', lua)
        self.assertIn('{ 3, 197, 103, 1, "Recipe 3", { 2589, 2 }, bop = true }', lua, 'ForeverDB fills an item the client lacks')
        self.assertIn('{ 5, 197, 105, 1, "Recipe 5", { 2589, 2 } }', lua, 'unknown binding: not marked')
        bonding, _ = self.module.foreverdb_bonding(self.items)
        self.assertEqual((bonding[103], bonding[104], bonding[106]), (True, False, True), 'a ForeverDB quest item cannot be sold either')

    def test_without_foreverdb_only_the_client_decides(self):
        rows = self.rows()
        self.assertEqual([rows[s][10] for s in (1, 2, 3, 4, 5, 7)], [True, False, None, None, None, True])

    def test_the_client_wins_over_foreverdb(self):
        (self.items / '101.json').write_text(json.dumps({'data': {'id': 101, 'bonding': 'Binds when equipped'}}))
        self.assertEqual(self.rows(self.items)[1][10], True)

    def test_unknown_lists_the_items_left_to_fetch(self):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.assertEqual(self.module.main(['recipes-data.py', '--unknown', '1.0.0.1', str(self.csv), '--items', str(self.items)]), 0)
        self.assertEqual(out.getvalue(), '105\n')
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.module.main(['recipes-data.py', '--unknown', '1.0.0.1', str(self.csv)])
        self.assertEqual(out.getvalue(), '103\n104\n105\n')

    def test_a_record_foreverdb_does_not_have_is_not_asked_again(self):
        tables(self.csv, {1: 101, 6: 999}, {101: 1, 2589: 0})
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.module.main(['recipes-data.py', '--unknown', '1.0.0.1', str(self.csv), '--items', str(self.items)])
        self.assertEqual(out.getvalue(), '')

    def test_bound_materials(self):
        tables(self.csv, {1: 101, 2: 102}, {101: 2, 102: 2, 2589: 1})
        lua = self.module.render('1.0.0.1', self.module.recipes(self.csv, {}), {2589})
        self.assertIn('    bound = {\n        [2589] = true,\n    },', lua, 'a material that binds on pickup has no price')
        self.assertLess(lua.index('bound = {'), lua.index('list = {'))
        rows = self.module.recipes(self.csv, {})
        self.assertEqual(self.module.materials(rows), {2589})
        self.assertEqual(self.module.binding(self.csv, {})[2589], True)

    def test_unknown_lists_materials_without_a_binding(self):
        tables(self.csv, {1: 101}, {101: 2})
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.module.main(['recipes-data.py', '--unknown', '1.0.0.1', str(self.csv)])
        self.assertEqual(out.getvalue(), '2589\n', 'a material the client lacks is fetched too')

    def test_usage(self):
        with self.assertRaises(SystemExit):
            self.module.main(['recipes-data.py'])
        with self.assertRaises(SystemExit):
            self.module.main(['recipes-data.py', '1.0.0.1', str(self.csv), '--items'])


if __name__ == '__main__':
    unittest.main()
