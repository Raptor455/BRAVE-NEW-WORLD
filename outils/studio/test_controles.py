"""Tests du sélecteur uniquement : aucun lancement du jeu."""
import sys
import unittest

if __package__:
    from .controles import CAMPAGNE, NIVEAUX, OUTILS, RACINE, WEB, plan
else:
    from controles import CAMPAGNE, NIVEAUX, OUTILS, RACINE, WEB, plan


class Selection(unittest.TestCase):
    def test_documentation(self):
        for noms in ([], ["docs/STUDIO.md", "src/LISEZMOI.md"], [CAMPAGNE + "README.md"]):
            for niveau in ("rapide", "lot"):
                self.assertEqual(plan(noms, niveau), [["studio-check"]])

    def test_entrees_invalides(self):
        with self.assertRaises(ValueError):
            plan([], "inconnu")
        for nom in ("", "../index.html", "/docs/texte", r"D:\jeu\a.gd", "x\0y"):
            with self.subTest(nom=nom), self.assertRaises(ValueError):
                plan([nom], "lot")

    def test_rapide_sans_interface(self):
        controles = plan(["src/campagne/160-etablissements.part", OUTILS + "marine.cjs"], "rapide")
        self.assertIn([sys.executable, "outils/assembler.py", "--verifier"], controles)
        self.assertIn(["node", WEB + "communautes.js"], controles)
        self.assertIn(["node", "--check", OUTILS + "marine.cjs"], controles)
        self.assertFalse(any(c[0] == "godot-test" or WEB + "controle.js" in c for c in controles))

    def test_installeur(self):
        controles = plan(["installeur/maj.js", "installeur/main.js", "VERSION.txt"], "lot")
        self.assertIn(["node", "--check", "installeur/main.js"], controles)
        self.assertIn(["node", "--test", "installeur/salon.test.js"], controles)
        self.assertIn(["node", "--test", WEB + "maj.test.js", WEB + "diagnostic.test.js"], controles)
        self.assertFalse(any(c[0] == "godot-test" for c in controles))

    def test_chemins_windows_et_suppression(self):
        controles = plan([r".\prototypes\campagne31\outils\archives-supprime.cjs"], "lot")
        self.assertIn(["node", OUTILS + "valider-archives.cjs"], controles)
        self.assertIn(["godot-test", "essai_bibliotheque61"], controles)
        self.assertNotIn("supprime", repr(controles))

    def test_web_et_pont(self):
        controles = plan(["src/campagne/171-cours-europe.part", "index.html"], "lot")
        self.assertIn(["node", WEB + "controle.js", "seul=cours"], controles)
        self.assertIn(["node", OUTILS + "valider-conseil.cjs", "--diplomatie"], controles)
        self.assertNotIn(["godot-test", "essai_marine"], controles)

    def test_lots_distincts(self):
        for nom, attendu in (
            ("conseil.gd", "cours109"), ("comptes.gd", "comptes110"),
            ("bataille.gd", "tactique91"), ("terrain.gd", "110_masque"),
            ("marine.gd", "marine"), ("depart.gd", "depart79"),
            ("inconnu.gd", "campagne60"),
        ):
            with self.subTest(nom=nom):
                self.assertIn(["godot-test", "essai_" + attendu], plan([CAMPAGNE + nom], "lot"))

    def test_regroupement_deterministe(self):
        chemins = ["bataille.html", "installeur/main.js", OUTILS + "conseil.cjs", CAMPAGNE + "conseil.gd"]
        for niveau in NIVEAUX:
            controles = plan(chemins, niveau)
            self.assertEqual(controles, plan(chemins[::-1] + chemins, niveau))
            self.assertEqual(len(controles), len(set(map(tuple, controles))))
            self.assertEqual(controles[0], ["studio-check"])

    def test_conseil_et_salon(self):
        lot = plan([OUTILS+"couronnes120.cjs",OUTILS+"passerelle.cjs"], "lot")
        for module in ("intendance113","expeditions116","couronnes120","salon119"):
            self.assertIn(["node",OUTILS+"valider-"+module+".cjs"],lot)
        self.assertEqual(lot.count(["godot-test","essai_120"]),1)

    def test_catalogue_complet(self):
        complet = plan([], "complet")
        self.assertIn(["node", WEB + "controle.js"], complet)
        self.assertIn(["node", OUTILS + "valider-reseau.cjs"], complet)
        self.assertIn(["godot-test", "essai_cours109"], complet)
        for c in complet:
            self.assertIn(c[0], ("studio-check", "godot-test", "node", sys.executable))
            fichiers = [OUTILS + c[1] + ".gd"] if c[0] == "godot-test" else c[1:]
            for nom in fichiers:
                if nom.endswith((".gd", ".js", ".cjs", ".py")) and nom != "test_controles.py":
                    self.assertTrue((RACINE / nom).is_file(), nom)

    def test_nom_git_ne_devient_pas_une_commande(self):
        noms = [OUTILS + "essai_faux.gd", "src/campagne/essai && commande.js"]
        self.assertFalse(any("faux" in str(c) or "&&" in str(c) for c in plan(noms, "lot")))


if __name__ == "__main__":
    unittest.main()
