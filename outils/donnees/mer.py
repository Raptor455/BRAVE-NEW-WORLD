#!/usr/bin/env python3
"""Fabrique jeu/donnees/1607/mer.json : la grille de mer où les flottes naviguent librement.

Source : carte/monde/climat6.png (canal G = part de terre de chaque case de 6 km).
Une case de 12 km est en mer si la terre y couvre moins de la moitié. Les détroits trop
étroits pour la grille sont ouverts à la main (PASSAGES), puis seul le grand bassin relié
à l'Atlantique est gardé : pas de lac ni de mer fermée où une flotte resterait coincée.
Chaque port reçoit son mouillage : la case de mer du bassin la plus proche.

    python3 outils/donnees/mer.py             # réécrit le fichier
    python3 outils/donnees/mer.py --verifier  # échoue si le fichier ne correspond plus
"""
import json, math, sys
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image

RACINE = Path(__file__).resolve().parents[2]
SORTIE = RACINE / "jeu/donnees/1607/mer.json"
PAS = 12  # km par case
MOUILLAGE_MAX = 160  # km entre un port et sa case de mer

# Détroits et estuaires ouverts à la main : segments [lon, lat] → [lon, lat].
PASSAGES = {
    "Gibraltar": [(-6.2, 35.95), (-5.0, 36.0)],
    "Pas de Calais": [(1.2, 50.85), (1.9, 51.2)],
    "Øresund": [(12.6, 56.15), (12.75, 55.45)],
    "Grand Belt": [(10.95, 55.75), (11.0, 55.1)],
    "Messine": [(15.6, 38.3), (15.65, 38.0)],
    "Bonifacio": [(9.2, 41.3), (9.3, 41.4)],
    "Belle Isle": [(-57.0, 51.3), (-56.0, 51.7)],
    "Saint-Laurent": [(-71.2, 46.8), (-70.6, 47.1), (-69.8, 47.6), (-68.5, 48.4)],
    "Tage": [(-9.4, 38.68), (-9.13, 38.7)],
    "Guadalquivir": [(-6.4, 36.8), (-6.2, 37.0), (-6.0, 37.38)],
    "Gironde": [(-1.2, 45.6), (-0.6, 44.9)],
    "Tamise": [(1.0, 51.5), (-0.1, 51.5)],
    "Seine": [(0.0, 49.45), (1.1, 49.45)],
    "Elbe": [(8.5, 53.9), (9.97, 53.55)],
    "Chesapeake": [(-76.0, 37.0), (-76.6, 37.2)],
    "Río de la Plata": [(-56.0, -35.5), (-58.4, -34.6)],
}

LAEA = dict(R=6371.0, l0=-40.0, p0=20.0, X0=-6700.0, Y0=6600.0)


def km(lon, lat):
    r = math.pi / 180
    l, p, p0 = (lon - LAEA["l0"]) * r, lat * r, LAEA["p0"] * r
    k = LAEA["R"] * math.sqrt(2 / (1 + math.sin(p0) * math.sin(p) + math.cos(p0) * math.cos(p) * math.cos(l)))
    return k * math.cos(p) * math.sin(l) - LAEA["X0"], LAEA["Y0"] - k * (math.cos(p0) * math.sin(p) - math.sin(p0) * math.cos(p) * math.cos(l))


def grille():
    terre = np.array(Image.open(RACINE / "carte/monde/climat6.png"))[..., 1].astype(float) / 255
    h, w = terre.shape[0] // 2, terre.shape[1] // 2
    mer = terre[:h * 2, :w * 2].reshape(h, 2, w, 2).mean(axis=(1, 3)) < 0.5
    for points in PASSAGES.values():
        for (a, b), (c, d) in zip(points, points[1:]):
            (x0, y0), (x1, y1) = km(a, b), km(c, d)
            n = max(1, int(math.hypot(x1 - x0, y1 - y0) / 3))
            for i in range(n + 1):
                x, y = x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n
                mer[min(h - 1, int(y // PAS)), min(w - 1, int(x // PAS))] = True
    return mer


def bassin(mer, depart):
    h, w = mer.shape
    vu = np.zeros_like(mer)
    vu[depart] = True
    file = deque([depart])
    while file:
        j, i = file.popleft()
        for dj in (-1, 0, 1):
            for di in (-1, 0, 1):
                q, p = j + dj, i + di
                if 0 <= q < h and 0 <= p < w and mer[q, p] and not vu[q, p]:
                    vu[q, p] = True
                    file.append((q, p))
    return vu


def mouillages(mer):
    d = json.loads((RACINE / "jeu/donnees/1607/lieux.json").read_text())
    lieux = d["lieux"] + d.get("sites", [])  # sites : lieux à fonder (Québec 1608…)
    h, w = mer.shape
    r = MOUILLAGE_MAX // PAS
    res, loin = {}, []
    for l in lieux:
        if not l.get("port"):
            continue
        x, y = km(l["lon"], l["lat"])
        ci, cj = int(x // PAS), int(y // PAS)
        best, bd = None, 1e18
        for j in range(max(0, cj - r), min(h, cj + r + 1)):
            for i in range(max(0, ci - r), min(w, ci + r + 1)):
                if mer[j, i]:
                    d = ((i + .5) * PAS - x) ** 2 + ((j + .5) * PAS - y) ** 2
                    if d < bd:
                        bd, best = d, j * w + i
        if best is None:
            loin.append(l["id"])
        else:
            res[l["id"]] = best
    return res, loin


def lignes(mer):
    out = []
    for rang in mer:
        runs, v, n = [], False, 0
        for c in rang:
            if bool(c) == v:
                n += 1
            else:
                runs.append(n)
                v, n = not v, 1
        runs.append(n)
        out.append(runs)
    return out


def main():
    mer = grille()
    x, y = km(-30, 45)
    mer = bassin(mer, (int(y // PAS), int(x // PAS)))
    ports, loin = mouillages(mer)
    h, w = mer.shape
    d = {"version": 1,
         "sources": ["carte/monde/climat6.png (part de terre par case de 6 km)", "outils/donnees/mer.py"],
         "note": "Grille de mer à cases de %d km (x vers l'est de la carte, y vers le sud). lignes : longueurs "
                 "alternées terre, mer, terre… de chaque rang. mouillages : port -> case (rang × l + colonne)." % PAS,
         "pas": PAS, "l": w, "h": h, "passages": sorted(PASSAGES), "sans_mouillage": sorted(loin),
         "mouillages": dict(sorted(ports.items())), "lignes": lignes(mer)}
    texte = json.dumps(d, ensure_ascii=False, separators=(",", ":")) + "\n"
    if "--verifier" in sys.argv:
        if not SORTIE.exists() or SORTIE.read_text() != texte:
            sys.exit("mer.json ne correspond plus à la carte.")
        print("mer.json identique.")
        return
    SORTIE.write_text(texte)
    print(f"mer.json : {w} × {h} cases, {int(mer.sum())} en mer, {len(ports)} mouillages, "
          f"{len(texte) // 1024} Ko ; sans mouillage : {', '.join(loin) or 'aucun'}")


if __name__ == "__main__":
    main()
