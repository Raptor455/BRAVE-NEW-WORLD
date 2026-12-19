#!/usr/bin/env python3
"""Fleuves des champs de bataille : jeu/donnees/1607/fleuves.json.

Garde, dans le tracé des fleuves de la carte du monde (carte/monde/fleuves.json,
coordonnées en dixièmes de km de la projection de la carte, Carte.km), les morceaux
qui passent à moins de 6 km d'une route ou d'un lieu : c'est là que les armées se
rencontrent. La bataille (simulation/bataille_champ.gd) en tire le cours d'eau qui
traverse le champ, ses gués et ses ponts, comme le bloc 078 de l'ancien jeu.

    python3 outils/donnees/fleuves.py              # réécrit le fichier
    python3 outils/donnees/fleuves.py --verifier   # échoue s'il ne correspond plus
"""
import json, math, os, sys

RACINE = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SOURCE = os.path.join(RACINE, "carte", "monde", "fleuves.json")
ROUTES = os.path.join(RACINE, "jeu", "donnees", "1607", "routes.json")
LIEUX = os.path.join(RACINE, "jeu", "donnees", "1607", "lieux.json")
LOCALITES = os.path.join(RACINE, "jeu", "donnees", "1607", "localites.json")
SORTIE = os.path.join(RACINE, "jeu", "donnees", "1607", "fleuves.json")
RAYON = 6.0   # km
CASE = 6.0

# Même projection que simulation/carte.gd (Carte.km).
R, L0, P0, X0, Y0 = 6371.0, -40.0, 20.0, 6700.0, 6600.0
def km(lon, lat):
    l = math.radians(lon - L0); p = math.radians(lat); p0 = math.radians(P0)
    k = R * math.sqrt(2.0 / (1.0 + math.sin(p0) * math.sin(p) + math.cos(p0) * math.cos(p) * math.cos(l)))
    return X0 + k * math.cos(p) * math.sin(l), Y0 - k * (math.cos(p0) * math.sin(p) - math.sin(p0) * math.cos(p) * math.cos(l))

def decoder(p):
    x, y = p[0] / 10.0, p[1] / 10.0
    pts = [(x, y)]
    for i in range(2, len(p), 2):
        x += p[i] / 10.0; y += p[i + 1] / 10.0
        pts.append((x, y))
    return pts

def fabriquer():
    cases = {}
    def poser(x, y):
        cases.setdefault((int(x // CASE), int(y // CASE)), []).append((x, y))
    for t in json.load(open(ROUTES, encoding="utf-8"))["troncons"]:
        if t.get("type") in ("mer", "detroit"):
            continue
        tr = t["trace"]
        for i in range(0, len(tr) - 2, 2):
            ax, ay, bx, by = tr[i], tr[i + 1], tr[i + 2], tr[i + 3]
            n = max(1, int(math.hypot(bx - ax, by - ay) / 1.0))
            for k in range(n + 1):
                poser(ax + (bx - ax) * k / n, ay + (by - ay) * k / n)
    lieux = json.load(open(LIEUX, encoding="utf-8"))
    for l in lieux["lieux"] + lieux.get("sites", []) + json.load(open(LOCALITES, encoding="utf-8"))["lieux"]:
        poser(*km(float(l["lon"]), float(l["lat"])))
    def pres(x, y):
        i, j = int(x // CASE), int(y // CASE)
        for di in (-1, 0, 1):
            for dj in (-1, 0, 1):
                for px, py in cases.get((i + di, j + dj), ()):
                    if (px - x) ** 2 + (py - y) ** 2 < RAYON * RAYON:
                        return True
        return False
    sortie = []
    for f in json.load(open(SOURCE, encoding="utf-8"))["fleuves"]:
        pts = decoder(f["p"])
        if len(pts) < 2:
            continue
        garde = [pres(x, y) for x, y in pts]
        # un point gardé emmène ses deux voisins : le tracé reste continu à travers le champ
        etendu = [garde[i] or (i > 0 and garde[i - 1]) or (i + 1 < len(pts) and garde[i + 1]) for i in range(len(pts))]
        morceau = []
        for i in range(len(pts) + 1):
            if i < len(pts) and etendu[i]:
                morceau += [round(pts[i][0], 2), round(pts[i][1], 2)]
                continue
            if len(morceau) >= 4:
                sortie.append({"n": f.get("n") or "", "o": int(f.get("o", 5)), "p": morceau})
            morceau = []
    return {
        "version": 1,
        "sources": ["carte/monde/fleuves.json (Natural Earth, rivières et lacs, tracé de la carte du monde)",
                    "bloc 078 de src/campagne (fleuves au vrai tracé dans la bataille rangée)"],
        "unite": "km, projection de simulation/carte.gd ; o : ordre du cours d'eau (1 grand fleuve, 5 ruisseau)",
        "fleuves": sortie,
    }

def texte(d):
    return json.dumps(d, ensure_ascii=False, separators=(",", ":")) + "\n"

if __name__ == "__main__":
    t = texte(fabriquer())
    if "--verifier" in sys.argv:
        if not os.path.exists(SORTIE) or open(SORTIE, encoding="utf-8").read() != t:
            print("fleuves.json ne correspond plus aux sources : relancer outils/donnees/fleuves.py")
            sys.exit(1)
        print("fleuves.json conforme")
    else:
        open(SORTIE, "w", encoding="utf-8").write(t)
        print("fleuves.json :", len(t) // 1024, "Ko")
