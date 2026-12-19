import importlib
import os
import pathlib
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2] / 'scripts'))
wago = importlib.import_module('klhdata.wago')

CSV = b"ID,Name\n1,a\n2,b\n"


class Fake:
    def __init__(self, *answers):
        self.answers = list(answers)
        self.urls = []

    def __call__(self, url):
        self.urls.append(url)
        return self.answers.pop(0)


class WagoTest(unittest.TestCase):
    def setUp(self):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        old = os.environ.get("XDG_CACHE_HOME")
        os.environ["XDG_CACHE_HOME"] = d.name
        self.addCleanup(lambda: os.environ.pop("XDG_CACHE_HOME") if old is None
                        else os.environ.__setitem__("XDG_CACHE_HOME", old))
        self.root = pathlib.Path(d.name)
        self.sleeps = []
        wago.reset()
        self.now = 100.0

    def sleep(self, n):
        self.sleeps.append(n)
        self.now += n

    def clock(self):
        return self.now

    def test_valid_table_is_cached(self):
        fake = Fake((200, CSV))
        path = wago.table("1.2.3", "Spell", fetch=fake, sleep=self.sleep, clock=self.clock)
        self.assertEqual(path, self.root / "klh" / "wago" / "1.2.3" / "Spell.csv")
        self.assertEqual(path.read_bytes(), CSV)
        self.assertEqual(fake.urls, ["https://wago.tools/db2/Spell/csv?build=1.2.3"])
        self.assertEqual(list(path.parent.glob("*.part")), [])

    def test_rate_limit_body_retried_after_20(self):
        fake = Fake((200, b"error code: 1015"), (200, CSV))
        path = wago.table("1", "Spell", fetch=fake, sleep=self.sleep, clock=self.clock)
        self.assertTrue(path.exists())
        self.assertIn(20, self.sleeps)

    def test_status_429_retried(self):
        fake = Fake((429, b"slow"), (200, CSV))
        wago.table("1", "Spell", fetch=fake, sleep=self.sleep, clock=self.clock)
        self.assertIn(20, self.sleeps)

    def test_three_rate_limits_raise_and_leave_no_file(self):
        fake = Fake(*[(200, b"error code: 1015")] * 3)
        with self.assertRaises(wago.RateLimited):
            wago.table("1", "Spell", fetch=fake, sleep=self.sleep, clock=self.clock)
        self.assertFalse((self.root / "klh" / "wago" / "1" / "Spell.csv").exists())
        self.assertEqual(len(fake.urls), 3)
        self.assertEqual(self.sleeps, [20, 20])

    def test_gap_is_remainder(self):
        fake = Fake((200, CSV), (200, CSV))
        wago.table("1", "A", fetch=fake, sleep=self.sleep, clock=self.clock)
        self.assertEqual(self.sleeps, [])
        self.now += 0.1
        wago.table("1", "B", fetch=fake, sleep=self.sleep, clock=self.clock)
        self.assertEqual(len(self.sleeps), 1)
        self.assertAlmostEqual(self.sleeps[0], 0.4)

    def test_server_errors_retried(self):
        for code in (500, 503):
            wago.reset()
            self.sleeps.clear()
            wago.table("1", "S", fetch=Fake((code, b"x"), (200, CSV)),
                       sleep=self.sleep, clock=self.clock)
            self.assertEqual(self.sleeps, [20])

    def test_other_status_runtime_error(self):
        with self.assertRaises(RuntimeError):
            wago.table("1", "S", fetch=Fake((418, b"x")), sleep=self.sleep, clock=self.clock)

    def test_casc_empty_none_and_garbage_rejected(self):
        self.assertIsNone(wago.casc(6, fetch=Fake((200, b"")), sleep=self.sleep, clock=self.clock))
        with self.assertRaises(ValueError):
            wago.casc(6, fetch=Fake((200, b"<html>")), sleep=self.sleep, clock=self.clock)
        self.assertFalse((self.root / "klh" / "wago" / "casc" / "6.bin").exists())

    def test_invalid_csv_not_cached(self):
        for body in (b"", b"<html>nope</html>"):
            with self.assertRaises(ValueError):
                wago.table("1", "Spell", fetch=Fake((200, body)), sleep=self.sleep, clock=self.clock)
        self.assertFalse((self.root / "klh" / "wago" / "1" / "Spell.csv").exists())

    def test_404_is_file_not_found(self):
        with self.assertRaises(FileNotFoundError):
            wago.table("1", "Spell", fetch=Fake((404, b"no")), sleep=self.sleep, clock=self.clock)

    def test_404_marks_the_table_missing_and_drops_a_stale_copy(self):
        folder = self.root / "klh" / "wago" / "1"
        wago.table("1", "Spell", fetch=Fake((200, CSV)), sleep=self.sleep, clock=self.clock)
        with self.assertRaises(FileNotFoundError):
            wago.table("1", "Spell", fetch=Fake((404, b"no")), sleep=self.sleep, clock=self.clock)
        self.assertFalse((folder / "Spell.csv").exists())
        self.assertTrue(wago.missing_mark("1", "Spell").is_file())
        wago.table("1", "Spell", fetch=Fake((200, CSV)), sleep=self.sleep, clock=self.clock)
        self.assertFalse(wago.missing_mark("1", "Spell").exists())

    def test_400_file_unavailable_is_file_not_found(self):
        with self.assertRaises(FileNotFoundError):
            wago.casc(5, fetch=Fake((400, b'{"error":"File unavailable"}')),
                      sleep=self.sleep, clock=self.clock)
        with self.assertRaises(RuntimeError):
            wago.casc(5, fetch=Fake((400, b"bad")), sleep=self.sleep, clock=self.clock)

    def test_tables_returns_folder(self):
        fake = Fake((200, CSV), (200, CSV))
        folder = wago.tables("9", ["A", "B"], fetch=fake, sleep=self.sleep, clock=self.clock)
        self.assertEqual(sorted(p.name for p in folder.iterdir()), ["A.csv", "B.csv"])

    def test_casc_zero_body_returns_none(self):
        got = wago.casc(5, fetch=Fake((200, b"\x00" * 3916)), sleep=self.sleep, clock=self.clock)
        self.assertIsNone(got)
        self.assertFalse((self.root / "klh" / "wago" / "casc" / "5.bin").exists())

    def test_casc_blp_cached(self):
        body = b"BLP2" + b"\x01" * 50
        fake = Fake((200, body))
        got = wago.casc(7, fetch=fake, sleep=self.sleep, clock=self.clock)
        self.assertEqual(got.read_bytes(), body)
        self.assertEqual(fake.urls, ["https://wago.tools/api/casc/7?download"])


if __name__ == "__main__":
    unittest.main()
