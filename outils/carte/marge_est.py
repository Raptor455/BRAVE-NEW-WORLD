"""Complément à la grille 6 km, à partir des côtes existantes et de Terrarium.
Depuis la racine avec numpy et Pillow. Sources et crédits dans FORMAT.md.
"""
from pathlib import Path
import subprocess
import tempfile
import json
import numpy as np
from PIL import Image, ImageDraw
from projection import unprj

root = Path('carte/monde')
mask = Image.new('L', (100, 14700))
pen = ImageDraw.Draw(mask)
for ring in json.loads((root/'cotes.json').read_text())['terre']:
    pts = np.array(ring).reshape(-1, 2).cumsum(axis=0) / 10
    if pts[:, 0].max() < 11300:
        continue
    pen.polygon([tuple(p) for p in np.floor(pts-[11300, 0]).astype(int)], fill=255)
mask.save(root/'est1.png')

xx, yy = np.meshgrid(np.arange(11307, 11400, 6), np.arange(3, 14700, 6))
lon, lat = unprj(xx, yy)
x = (lon + 180) / 360 * 32
y = (1 - np.arcsinh(np.tan(np.radians(lat))) / np.pi) * 16
h = np.zeros(x.shape, dtype=int)
with tempfile.TemporaryDirectory() as tmp:
    for i, j in sorted(set(zip(x.astype(int).ravel(), y.astype(int).ravel()))):
        f = Path(tmp)/'terrain.png'
        subprocess.run(['curl', '-fsSL', '--retry', '2', '--max-time', '30',
                        f'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/5/{i}/{j}.png',
                        '-o', str(f)], check=True)
        im = np.array(Image.open(f)).astype(int)
        sel = (x.astype(int) == i) & (y.astype(int) == j)
        a = im[((y[sel]-j)*256).astype(int), ((x[sel]-i)*256).astype(int)]
        h[sel] = a[:, 0]*256+a[:, 1]-32768
h += 11000
Image.fromarray(np.stack([h//256, h%256, np.zeros_like(h)], axis=-1).astype('uint8')).save(root/'est6.png')
