#!/usr/bin/env python3
"""Télécharge les jeux de données de la carte dans outils/carte/sources/ (ignoré par git).

Chaque source est facultative : en cas d'échec, le script continue et dit à la fin
lesquelles manquent. Un fichier déjà présent (et valide) n'est pas retéléchargé.
Un fichier posé à la main sous le bon nom est accepté tel quel.

Usage : python3 outils/carte/telecharger.py [--seulement cle1,cle2] [--liste]
"""
import argparse
import json
import os
import sys
import time
import urllib.request
import zipfile

ICI = os.path.dirname(os.path.abspath(__file__))
SOURCES_DIR = os.path.join(ICI, 'sources')
AGENT = 'carte-pipeline/1.0 (python-urllib)'

NE = 'https://naciscdn.org/naturalearth/10m/physical/ne_10m_{}.zip'
HYDRORIVERS = 'https://data.hydrosheds.org/file/HydroRIVERS/HydroRIVERS_v10_{}_shp.zip'

# --- Adresses à vérifier si un téléchargement échoue ----------------------------------
# GLWD niveau 3 (WWF / Lehner et Döll 2004), grille ArcInfo dans un zip.
URL_GLWD3 = 'https://files.worldwildlife.org/wwfcmsprod/files/Publication/file/9slil0ww7t_GLWD_level3.zip'
# Köppen-Geiger 1991-2020 (Beck et al. 2023), article figshare 21789074.
# Le script interroge d'abord l'API figshare pour trouver koppen_geiger_tif.zip ;
# si l'API ne répond pas, il essaie cet identifiant de fichier (NON VÉRIFIÉ).
FIGSHARE_ARTICLE_KOPPEN = 21789074
URL_KOPPEN = 'https://ndownloader.figshare.com/files/45057352'
# ---------------------------------------------------------------------------------------

# (clé, URL, nom du fichier dans sources/, taille approximative en Mo, description)
SOURCES = [
    ('ne_land', NE.format('land'), 'ne_10m_land.zip', 5, 'Natural Earth 10 m, terres'),
    ('ne_iles', NE.format('minor_islands'), 'ne_10m_minor_islands.zip', 1, 'Natural Earth 10 m, petites îles'),
    ('ne_lacs', NE.format('lakes'), 'ne_10m_lakes.zip', 2, 'Natural Earth 10 m, lacs'),
    ('ne_fleuves', NE.format('rivers_lake_centerlines'), 'ne_10m_rivers_lake_centerlines.zip', 2,
     'Natural Earth 10 m, fleuves (noms)'),
    ('etopo', 'https://www.ngdc.noaa.gov/thredds/fileServer/global/ETOPO2022/60s/60s_surface_elev_netcdf/'
              'ETOPO_2022_v1_60s_N90W180_surface.nc',
     'ETOPO_2022_v1_60s_N90W180_surface.nc', 470, 'ETOPO 2022, 60 secondes, altitude de surface'),
    ('hydro_na', HYDRORIVERS.format('na'), 'HydroRIVERS_v10_na_shp.zip', 250, 'HydroRIVERS Amérique du Nord'),
    ('hydro_ar', HYDRORIVERS.format('ar'), 'HydroRIVERS_v10_ar_shp.zip', 150, 'HydroRIVERS Arctique nord-américain'),
    ('hydro_sa', HYDRORIVERS.format('sa'), 'HydroRIVERS_v10_sa_shp.zip', 300, 'HydroRIVERS Amérique du Sud'),
    ('hydro_eu', HYDRORIVERS.format('eu'), 'HydroRIVERS_v10_eu_shp.zip', 250, 'HydroRIVERS Europe et Moyen-Orient'),
    # L'Afrique de l'Ouest (Sénégal, Gambie, Niger) est dans le cadre de la carte.
    ('hydro_af', HYDRORIVERS.format('af'), 'HydroRIVERS_v10_af_shp.zip', 300, 'HydroRIVERS Afrique'),
    ('ecoregions', 'https://storage.googleapis.com/teow2016/Ecoregions2017.zip', 'Ecoregions2017.zip', 150,
     'Écorégions RESOLVE 2017'),
    ('glwd3', URL_GLWD3, 'GLWD_level3.zip', 10, 'GLWD niveau 3 (zones humides)'),
    ('koppen', URL_KOPPEN, 'koppen_geiger_tif.zip', 1500, 'Köppen-Geiger 1 km (Beck et al. 2023)'),
]

# Fichiers posés à la main acceptés à la place du téléchargement (chemins relatifs à sources/).
ALTERNATIVES = {
    'koppen': ['koppen/1991_2020/koppen_geiger_0p00833333.tif', 'koppen_geiger_0p00833333.tif',
               'koppen/1991_2020/koppen_geiger_0p1.tif', 'koppen_geiger_0p1.tif'],
    'glwd3': ['glwd_3', 'GLWD_level3/glwd_3', 'glwd_3.tif'],
    'etopo': ['ETOPO_2022_v1_60s_N90W180_surface.tif'],
}


def mo(n):
    return f'{n / 1e6:,.1f} Mo'.replace(',', ' ')


def fichier_valide(chemin):
    """Vérifie grossièrement le contenu (zip lisible, NetCDF/HDF5, pas une page HTML d'erreur)."""
    if not os.path.isfile(chemin) or os.path.getsize(chemin) < 1000:
        return False
    with open(chemin, 'rb') as f:
        tete = f.read(8)
    if chemin.endswith('.zip'):
        return zipfile.is_zipfile(chemin)
    if chemin.endswith('.nc'):
        return tete[:3] == b'CDF' or tete[:8] == b'\x89HDF\r\n\x1a\n'
    return not tete.lstrip().lower().startswith(b'<')


def url_koppen_par_api():
    """Cherche koppen_geiger_tif.zip dans l'article figshare (dernière version)."""
    api = f'https://api.figshare.com/v2/articles/{FIGSHARE_ARTICLE_KOPPEN}'
    try:
        req = urllib.request.Request(api, headers={'User-Agent': AGENT})
        with urllib.request.urlopen(req, timeout=60) as r:
            art = json.load(r)
        for f in art.get('files', []):
            if f.get('name') == 'koppen_geiger_tif.zip':
                return f.get('download_url')
    except Exception as e:  # l'API est un confort : on retombe sur URL_KOPPEN
        print(f'  (API figshare indisponible : {e} ; on essaie l\'adresse fixe)')
    return None


def telecharger(url, dest, essais=3):
    """Télécharge url vers dest (via dest.part), avec reprise et affichage de la progression."""
    part = dest + '.part'
    for essai in range(1, essais + 1):
        try:
            deja = os.path.getsize(part) if os.path.exists(part) else 0
            entetes = {'User-Agent': AGENT}
            if deja:
                entetes['Range'] = f'bytes={deja}-'
            req = urllib.request.Request(url, headers=entetes)
            with urllib.request.urlopen(req, timeout=120) as r:
                if deja and r.status != 206:      # le serveur ne reprend pas : on recommence
                    deja = 0
                total = r.headers.get('Content-Length')
                total = int(total) + deja if total else None
                t0, dernier = time.time(), 0.0
                with open(part, 'ab' if deja else 'wb') as f:
                    lu = deja
                    while True:
                        bloc = r.read(1 << 20)
                        if not bloc:
                            break
                        f.write(bloc)
                        lu += len(bloc)
                        now = time.time()
                        if now - dernier > 2:
                            dernier = now
                            vit = (lu - deja) / max(now - t0, 1e-6)
                            pct = f'{100 * lu / total:5.1f} %' if total else '   ?  '
                            print(f'\r  {pct}  {mo(lu)}  {mo(vit)}/s      ', end='', flush=True)
            print(f'\r  terminé : {mo(lu)}' + ' ' * 30)
            if total and lu < total:
                raise IOError(f'fichier incomplet ({lu} / {total} octets)')
            os.replace(part, dest)
            if not fichier_valide(dest):
                os.remove(dest)
                raise IOError('contenu invalide (page d\'erreur ou archive corrompue ?)')
            return
        except Exception as e:
            print(f'\n  échec (essai {essai}/{essais}) : {e}')
            if 'invalide' in str(e) and os.path.exists(part):
                os.remove(part)
            if essai < essais:
                time.sleep(5 * essai)
    raise IOError('abandon après plusieurs essais')


def main():
    ap = argparse.ArgumentParser(description='Télécharge les sources de la carte.')
    ap.add_argument('--seulement', help='clés séparées par des virgules (voir --liste)')
    ap.add_argument('--liste', action='store_true', help='affiche les sources et quitte')
    a = ap.parse_args()
    if a.liste:
        for cle, url, nom, taille, desc in SOURCES:
            print(f'{cle:11s} ~{taille:5d} Mo  {nom:42s} {desc}\n            {url}')
        return 0
    voulues = set(a.seulement.split(',')) if a.seulement else None
    os.makedirs(SOURCES_DIR, exist_ok=True)
    ok, echecs, deja = [], [], []
    t0 = time.time()
    for cle, url, nom, taille, desc in SOURCES:
        if voulues and cle not in voulues:
            continue
        dest = os.path.join(SOURCES_DIR, nom)
        print(f'[{cle}] {desc} (~{taille} Mo)')
        if fichier_valide(dest):
            print(f'  déjà là : {nom}')
            deja.append(cle)
            continue
        alt = [p for p in ALTERNATIVES.get(cle, []) if os.path.exists(os.path.join(SOURCES_DIR, p))]
        if alt:
            print(f'  fichier posé à la main trouvé : {alt[0]}')
            deja.append(cle)
            continue
        urls = [url]
        if cle == 'koppen':
            u = url_koppen_par_api()
            if u and u != url:
                urls.insert(0, u)
        for u in urls:
            print(f'  {u}')
            try:
                telecharger(u, dest)
                ok.append(cle)
                break
            except Exception as e:
                print(f'  ÉCHEC : {e}')
        else:
            echecs.append((cle, nom, urls[-1]))
    print(f'\nBilan ({time.time() - t0:.0f} s) : {len(ok)} téléchargées, {len(deja)} déjà présentes, '
          f'{len(echecs)} en échec.')
    for cle, nom, url in echecs:
        print(f'  MANQUE {cle} : poser le fichier à la main sous sources/{nom}  ({url})')
    if echecs:
        print('fabriquer.py fonctionne sans les sources facultatives (voir LISEZMOI.md).')
    return 1 if echecs else 0


if __name__ == '__main__':
    sys.exit(main())
