import pathlib, re, unittest
ROOT = pathlib.Path(__file__).resolve().parents[1]
class Catalog(unittest.TestCase):
    def test_toc(self):
        toc = (ROOT / "SchamanenRP.toc").read_text(encoding="utf-8")
        self.assertIn("## Version: 0.1.0", toc)
        for line in toc.splitlines():
            if line.endswith(".lua"):
                self.assertTrue((ROOT / line.replace(chr(92), "/")).is_file(), line)
    def test_catalog_parity(self):
        sets = []
        for lang in ("deDE", "enUS", "frFR"):
            c = (ROOT / "locales" / lang / "Texts.lua").read_text(encoding="utf-8")
            keys = re.findall(r"^\s*([A-Z][A-Z_0-9]+)\s*=", c, re.M)
            self.assertEqual(len(keys), 57)
            self.assertEqual(len(keys), len(set(keys)))
            sets.append(set(keys))
            racial = (ROOT / "locales" / lang / "Racial.lua").read_text(encoding="utf-8")
            for race in ("DWARF","ORC","TAUREN","TROLL","SKYBORNE"):
                self.assertIn(race + " = {", racial)
        self.assertEqual(sets[0], sets[1])
        self.assertEqual(sets[0], sets[2])
    def test_no_cast_listener(self):
        for p in list((ROOT / "core").rglob("*.lua")) + [ROOT / "SchamanenRP.lua"]:
            self.assertNotIn("UNIT_SPELLCAST_SUCCEEDED", p.read_text(encoding="utf-8"))
if __name__ == "__main__":
    unittest.main()
