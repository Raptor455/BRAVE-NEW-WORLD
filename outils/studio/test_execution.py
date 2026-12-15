"""Isolation des profils, intégrité du comparatif et refus de faux positifs."""
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from execution import comparer, isoler


class StudioTest(unittest.TestCase):
    def setUp(self):
        self.base = Path(self.enterContext(TemporaryDirectory()))

    def test_isolation(self):
        source = {"APPDATA":"perso","BNW_COOP_CLE":"prive","BNW_CONTROLE_40":"1"}
        a = isoler(source,self.base/"a")
        b = isoler(source,self.base/"b")
        for k in ("APPDATA","LOCALAPPDATA","BNW_MESURES","BNW_ARCHIVES_TEST"):
            self.assertNotEqual(a[k],b[k])
            self.assertTrue(Path(a[k]).is_relative_to(self.base/"a"))
        self.assertEqual(source["APPDATA"],"perso")
        self.assertNotIn("BNW_COOP_CLE",a)
        self.assertNotIn("BNW_CONTROLE_40",a)

    def serie(self, nom, zoom=3):
        rep = self.base/nom
        rep.mkdir()
        vues = []
        for lieu in "paris brest europe detail region madrid flandres".split():
            vues.append(dict(nom=lieu,jour=1,date="mars",chef="fra",zoom=zoom,centre=[0,0]))
            (rep/(lieu+".png")).write_bytes(b"\x89PNG\r\n\x1a\n" + bytes(16))
        (rep/"mesures.json").write_text(json.dumps(dict(vues=vues,erreurs=[])),encoding="utf8")
        return rep

    def test_cadrage(self):
        avant = self.serie("avant")
        apres = self.serie("apres")
        comparer(apres,avant)
        self.assertEqual((apres/"vues.html").read_text(encoding="utf8").count("data:image/png"),14)
        with self.assertRaises(ValueError):
            comparer(self.serie("autre",zoom=2),avant)
        self.assertFalse((self.base/"autre/vues.html").exists())
