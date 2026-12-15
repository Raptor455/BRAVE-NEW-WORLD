"""Essais de l'atelier dans des répertoires jetables, sans appel à Git."""
import hashlib
import io
import json
import sqlite3
from contextlib import closing, redirect_stdout
from pathlib import Path
from tempfile import TemporaryDirectory
from types import SimpleNamespace
import unittest
from unittest.mock import Mock, patch

if __package__:
    from . import atelier
else:
    import atelier


class AtelierIsole(unittest.TestCase):
    def setUp(self):
        bac = Path(self.enterContext(TemporaryDirectory()))
        self.racine = bac / "copie A"
        self.jeu = self.racine / "prototypes/campagne31"
        self.jeu.mkdir(parents=True)
        self.commun = bac / "commun"
        self.enterContext(patch.multiple(
            atelier, ROOT=self.racine, GAME=self.jeu,
            commun=Mock(return_value=self.commun), branche=Mock(return_value="studio/essai"),
            git=Mock(side_effect=self.git_fictif),
        ))
        self.enterContext(redirect_stdout(io.StringIO()))

    def git_fictif(self, *args):
        if args[:2] == ("ls-files", "-z"):
            return "src/regles.part\0"
        return {("rev-parse", "--short", "HEAD"): "abc1234",
                ("status", "--short"): " M src/regles.part"}[args]


class Reservations(AtelierIsole):
    def test_fins_de_ligne_et_binaire(self):
        f = self.racine/"source"
        for prefixe in [b"", b"\0"]:
            f.write_bytes(prefixe+b"abc\r\n")
            a = atelier.empreinte_source(f)
            f.write_bytes(prefixe+b"abc\n")
            self.assertEqual(a == atelier.empreinte_source(f), not prefixe)

    def test_historique_filtre_la_branche_et_la_date(self):
        for i, (jour, br) in enumerate([("01", "a"), ("02","a"), ("02","b")]):
            dossier = self.racine/".bnw-studio/rapports"/str(i)
            dossier.mkdir(parents=True)
            r = dict(date=jour, branche=br, head="abc", resultats=[dict(succes=False, secondes=1.3)])
            (dossier/"rapport.json").write_text(json.dumps(r), encoding="utf8")
        traces = atelier.historique_local("02", "a")
        self.assertEqual(len(traces), 1)
        self.assertIn("0 réussis sur 1", traces[0])

    def sujets(self):
        with atelier.registre() as db:
            return {nom: json.loads(chemins) for nom, _, _, chemins in atelier.actifs(db)}

    def test_chemins_proches_et_doublons(self):
        atelier.reserver("mer", [r".\SRC\Marine", "src/marine/"])
        atelier.reserver("voisin", ["src/marine44", "src/marine.gd"])
        self.assertEqual(self.sujets(), {
            "mer": ["src/marine"], "voisin": ["src/marine.gd", "src/marine44"],
        })

    def test_chemins_invalides_et_nom_invalide(self):
        for nom in ("", ".", "../src", "src/../autre", "/jeu", r"C:\jeu", r"\\hote\jeu",
                    "src/*.part", "src/nom\n"):
            with self.subTest(nom=nom), self.assertRaises(ValueError):
                atelier.reserver("essai", ["src/valide", nom])
        with self.assertRaises(ValueError):
            atelier.reserver("../essai", ["src"])
        self.assertEqual(self.sujets(), {})

    def test_collision_dans_les_deux_sens_et_aucune_reservation_partielle(self):
        atelier.reserver("carte", ["src/carte"])
        with patch.object(atelier, "branche", return_value="autre"):
            for zone in ("src", "SRC/CARTE", r"Src\Carte\dessin.gd"):
                with self.subTest(zone=zone), self.assertRaisesRegex(ValueError, "carte"):
                    atelier.reserver("autre", ["libre", zone])
            with self.assertRaises(ValueError):
                atelier.reserver("carte", ["libre"])
        self.assertEqual(self.sujets(), {"carte": ["src/carte"]})

    def test_verrou_de_charge_libere_meme_sur_erreur(self):
        def autre_processus():
            with closing(sqlite3.connect(self.commun / "charge.sqlite", timeout=0)) as db:
                db.execute("BEGIN IMMEDIATE")

        with self.assertRaises(InterruptedError), atelier.charge():
            with self.assertRaises(sqlite3.OperationalError):
                autre_processus()
            raise InterruptedError()
        autre_processus()

    def test_liberation_reservee_a_la_branche_et_a_la_copie(self):
        atelier.reserver("carte", ["src/carte"])
        req = SimpleNamespace(action="liberer", nom="carte")
        for cle, valeur in (("ROOT", self.racine.parent / "copie B"),
                            ("branche", Mock(return_value="autre"))):
            with self.subTest(cle=cle), patch.object(atelier, cle, valeur), self.assertRaises(ValueError):
                atelier.terminer(req)
        self.assertIn("carte", self.sujets())
        atelier.terminer(req)
        self.assertFalse((self.racine / "STUDIO/passations/carte.md").exists())
        atelier.reserver("suite", ["src/carte"])
        self.assertEqual(self.sujets(), {"suite": ["src/carte"]})

    def test_fiche_et_refus_de_remplacer_une_passation(self):
        champs = dict(fait="Départ testé", reste="Reprise", decision="Conserver le nord",
                      tests="Essai local", limite="Solo", suite="Deux postes")
        req = SimpleNamespace(action="fin", nom="carte", **champs)
        atelier.reserver("carte", ["src/carte"])
        atelier.terminer(req)
        self.assertEqual(self.sujets(), {})
        fiche = self.racine / "STUDIO/passations/carte.md"
        contenu = fiche.read_text(encoding="utf8")
        for attendu in ("studio/essai", "abc1234", "src/carte", " M src/regles.part"):
            self.assertIn(attendu, contenu)
        for titre, valeur in champs.items():
            self.assertIn("## " + titre.capitalize() + "\n" + valeur, contenu)
        atelier.reserver("carte", ["docs"])
        with self.assertRaises(FileExistsError):
            atelier.terminer(req)
        self.assertEqual(fiche.read_text(encoding="utf8"), contenu)
        self.assertEqual(self.sujets(), {"carte": ["docs"]})


class CacheCarte(AtelierIsole):
    def setUp(self):
        super().setUp()
        self.source = self.racine / "src/regles.part"
        self.source.parent.mkdir()
        self.source.write_bytes(b"regles")
        self.monde = self.racine / "monde"
        self.monde.mkdir()
        (self.monde / "index.html").write_bytes(b"jeu")
        manifeste = {"index.html": hashlib.sha256(b"jeu").hexdigest()}
        (self.monde / "empreintes.json").write_text(json.dumps(manifeste), encoding="utf8")
        self.donnees = self.jeu / "donnees"
        (self.donnees / "villes").mkdir(parents=True)
        for nom in ("monde.json", "traces.json", "terroirs.json", "provinces55.json", "foret.png",
                    "arbres.png", "exploration.png", "provinces.png", "fermes.dat", "pieces.png",
                    "villages.png", "passages.png", "villes/1.png", "villes/7.png"):
            (self.donnees / nom).write_bytes(b"{}" if nom.endswith(".json") else nom.encode())
        villes = {"cites": [{"i": 1, "nom": "Paris"}, {"i": 7, "nom": "Rouen"}]}
        (self.donnees / "reperes.json").write_text(json.dumps(villes), encoding="utf8")

    def test_restauration_et_refus_decraser_les_modifications(self):
        atelier.cache(self.monde, "sauver")
        autre = self.racine / "autre jeu"
        autre.mkdir()
        with patch.object(atelier, "GAME", autre):
            atelier.cache(self.monde, "restaurer")
            self.assertEqual(atelier.inventaire(autre / "donnees"), atelier.inventaire(self.donnees))
            plan = autre / "donnees/villes/7.png"
            plan.write_bytes(b"local")
            with self.assertRaises(ValueError):
                atelier.cache(self.monde, "restaurer")
            self.assertEqual(plan.read_bytes(), b"local")

    def test_cache_corrompu_non_extrait(self):
        atelier.cache(self.monde, "sauver")
        instantane, = (self.commun / "cartes").iterdir()
        (instantane / "donnees/foret.png").write_bytes(b"alteration")
        autre = self.racine / "autre jeu"
        autre.mkdir()
        with patch.object(atelier, "GAME", autre), self.assertRaises(ValueError):
            atelier.cache(self.monde, "restaurer")
        self.assertFalse((autre / "donnees").exists())

    def test_monde_modifie_avant_mise_en_cache(self):
        (self.monde / "index.html").write_bytes(b"autre")
        with self.assertRaises(ValueError):
            atelier.cache(self.monde, "sauver")
        self.assertFalse(list(self.commun.glob("cartes/*/index.json")))

    def test_manifeste_ne_peut_pas_pointer_hors_du_monde(self):
        fichier = self.monde / "empreintes.json"
        manifeste = json.loads(fichier.read_text(encoding="utf8"))
        manifeste["../src/regles.part"] = hashlib.sha256(self.source.read_bytes()).hexdigest()
        fichier.write_text(json.dumps(manifeste), encoding="utf8")
        with self.assertRaises(ValueError):
            atelier.cache(self.monde, "sauver")

    def test_export_incomplet(self):
        (self.donnees / "passages.png").unlink()
        with self.assertRaises(ValueError):
            atelier.cache(self.monde, "sauver")
        self.assertFalse(list(self.commun.glob("cartes/*/index.json")))

    def test_un_plan_manquant_parmi_plusieurs(self):
        (self.donnees / "villes/7.png").unlink()
        with self.assertRaises(ValueError):
            atelier.cache(self.monde, "sauver")
        self.assertFalse(list(self.commun.glob("cartes/*/index.json")))

    def test_source_modifiee_cree_une_autre_entree(self):
        atelier.cache(self.monde, "sauver")
        self.source.write_bytes(b"regles modifiees")
        atelier.cache(self.monde, "sauver")
        self.assertEqual(len(list(self.commun.glob("cartes/*/index.json"))), 2)


if __name__ == "__main__":
    unittest.main()
