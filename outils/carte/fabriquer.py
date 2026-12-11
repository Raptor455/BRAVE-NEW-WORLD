#!/usr/bin/env python3
"""Fabrique carte/monde/ à partir des sources de outils/carte/sources/ (voir FORMAT.md).

Étapes :
  1. lecture des sources vectorielles (Natural Earth, écorégions, HydroRIVERS), découpe
     en lon/lat à la région utile (rectangle de la carte + marge, donc moins de 120° du
     centre), densification puis projection en km de jeu ;
  2. lecture des grilles (ETOPO, Köppen, GLWD), recadrées sur la région utile ;
  3. fleuves : tronçons HydroRIVERS (bassin amont >= 2 000 km²) chaînés en longues lignes
     en suivant NEXT_DOWN, nommés d'après Natural Earth, simplifiés ;
  4. traitement par bandes de tuiles (une bande = une rangée j de tuiles, 192 km de haut),
     en parallèle : grilles à 1,5 km (altitude, octet de terrain), à 750 m (part de terre),
     masques à 500 m des tuiles côtières, puis réduction à 6 km ;
  5. écriture de monde.json, relief6.png, climat6.png, cotes.json, fleuves.json, t/*.png.

Réduction de l'altitude à 6 km : chaque case de 6 km regroupe exactement 4 × 4 cases de
1,5 km (échantillonnées en bilinéaire dans ETOPO). On prend la moyenne m et le maximum M
des 16 valeurs ; sur terre (M > 0) la case vaut max(m, (m + M) / 2). Une moyenne seule
aplatirait les sommets (un massif à 4 000 m tomberait vers 2 500 m) ; le maximum seul
gonflerait les vallées. En mer (M <= 0) c'est la moyenne, la vraie profondeur.

Usage :
  python3 outils/carte/fabriquer.py                       (toute la carte)
  python3 outils/carte/fabriquer.py --zone 9000,2300,10200,3500 -j 4
  python3 outils/carte/fabriquer.py --sans-tuiles
"""
import argparse
import glob
import json
import math
import multiprocessing as mp
import os
import sys
import time
import zipfile

import numpy as np
from PIL import Image
import shapefile                      # pyshp
import shapely
from shapely.geometry import box, Polygon, MultiPolygon, LineString, Point
from shapely.validation import make_valid
from shapely.strtree import STRtree
from scipy import ndimage
import rasterio
from rasterio import features
from rasterio.transform import Affine
from rasterio.windows import from_bounds

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ICI)
from projection import prj, unprj, constantes, MW, MH, G6, TUILE, TW, TH, W6, H6  # noqa: E402
import noms  # noqa: E402

DEPOT = os.path.abspath(os.path.join(ICI, '..', '..'))
SOURCES = os.path.join(ICI, 'sources')
SORTIE = os.path.join(DEPOT, 'carte', 'monde')

P15 = 1.5                  # km par case des tuiles de relief
N15 = 128                  # cases de 1,5 km par tuile
N05 = 384                  # cases de 500 m par tuile (masque)
MARGE_REGION = 400.0       # km autour de la carte pour la découpe lon/lat
MARGE_BOITE = 100.0        # km autour de la carte (ou de la zone) pour les géométries
SEUIL_AMONT = 2000.0       # km², fleuves gardés
SEUILS_O = [(500000, 1), (100000, 2), (20000, 3), (5000, 4), (2000, 5)]
SURFACE_MIN = 20.0         # km², îles et lacs de cotes.json (et grands lacs des masques)
SIMPL_COTES = 1.0          # km
SIMPL_FLEUVES = 0.7        # km
BIOME_DEFAUT = 4           # si aucune écorégion n'est disponible
H_MIN, H_MAX = -11000, 65535 - 11000

T0 = time.time()


def dire(msg):
    print(f'[{time.time() - T0:7.1f} s] {msg}', flush=True)


# =====================================================================================
#  Fichiers sources
# =====================================================================================

def extraire(nom_zip):
    """Décompresse sources/<nom>.zip dans sources/<nom>/ une seule fois. Renvoie le dossier ou None."""
    z = os.path.join(SOURCES, nom_zip)
    d = os.path.join(SOURCES, os.path.splitext(nom_zip)[0])
    if os.path.exists(os.path.join(d, '.extrait')):
        return d
    if not os.path.isfile(z):
        return d if os.path.isdir(d) else None
    dire(f'décompression de {nom_zip}')
    try:
        with zipfile.ZipFile(z) as f:
            f.extractall(d)
    except zipfile.BadZipFile as e:
        dire(f'  archive illisible ({e}) : source ignorée')
        return None
    open(os.path.join(d, '.extrait'), 'w').close()
    return d


def chercher(dossier, motif):
    if not dossier:
        return []
    return sorted(glob.glob(os.path.join(dossier, '**', motif), recursive=True))


def geometrie(shp):
    """Forme pyshp -> géométrie shapely, sans passer par __geo_interface__ (trop lent sur les
    grands polygones des écorégions). Anneaux horaires = extérieurs, anti-horaires = trous ;
    chaque trou va à l'extérieur le plus petit qui le contient."""
    pts = np.asarray(shp.points, dtype=np.float64)
    if pts.ndim != 2 or len(pts) < 2:
        return None
    bornes = list(shp.parts) + [len(pts)]
    morceaux = [pts[a:b] for a, b in zip(bornes[:-1], bornes[1:]) if b - a >= 2]
    if shp.shapeType in (3, 13, 23):                     # polylignes
        ls = [LineString(m) for m in morceaux]
        return ls[0] if len(ls) == 1 else shapely.MultiLineString(ls)
    if shp.shapeType not in (5, 15, 25):
        return None
    anneaux = [m for m in morceaux if len(m) >= 4]
    if not anneaux:
        return None
    aire = np.array([0.5 * np.sum(m[:-1, 0] * m[1:, 1] - m[1:, 0] * m[:-1, 1]) for m in anneaux])
    ext = [k for k in range(len(anneaux)) if aire[k] < 0]
    trous = [k for k in range(len(anneaux)) if aire[k] > 0]
    if not ext:                                          # sens inversé : tout est extérieur
        ext, trous = trous, []
    polys = [Polygon(anneaux[k]) for k in ext]
    if len(polys) == 1:
        return Polygon(anneaux[ext[0]], [anneaux[k] for k in trous])
    attribues = [[] for _ in ext]
    if trous:
        arbre = STRtree(polys)
        aires = np.array([p.area for p in polys])
        pts_trous = shapely.points([anneaux[k][0] for k in trous])
        i_t, i_e = arbre.query(pts_trous, predicate='intersects')
        meilleur = {}
        for t, e in zip(i_t, i_e):
            if t not in meilleur or aires[e] < aires[meilleur[t]]:
                meilleur[t] = e
        for t, e in meilleur.items():
            attribues[e].append(anneaux[trous[t]])
    return MultiPolygon([Polygon(anneaux[k], h) for k, h in zip(ext, attribues)])


def lire_shp(chemin):
    """Itère (enregistrement en dict aux clés minuscules, géométrie shapely en lon/lat)."""
    sf = shapefile.Reader(chemin, encoding='utf-8', encodingErrors='replace')
    noms_champs = [f[0] for f in sf.fields[1:]]
    for sr in sf.iterShapeRecords():
        if sr.shape.shapeType == 0 or not sr.shape.points:
            continue
        rec = {n.lower(): v for n, v in zip(noms_champs, list(sr.record))}
        try:
            g = geometrie(sr.shape)
        except Exception as e:
            dire(f'  géométrie illisible ignorée ({e})')
            continue
        if g is not None:
            yield rec, g
    sf.close()


def colonnes_dbf(chemin_shp, noms_col):
    """Lit quelques colonnes numériques d'un .dbf d'un coup avec numpy (HydroRIVERS : un million
    d'enregistrements). Renvoie {nom: tableau float64}."""
    with open(os.path.splitext(chemin_shp)[0] + '.dbf', 'rb') as f:
        brut = f.read()
    n = int.from_bytes(brut[4:8], 'little')
    lg_tete = int.from_bytes(brut[8:10], 'little')
    lg_rec = int.from_bytes(brut[10:12], 'little')
    champs, pos, off = {}, 32, 1                         # octet 0 de chaque enregistrement : effacé
    while brut[pos] != 0x0D:
        nom = brut[pos:pos + 11].split(b'\0')[0].decode('ascii', 'replace').upper()
        taille = brut[pos + 16]
        champs[nom] = (off, taille)
        off += taille
        pos += 32
    recs = np.frombuffer(brut, np.uint8, count=n * lg_rec, offset=lg_tete).reshape(n, lg_rec)
    out = {}
    for nom in noms_col:
        o, t = champs[nom.upper()]
        col = np.ascontiguousarray(recs[:, o:o + t]).view(f'S{t}').ravel()
        col = np.char.strip(col)
        col[col == b''] = b'0'
        out[nom] = col.astype(np.float64)
    return out


# =====================================================================================
#  Région utile et passage en km de jeu
# =====================================================================================

def region_lonlat(marge):
    """Polygone lon/lat image réciproque du rectangle de la carte élargi de `marge` km."""
    pas = 20.0
    x0, y0, x1, y1 = -marge, -marge, MW + marge, MH + marge
    n_x, n_y = int((x1 - x0) / pas), int((y1 - y0) / pas)
    xs = np.concatenate([np.linspace(x0, x1, n_x, endpoint=False), np.full(n_y, x1),
                         np.linspace(x1, x0, n_x, endpoint=False), np.full(n_y, x0)])
    ys = np.concatenate([np.full(n_x, y0), np.linspace(y0, y1, n_y, endpoint=False),
                         np.full(n_x, y1), np.linspace(y1, y0, n_y, endpoint=False)])
    lon, lat = unprj(xs, ys)
    assert np.ptp(lon) < 300, 'la région utile traverse l\'antiméridien : marge trop grande'
    _, ypole = prj(0.0, 90.0)
    assert ypole < y0, 'la région utile contient le pôle Nord : marge trop grande'
    g = Polygon(np.column_stack([lon, lat]))
    return g if g.is_valid else make_valid(g)


REGION = region_lonlat(MARGE_REGION)
shapely.prepare(REGION)
BOITE_CARTE = (-MARGE_BOITE, -MARGE_BOITE, MW + MARGE_BOITE, MH + MARGE_BOITE)


def _prj_coords(c):
    x, y = prj(c[:, 0], c[:, 1])
    return np.column_stack([x, y])


def vers_carte(g, boite=None):
    """Géométrie lon/lat -> km de jeu, découpée à la région utile puis à la boîte."""
    if g is None or g.is_empty:
        return None
    if not g.is_valid:
        g = make_valid(g)
    if not REGION.intersects(g):
        return None
    if not REGION.contains(g):
        g = g.intersection(REGION)
        if g.is_empty:
            return None
    g = shapely.segmentize(g, 0.2)                 # arêtes courtes avant projection
    g = shapely.transform(g, _prj_coords)
    if not g.is_valid:
        g = make_valid(g)
    g = shapely.clip_by_rect(g, *(boite or BOITE_CARTE))
    return None if g.is_empty else g


def polygones(g):
    if g is None or g.is_empty:
        return []
    if isinstance(g, Polygon):
        return [g]
    if hasattr(g, 'geoms'):
        return [p for q in g.geoms for p in polygones(q)]
    return []


def lignes(g):
    if g is None or g.is_empty:
        return []
    if isinstance(g, LineString):
        return [g]
    if hasattr(g, 'geoms'):
        return [p for q in g.geoms for p in lignes(q)]
    return []


# =====================================================================================
#  Grilles régulières lon/lat (ETOPO, Köppen, GLWD)
# =====================================================================================

class Grille:
    """Grille recadrée : arr[ligne, colonne], centre de la case (0,0) en (lon0, lat0)."""

    def __init__(self, arr, lon0, dlon, lat0, dlat, nom):
        self.arr, self.lon0, self.dlon, self.lat0, self.dlat, self.nom = arr, lon0, dlon, lat0, dlat, nom

    def _idx(self, lon, lat):
        return (lat - self.lat0) / self.dlat, (lon - self.lon0) / self.dlon

    def bilineaire(self, lon, lat):
        r, c = self._idx(lon, lat)
        return ndimage.map_coordinates(self.arr, [r.ravel(), c.ravel()], order=1, mode='nearest',
                                       output=np.float32).reshape(np.shape(lon))

    def proche(self, lon, lat):
        r, c = self._idx(lon, lat)
        r, c = np.rint(r).astype(np.int64), np.rint(c).astype(np.int64)
        h, w = self.arr.shape
        dedans = (r >= 0) & (r < h) & (c >= 0) & (c < w)
        out = np.zeros(np.shape(lon), self.arr.dtype)
        out[dedans] = self.arr[r[dedans], c[dedans]]
        return out


def bornes_region():
    lo0, la0, lo1, la1 = REGION.bounds
    return lo0 - 0.5, max(la0 - 0.5, -90), lo1 + 0.5, min(la1 + 0.5, 90)


def lire_raster(chemin, nom, dtype=None):
    """Lit une grille lon/lat (GeoTIFF, grille ArcInfo…) avec rasterio, recadrée à la région."""
    lo0, la0, lo1, la1 = bornes_region()
    with rasterio.open(chemin) as ds:
        t = ds.transform
        w = from_bounds(lo0, la0, lo1, la1, t).round_offsets().round_lengths()
        w = w.intersection(rasterio.windows.Window(0, 0, ds.width, ds.height))
        arr = ds.read(1, window=w)
        nd = ds.nodata
    if dtype is not None:
        if nd is not None:
            arr = np.where(arr == nd, 0, arr)
        arr = np.clip(arr, 0 if np.issubdtype(dtype, np.unsignedinteger) else -32000,
                      255 if dtype == np.uint8 else 32000).astype(dtype)
    lon0 = t.c + (w.col_off + 0.5) * t.a
    lat0 = t.f + (w.row_off + 0.5) * t.e
    dire(f'  {nom} : {arr.shape[1]} × {arr.shape[0]} cases, pas {abs(t.a) * 3600:.0f}″')
    return Grille(arr, lon0, t.a, lat0, t.e, nom)


def lire_etopo():
    nc = os.path.join(SOURCES, 'ETOPO_2022_v1_60s_N90W180_surface.nc')
    tif = os.path.join(SOURCES, 'ETOPO_2022_v1_60s_N90W180_surface.tif')
    if os.path.isfile(nc):
        import netCDF4
        lo0, la0, lo1, la1 = bornes_region()
        with netCDF4.Dataset(nc) as ds:
            v = {k.lower(): k for k in ds.variables}
            klat = v.get('lat') or v.get('latitude') or v.get('y')
            klon = v.get('lon') or v.get('longitude') or v.get('x')
            kz = v.get('z') or v.get('elevation') or v.get('band1')
            lat = np.asarray(ds[klat][:], dtype=np.float64)
            lon = np.asarray(ds[klon][:], dtype=np.float64)
            rl = np.nonzero((lat >= la0) & (lat <= la1))[0]
            cl = np.nonzero((lon >= lo0) & (lon <= lo1))[0]
            zv = ds[kz]
            zv.set_auto_mask(False)
            z = zv[rl[0]:rl[-1] + 1, cl[0]:cl[-1] + 1]
        z = np.clip(np.rint(np.asarray(z, dtype=np.float32)), -32000, 32000).astype(np.int16)
        g = Grille(z, lon[cl[0]], lon[1] - lon[0], lat[rl[0]], lat[1] - lat[0], 'ETOPO')
        dire(f'  ETOPO : {z.shape[1]} × {z.shape[0]} cases, pas {abs(g.dlon) * 3600:.0f}″')
        return g
    if os.path.isfile(tif):
        return lire_raster(tif, 'ETOPO', np.int16)
    return None


def lire_koppen():
    # par ordre de préférence : 1 km, puis plus grossier
    motifs = ['koppen_geiger_0p00833333.tif', 'koppen_geiger_0p01.tif', 'koppen_geiger_0p1.tif',
              'koppen_geiger_0p5.tif']
    candidats = []
    d = os.path.join(SOURCES, 'koppen_geiger_tif')
    z = os.path.join(SOURCES, 'koppen_geiger_tif.zip')
    if os.path.isfile(z) and not os.path.exists(os.path.join(d, '.extrait')):
        # le zip contient toutes les périodes et scénarios : on n'extrait que 1991-2020
        try:
            with zipfile.ZipFile(z) as f:
                membres = [m for m in f.namelist() if '1991_2020' in m and m.endswith('.tif')]
                for motif in motifs:
                    m = [x for x in membres if x.endswith(motif)]
                    if m:
                        dire(f'extraction de {m[0]}')
                        f.extract(m[0], d)
                        break
            os.makedirs(d, exist_ok=True)
            open(os.path.join(d, '.extrait'), 'w').close()
        except zipfile.BadZipFile as e:
            dire(f'  koppen_geiger_tif.zip illisible ({e})')
    for motif in motifs:
        for base in (d, os.path.join(SOURCES, 'koppen'), SOURCES):
            candidats += [c for c in chercher(base, motif) if '1991_2020' in c or os.path.dirname(c) == SOURCES]
    if not candidats:
        return None
    g = lire_raster(candidats[0], 'Köppen-Geiger', np.uint8)
    g.arr[g.arr > 30] = 0                               # classes 1 à 30, le reste est de l'eau
    return g


def lire_glwd():
    d = extraire('GLWD_level3.zip')
    cands = []
    for base in [d, SOURCES]:
        if not base:
            continue
        cands += [os.path.dirname(p) for p in chercher(base, 'hdr.adf')]
        cands += [p for p in chercher(base, '*.tif') if 'glwd' in os.path.basename(p).lower()]
    if not cands:
        return None
    return lire_raster(cands[0], 'GLWD-3', np.uint8)


# =====================================================================================
#  Sources vectorielles
# =====================================================================================

def charger_ne(nom):
    d = extraire(f'ne_10m_{nom}.zip')
    shp = chercher(d, f'ne_10m_{nom}.shp')
    return shp[0] if shp else None


def charger_terres():
    terres = []
    for nom in ('land', 'minor_islands'):
        shp = charger_ne(nom)
        if not shp:
            dire(f'  ne_10m_{nom} absent' + (' : OBLIGATOIRE' if nom == 'land' else ''))
            continue
        n0 = len(terres)
        for rec, g in lire_shp(shp):
            terres += polygones(vers_carte(g))
        dire(f'  ne_10m_{nom} : {len(terres) - n0} polygones dans la carte')
    return terres


def charger_lacs():
    shp = charger_ne('lakes')
    lacs = []
    if not shp:
        dire('  ne_10m_lakes absent')
        return lacs
    for rec, g in lire_shp(shp):
        if 'reservoir' in str(rec.get('featurecla', '')).lower():
            continue                                    # pas de barrages en 1607
        nom = noms.nom_lac(rec.get('name') or None, rec.get('name_fr') or None)
        for p in polygones(vers_carte(g)):
            lacs.append((nom, p))
    dire(f'  ne_10m_lakes : {len(lacs)} polygones (réservoirs exclus)')
    return lacs


def charger_noms_fleuves():
    shp = charger_ne('rivers_lake_centerlines')
    out = []
    if not shp:
        dire('  ne_10m_rivers_lake_centerlines absent : fleuves sans nom')
        return out
    for rec, g in lire_shp(shp):
        nom = rec.get('name') or rec.get('name_en') or None
        if not nom:
            continue
        nom = noms.nom_fleuve(nom, rec.get('name_fr') or None)
        for l in lignes(vers_carte(g)):
            out.append((nom, l))
    dire(f'  noms de fleuves Natural Earth : {len(out)} lignes')
    return out


def code_biome(rec):
    """BIOME_NUM -> biome de FORMAT.md ; 99 = lac (bit lac, biome repris des voisins)."""
    nom = str(rec.get('eco_name', '')).strip().lower()
    if 'rock' in nom and 'ice' in nom:
        return 15
    if nom == 'lake':
        return 99
    try:
        b = int(float(rec.get('biome_num') or 0))
    except ValueError:
        return 0
    if 1 <= b <= 14:
        return b
    return {98: 99, 99: 15}.get(b, 0)


def charger_ecoregions():
    d = extraire('Ecoregions2017.zip')
    shp = chercher(d, 'Ecoregions2017.shp') or chercher(d, '*.shp')
    eco = []
    if not shp:
        dire(f'  Ecoregions2017 absent : biome {BIOME_DEFAUT} partout sur terre')
        return eco
    for rec, g in lire_shp(shp[0]):
        b = code_biome(rec)
        if b:
            eco += [(p, b) for p in polygones(vers_carte(g))]
    dire(f'  écorégions : {len(eco)} polygones')
    return eco


# =====================================================================================
#  Fleuves HydroRIVERS
# =====================================================================================

def classe_o(amont):
    for seuil, o in SEUILS_O:
        if amont > seuil:
            return o
    return 5


def lire_hydrorivers():
    """Renvoie {id: (next_down, amont, coords lon/lat Nx2)} pour les tronçons gardés."""
    troncons = {}
    lo0, la0, lo1, la1 = REGION.bounds
    for reg in ('na', 'ar', 'sa', 'eu', 'af'):
        d = extraire(f'HydroRIVERS_v10_{reg}_shp.zip')
        shp = chercher(d, '*.shp')
        if not shp:
            dire(f'  HydroRIVERS {reg} absent')
            continue
        try:
            col = colonnes_dbf(shp[0], ['HYRIV_ID', 'NEXT_DOWN', 'UPLAND_SKM'])
        except (KeyError, ValueError, IndexError) as e:
            dire(f'  HydroRIVERS {reg} : table illisible ou champs inattendus ({e}) : ignoré')
            continue
        sf = shapefile.Reader(shp[0])
        n0 = len(troncons)
        ks = np.nonzero(col['UPLAND_SKM'] >= SEUIL_AMONT)[0]
        gardes = [(int(k), int(col['HYRIV_ID'][k]), int(col['NEXT_DOWN'][k]), float(col['UPLAND_SKM'][k]))
                  for k in ks]
        for k, rid, nd, up in gardes:
            s = sf.shape(k)
            if not s.points:
                continue
            c = np.asarray(s.points, dtype=np.float64)
            if c[:, 0].max() < lo0 or c[:, 0].min() > lo1 or c[:, 1].max() < la0 or c[:, 1].min() > la1:
                continue
            troncons[rid] = (nd, up, c)
        sf.close()
        dire(f'  HydroRIVERS {reg} : {len(troncons) - n0} tronçons (amont >= {SEUIL_AMONT:.0f} km²)')
    return troncons


def chaines(troncons):
    """Chaîne les tronçons : chaque tronçon continue vers l'aval tant qu'il est le principal
    affluent (plus grand bassin) du tronçon aval. Renvoie des listes d'identifiants, amont -> aval."""
    amonts = {}
    for rid, (nd, up, _) in troncons.items():
        if nd in troncons:
            amonts.setdefault(nd, []).append(rid)
    principal = {d: max(l, key=lambda r: troncons[r][1]) for d, l in amonts.items()}
    suite = {}
    for rid, (nd, _, _) in troncons.items():
        if nd in troncons and principal[nd] == rid:
            suite[rid] = nd
    tetes = [r for r in troncons if r not in principal]       # aucun tronçon gardé en amont
    out = []
    for t in tetes:
        ch, r, vus = [t], t, {t}
        while r in suite and suite[r] not in vus:
            r = suite[r]
            ch.append(r)
            vus.add(r)
        out.append(ch)
    return out


def coords_chaine(ids, troncons):
    """Coordonnées lon/lat d'une chaîne, chaque tronçon orienté de l'amont vers l'aval."""
    morceaux = [troncons[r][2] for r in ids]
    res = []
    for k, c in enumerate(morceaux):
        if k + 1 < len(morceaux):
            n = morceaux[k + 1]
            # la fin du tronçon doit toucher le tronçon suivant
            dfin = min(np.hypot(*(c[-1] - n[0])), np.hypot(*(c[-1] - n[-1])))
            ddeb = min(np.hypot(*(c[0] - n[0])), np.hypot(*(c[0] - n[-1])))
            if ddeb < dfin:
                c = c[::-1]
        elif res:
            if np.hypot(*(c[-1] - res[-1][-1])) < np.hypot(*(c[0] - res[-1][-1])):
                c = c[::-1]
        res.append(c)
    return res


def nommer(points, arbre, noms_ne):
    """Nom Natural Earth le plus proche (moins de 8 km) de chaque point, ou None."""
    if arbre is None or not len(points):
        return [None] * len(points)
    pts = shapely.points(points)
    i_pt, i_ne = arbre.query_nearest(pts, max_distance=8.0, all_matches=False)
    out = [None] * len(points)
    for a, b in zip(i_pt, i_ne):
        out[a] = noms_ne[b][0]
    return out


def fabriquer_fleuves(boite):
    dire('fleuves HydroRIVERS')
    troncons = lire_hydrorivers()
    if not troncons:
        return []
    noms_ne = charger_noms_fleuves()
    arbre = STRtree([l for _, l in noms_ne]) if noms_ne else None
    lst = chaines(troncons)
    dire(f'  {len(troncons)} tronçons en {len(lst)} chaînes')
    fleuves = []
    for ids in lst:
        parts = coords_chaine(ids, troncons)
        # projection de chaque tronçon et point milieu pour le nom
        pj = [np.column_stack(prj(c[:, 0], c[:, 1])) for c in parts]
        milieux = np.array([p[len(p) // 2] for p in pj])
        n_tr = nommer(milieux, arbre, noms_ne)
        lg = np.array([np.hypot(*np.diff(p, axis=0).T).sum() for p in pj])
        # séries nommées de moins de 15 km oubliées (souvent un affluent qui frôle le
        # grand fleuve à la confluence et en prendrait le nom)
        if lg.sum() >= 15:
            k = 0
            while k < len(n_tr):
                e = k
                while e + 1 < len(n_tr) and n_tr[e + 1] == n_tr[k]:
                    e += 1
                if n_tr[k] is not None and lg[k:e + 1].sum() < 15:
                    for q in range(k, e + 1):
                        n_tr[q] = None
                k = e + 1
        # noms manquants : repris du tronçon nommé vers l'aval (sources que Natural Earth
        # ne trace pas), sinon vers l'amont
        for k in range(len(n_tr) - 2, -1, -1):
            if n_tr[k] is None:
                n_tr[k] = n_tr[k + 1]
        for k in range(1, len(n_tr)):
            if n_tr[k] is None:
                n_tr[k] = n_tr[k - 1]
        o_tr = [classe_o(troncons[r][1]) for r in ids]
        # coupe là où la classe ou le nom changent
        k = 0
        while k < len(ids):
            e = k
            while e + 1 < len(ids) and o_tr[e + 1] == o_tr[k] and n_tr[e + 1] == n_tr[k]:
                e += 1
            c = np.concatenate([pj[q] if q == k else pj[q][1:] for q in range(k, e + 1)])
            if e + 1 < len(ids):
                c = np.vstack([c, pj[e + 1][:1]])          # rejoint le morceau suivant
            if len(c) >= 2:
                g = shapely.clip_by_rect(LineString(c), *boite)
                ligne = LineString(c)
                for l in lignes(g):
                    a0, a1 = ligne.project(Point(l.coords[0])), ligne.project(Point(l.coords[-1]))
                    if a1 < a0:                                 # garde le sens source -> embouchure
                        l = l.reverse()
                    l = l.simplify(SIMPL_FLEUVES)
                    if l.length > 0.5:
                        fleuves.append({'n': n_tr[k], 'o': o_tr[k], 'l': l})
            k = e + 1
    # les morceaux découpés par le rectangle doivent garder le sens amont -> aval : clip_by_rect le garde
    fleuves.sort(key=lambda f: (f['o'], -f['l'].length))
    nommes = sum(1 for f in fleuves if f['n'])
    dire(f'  {len(fleuves)} lignes de fleuve, {nommes} nommées')
    return fleuves


# =====================================================================================
#  Rastérisation
# =====================================================================================

def rasteriser(formes, x0, y0, pas, h, w, all_touched=False, fond=0):
    """Rastérise [(géométrie km de jeu, valeur)] sur la grille (x0, y0) en haut à gauche."""
    if not formes:
        return np.full((h, w), fond, np.uint8)
    return features.rasterize(formes, out_shape=(h, w), transform=Affine(pas, 0, x0, 0, pas, y0),
                              fill=fond, dtype='uint8', all_touched=all_touched)


def decouper(arbre, geoms, valeurs, b):
    """Géométries intersectant la boîte b = (x0, y0, x1, y1), découpées à b."""
    if arbre is None:
        return []
    out = []
    for k in arbre.query(box(*b)):
        g = shapely.clip_by_rect(geoms[k], *b)
        if not g.is_empty:
            out.append((g, valeurs[k] if isinstance(valeurs, (list, tuple, np.ndarray)) else valeurs))
    return out


# --- état partagé avec les processus (rempli avant le fork) ---------------------------
D = {}


class Local:
    """Terres et grands lacs déjà découpés à une bande : les découpes par tuile restent rapides
    même pour les très grands polygones (Amériques, Eurasie)."""

    def __init__(self, b):
        self.t = [g for g, _ in decouper(D['a_terres'], D['terres'], 1, b)]
        self.l = [g for g, _ in decouper(D['a_glacs'], D['glacs'], 2, b)]
        self.at = STRtree(self.t) if self.t else None
        self.al = STRtree(self.l) if self.l else None
        shapely.prepare(self.t)

    def classe(self, i, j):
        b = box(i * TUILE, j * TUILE, (i + 1) * TUILE, (j + 1) * TUILE)
        if self.at is None:
            return '0'
        cand = self.at.query(b, predicate='intersects')
        if len(cand) == 0:
            return '0'
        if any(self.t[k].contains(b) for k in cand):
            if self.al is None or len(self.al.query(b, predicate='intersects')) == 0:
                return '1'
        return '2'

    def formes(self, b):
        """Terre = 1, grand lac = 2 (brûlé par-dessus), dans la boîte b."""
        return decouper(self.at, self.t, 1, b) + decouper(self.al, self.l, 2, b)


def blocs(a, k):
    h, w = a.shape
    return a.reshape(h // k, k, w // k, k).transpose(0, 2, 1, 3).reshape(h // k, w // k, k * k)


def mode_non_nul(b, vmax):
    """Valeur non nulle la plus fréquente sur le dernier axe (0 si aucune)."""
    comptes = np.stack([(b == v).sum(-1) for v in range(1, vmax + 1)], -1)
    m = comptes.argmax(-1) + 1
    return np.where(comptes.max(-1) > 0, m, 0).astype(np.uint8)


def remplir_proche(val, valide):
    """Remplace les cases non valides par la valeur valide la plus proche."""
    if valide.all() or not valide.any():
        return val
    _, (r, c) = ndimage.distance_transform_edt(~valide, return_indices=True)
    return val[r, c]


def coder_altitude(h):
    v = np.clip(np.rint(h), H_MIN, H_MAX).astype(np.int64) + 11000
    return (v >> 8).astype(np.uint8), (v & 255).astype(np.uint8)


def rgba(r, g, b):
    return np.dstack([r, g, b, np.full(r.shape, 255, np.uint8)])


def ecrire_png(chemin, arr):
    Image.fromarray(arr, 'RGBA').save(chemin, optimize=True)
    return os.path.getsize(chemin)


def traiter_bande(j):
    """Une rangée j de tuiles de la zone : grilles 1,5 km, tuiles, rangée de la couche 6 km."""
    i0, i1 = D['i0'], D['i1']
    nt = i1 - i0
    W, H, M = nt * N15, N15, 16
    xa, ya = i0 * TUILE, j * TUILE
    xs = xa + (np.arange(-M, W + M) + 0.5) * P15
    ys = ya + (np.arange(-M, H + M) + 0.5) * P15
    lon, lat = unprj(*np.meshgrid(xs, ys))
    c = (slice(M, M + H), slice(M, M + W))
    lonc, latc = lon[c], lat[c]

    # altitude à 1,5 km (bilinéaire)
    h15 = D['etopo'].bilineaire(lonc, latc) if D['etopo'] is not None else np.zeros((H, W), np.float32)

    # terre / grands lacs à 750 m
    bc = (xa, ya, xa + nt * TUILE, ya + TUILE)
    loc = Local((xa - 2, ya - 2, xa + nt * TUILE + 2, ya + TUILE + 2))
    t750 = rasteriser(loc.formes(bc), xa, ya, P15 / 2, 2 * H, 2 * W)
    terre_any = blocs(t750 > 0, 2).any(-1)

    # biomes (avec marge pour reprendre le biome voisin dans les trous)
    bm = (xa - M * P15, ya - M * P15, xa + nt * TUILE + M * P15, ya + TUILE + M * P15)
    if D['eco']:
        bio = rasteriser(decouper(D['a_eco'], D['eco_g'], D['eco_v'], bm), bm[0], bm[1], P15,
                         H + 2 * M, W + 2 * M)
        lac = bio[c] == 99
        valide = (bio >= 1) & (bio <= 15)
        bio = remplir_proche(bio, valide)[c] if valide.any() else np.full((H, W), BIOME_DEFAUT, np.uint8)
        bio = np.where((bio >= 1) & (bio <= 15), bio, BIOME_DEFAUT).astype(np.uint8)
    else:
        lac = np.zeros((H, W), bool)
        bio = np.full((H, W), BIOME_DEFAUT, np.uint8)
    bio = np.where(terre_any, bio, 0).astype(np.uint8)

    # lacs, marais, fleuves
    lac |= rasteriser(decouper(D['a_lacs'], D['lacs'], 1, bc), xa, ya, P15, H, W) > 0
    marais = np.zeros((H, W), bool)
    if D['glwd'] is not None:
        gl = D['glwd'].proche(lonc, latc)
        marais = (gl >= 4) & (gl <= 9)
        lac |= (gl == 1) | (gl == 3)                     # lacs et grands fleuves (pas les réservoirs)
    marais &= terre_any
    lac &= terre_any
    fl = rasteriser(decouper(D['a_fl'], D['fl'], 1, bc), xa, ya, P15, H, W, all_touched=True) > 0
    terrain = (bio | (marais.astype(np.uint8) << 5) | (lac.astype(np.uint8) << 6)
               | (fl.astype(np.uint8) << 7)).astype(np.uint8)

    # ---------- couche 6 km ----------
    hb = blocs(h15, 4)
    m, mx = hb.mean(-1), hb.max(-1)
    h6 = np.where(mx > 0, np.maximum(m, (m + mx) / 2), m)
    part = np.rint(blocs(t750 == 1, 8).mean(-1) * 255).astype(np.uint8)
    bio6 = mode_non_nul(blocs(bio, 4), 15)
    marais6 = blocs(marais, 4).sum(-1) >= 4
    lac6 = blocs(lac, 4).sum(-1) >= 4
    fl6 = blocs(fl, 4).any(-1)
    terrain6 = (bio6 | (marais6.astype(np.uint8) << 5) | (lac6.astype(np.uint8) << 6)
                | (fl6.astype(np.uint8) << 7)).astype(np.uint8)
    if D['koppen'] is not None:
        kg6 = mode_non_nul(blocs(D['koppen'].proche(lonc, latc), 4), 30)
        a_terre = part > 0
        kg6 = remplir_proche(kg6, kg6 > 0)
        kg6 = np.where(a_terre, kg6, 0).astype(np.uint8)
    else:
        kg6 = np.zeros_like(part)
    R6, G6_ = coder_altitude(h6)

    # ---------- tuiles ----------
    classes, octets, n_r, n_m = [], 0, 0, 0
    h15t = h15
    if D['arrondi'] > 1:                                # grands fonds arrondis : tuiles plus légères
        n = D['arrondi']
        h15t = np.where(h15 < -50, np.rint(h15 / n) * n, h15)
    Rr, Gr = coder_altitude(h15t)
    for k in range(nt):
        i = i0 + k
        cl = loc.classe(i, j)
        masque = None
        if cl == '2':
            x0, y0 = i * TUILE, j * TUILE
            v = rasteriser(loc.formes((x0, y0, x0 + TUILE, y0 + TUILE)), x0, y0, 0.5, N05, N05)
            masque = np.where(v == 1, 255, 0).astype(np.uint8)
            if masque.all():
                cl, masque = '1', None
            elif not masque.any():
                cl, masque = '0', None
        classes.append(cl)
        if D['sans_tuiles']:
            continue
        fr = os.path.join(D['dossier_t'], f'r_{i}_{j}.png')
        fm = os.path.join(D['dossier_t'], f'm_{i}_{j}.png')
        for f in (fr, fm):
            if os.path.exists(f):
                os.remove(f)
        if cl in '12':
            s = (slice(None), slice(k * N15, (k + 1) * N15))
            octets += ecrire_png(fr, rgba(Rr[s], Gr[s], terrain[s]))
            n_r += 1
        if cl == '2':
            z = np.zeros_like(masque)
            octets += ecrire_png(fm, rgba(masque, z, z))
            n_m += 1
    return {'j': j, 'relief': np.dstack([R6, G6_, terrain6]), 'climat': np.dstack([kg6, part]),
            'classes': ''.join(classes), 'octets': octets, 'n_r': n_r, 'n_m': n_m}


# =====================================================================================
#  cotes.json et fleuves.json
# =====================================================================================

def coder_ligne(coords):
    """[x0, y0, dx, dy, …] en dixièmes de km ; points consécutifs identiques retirés."""
    q = np.rint(np.asarray(coords)[:, :2] * 10).astype(np.int64)
    if len(q) > 1:
        garde = np.concatenate([[True], np.any(np.diff(q, axis=0) != 0, axis=1)])
        q = q[garde]
    d = np.vstack([q[:1], np.diff(q, axis=0)])
    return d.ravel().tolist()


def coder_anneau(anneau):
    c = np.asarray(anneau.coords)
    if len(c) > 1 and np.allclose(c[0], c[-1]):
        c = c[:-1]                                      # anneau fermé implicitement
    return coder_ligne(c) if len(c) >= 3 else None


def fabriquer_cotes(terres, glacs, boite):
    terre, lacs = [], []
    for p in terres:
        g = shapely.clip_by_rect(p, *boite)
        for q in polygones(g.simplify(SIMPL_COTES, preserve_topology=True)):
            if q.area < SURFACE_MIN:
                continue
            a = coder_anneau(q.exterior)
            if a:
                terre.append(a)
            for h in q.interiors:                       # trou dans la terre : mer intérieure
                if Polygon(h).area >= SURFACE_MIN and (a := coder_anneau(h)):
                    lacs.append({'n': None, 'p': a})
    for nom, p in glacs:
        g = shapely.clip_by_rect(p, *boite)
        for q in polygones(g.simplify(SIMPL_COTES, preserve_topology=True)):
            if q.area < SURFACE_MIN:
                continue
            a = coder_anneau(q.exterior)
            if a:
                lacs.append({'n': nom, 'p': a})
            for h in q.interiors:                       # île dans un lac
                if Polygon(h).area >= SURFACE_MIN and (a := coder_anneau(h)):
                    terre.append(a)
    return {'terre': terre, 'lacs': lacs}


# =====================================================================================
#  Programme principal
# =====================================================================================

SOURCES_JSON = [
    {'nom': 'Natural Earth 10 m (land, minor_islands, lakes, rivers_lake_centerlines)',
     'licence': 'domaine public', 'url': 'https://www.naturalearthdata.com'},
    {'nom': 'ETOPO 2022, 60 secondes (NOAA NCEI)', 'licence': 'domaine public',
     'url': 'https://doi.org/10.25921/fd45-gt74'},
    {'nom': 'HydroRIVERS v1.0 (Lehner et Grill 2013, HydroSHEDS)', 'licence': 'libre avec attribution',
     'url': 'https://www.hydrosheds.org'},
    {'nom': 'Ecoregions 2017 (Dinerstein et al. 2017, RESOLVE)', 'licence': 'CC-BY 4.0',
     'url': 'https://ecoregions.appspot.com'},
    {'nom': 'GLWD niveau 3 (Lehner et Döll 2004, WWF)', 'licence': 'libre pour usage non commercial',
     'url': 'https://www.worldwildlife.org/pages/global-lakes-and-wetlands-database'},
    {'nom': 'Köppen-Geiger 1991-2020, 1 km (Beck et al. 2023)', 'licence': 'CC-BY 4.0',
     'url': 'https://doi.org/10.1038/s41597-023-02549-6'},
]


def lire_png_existant(chemin, forme, defaut):
    if os.path.isfile(chemin):
        im = np.asarray(Image.open(chemin).convert('RGBA'))
        if im.shape[:2] == forme:
            return im.copy()
    return np.broadcast_to(np.array(defaut, np.uint8), forme + (4,)).copy()


def taille(chemin):
    return os.path.getsize(chemin) if os.path.isfile(chemin) else 0


def mo(n):
    return f'{n / 1e6:.1f} Mo'


def main():
    global SOURCES
    ap = argparse.ArgumentParser(description='Fabrique carte/monde/ (voir FORMAT.md).')
    ap.add_argument('--zone', help='x0,y0,x1,y1 en km de jeu (arrondi aux tuiles de 192 km)')
    ap.add_argument('--sans-tuiles', action='store_true', help="n'écrit pas carte/monde/t/")
    ap.add_argument('-j', type=int, default=os.cpu_count() or 1, help='processus en parallèle')
    ap.add_argument('--arrondi-mer', type=int, default=10, metavar='M',
                    help='dans les tuiles de 1,5 km, profondeurs au-delà de 50 m arrondies à M m '
                         '(10 par défaut, 1 = valeurs exactes) ; la couche 6 km reste exacte')
    ap.add_argument('--sortie', default=SORTIE, help='dossier de sortie (carte/monde par défaut)')
    ap.add_argument('--sources', default=SOURCES, help='dossier des sources (outils/carte/sources par défaut)')
    a = ap.parse_args()
    SOURCES = os.path.abspath(a.sources)
    dire(f'sources : {SOURCES}')

    if a.zone:
        x0, y0, x1, y1 = [float(v) for v in a.zone.split(',')]
        i0, j0 = max(0, int(x0 // TUILE)), max(0, int(y0 // TUILE))
        i1, j1 = min(TW, int(math.ceil(x1 / TUILE))), min(TH, int(math.ceil(y1 / TUILE)))
        if i1 <= i0 or j1 <= j0:
            sys.exit('zone vide')
        boite = (i0 * TUILE - MARGE_BOITE, j0 * TUILE - MARGE_BOITE,
                 i1 * TUILE + MARGE_BOITE, j1 * TUILE + MARGE_BOITE)
    else:
        i0, j0, i1, j1 = 0, 0, TW, TH
        boite = BOITE_CARTE
    dire(f'zone : tuiles i {i0}..{i1 - 1}, j {j0}..{j1 - 1} ({(i1 - i0) * (j1 - j0)} tuiles)')
    sortie = os.path.abspath(a.sortie)
    dossier_t = os.path.join(sortie, 't')
    os.makedirs(dossier_t, exist_ok=True)

    # ---------- sources ----------
    dire('lecture des sources vectorielles')
    terres = charger_terres()
    if not terres:
        sys.exit('ERREUR : ne_10m_land.zip est indispensable (lancer telecharger.py).')
    lacs = charger_lacs()
    glacs = [(n, p) for n, p in lacs if p.area >= SURFACE_MIN]
    eco = charger_ecoregions()
    fleuves = fabriquer_fleuves(boite)

    dire('lecture des grilles')
    etopo = lire_etopo()
    if etopo is None:
        dire('  ETOPO absent : altitude 0 partout (relief INUTILISABLE)')
    koppen = lire_koppen()
    if koppen is None:
        dire('  Köppen-Geiger absent : climat 0 partout')
    glwd = lire_glwd()
    if glwd is None:
        dire('  GLWD-3 absent : pas de marais')

    shapely.prepare(terres)
    D.update(
        i0=i0, i1=i1, sans_tuiles=a.sans_tuiles, arrondi=max(1, a.arrondi_mer), dossier_t=dossier_t,
        terres=terres, a_terres=STRtree(terres),
        glacs=[p for _, p in glacs], a_glacs=STRtree([p for _, p in glacs]) if glacs else None,
        lacs=[p for _, p in lacs], a_lacs=STRtree([p for _, p in lacs]) if lacs else None,
        eco=bool(eco), eco_g=[g for g, _ in eco], eco_v=[v for _, v in eco],
        a_eco=STRtree([g for g, _ in eco]) if eco else None,
        fl=[f['l'] for f in fleuves], a_fl=STRtree([f['l'] for f in fleuves]) if fleuves else None,
        etopo=etopo, koppen=koppen, glwd=glwd)

    # ---------- bandes ----------
    js = list(range(j0, j1))
    dire(f'traitement de {len(js)} bandes de tuiles sur {a.j} processus')
    relief = lire_png_existant(os.path.join(sortie, 'relief6.png'), (H6, W6), (42, 248, 0, 255)) \
        if a.zone else np.broadcast_to(np.array((42, 248, 0, 255), np.uint8), (H6, W6, 4)).copy()
    climat = lire_png_existant(os.path.join(sortie, 'climat6.png'), (H6, W6), (0, 0, 0, 255)) \
        if a.zone else np.broadcast_to(np.array((0, 0, 0, 255), np.uint8), (H6, W6, 4)).copy()
    ancien = None
    if a.zone and os.path.isfile(os.path.join(sortie, 'monde.json')):
        try:
            ancien = json.load(open(os.path.join(sortie, 'monde.json'), encoding='utf-8')).get('tuiles')
        except (ValueError, OSError):
            ancien = None
    tuiles = list(ancien if ancien and len(ancien) == TW * TH else '0' * (TW * TH))
    if not a.zone and not a.sans_tuiles:
        for f in glob.glob(os.path.join(dossier_t, '*.png')):
            os.remove(f)

    def recevoir(res):
        j = res['j']
        ya, xa = j * 32, i0 * 32                        # 32 cases de 6 km par tuile
        hh = min(32, H6 - ya)
        ww = min((i1 - i0) * 32, W6 - xa)
        if hh > 0 and ww > 0:
            relief[ya:ya + hh, xa:xa + ww, :3] = res['relief'][:hh, :ww]
            climat[ya:ya + hh, xa:xa + ww, :2] = res['climat'][:hh, :ww]
            climat[ya:ya + hh, xa:xa + ww, 2] = 0
        for k, cl in enumerate(res['classes']):
            tuiles[j * TW + i0 + k] = cl

    stats = {'octets': 0, 'n_r': 0, 'n_m': 0}
    t_b = time.time()
    if a.j > 1 and 'fork' in mp.get_all_start_methods():
        with mp.get_context('fork').Pool(a.j) as pool:
            for n, res in enumerate(pool.imap_unordered(traiter_bande, js), 1):
                recevoir(res)
                for k in stats:
                    stats[k] += res[k]
                dire(f'  bande {res["j"]:2d} finie ({n}/{len(js)}, {res["classes"].count("1")} pleines, '
                     f'{res["classes"].count("2")} côtières)')
    else:
        for n, j in enumerate(js, 1):
            res = traiter_bande(j)
            recevoir(res)
            for k in stats:
                stats[k] += res[k]
            dire(f'  bande {j:2d} finie ({n}/{len(js)}, {res["classes"].count("1")} pleines, '
                 f'{res["classes"].count("2")} côtières)')
    dire(f'bandes terminées en {time.time() - t_b:.0f} s')

    # ---------- écriture ----------
    tuiles = ''.join(tuiles)
    relief[..., 3] = 255
    climat[..., 3] = 255
    ecrire_png(os.path.join(sortie, 'relief6.png'), relief)
    ecrire_png(os.path.join(sortie, 'climat6.png'), climat)
    monde = {'v': 1, 'proj': constantes(), 'mw': int(MW), 'mh': int(MH), 'g': G6, 'tuile': TUILE,
             'tw': TW, 'th': TH, 'tuiles': tuiles, 'sources': SOURCES_JSON}
    with open(os.path.join(sortie, 'monde.json'), 'w', encoding='utf-8') as f:
        json.dump(monde, f, ensure_ascii=False, separators=(',', ':'))
    dire('cotes.json')
    cotes = fabriquer_cotes(terres, glacs, boite)
    with open(os.path.join(sortie, 'cotes.json'), 'w', encoding='utf-8') as f:
        json.dump(cotes, f, ensure_ascii=False, separators=(',', ':'))
    with open(os.path.join(sortie, 'fleuves.json'), 'w', encoding='utf-8') as f:
        json.dump({'fleuves': [{'n': fl['n'], 'o': fl['o'], 'p': coder_ligne(np.asarray(fl['l'].coords))}
                               for fl in fleuves]}, f, ensure_ascii=False, separators=(',', ':'))

    # ---------- bilan ----------
    print()
    tot_t = sum(taille(p) for p in glob.glob(os.path.join(dossier_t, '*.png')))
    for nom in ('monde.json', 'relief6.png', 'climat6.png', 'cotes.json', 'fleuves.json'):
        print(f'  {nom:14s} {mo(taille(os.path.join(sortie, nom))):>10s}')
    print(f'  t/ (zone)      {mo(stats["octets"]):>10s}  ({stats["n_r"]} reliefs, {stats["n_m"]} masques)')
    print(f'  t/ (total)     {mo(tot_t):>10s}')
    total = tot_t + sum(taille(os.path.join(sortie, n)) for n in
                        ('monde.json', 'relief6.png', 'climat6.png', 'cotes.json', 'fleuves.json'))
    print(f'  TOTAL          {mo(total):>10s}')
    print(f'  tuiles : {tuiles.count("0")} mer, {tuiles.count("1")} pleines, {tuiles.count("2")} côtières')
    print(f'  côtes : {len(cotes["terre"])} polygones de terre, {len(cotes["lacs"])} lacs ; '
          f'{len(fleuves)} lignes de fleuve')
    dire('terminé')


if __name__ == '__main__':
    main()
