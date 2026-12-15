"""Construire un carnet local à partir des captures réelles des parcours contrôlés."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import struct
import zipfile


def lire(chemin):
    return json.loads(chemin.read_bytes())


def creer(avant, mesures, edition, archive, sortie):
    outils = Path(__file__).parent
    images, traces = sortie / "images", sortie / "mesures"
    images.mkdir(parents=True, exist_ok=True)
    traces.mkdir(parents=True, exist_ok=True)

    def copier(source, nom):
        with source.open("rb") as f:
            entete = f.read(24)
        if entete[:8] != b"\x89PNG\r\n\x1a\n" or struct.unpack(">II", entete[16:24]) != (1600, 900):
            raise ValueError(f"Capture inattendue {source}")
        shutil.copyfile(source, images / (nom + ".png"))

    for z in ("0.38", "3", "64"):
        copier(avant / f"avant-{z}.png", "web-" + z)
        copier(avant / f"godot-{z}.png", "v31-" + z)
        copier(mesures / "portable" / f"godot-{z}.png", "godot-" + z)

    groupes = {}

    def photo(groupe, nom, date, titre, texte, action):
        dest = nom.replace("/", "-")
        origine = mesures
        if "/" not in nom and (mesures / "archive-ouverte" / (nom + ".png")).is_file():
            origine /= "archive-ouverte"
        if nom.startswith("synchro/duo-"):
            nom = nom.replace("synchro/", "archive-coop/")
        copier(origine / (nom + ".png"), dest)
        groupes.setdefault(groupe, []).append((dest, date, titre, texte, action))

    debut = "1er mars 1607"
    photo("Carte", "atlas", debut, "L’Atlantique",
          "Le cadre doré de la loupe suit votre choix. Le secteur européen délimite les ordres possibles. Les régions inexplorées au début de campagne sont hachurées.",
          "J ouvre l’atlas. Cliquez puis zoomez.")
    photo("Carte", "atlas-rouen", debut, "Retrouver Rouen",
          "Le repère s’accroche à la ville proche. Le retour vers la campagne déplace la vue en conservant vos ordres.",
          "Entrée recentre la carte.")
    photo("Carte", "distance", debut, "Mesurer",
          "La distance Paris–Rouen est de 116,6 km en ligne droite, contre environ 119,9 km par la route du jeu. Les deux calculs utilisent les kilomètres de la campagne.",
          "D puis deux clics sur la carte.")
    photo("Carte", "province", debut, "Lire une province",
          "La capitale reste sélectionnable depuis la vue politique. Sa fiche permet de passer directement à la ville.",
          "A puis clic gauche sur Paris.")
    photo("Carte", "trouver", debut, "Chercher par nom",
          "Taper les premières lettres sans les accents retrouve Orléans. La ville peut être examinée sans envoyer le général.",
          "Ctrl + F puis Entrée.")
    photo("Marche", "allure", debut, "Choisir l’allure",
          "Sully peut gagner 25 % de vitesse en marche forcée. L’usure augmente de 50 % et la fatigue monte plus vite. L’allure s’applique jusqu’au prochain changement.",
          "I ouvre la fiche de l’armée.")
    photo("Marche", "detour", debut, "Passer par Amiens",
          "Le détour par Amiens porte le trajet à 220,8 km. Comparez les jours de vivres restants. La marche directe amène les 6 548 hommes à Rouen le 11 mars.",
          "Clic droit sur Rouen, Tab, Entrée.")
    photo("Marche", "fatigue", "19 mars 1607", "Après la marche",
          "Sur le trajet via Amiens, la fatigue atteint 72 au jour 18. Le ralentissement de 15 % décale l’arrivée d’environ 3 h 47. La position finale et l’heure simulée correspondent au calcul indépendant dans le jeu Web.",
          "H permet une halte en chemin.")
    photo("Marche", "camp", "6 mars 1607 · En campagne", "Choisir une halte",
          "Après quatre jours de marche forcée, Sully s’est arrêté. Un jour plus tard, le camp est prêt et la fatigue a baissé de quinze points.",
          "H puis I, Établir un camp.")
    photo("Armées", "armees/atelier", debut, "Créer un régiment",
          "Choisissez un modèle, le corps et le lieu de recrutement. Une levée à Paris peut renforcer Sully, une autre à Rouen créer un général.",
          "T ouvre l’atelier.")
    photo("Armées", "armees/enseigne", debut, "Dessiner une enseigne",
          "Le créateur permet de choisir une livrée et un drapeau pour retrouver plus facilement son régiment.",
          "T puis l’onglet de l’enseigne.")
    photo("Armées", "armees/trois-marches", "16 mars 1607 · ×1,3", "Trois marches",
          "Après les levées, trois commandements ont reçu des ordres distincts. Le général sélectionné est conservé pendant le déplacement de la caméra.",
          "Cliquez sur un fanion puis appuyez sur F.")
    photo("Armées", "armees/colonne", "16 mars 1607 · ×52", "Auprès de la colonne",
          "À grande échelle, les hommes apparaissent le long de la route. La pause ramène la colonne à sa dernière position confirmée.",
          "Molette puis Espace.")
    photo("Armées", "armees/service", debut, "Recruter une compagnie",
          "Un engagement de 30 ou de 90 jours mobilise des fonds. La proximité avec le général influe sur la rémunération à la quinzaine.",
          "C ouvre les contrats.")
    photo("Conseil", "conseil/web-conseil-marches", debut + " · Web", "Marché de référence",
          "La comparaison part de la France à la même date. Le trésor initial est de 700 or. Le moteur de campagne applique les décisions dans les deux versions.",
          "Jeu Web d’origine.")
    photo("Conseil", "conseil/conseil-marches", debut + " · Godot", "Moulins de Paris",
          "L’acte coûte 60 or. La projection de production passe de 3,3 à 5,1 lots, le stock de 8,7 à 10,5 et le prix de 1,99 à 1,75. Le joueur peut comparer avant de signer.",
          "G puis Marchés.")
    photo("Conseil", "conseil/conseil-crise-test", "1er mai 1607 · Situation provoquée", "Guerre civile",
          "Pour tester les décisions exceptionnelles, une crise et une régence ont été provoquées sur une copie dédiée. Ces événements ne sont pas garantis au cours d’une partie ordinaire.",
          "Essai contrôlé du Conseil.")
    photo("Conseil", "conseil/conseil-accord-test", "1er mai 1607 · Situation provoquée", "Sortie de crise",
          "Les décisions prises sur la copie de contrôle remontent la stabilité de 0 à 24. Le trésor passe de 650 à 520 or.",
          "Comparer la stabilité et le trésor.")
    photo("Conseil", "conseil/conseil-confirmation", debut, "Prévoir une intervention",
          "Après un accord commercial avec le Portugal, la déclaration de guerre engage également l’Espagne. La réputation de la France descend de 50 à 35 dans ce parcours.",
          "G, Cours d’Europe, Alliances et conflits.")
    photo("Conseil", "conseil/conseil-paix", debut, "Offrir une indemnité",
          "Offrir 100 or fait passer l’avis de la cour de −5 à +2. La paix est acceptée, le trésor passe de 700 à 600 or. Les villes restent sous leur contrôle actuel.",
          "Sélectionner la paix puis +100 et examiner.")
    photo("Conseil", "conseil/conseil-treve", debut, "Respecter une trêve",
          "La trêve lie les deux royaumes jusqu’au 1er mars 1612. Une nouvelle déclaration immédiate coûte 25 points de réputation supplémentaires.",
          "Examiner la rupture avant de confirmer.")
    photo("Marine", "marine/escadres", "1er mars 1607 · Brest", "Détacher les transports",
          "Deux frégates peuvent escorter les trois flûtes du Ponant. Une séparation préserve les hommes embarqués et les cargaisons.",
          "N puis Escadres et Détacher les flûtes.")
    photo("Marine", "marine/convoi-escorte", "2 mars 1607 · ×4,5", "Garder le contact",
          "Le convoi suit à 35,7 km. Des flûtes vides peuvent ravitailler leur escorte à moins de 12 km. Un cap autonome confirmé interrompt le suivi.",
          "À moins de 40 km, choisir Suivre.")
    photo("Marine", "marine/escadre-reunie", "6 mars 1607 · La Rochelle", "Retrouver cinq navires",
          "Les escadres à l’arrêt se rassemblent à moins de 6 km. La flotte sélectionnée conserve le commandement.",
          "Escadres puis Réunir.")
    photo("Marine", "marine/cinq-escadres", "18 mars 1607", "Gérer cinq escadres",
          "Dans une autre partie, les chantiers de Dieppe, Marseille, Bayonne et Calais ont porté la marine à vingt-cinq navires, répartis entre cinq flottes.",
          "Feuilleter le registre des escadres.")
    photo("Marine", "marine/transport-final/embarquement", "16 mars 1607 · La Rochelle", "Embarquer",
          "Les 1 200 Volontaires du Ponant quittent la terre. Leur état et leur position sont liés à la flotte jusqu’au débarquement.",
          "N puis choix de l’escadre.")
    photo("Marine", "marine/transport-final/debarquement", "22 mars 1607 · Brest", "Débarquer",
          "L’essai retrouve les 1 200 hommes à Brest. La reprise au cours de la traversée conserve la position, la route et le ravitaillement.",
          "Rejoindre un port et débarquer.")
    photo("Marine", "marine/gibraltar/corsaires", "8 avril 1607 · Gibraltar", "Repérer les corsaires",
          "Dans une autre campagne, cinq sloops français repèrent onze navires des corsaires de Salé. Le contact est spontané, sa date varie d’une partie à l’autre.",
          "N permet de suivre un contact visible.")
    photo("Marine", "marine/gibraltar/mer-contact", "9 avril 1607 · Gibraltar", "Rencontre en mer",
          "Les flottes passent de la campagne à la vue tactique. Pendant cette vérification, le commandement du combat a été confié à l’ordinateur.",
          "La rencontre ouvre le combat.")
    photo("Marine", "marine/gibraltar/mer-rapport", "9 avril 1607 · Gibraltar", "Prises et pertes",
          "Quatre bâtiments passent aux corsaires. Le dernier sloop français est conservé au retour sur la carte. L’escadre adverse en compte désormais quinze.",
          "Fermer le rapport pour reprendre la campagne.")
    photo("Marine", "marine/gibraltar/retour-campagne", "9 avril 1607 · Gibraltar", "Retour sur la carte",
          "L’ordre de bataille a changé à l’issue de la rencontre. Le joueur peut examiner le navire survivant depuis la marine.",
          "N puis choix de la flotte.")
    photo("Batailles", "batailles/chambery-trajet", debut + " · Lyon", "Engager la France",
          "Le trajet vers Chambéry passe une frontière. La deuxième confirmation engage la France contre la Savoie. Lesdiguières quitte Lyon à la tête de 4 700 hommes.",
          "L puis clic sur le fanion et clic droit sur Chambéry.")
    photo("Batailles", "batailles/chambery-siege", "6 mars 1607 · Chambéry", "Choisir au siège",
          "La garnison compte 720 hommes. Le délai initial est de quinze jours, mais la garnison peut rationner ses vivres.",
          "À l’arrivée, B ouvre les deux options.")
    photo("Batailles", "batailles/chambery-mouvement", "6 mars 1607 · Chambéry", "Passer au combat",
          "La bataille utilise les forces de la campagne. Le commandement peut être délégué. Une victoire reste incertaine, une deuxième tentative a échoué.",
          "Donner l’assaut puis confirmer.")
    photo("Batailles", "batailles/chambery-apres", "6 mars 1607 · Lyon ×3", "Après l’assaut",
          "Dans cette partie, la ville est française dès le 6 mars. Lesdiguières conserve 2 562 hommes, 4 régiments et 35 jours de vivres. Le trésor atteint 720 or.",
          "Après le rapport, F5 puis F9 permettent de vérifier la reprise.")
    photo("Batailles", "batailles/attente/chambery-ration", "16 mars 1607 · Chambéry", "Tenir le siège",
          "Dans la seconde partie, la garnison a rationné ses vivres. Dix jours d’attente restent affichés le 16 mars.",
          "Attendre sur la carte et surveiller les réserves.")
    photo("Batailles", "batailles/attente/chambery-reddition", "26 mars 1607 · Lyon ×3", "Après la reddition",
          "La ville tombe vingt jours plus tard. Il reste 4 656 hommes, 5 régiments et 15 jours de vivres. Le trésor atteint 700 or. Ces deux essais illustrent un choix, le résultat varie.",
          "Comparer avec l’issue du 6 mars au même cadrage.")
    photo("Batailles", "batailles/terre-ligne", "1er mars 1607 · Exercice", "Déploiement",
          "Les exercices permettent de comparer les formations et de tester la lecture des unités à plusieurs échelles. Les pertes de cet exercice restent hors de la campagne.",
          "B en dehors d’un siège.")
    photo("Batailles", "batailles/terre-loin", "1er mars 1607 · Exercice", "Petits carrés",
          "Les marqueurs simplifiés facilitent la lecture des formations à distance.",
          "Changer l’échelle de la vue tactique.")
    photo("Partie", "partie", debut, "Gérer la campagne",
          "Le menu intercepte les clics. Un clic droit sur Rouen derrière la fenêtre ne prépare aucun mouvement.",
          "F2 pour le menu, F5 et F9 pour le point de reprise.")
    photo("Partie", "archive", debut, "Vérifier une copie",
          "Le moteur relit la copie dans une session séparée. Une modification entre lecture et confirmation bloque l’import. L’état précédent est conservé.",
          "Déposer une copie de confiance sous Archives/Importer.json.")
    photo("Partie", "reprise-tardive", "1er juin 1607 · Rouen", "Reprendre en juin",
          "Après trois mois, le contrôle retrouve les armées et le trésor de 956 or. Ce parcours se poursuit au-delà de la limite des 40 jours de la V31.",
          "F5 enregistre, F9 propose la reprise.")
    annee = lire(mesures / "annee/annee.json")
    mois = annee["mois"]
    assert [m["jour"] for m in mois] == list(range(0, 361, 30))
    assert annee["reprises"] == ["1er juin 1607", "1er septembre 1607", "1er janvier 1608", "1er mars 1608"]
    assert not annee["erreurs"] and mois[-1]["date"] == annee["reprises"][-1]
    photo("Partie", "annee/conseil-10", "1er janvier 1608 · France", "Passer le nouvel an",
          f"Les deux marches ont été lancées dès le 1er mars. En janvier, la carte, le Conseil et le point de départ du graphique indiquent {int(mois[10]['tresor'])} pièces disponibles.",
          "G ouvre les finances. Le moteur conserve les fractions de pièce.")
    photo("Partie", "annee/conseil-12", "1er mars 1608 · France", "Une année de campagne",
          "Dans cette autre partie, Sully a rejoint Rouen et Lesdiguières a gagné Paris. Quatre reprises ont restitué la date, les positions, les effectifs, les ordres et le trésor.",
          "F5, laisser passer une journée puis F9 et confirmer.")
    for poste, nom in (("hote", "Sully"), ("invite", "Lesdiguières")):
        photo("Partie", "synchro/duo-" + poste, "3 mars 1607 · Deux postes", nom,
              "Les deux fenêtres présentent la même date et les mêmes troupes. Chaque participant garde ses propres choix de caméra et de général.",
              "Coop.cmd sur un seul PC.")

    # La copie reste publiée séparément des données d'essai et des sauvegardes.
    version = lire(mesures / "versions/validation-finale.json")
    assert version["lancements_hors_ecran"] == 3 and version["retour_altere_refuse"]
    assert version["fichiers"]["v40"] == len(lire(edition / "empreintes.json"))
    assert lire(mesures / "archive-coop/duo-invite.json") == lire(mesures / "archive-coop/duo-hote.json")
    assert lire(mesures / "conseil/diplomatie-liaison.json") == lire(mesures / "conseil/diplomatie-web.json")
    assert lire(mesures / "conseil/conseil-liaison.json") == lire(mesures / "conseil/conseil-web.json")
    assert lire(mesures / "batailles/chambery.json")["rencontres"][0]["rapport"]["campagne"]["apres"] == [2562, 0]
    assert lire(mesures / "batailles/attente/chambery.json")["rencontres"][0]["hommes"] == 4656
    assert lire(mesures / "geographie.json")["villes"] == 186
    assert lire(mesures / "cotes-godot.json")["total"] == 19208
    shutil.copyfile(mesures / "versions/validation-finale.json", traces / "validation.json")
    for nom in ("geographie", "itineraires", "archive-ouverte/transversal", "portable/ordre-godot", "ordre-web", "allures",
                "saison", "cotes-godot", "portable/verification", "marine/parcours-escadres",
                "archives/archives", "conseil/conseil-liaison", "conseil/conseil-web", "armees/validation-armees",
                "marine/transport-final/parcours-marine", "marine/gibraltar/parcours-rencontre",
                "archive-coop/duo-invite", "archive-coop/duo-hote", "synchro/synchro-campagne",
                "conseil/conseil-mesures", "conseil/conseil-godot", "conseil/diplomatie-liaison",
                "conseil/diplomatie-web", "batailles/chambery", "batailles/chambery-verification",
                "batailles/retours-batailles", "annee/annee"):
        f = mesures / (nom + ".json")
        if isinstance(lire(f), dict) and lire(f).get("erreurs"):
            raise ValueError(f"Essai en erreur {f}")
        shutil.copyfile(f, traces / f.name)
    shutil.copyfile(mesures / "batailles/attente/chambery.json", traces / "chambery-reddition.json")
    for f in (mesures / "cadences-finales").glob("*.json"):
        if f.name.startswith(("web-", "godot-", "cadences-")):
            shutil.copyfile(f, traces / f.name)
    for numero in (1, 2, 3):
        log = f"godot-{numero}.log"
        shutil.copyfile(mesures / "cadences-finales" / log, traces / log)
    shutil.copyfile(outils / "bilan-cadences.cjs", traces / "bilan-cadences.cjs")
    shutil.copyfile(outils.parent / "parcours-cadences.json", sortie / "parcours-cadences.json")
    shutil.copyfile(outils.parent / "parcours-cadences.json", traces / "parcours-cadences.json")
    shutil.copyfile(edition / "Lisez-moi.txt", sortie / "Lisez-moi.txt")
    with archive.open("rb") as f:
        sha = hashlib.file_digest(f, "sha256").hexdigest()
    (sortie / "archive.sha256").write_text(sha + "  " + archive.name + "\n", encoding="ascii")
    data = json.dumps({"groupes": groupes, "cadences": lire(traces / "cadences-v40.json")}, ensure_ascii=False)
    html = (outils / "bilan.html").read_text(encoding="utf8").replace("/*DONNEES*/null", data)
    (sortie / "Comparaison.html").write_text(html, encoding="utf8")
    with zipfile.ZipFile(sortie.with_suffix(".zip"), "x", zipfile.ZIP_DEFLATED, compresslevel=4) as z:
        for p in sorted(sortie.rglob("*")):
            if p.is_file():
                z.write(p, p.relative_to(sortie.parent))
    print(len(list(images.iterdir())), "captures", len(list(traces.iterdir())), "relevés", sha)


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    for cle in ("avant", "mesures", "edition", "archive", "sortie"):
        ap.add_argument("--" + cle, type=Path, required=True)
    creer(**vars(ap.parse_args()))
