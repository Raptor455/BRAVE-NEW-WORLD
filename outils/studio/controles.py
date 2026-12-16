"""Sélection des contrôles BNW, sans exécution, Git ni dépendance externe.

Les chemins viennent de Git (un nom relatif par entrée, les deux noms d'un
renommage). L'appelant fournit un bac hors ligne et un profil vierge par
scénario. Seules les deux commandes symboliques sont résolues par Studio.
"""
import re
import sys
from pathlib import Path, PurePosixPath

RACINE = Path(__file__).resolve().parents[2]
CAMPAGNE = "prototypes/campagne31/"
OUTILS = CAMPAGNE + "outils/"
WEB = "outils/controle/"
NIVEAUX = ("rapide", "lot", "complet")

# Motifs sur les noms des sources, contrôles web, validateurs Node du pont,
# puis scénarios Godot. Une source peut concerner plusieurs lignes.
# Ne prévoir ici que des parcours autonomes, sans installation ni témoin
# externe. Le nom d'un fichier reçu de Git ne désigne jamais un test à lancer.
LOTS = (
    ("europe240|atlas240", "", "europe240", "240"),
    ("essai_240", "", "", "240"),
    ("ligne230|fronts230", "", "fronts230", "230"),
    ("essai_230", "", "", "230"),
    ("fronts220", "", "fronts220", "220"),
    ("essai_220", "", "", "220"),
    ("royaume210", "", "royaume210", "210"),
    ("essai_210", "", "", "210"),
    ("missions200\\.cjs", "", "missions200", "200"),
    ("missions200\\.gd|essai_200", "", "", "200"),
    ("controle190", "", "controle190", "190"),
    ("places190|essai_190", "", "", "190"),
    ("pilote180|lieux180|bourgs180|essai_180", "", "", "180"),
    ("carrieres170|essai_170|commandement150", "", "carrieres170", "170"),
    ("volet160|carte160|essai_160", "", "", "160"),
    ("commandement150|essai_150", "", "commandement150", "150"),
    ("strategie130|essai_130|couronnes\\.gd", "", "strategie130", "130"),
    ("intendance113|couronnes120", "", "intendance113", "120"),
    ("expeditions116|couronnes120", "", "expeditions116", "120"),
    ("couronnes120|couronnes\\.gd|essai_120", "", "couronnes120", "120"),
    ("salon119|passerelle|synchro", "", "salon119", ""),
    ("archive|sauvegarde|reprise|session|bibliotheque", "1607", "archives", "bibliotheque61"),
    ("depart|peuples|identite|capitaine", "1607", "depart79", "depart79"),
    ("quebec|hiver|guide", "quebec", "guide79", "hiver100"),
    ("colon|communaut|etablissement|exploration|nations|amerindien|juridiction", "colonie nations", "guide79", "monde100"),
    ("conseil|gouvernement|intendance|greniers|vivres|crises", "gouvernement", "conseil", "conseil"),
    ("diplomatie|cours|chancellerie|traites|ambassade|conseil", "cours", "diplomatie", "cours109"),
    ("marches|bourse|commerce|economie|compte|finances|fiscal|impot", "marches", "comptes110", "comptes110"),
    ("registre|carriere|compagnie|mandats", "1607", "registres", "campagne60"),
    ("depeches|agenda", "1607", "registres", "depeches62"),
    ("but[s]?|fin1713|equilibre", "fin", "buts", ""),
    ("bataill|siege|tactique|combat|formation|plaine|melee|ordres91", "bataille", "batailles ordres91", "tactique91"),
    ("siege", "bataille", "siege", ""),
    ("marine|naval|navigat|flotte|escad|escale|voiles|vigie|galion|amiraute|rencontre", "naval", "marine", "marine"),
    ("haute.mer|littoral|cotes|hauturiere", "monde", "haute-mer cotes", "haute_mer"),
    ("escadre|escale|vigie|rencontre", "naval", "rencontre", "escadres vigie94"),
    ("atlantique|convoi|affret", "atlantique", "guide79", "monde100"),
    ("armees?|regiment|atelier|generaux|levee|effectif|colonne", "1607", "armees", "armees"),
    ("deplacement|itineraire|allure|marche(?!s)|route|logistique|fatigue", "rythme", "itineraires allures", "campagne60"),
    ("carte|terrain|relief|provinces|geographie|paysage|cartograph|atlas|projection|vision|camera|echelle|villes", "projection paysages", "cotes", "110_masque"),
    ("reseau|synchro|couronnes|passerelle|coop|multijoueur|salon|deux.monde", "1607", "reseau couronnes79 puissances", ""),
    ("livre|revue|aide", "1607", "", "livre63"),
    ("campagne|simulation|liaison|etat.major|calendrier|controle|gravures|project|monde|110_masque", "1607", "base", "campagne60"),
)

# Scénarios de règles utilisables sans lancer de navigateur.
REGLES = (
    ("colon|communaut|etablissement|quebec|atlantique|exploration|juridiction", "communautes"),
    ("atlantique|convoi|affret", "atlantique"),
    ("juridiction|nations|amerindien", "juridictions"),
    ("exploration|decouverte|vision", "exploration"),
    ("atelier|regiment|armees", "atelier1607"),
    ("couleur|rendu|uniforme", "couleurs1607"),
)

# Les options font partie de l'identité du test. Le contrôle historique du
# duo à deux généraux est remplacé par le scénario couronnes79 à trois chefs.
OPTIONS = {
    "base": ("valider.cjs",),
    "diplomatie": ("valider-conseil.cjs", "--diplomatie"),
    "rencontre": ("valider-marine.cjs", "--rencontre"),
    "puissances": ("valider-synchro.cjs", "--puissances"),
}


def _chemin(nom: str) -> str:
    if not isinstance(nom, str) or not nom or "\0" in nom:
        raise ValueError("Nom Git invalide")
    chemin = PurePosixPath(nom.replace("\\", "/"))
    if not chemin.parts or chemin.is_absolute() or ".." in chemin.parts or ":" in chemin.parts[0]:
        raise ValueError("Chemin Git relatif attendu")
    return chemin.as_posix()


def plan(fichiers: list[str], niveau: str) -> list[list[str]]:
    """Renvoie une suite stable d'argv à exécuter depuis la racine du dépôt.

    rapide vérifie les sources et règles locales, lot ajoute les tests des
    domaines touchés, complet couvre le catalogue même si Git est propre.
    """
    if niveau not in NIVEAUX:
        raise ValueError("Niveau attendu : rapide, lot ou complet")
    if isinstance(fichiers, str):
        raise TypeError("Liste de chemins attendue")
    noms = sorted({_chemin(nom) for nom in fichiers})
    complet = niveau == "complet"
    commandes = {("studio-check",): None}

    def ajouter(*args):
        commandes[args] = None

    web = godot = installeur = studio = complet
    sujets_web, sujets_godot = set(), set()
    syntaxes = set()
    for nom in noms:
        n = nom.casefold()
        if n.startswith("docs/") or n.endswith((".md", ".rst")) or n in ("licence", "license", CAMPAGNE + "jouer.txt"):
            continue
        # Une suppression sélectionne le lot, sans essayer de lire le fichier
        # disparu. Les chemins de Git ne sont passés qu'aux analyseurs statiques.
        fichier = RACINE / nom
        if (n.endswith((".js", ".cjs", ".mjs", ".py")) and not nom.startswith("-")
                and fichier.is_file() and fichier.resolve().is_relative_to(RACINE)):
            syntaxes.add(nom)
        if n.startswith("outils/studio/"):
            studio = True
            continue
        if (n.startswith(("installeur/", ".github/workflows/installeur", ".github/workflows/essai-windows"))
                or n in ("version.txt", WEB + "maj.test.js", WEB + "diagnostic.test.js",
                         WEB + "windows.js", WEB + "distribution.py", OUTILS + "portable.py",
                         OUTILS + "versions.py", OUTILS + "valider-versions.py")):
            installeur = True
            continue
        if n.startswith("prototypes/"):
            godot = True
            sujets_godot.add(n.removeprefix(CAMPAGNE))
            continue
        # Le moteur web sert aussi de référence pour les règles de campagne.
        web = True
        sujet = n.removeprefix("src/campagne/").removeprefix(WEB)
        sujets_web.add(sujet)
        if n.startswith(("src/", "carte/")) or n in ("index.html", "bataille.html", "naval.html", "outils/hors-ligne.py"):
            sujets_godot.add(sujet)
        if n.startswith(".github/"):
            studio = godot = installeur = True

    if web:
        ajouter(sys.executable, "outils/assembler.py", "--verifier")
    if installeur:
        syntaxes.add("installeur/main.js")
    if godot:
        syntaxes.add(OUTILS + "simulation.cjs")
    for nom in sorted(syntaxes):
        if nom.lower().endswith(".py"):
            ajouter(sys.executable, "-m", "py_compile", nom)
        else:
            ajouter("node", "--check", nom)
    if studio:
        ajouter(sys.executable, "-B", "-m", "unittest", "discover", "-s", "outils/studio")
    if installeur:
        ajouter("node", "--test", WEB + "maj.test.js", WEB + "diagnostic.test.js")
        ajouter("node", "--test", "installeur/salon.test.js")

    def touche(motif, sujets):
        return complet or any(re.search(motif, nom) for nom in sujets)

    for motif, test in REGLES:
        if touche(motif, sujets_web):
            ajouter("node", WEB + test + ".js")

    if niveau != "rapide":
        parcours, validateurs, scenes = set(), set(), set()
        for motif, navigateur, node, gd in LOTS:
            if touche(motif, sujets_web):
                parcours.update(navigateur.split())
            if touche(motif, sujets_godot):
                validateurs.update(node.split())
                scenes.update(gd.split())
        if complet:
            ajouter("node", WEB + "controle.js")
            parcours.difference_update(("1607", "colonie", "nations", "monde", "bataille", "naval"))
            parcours.update(("camera", "continuite", "passages", "echelles", "paris", "milan"))
            validateurs.add("equilibre105")
        elif web and (not parcours or "index.html" in sujets_web):
            parcours.add("1607")
        if godot and not (validateurs or scenes):
            validateurs.add("base")
            scenes.add("campagne60")
        for nom in sorted(parcours):
            ajouter("node", WEB + "controle.js", "seul=" + nom)
        for nom in sorted(validateurs):
            script, *options = OPTIONS.get(nom, ("valider-" + nom + ".cjs",))
            ajouter("node", OUTILS + script, *options)
        for nom in sorted(scenes):
            ajouter("godot-test", "essai_" + nom)
    return [list(args) for args in commandes]
