#!/usr/bin/env python3
"""Copies légères de la couche d'ensemble pour le jeu : relief6.webp et climat6.webp (WebP sans perte, RGB).

Les PNG de carte/monde/ restent la référence (fabriquer.py, verifier.py) ; le jeu charge les .webp
s'ils sont là, sinon les .png. Dans relief6.webp, les fonds au-delà de 50 m sont arrondis à 10 m,
comme dans les tuiles (--arrondi-mer de fabriquer.py) : 7,0 Mo -> 4,0 Mo.

    python3 outils/carte/alleger.py            (à relancer après fabriquer.py)
"""
import os, sys
import numpy as np
from PIL import Image

D = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'carte', 'monde')
ARRONDI = 10

def main():
    r = np.array(Image.open(os.path.join(D, 'relief6.png')).convert('RGBA')).astype(np.int32)
    h = r[..., 0] * 256 + r[..., 1] - 11000
    h = np.where(h < -50, np.round(h / ARRONDI) * ARRONDI, h).astype(np.int32) + 11000
    r[..., 0], r[..., 1] = h >> 8, h & 255
    for nom, a in (('relief6', r), ('climat6', np.array(Image.open(os.path.join(D, 'climat6.png')).convert('RGBA')))):
        f = os.path.join(D, nom + '.webp')
        Image.fromarray(a[..., :3].astype(np.uint8), 'RGB').save(f, 'WEBP', lossless=True, quality=100, method=6)
        # relecture : le décodage doit rendre exactement les valeurs
        b = np.array(Image.open(f).convert('RGB'))
        if not np.array_equal(b, a[..., :3].astype(np.uint8)):
            sys.exit(f'{nom}.webp : relecture différente')
        print(f'{nom}.webp : {os.path.getsize(f) / 1e6:.2f} Mo (png {os.path.getsize(os.path.join(D, nom + ".png")) / 1e6:.2f} Mo)')

if __name__ == '__main__':
    main()
