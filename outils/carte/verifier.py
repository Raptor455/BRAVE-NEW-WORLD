#!/usr/bin/env python3
"""Relit carte/monde/ et vérifie qu'il respecte FORMAT.md ; affiche les villes de référence.

Usage : python3 outils/carte/verifier.py [--dossier carte/monde] [--complet]
  --complet : ouvre toutes les tuiles (sinon un échantillon de 300).
Code de sortie 1 s'il y a des erreurs.
"""
import argparse
import glob
import json
import os
import random
import re
import sys

import numpy as np
from PIL import Image

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ICI)
from projection import prj, unprj, constantes, MW, MH, G6, TUILE, TW, TH, W6, H6  # noqa: E402

VILLES = [('Londres', -0.1276, 51.5072), ('Paris', 2.3522, 48.8566), ('Madrid', -3.7038, 40.4168),
          ('Lisbonne', -9.1393, 38.7223), ('Amsterdam', 4.9041, 52.3676), ('Stockholm', 18.0686, 59.3293),
          ('Québec', -71.2080, 46.8139), ('Boston', -71.0589, 42.3601), ('La Havane', -82.3666, 23.1136),
          ('Mexico', -99.1332, 19.4326), ('Lima', -77.0428, -12.0464), ('Cap Horn', -67.2756, -55.9833)]

erreurs = []


def err(msg):
    erreurs.append(msg)
    print('  ERREUR :', msg)


def lire_rgba(chemin, taille):
    im = Image.open(chemin)
    if im.mode != 'RGBA':
        err(f'{os.path.basename(chemin)} : mode {im.mode}, RGBA attendu')
        im = im.convert('RGBA')
    a = np.asarray(im)
    if a.shape[:2] != (taille[1], taille[0]):
        err(f'{os.path.basename(chemin)} : {a.shape[1]} × {a.shape[0]} px, {taille[0]} × {taille[1]} attendu')
    if (a[..., 3] != 255).any():
        err(f'{os.path.basename(chemin)} : alpha différent de 255')
    return a


def altitude(a):
    return a[..., 0].astype(np.int32) * 256 + a[..., 1].astype(np.int32) - 11000


def decoder(p):
    q = np.asarray(p, dtype=np.int64).reshape(-1, 2)
    return np.cumsum(q, axis=0) / 10.0


def main():
    ap = argparse.ArgumentParser(description='Vérifie carte/monde/.')
    ap.add_argument('--dossier', default=os.path.join(ICI, '..', '..', 'carte', 'monde'))
    ap.add_argument('--complet', action='store_true')
    a = ap.parse_args()
    d = os.path.abspath(a.dossier)
    print(f'Dossier : {d}')

    # projection : aller-retour
    lon = np.random.default_rng(0).uniform(-150, 50, 2000)
    lat = np.random.default_rng(1).uniform(-60, 80, 2000)
    x, y = prj(lon, lat)
    lo2, la2 = unprj(x, y)
    e = max(np.abs(lo2 - lon).max(), np.abs(la2 - lat).max())
    print(f'projection aller-retour : écart max {e:.2e}°')
    if e > 1e-7:
        err('prj/unprj ne sont pas inverses')

    # monde.json
    m = json.load(open(os.path.join(d, 'monde.json'), encoding='utf-8'))
    attendu = {'v': 1, 'mw': MW, 'mh': MH, 'g': G6, 'tuile': TUILE, 'tw': TW, 'th': TH}
    for k, v in attendu.items():
        if m.get(k) != v:
            err(f'monde.json : {k} = {m.get(k)!r}, {v!r} attendu')
    if m.get('proj') != constantes():
        err(f'monde.json : proj = {m.get("proj")}')
    t = m.get('tuiles', '')
    if len(t) != TW * TH or set(t) - set('012'):
        err(f'monde.json : chaîne "tuiles" invalide (longueur {len(t)})')
    print(f'monde.json : {t.count("0")} tuiles mer, {t.count("1")} pleines, {t.count("2")} côtières ; '
          f'{len(m.get("sources", []))} sources')

    # couche d'ensemble
    rel = lire_rgba(os.path.join(d, 'relief6.png'), (W6, H6))
    cli = lire_rgba(os.path.join(d, 'climat6.png'), (W6, H6))
    h6 = altitude(rel)
    print(f'relief6 : altitude de {h6.min()} à {h6.max()} m ; biomes présents '
          f'{sorted(set(np.unique(rel[..., 2] & 31).tolist()))}')
    if (rel[..., 2] & 31).max() > 15:
        err('relief6 : biome > 15')
    kg = cli[..., 0]
    if kg.max() > 30:
        err('climat6 : classe Köppen > 30')
    if (cli[..., 2] != 0).any():
        err('climat6 : canal B non nul')
    if ((cli[..., 1] == 0) & (kg != 0)).any():
        err('climat6 : classe Köppen en pleine mer')
    print(f'climat6 : classes {sorted(set(np.unique(kg).tolist()))}, terre {np.mean(cli[..., 1]) / 2.55:.1f} %')

    # tuiles
    dt = os.path.join(d, 't')
    fichiers = set(os.path.basename(f) for f in glob.glob(os.path.join(dt, '*.png')))
    attendus = set()
    for j in range(TH):
        for i in range(TW):
            c = t[j * TW + i] if len(t) == TW * TH else '0'
            if c in '12':
                attendus.add(f'r_{i}_{j}.png')
            if c == '2':
                attendus.add(f'm_{i}_{j}.png')
    manquants, orphelins = attendus - fichiers, fichiers - attendus
    if fichiers and manquants:
        err(f'{len(manquants)} tuiles annoncées mais absentes (ex. {sorted(manquants)[:3]})')
    if not fichiers:
        print('  (aucune tuile de détail : fabriqué avec --sans-tuiles ?)')
    if orphelins:
        err(f'{len(orphelins)} fichiers de tuile non annoncés (ex. {sorted(orphelins)[:3]})')
    ouvrir = sorted(fichiers & attendus)
    if not a.complet and len(ouvrir) > 300:
        ouvrir = random.Random(0).sample(ouvrir, 300)
    for f in ouvrir:
        i, j = map(int, re.findall(r'\d+', f))
        if f.startswith('r_'):
            arr = lire_rgba(os.path.join(dt, f), (128, 128))
            if (arr[..., 2] & 31).max() > 15:
                err(f'{f} : biome > 15')
            # cohérence avec la couche 6 km (moyenne des 4 × 4 cases)
            hh = altitude(arr).reshape(32, 4, 32, 4).mean(axis=(1, 3))
            y0, x0 = j * 32, i * 32
            ref = h6[y0:y0 + 32, x0:x0 + 32]
            if ref.size and np.abs(hh[:ref.shape[0], :ref.shape[1]] - ref).max() > 3000:
                err(f'{f} : altitude incohérente avec relief6')
        else:
            arr = lire_rgba(os.path.join(dt, f), (384, 384))
            if set(np.unique(arr[..., 0]).tolist()) - {0, 255} or arr[..., 1:3].any():
                err(f'{f} : masque autre que R = 0/255, G = B = 0')
            if arr[..., 0].all() or not arr[..., 0].any():
                err(f'{f} : masque uniforme dans une tuile côtière')
    taille_t = sum(os.path.getsize(os.path.join(dt, f)) for f in fichiers)
    print(f'tuiles : {len(fichiers)} fichiers ({taille_t / 1e6:.1f} Mo), {len(ouvrir)} ouvertes')

    # vecteurs
    c = json.load(open(os.path.join(d, 'cotes.json'), encoding='utf-8'))
    pts = [decoder(p) for p in c['terre']] + [decoder(l['p']) for l in c['lacs']]
    if pts:
        tout = np.vstack(pts)
        print(f'cotes.json : {len(c["terre"])} terres, {len(c["lacs"])} lacs, {len(tout)} points, '
              f'x {tout[:, 0].min():.0f}..{tout[:, 0].max():.0f}, y {tout[:, 1].min():.0f}..{tout[:, 1].max():.0f}')
    fl = json.load(open(os.path.join(d, 'fleuves.json'), encoding='utf-8'))['fleuves']
    if any(f['o'] not in (1, 2, 3, 4, 5) for f in fl):
        err('fleuves.json : classe o hors de 1..5')
    noms = sorted({f['n'] for f in fl if f['n']})
    print(f'fleuves.json : {len(fl)} lignes, {len(noms)} noms (ex. {", ".join(noms[:12])})')

    # villes de référence
    print('\n  ville          lon      lat        x km     y km   tuile    classe  alt6   alt1,5  masque')
    for nom, lo, la in VILLES:
        x, y = (float(v) for v in prj(lo, la))
        i, j = int(x // TUILE), int(y // TUILE)
        dedans = 0 <= x < MW and 0 <= y < MH
        cl = t[j * TW + i] if dedans and len(t) == TW * TH else '-'
        a6 = h6[int(y // G6), int(x // G6)] if dedans else None
        a15 = msk = '-'
        fr, fm = os.path.join(dt, f'r_{i}_{j}.png'), os.path.join(dt, f'm_{i}_{j}.png')
        if os.path.isfile(fr):
            a15 = altitude(np.asarray(Image.open(fr)))[int((y - j * TUILE) / 1.5), int((x - i * TUILE) / 1.5)]
        if os.path.isfile(fm):
            msk = np.asarray(Image.open(fm))[int((y - j * TUILE) / 0.5), int((x - i * TUILE) / 0.5), 0]
        print(f'  {nom:12s} {lo:8.3f} {la:8.3f}  {x:8.1f} {y:8.1f}  ({i:2d},{j:2d})  {cl:^6s}  '
              f'{a6 if a6 is not None else "-":>5}  {a15:>6}  {msk:>6}')
    print()
    if erreurs:
        print(f'{len(erreurs)} ERREUR(S)')
        return 1
    print('Tout est conforme.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
