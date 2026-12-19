import importlib.util
import contextlib
import io
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location('quests', ROOT / 'scripts' / 'rep-quests.py')
quests = importlib.util.module_from_spec(spec)
spec.loader.exec_module(quests)


class QuestsScriptTest(unittest.TestCase):
    def test_factions_from_lua_reads_the_catalog(self):
        text = (ROOT / 'Features' / 'RepFinder' / 'Data' / 'Factions.lua').read_text(encoding='utf-8')
        factions = quests.factions_from_lua(text)
        self.assertEqual(len(factions), 50)
        self.assertIn((21, 'Booty Bay', None), factions)
        self.assertIn((530, 'Darkspear Trolls', 'Horde'), factions)
        self.assertIn((471, 'Wildhammer Clan', 'Alliance'), factions)
        self.assertIn((2799, 'Theramore Expeditionary Force', 'Alliance'), factions)
        self.assertIn((576, 'Timbermaw Hold', None), factions)

    def test_side_fixes_from_lua(self):
        text = 'side("Horde", { 1, 2 })\nside("both", {3})\nminRep(576, 0, { 9 })\n'
        self.assertEqual(quests.side_fixes_from_lua(text), {1: 'Horde', 2: 'Horde', 3: 'both'})
        commented = "side('Horde', {\n  5, -- 99, 100\n  6,\n})\n-- side(\"both\", { 7 })\n"
        self.assertEqual(quests.side_fixes_from_lua(commented), {5: 'Horde', 6: 'Horde'})
        real = (ROOT / 'Features' / 'RepFinder' / 'Data' / 'QuestFixes.lua').read_text(encoding='utf-8')
        fixes = quests.side_fixes_from_lua(real)
        for qid in (99199, 99200):
            self.assertEqual(fixes[qid], 'Horde')
        for qid in (92646, 92700, 93735, 92551):
            self.assertEqual(fixes[qid], 'both')

    def test_race_and_cap_fixes_from_lua(self):
        text = 'notRaces({ "Tauren", "Orc" }, { 1, 2 })\nmaxRep(2740, 9000, { 3 }) -- x\nside("Horde", { 4 })\n'
        self.assertEqual(quests.race_fixes_from_lua(text), {1: ['Tauren', 'Orc'], 2: ['Tauren', 'Orc']})
        self.assertEqual(quests.max_rep_fixes_from_lua(text), {3: (2740, 9000)})
        real = (ROOT / 'Features' / 'RepFinder' / 'Data' / 'QuestFixes.lua').read_text(encoding='utf-8')
        self.assertEqual(quests.race_fixes_from_lua(real)[96241], ['Tauren'])
        self.assertEqual(quests.max_rep_fixes_from_lua(real)[96602], (2740, 9000))

    def test_fixed_out_applies_race_and_cap(self):
        race, cap = {1: ['Tauren']}, {2: (2740, 9000)}
        tauren, orc = {'race': 'Tauren'}, {'race': 'Orc'}
        self.assertTrue(quests.fixed_out(1, tauren, {}, race, cap))
        self.assertFalse(quests.fixed_out(1, orc, {}, race, cap))
        self.assertTrue(quests.fixed_out(2, orc, {2740: {'standing': 6}}, race, cap))
        self.assertFalse(quests.fixed_out(2, orc, {2740: {'standing': 5}}, race, cap))
        self.assertFalse(quests.fixed_out(2, orc, {}, race, cap))

    def test_standing_reached_negative_cap(self):
        self.assertFalse(quests.standing_reached({'standing': 3}, 0))
        self.assertTrue(quests.standing_reached({'standing': 3}, -3000))
        self.assertFalse(quests.standing_reached({'standing': 2}, -3000))

    def test_standing_reached(self):
        self.assertTrue(quests.standing_reached({'standing': 6}, 9000))
        self.assertFalse(quests.standing_reached({'standing': 5}, 9000))
        self.assertFalse(quests.standing_reached(None, 9000))

    def test_format_row_splits_amount_and_losses(self):
        row = {1: 'Quest', 4: 50, 5: 55, 13: [7], 19: [93, 3000], 26: [[93, 25], [92, -100], [91, 0]]}
        line = quests.format_row(10, row, 93, (11, 'Zone', 12)).split('\t')
        self.assertEqual(line, ['10', 'Quest', '50', '55', '93:3000', '11', 'Zone', '12', '7', '-', '25', '92:-100'])

    def test_losses_are_negative_rewards_to_other_factions(self):
        row = {1: 'Q', 26: [[2779, 75], [2778, 50], [2778, 0], [92, -10]]}
        line = quests.format_row(1, row, 2779, (None, None, None)).split('\t')
        self.assertEqual(line[-2:], ['75', '92:-10'])

    def test_own_amounts_are_summed(self):
        row = {1: 'Q', 26: [[576, 25], [576, -10]]}
        line = quests.format_row(1, row, 576, (None, None, None)).split('\t')
        self.assertEqual(line[-2:], ['15', '-'])

    def test_faction_table_reads_flags_and_nested_tables(self):
        text = (
            'ns.Data.RepFactions = {\n'
            '  { id = 1, name = "One", noQuests = true, notLive = { { 5, 7 }, { 9, 9 } }, note = "a } b" },\n'
            '  { id = 2, name = "Two", side = "Horde" }, -- comment { \n'
            '}\n')
        factions = quests.faction_table(text)
        self.assertEqual([f['id'] for f in factions], [1, 2])
        self.assertTrue(factions[0]['noQuests'])
        self.assertEqual(quests.not_live(factions), {1: [(5, 7), (9, 9)]})
        self.assertEqual(quests.factions_from_lua(text), [(1, 'One', None), (2, 'Two', 'Horde')])

    def test_report_factions_honours_side_and_no_quests(self):
        factions = [{'id': 1, 'name': 'One', 'noQuests': True}, {'id': 2, 'name': 'Two', 'side': 'Horde'},
                    {'id': 3, 'name': 'Three', 'side': 'Alliance'}, {'id': 4, 'name': 'Four'}]
        self.assertEqual(quests.report_factions(factions, 'Horde'), [(1, 'One', True), (2, 'Two', False), (4, 'Four', False)])
        text = (ROOT / 'Features' / 'RepFinder' / 'Data' / 'Factions.lua').read_text(encoding='utf-8')
        listed = {fid: skip for fid, _, skip in quests.report_factions(quests.faction_table(text), 'Alliance')}
        self.assertTrue(listed[2586]); self.assertTrue(listed[2641]); self.assertFalse(listed[576])

    def test_zero_amount_is_neither_gain_nor_loss(self):
        row = {1: 'Q', 26: [[93, 0], [92, 0]]}
        line = quests.format_row(1, row, 93, (None, None, None)).split('\t')
        self.assertEqual(line[-2:], ['0', '-'])

    def test_factions_ignore_field_order_and_whitespace(self):
        text = (
            'ns.Data.RepFactions = {\n'
            '  {icon = "a{b", id=1, name = "One", side = "Horde", rewards = { Honored = { "x" } } },\n'
            '  { rewards = { Friendly = { "y" } }, name="Two",\n    id = 2 },\n'
            '  { id = 3, name = "Three", home = "Z", side = "Alliance" },\n'
            '}\n')
        self.assertEqual(quests.factions_from_lua(text), [(1, 'One', 'Horde'), (2, 'Two', None), (3, 'Three', 'Alliance')])

    def test_list_needs_an_integer_id(self):
        for argv in (['--list'], ['--list', 'x'], ['--list', '1', '2'], ['-h']):
            with self.assertRaises(SystemExit) as ctx:
                quests.parse_args(argv)
            self.assertIn('Usage', str(ctx.exception))
        self.assertEqual(quests.parse_args(['--list', '576']), ('list', 576))
        self.assertEqual(quests.parse_args(['Bob']), ('report', 'Bob'))
        self.assertEqual(quests.parse_args([]), ('report', None))

    def test_list_faction_givers_and_inclusion(self):
        db = FakeDb({
            1: {1: 'A', 2: [[10]], 26: [[93, 25]]},
            2: {1: 'B', 2: {1: [11], 3: [77]}, 26: [[93, -5]]},
            3: {1: 'C', 2: {1: [12]}, 26: [[93, 0]]},
            4: {1: 'D', 2: {1: [13]}, 26: [[92, 9]]},
            5: {1: 'E', 2: {1: [14]}, 26: [[93, 7]]},
        }, {10: {1: 'N', 9: 5}, 11: {1: 'M', 9: 6}})
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            quests.list_faction(db, {5: 'Five'}, 93)
        rows = [r.split('\t') for r in out.getvalue().splitlines()]
        self.assertEqual([r[0] for r in rows], ['1', '2', '5'])
        self.assertEqual(rows[0][5:8], ['10', 'Five', '-'])
        self.assertEqual(rows[1][5:8], ['11', '-', '77'])
        self.assertEqual(rows[1][10], '-5')
        self.assertEqual(rows[2][5:8], ['14', '-', '-'])

    def test_not_live_matches_the_faction_table(self):
        text = (ROOT / 'Features' / 'RepFinder' / 'Data' / 'Factions.lua').read_text(encoding='utf-8')
        starts = list(re.finditer(r'\{ id = (\d+),', text))
        expected = {}
        for i, match in enumerate(starts):
            segment = text[match.start():starts[i + 1].start() if i + 1 < len(starts) else len(text)]
            at = segment.find('notLive = {')
            if at < 0:
                continue
            begin = at + len('notLive = ')
            depth = 0
            for end in range(begin, len(segment)):
                depth += (segment[end] == '{') - (segment[end] == '}')
                if depth == 0:
                    break
            ranges = re.findall(r'\{\s*(\d+)\s*,\s*(\d+)\s*\}', segment[begin + 1:end])
            expected[int(match.group(1))] = [(int(lo), int(hi)) for lo, hi in ranges]
        self.assertEqual(quests.not_live(quests.faction_table(text)), expected)
        self.assertIn(2641, expected)


class FakeDb:
    def __init__(self, quests, npcs):
        self.quests, self.npcs = quests, npcs

    def ids(self, kind):
        return sorted(self.quests)

    def raw(self, key):
        return 'x'

    def field(self, kind, id_, index):
        return self.quests[id_].get(index)

    def row(self, kind, id_):
        if kind == 'Quest':
            return {k: v for k, v in self.quests[id_].items() if k in (1,)}
        return self.npcs.get(id_, {})


if __name__ == '__main__':
    unittest.main()
