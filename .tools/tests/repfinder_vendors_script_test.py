import importlib.util
import pathlib
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parents[2] / 'scripts' / 'rep_rewards_vendors.py'


def load():
    spec = importlib.util.spec_from_file_location('rep_rewards_vendors_test', SCRIPT)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def sell(item, seen=True, classic=False):
    return {'itemId': item, 'seenInForever': seen, 'classicData': classic}


def vendor(ident, name, side, sells, seen=True):
    return {'id': ident, 'name': name, 'side': side, 'seenInForever': seen, 'sells': sells}


FACTIONS = '''ns.Data.RepFactions = {
    { id = 1, name = "Neutral", icon = "i", home = "h", start = 0 },
    { id = 2, name = "Alliance Only", side = "Alliance", icon = "i", home = "h", start = 0 },
}
'''


class VendorTests(unittest.TestCase):
    def setUp(self):
        self.mod = load()

    def test_sides(self):
        self.assertEqual(self.mod.faction_sides(FACTIONS), {1: None, 2: 'Alliance'})

    def test_vendors_from_foreverdb(self):
        vendors = [
            vendor(10, 'Two', 'both', [sell(100), sell(101)]),
            vendor(11, 'One', 'Horde', [sell(100)]),
            vendor(12, 'Classic', 'both', [sell(100, classic=True)]),
            vendor(13, 'Unseen', 'both', [sell(100)], seen=False),
            vendor(14, 'Item unseen', 'both', [sell(101, seen=False)]),
            vendor(15, 'Ally', 'Alliance', [sell(200)]),
            vendor(16, 'Horde for ally', 'Horde', [sell(200), sell(201)]),
        ]
        catalog = {1: {100, 101}, 2: {200, 201}}
        found = self.mod.reward_vendors(vendors, catalog, {1: None, 2: 'Alliance'}, {})
        self.assertEqual(found[1], [{'npc': 10, 'name': 'Two', 'side': None, 'source': self.mod.FOREVERDB_NPC + '10'},
                                    {'npc': 11, 'name': 'One', 'side': 'Horde', 'source': self.mod.FOREVERDB_NPC + '11'}])
        self.assertEqual([v['npc'] for v in found[2]], [15], 'a side faction keeps its side and both-side vendors')

    def test_manual_entries_win(self):
        manual = {3: [{'npc': 30, 'name': 'Manual', 'side': None, 'source': 'https://example.org/x'}]}
        found = self.mod.reward_vendors([], {3: {1}}, {3: None}, manual)
        self.assertEqual(found[3][0]['npc'], 30)
        seen = [vendor(31, 'Seen', 'both', [sell(1)])]
        found = self.mod.reward_vendors(seen, {3: {1}, 4: {1}}, {3: None, 4: None}, manual)
        self.assertEqual([v['npc'] for v in found[3]], [30], 'a manual list wins over ForeverDB vendors')
        self.assertIsNot(found[3][0], manual[3][0], 'the manual entry is copied')
        self.assertEqual([v['npc'] for v in found[4]], [31], 'a faction without a manual list keeps ForeverDB vendors')
        self.assertNotIn(5, self.mod.reward_vendors(seen, {5: {2}}, {5: None}, manual), 'no vendor, no manual list: no row')

    def test_battleground_supply_officers_are_manual(self):
        for faction, side in ((729, 'Horde'), (730, 'Alliance')):
            self.assertEqual({e['side'] for e in self.mod.MANUAL_VENDORS[faction]}, {side})
        self.assertEqual([e['npc'] for e in self.mod.MANUAL_VENDORS[730]], [13217, 13216])
        self.assertEqual([e['npc'] for e in self.mod.MANUAL_VENDORS[729]], [13219, 13218])

    def test_render(self):
        text = self.mod.render({2: [{'npc': 15, 'name': "Al'ly", 'side': 'Alliance', 'source': 'x'}], 1: [{'npc': 10, 'name': 'Two', 'side': None, 'source': 'x'}]})
        self.assertIn('ns.Data.RepRewardVendors = {', text)
        self.assertLess(text.index('[1] = {'), text.index('[2] = {'))
        self.assertIn('{ npc = 15, name = "Al\'ly", side = "Alliance" },', text)
        self.assertIn('{ npc = 10, name = "Two" },', text)
        with self.assertRaises(ValueError):
            self.mod.render({1: [{'npc': 1, 'name': 'bad"quote', 'side': None, 'source': 'x'}]})
        with self.assertRaises(ValueError):
            self.mod.render({1: [{'npc': 1, 'name': 'x', 'side': 'Neutral', 'source': 'x'}]})

    def test_doc_rows(self):
        rows = self.mod.doc_rows({1: [{'npc': 10, 'name': 'Two', 'side': None, 'source': 'https://a'}]})
        self.assertEqual(rows, ['| 1 | 10 | Two | both | https://a |'])

    def test_manual_list_is_sourced(self):
        for faction, entries in self.mod.MANUAL_VENDORS.items():
            for entry in entries:
                self.assertTrue(entry['source'].startswith('https://'), entry)
                self.assertIn(entry['side'], (None, 'Alliance', 'Horde'))


if __name__ == '__main__':
    unittest.main()
