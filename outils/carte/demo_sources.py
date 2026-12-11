#!/usr/bin/env python3
"""Fabrique de petites sources synthétiques, aux mêmes formats et noms de champs que les vraies,
pour faire tourner fabriquer.py sans réseau.

Géographie inventée autour de la Manche : un continent grossier (France, Benelux, Ibérie),
une « Grande-Bretagne », deux petites îles, le lac Léman, la Loire, la Seine, le Rhin,
la Tamise, des marais, des Alpes et des Pyrénées.

Usage :
  python3 outils/carte/demo_sources.py                  (écrit outils/carte/sources_demo/)
  python3 outils/carte/fabriquer.py --sources outils/carte/sources_demo \\
          --zone 9000,2300,10200,3500 --sortie /tmp/monde_demo
"""
import argparse
import io
import os
import zipfile

import numpy as np
import shapefile
from shapely.geometry import Polygon, LineString, Point, box
from shapely.geometry.polygon import orient
import rasterio
from rasterio import features
from rasterio.transform import from_origin
from scipy import ndimage

ICI = os.path.dirname(os.path.abspath(__file__))

CONTINENT = [(-1.8, 43.4), (-1.2, 44.6), (-1.3, 46.2), (-2.3, 47.2), (-4.7, 47.9), (-4.8, 48.5),
             (-3.0, 48.8), (-1.6, 48.7), (-1.4, 49.7), (0.2, 49.5), (1.6, 50.2), (1.6, 50.9),
             (3.0, 51.3), (4.2, 52.0), (4.8, 53.0), (7.0, 53.6), (9.0, 54.0), (12.0, 54.2),
             (14.0, 54.0), (14.0, 42.0), (7.0, 43.5), (4.5, 43.4), (3.0, 42.5), (0.0, 40.0),
             (-9.0, 39.0), (-9.3, 43.2)]
BRETAGNE = [(-5.7, 50.0), (1.4, 51.2), (1.7, 52.7), (0.0, 53.5), (-0.5, 54.5), (-1.8, 55.8),
            (-3.0, 58.6), (-5.0, 58.6), (-6.0, 56.5), (-4.8, 54.8), (-3.2, 54.0), (-4.5, 53.3),
            (-4.6, 52.0), (-5.3, 51.7), (-3.5, 51.4)]

# fleuves : (nom Natural Earth ou None, tracé source -> embouchure, amont à la source, à l'embouchure)
FLEUVES = [
    ('Loire', [(4.0, 45.0), (2.9, 47.0), (1.9, 47.9), (0.7, 47.4), (-1.5, 47.2), (-2.2, 47.28)], 1500, 117000),
    (None, [(2.0, 46.0), (1.5, 46.8), (0.7, 47.4)], 2500, 13700),                  # « Cher », sans nom NE
    ('Seine', [(4.7, 47.8), (3.5, 48.5), (2.35, 48.85), (1.1, 49.4), (0.2, 49.45)], 2100, 78000),
    ('Rhine', [(8.6, 47.6), (7.6, 47.6), (8.2, 49.0), (7.6, 50.3), (6.8, 51.2), (6.0, 51.9), (4.1, 51.95)],
     36000, 185000),
    ('Thames', [(-2.0, 51.7), (-0.13, 51.5), (0.7, 51.5)], 2000, 9948),
    (None, [(-3.5, 57.4), (-2.1, 57.15)], 2200, 2800),                              # petit fleuve écossais
]


def anneau(pts):
    return orient(Polygon(pts), sign=-1.0)               # extérieur dans le sens horaire (shapefile)


def ellipse(lon, lat, rx, ry, n=48):
    t = np.linspace(0, 2 * np.pi, n, endpoint=False)
    return Polygon(np.column_stack([lon + rx * np.cos(t), lat + ry * np.sin(t)]))


def ecrire_shp(zip_chemin, nom_shp, type_geom, champs, objets):
    """objets : [(géométrie shapely, dict des champs)]. Écrit le shapefile dans un zip."""
    buf = {k: io.BytesIO() for k in ('shp', 'shx', 'dbf')}
    w = shapefile.Writer(shp=buf['shp'], shx=buf['shx'], dbf=buf['dbf'], shapeType=type_geom)
    for c in champs:
        w.field(*c)
    for g, rec in objets:
        if type_geom == shapefile.POLYGON:
            polys = list(g.geoms) if hasattr(g, 'geoms') else [g]
            parts = []
            for p in polys:
                p = orient(p, sign=-1.0)
                parts.append([list(c) for c in p.exterior.coords])
                parts += [[list(c) for c in h.coords] for h in p.interiors]
            w.poly(parts)
        else:
            w.line([[list(c) for c in g.coords]])
        w.record(**{c[0]: rec.get(c[0]) for c in champs})
    w.close()
    prj = ('GEOGCS["GCS_WGS_1984",DATUM["D_WGS_1984",SPHEROID["WGS_1984",6378137.0,298.257223563]],'
           'PRIMEM["Greenwich",0.0],UNIT["Degree",0.0174532925199433]]')
    with zipfile.ZipFile(zip_chemin, 'w', zipfile.ZIP_DEFLATED) as z:
        for k, b in buf.items():
            z.writestr(f'{nom_shp}.{k}', b.getvalue())
        z.writestr(f'{nom_shp}.prj', prj)


def ecrire_tif(chemin, arr, lon0, lat1, pas):
    with rasterio.open(chemin, 'w', driver='GTiff', width=arr.shape[1], height=arr.shape[0], count=1,
                       dtype=arr.dtype, crs='EPSG:4326', transform=from_origin(lon0, lat1, pas, pas),
                       compress='deflate') as ds:
        ds.write(arr, 1)


def grille_terre(lon0, lat1, pas, w, h):
    """Masque terre (lignes vers le sud) sur une grille lon/lat."""
    formes = [(Polygon(CONTINENT), 1), (Polygon(BRETAGNE), 1)]
    return features.rasterize(formes, out_shape=(h, w), transform=from_origin(lon0, lat1, pas, pas),
                              dtype='uint8') > 0


def main():
    ap = argparse.ArgumentParser(description='Sources synthétiques pour essayer fabriquer.py.')
    ap.add_argument('--dest', default=os.path.join(ICI, 'sources_demo'))
    a = ap.parse_args()
    d = a.dest
    os.makedirs(d, exist_ok=True)
    rng = np.random.default_rng(1607)

    # --- Natural Earth ---
    ne = [('featurecla', 'C', 32), ('scalerank', 'N', 4, 0), ('min_zoom', 'N', 6, 1)]
    ecrire_shp(os.path.join(d, 'ne_10m_land.zip'), 'ne_10m_land', shapefile.POLYGON, ne,
               [(Polygon(CONTINENT), {'featurecla': 'Land', 'scalerank': 0, 'min_zoom': 0}),
                (Polygon(BRETAGNE), {'featurecla': 'Land', 'scalerank': 0, 'min_zoom': 0})])
    ecrire_shp(os.path.join(d, 'ne_10m_minor_islands.zip'), 'ne_10m_minor_islands', shapefile.POLYGON, ne,
               [(ellipse(-3.0, 49.4, 0.08, 0.05), {'featurecla': 'Minor island', 'scalerank': 9}),
                (ellipse(-2.6, 49.6, 0.01, 0.008), {'featurecla': 'Minor island', 'scalerank': 9})])
    champs_lacs = ne + [('name', 'C', 64), ('name_alt', 'C', 64), ('name_fr', 'C', 64), ('admin', 'C', 64)]
    leman = ellipse(6.5, 46.4, 0.35, 0.06)
    ecrire_shp(os.path.join(d, 'ne_10m_lakes.zip'), 'ne_10m_lakes', shapefile.POLYGON, champs_lacs,
               [(leman, {'featurecla': 'Lake', 'name': 'Lake Geneva', 'name_fr': 'Lac Léman'}),
                (ellipse(-1.75, 47.08, 0.03, 0.02), {'featurecla': 'Lake', 'name': 'Lac de Grand-Lieu'}),
                (ellipse(6.3, 44.5, 0.08, 0.03), {'featurecla': 'Reservoir', 'name': 'Lac de Serre-Ponçon'}),
                (ellipse(-4.4, 57.25, 0.3, 0.04), {'featurecla': 'Lake', 'name': 'Loch Ness'})])
    champs_fl = ne + [('name', 'C', 64), ('name_alt', 'C', 64), ('name_fr', 'C', 64), ('rivernum', 'N', 6, 0)]
    ecrire_shp(os.path.join(d, 'ne_10m_rivers_lake_centerlines.zip'), 'ne_10m_rivers_lake_centerlines',
               shapefile.POLYLINE, champs_fl,
               [(LineString(p), {'featurecla': 'River', 'name': n, 'rivernum': k})
                for k, (n, p, _, _) in enumerate(FLEUVES) if n])

    # --- HydroRIVERS : tronçons d'environ 0,08°, du plus en amont vers l'aval ---
    champs_h = [('HYRIV_ID', 'N', 10, 0), ('NEXT_DOWN', 'N', 10, 0), ('MAIN_RIV', 'N', 10, 0),
                ('LENGTH_KM', 'N', 12, 2), ('DIST_DN_KM', 'N', 12, 1), ('DIST_UP_KM', 'N', 12, 1),
                ('CATCH_SKM', 'N', 15, 2), ('UPLAND_SKM', 'N', 15, 1), ('ENDORHEIC', 'N', 1, 0),
                ('DIS_AV_CMS', 'N', 15, 3), ('ORD_STRA', 'N', 2, 0), ('ORD_CLAS', 'N', 2, 0),
                ('ORD_FLOW', 'N', 2, 0), ('HYBAS_L12', 'N', 13, 0)]
    objets, prochain, troncons_par_fleuve = [], 20000001, []
    for n, pts, a0, a1 in FLEUVES:
        l = LineString(pts)
        k = max(2, int(l.length / 0.08))
        ds = np.linspace(0, l.length, k + 1)
        ids = []
        for q in range(k):
            seg = [l.interpolate(t) for t in np.linspace(ds[q], ds[q + 1], 4)]
            up = a0 * (a1 / a0) ** ((q + 1) / k)
            ids.append(prochain)
            objets.append([LineString([(p.x, p.y) for p in seg]),
                           {'HYRIV_ID': prochain, 'NEXT_DOWN': 0, 'MAIN_RIV': 0, 'LENGTH_KM': 8.0,
                            'UPLAND_SKM': round(up, 1), 'CATCH_SKM': 30.0, 'ENDORHEIC': 0,
                            'DIS_AV_CMS': round(up / 100, 3), 'ORD_STRA': 4, 'ORD_CLAS': 1, 'ORD_FLOW': 5,
                            'HYBAS_L12': 2120000000}])
            prochain += 1
        troncons_par_fleuve.append(ids)
    index = {o[1]['HYRIV_ID']: o for o in objets}
    for ids in troncons_par_fleuve:
        for a, b in zip(ids, ids[1:]):
            index[a][1]['NEXT_DOWN'] = b
        for o in (index[i] for i in ids):
            o[1]['MAIN_RIV'] = ids[-1]
    # affluent « Cher » : se jette dans le tronçon de la Loire qui contient son dernier point
    fin = Point(FLEUVES[1][1][-1])
    loire = troncons_par_fleuve[0]
    proche = min(loire, key=lambda i: index[i][0].distance(fin))
    index[troncons_par_fleuve[1][-1]][1]['NEXT_DOWN'] = proche
    # tronçons plus petits que le seuil (doivent être ignorés)
    objets.append([LineString([(3.0, 47.5), (3.1, 47.6)]), {'HYRIV_ID': prochain, 'NEXT_DOWN': 0,
                                                             'UPLAND_SKM': 150.0}])
    ecrire_shp(os.path.join(d, 'HydroRIVERS_v10_eu_shp.zip'), 'HydroRIVERS_v10_eu_shp/HydroRIVERS_v10_eu',
               shapefile.POLYLINE, champs_h, objets)

    # --- Écorégions RESOLVE 2017 (une bande de 9° à 9,6° E laissée vide exprès) ---
    champs_e = [('OBJECTID', 'N', 10, 0), ('ECO_NAME', 'C', 150), ('BIOME_NUM', 'N', 24, 15),
                ('BIOME_NAME', 'C', 254), ('REALM', 'C', 254), ('ECO_BIOME_', 'C', 254), ('NNH', 'N', 10, 0),
                ('ECO_ID', 'N', 10, 0), ('SHAPE_LENG', 'N', 24, 15), ('SHAPE_AREA', 'N', 24, 15),
                ('NNH_NAME', 'C', 64), ('COLOR', 'C', 7), ('COLOR_BIO', 'C', 7), ('COLOR_NNH', 'C', 7),
                ('LICENSE', 'C', 64)]
    eco = [(box(-10, 45, 9, 60), 4, 'Atlantic mixed forests', 'Temperate Broadleaf & Mixed Forests'),
           (box(-10, 38, 9, 45), 12, 'Iberian sclerophyllous and semi-deciduous forests',
            'Mediterranean Forests, Woodlands & Scrub'),
           (box(9.6, 38, 15, 60), 5, 'Alps conifer and mixed forests', 'Temperate Conifer Forests'),
           (box(-7, 56.5, -2, 59), 11, 'Scottish tundra (fictif)', 'Tundra'),
           (ellipse(6.9, 45.9, 0.4, 0.2), 98, 'Rock and Ice', 'N/A'),
           (leman.buffer(0.01), 98, 'Lake', 'N/A')]
    # dans le vrai fichier les écorégions ne se recouvrent pas : on retranche les petites des grandes
    petites = [g for g, b, _, _ in eco if b == 98]
    objets = []
    for k, (g, b, n, bn) in enumerate(eco):
        if b != 98:
            for p in petites:
                g = g.difference(p)
        objets.append((g, {'OBJECTID': k + 1, 'ECO_NAME': n, 'BIOME_NUM': float(b), 'BIOME_NAME': bn,
                           'REALM': 'Palearctic', 'ECO_ID': 600 + k, 'LICENSE': 'CC-BY 4.0'}))
    ecrire_shp(os.path.join(d, 'Ecoregions2017.zip'), 'Ecoregions2017', shapefile.POLYGON, champs_e, objets)

    # --- ETOPO 2022 60″ : NetCDF, mêmes variables (lat, lon, z), sous-région seulement ---
    import netCDF4
    pas = 1 / 60
    lon0, lon1, lat0, lat1 = -15.0, 20.0, 35.0, 62.0
    lon = lon0 + (np.arange(int((lon1 - lon0) / pas)) + 0.5) * pas
    lat = lat0 + (np.arange(int((lat1 - lat0) / pas)) + 0.5) * pas
    terre = grille_terre(lon0, lat1, pas, len(lon), len(lat))[::-1]       # lignes vers le nord
    LO, LA = np.meshgrid(lon, lat)
    bruit = ndimage.gaussian_filter(rng.standard_normal(terre.shape), 12) * 40
    bruit += ndimage.gaussian_filter(rng.standard_normal(terre.shape), 3) * 4
    relief = (120 + 500 * bruit.clip(-0.2, None)
              + 3800 * np.exp(-(((LO - 7.5) / 2.2) ** 2 + ((LA - 46.0) / 0.6) ** 2))
              + 2600 * np.exp(-(((LO - 0.5) / 2.0) ** 2 + ((LA - 42.7) / 0.25) ** 2))
              + 1000 * np.exp(-(((LO + 4.5) / 1.0) ** 2 + ((LA - 57.0) / 0.8) ** 2)))
    dist = ndimage.distance_transform_edt(~terre) * pas * 111
    fond = -np.minimum(4500, 20 + dist * 12 + 500 * np.clip(dist - 150, 0, None) / 50)
    z = np.where(terre, np.maximum(relief, 2), fond).astype(np.float32)
    nc = os.path.join(d, 'ETOPO_2022_v1_60s_N90W180_surface.nc')
    with netCDF4.Dataset(nc, 'w') as ds:
        ds.createDimension('lat', len(lat))
        ds.createDimension('lon', len(lon))
        v = ds.createVariable('lat', 'f8', ('lat',))
        v[:] = lat
        v.units = 'degrees_north'
        v = ds.createVariable('lon', 'f8', ('lon',))
        v[:] = lon
        v.units = 'degrees_east'
        v = ds.createVariable('z', 'f4', ('lat', 'lon'), zlib=True)
        v[:] = z
        v.units = 'meters'
        ds.title = 'ETOPO 2022 (DÉMO SYNTHÉTIQUE)'

    # --- Köppen-Geiger : zip avec 1991_2020/koppen_geiger_0p1.tif ---
    pk = 0.1
    w, h = int((lon1 - lon0) / pk), int((lat1 - lat0) / pk)
    t = grille_terre(lon0, lat1, pk, w, h)
    LA = lat1 - (np.arange(h) + 0.5)[:, None] * pk + 0 * np.arange(w)[None, :]
    LO = lon0 + (np.arange(w) + 0.5)[None, :] * pk + 0 * LA
    kg = np.where(LA < 44, 8, np.where(LO < 3, 15, 26))
    kg = np.where(np.exp(-(((LO - 7.5) / 1.2) ** 2 + ((LA - 46.0) / 0.4) ** 2)) > 0.5, 29, kg)
    kg = np.where(t, kg, 0).astype(np.uint8)
    tif = os.path.join(d, '_kg.tif')
    ecrire_tif(tif, kg, lon0, lat1, pk)
    with zipfile.ZipFile(os.path.join(d, 'koppen_geiger_tif.zip'), 'w') as zf:
        zf.write(tif, '1991_2020/koppen_geiger_0p1.tif')
        zf.write(tif, '2041_2070/ssp245/koppen_geiger_0p1.tif')
    os.remove(tif)

    # --- GLWD niveau 3 : la vraie archive contient une grille ArcInfo (glwd_3/hdr.adf) que
    #     GDAL ne sait pas écrire ; la démo met un GeoTIFF, lu de la même façon par rasterio ---
    pg = 1 / 120
    w, h = int((lon1 - lon0) / pg), int((lat1 - lat0) / pg)
    formes = [(ellipse(-2.2, 47.35, 0.15, 0.08), 4),        # Brière
              (ellipse(4.5, 52.3, 0.4, 0.15), 6),           # côte basse hollandaise
              (ellipse(-3.8, 58.3, 0.5, 0.15), 8),          # tourbières du Nord
              (ellipse(1.5, 46.6, 0.12, 0.1), 2),           # réservoir (ignoré)
              (leman, 1)]
    g3 = features.rasterize(formes, out_shape=(h, w), transform=from_origin(lon0, lat1, pg, pg), dtype='uint8')
    tif = os.path.join(d, '_glwd.tif')
    ecrire_tif(tif, g3, lon0, lat1, pg)
    with zipfile.ZipFile(os.path.join(d, 'GLWD_level3.zip'), 'w', zipfile.ZIP_DEFLATED) as zf:
        zf.write(tif, 'glwd_3/glwd_3.tif')
    os.remove(tif)

    for f in sorted(os.listdir(d)):
        p = os.path.join(d, f)
        if os.path.isfile(p):
            print(f'  {f:45s} {os.path.getsize(p) / 1e6:6.2f} Mo')
    print(f'Sources de démonstration écrites dans {d}')


if __name__ == '__main__':
    main()
