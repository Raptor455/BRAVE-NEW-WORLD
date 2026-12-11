"""Projection de la carte (voir FORMAT.md) : azimutale équivalente de Lambert sur la sphère.

Les mêmes formules que le moteur JS (`prj`, `unprj`), écrites en numpy pour travailler
sur des tableaux entiers. Tout est en km de jeu : x vers la droite, y vers le bas,
origine au coin haut gauche de la carte.
"""
import numpy as np

R = 6371.0                 # rayon de la sphère (km)
LON0, LAT0 = -40.0, 20.0   # centre de la projection (degrés)
X0, Y0 = -6700.0, 6600.0   # coin haut gauche en coordonnées projetées (km)
MW, MH = 11300.0, 14700.0  # taille de la carte (km)
G6 = 6                     # km par case de la couche d'ensemble
TUILE = 192                # km par tuile de détail
TW, TH = 59, 77            # tuiles en x, en y
W6, H6 = 1884, 2450        # taille de relief6.png / climat6.png

_P0 = np.radians(LAT0)
_SP0, _CP0 = np.sin(_P0), np.cos(_P0)


def prj(lon, lat):
    """(lon, lat) en degrés -> (x, y) en km de jeu. Accepte scalaires ou tableaux."""
    l = np.radians(np.asarray(lon, dtype=np.float64) - LON0)
    p = np.radians(np.asarray(lat, dtype=np.float64))
    sp, cp, cl = np.sin(p), np.cos(p), np.cos(l)
    d = 1.0 + _SP0 * sp + _CP0 * cp * cl
    k = np.sqrt(2.0 / np.maximum(d, 1e-12))   # l'antipode (d = 0) est rejeté au bord
    X = R * k * cp * np.sin(l)
    Y = R * k * (_CP0 * sp - _SP0 * cp * cl)
    return X - X0, Y0 - Y


def unprj(x, y):
    """(x, y) en km de jeu -> (lon, lat) en degrés (formule inverse standard, Snyder 24-16)."""
    X = np.asarray(x, dtype=np.float64) + X0
    Y = Y0 - np.asarray(y, dtype=np.float64)
    rho = np.hypot(X, Y)
    c = 2.0 * np.arcsin(np.clip(rho / (2.0 * R), -1.0, 1.0))
    sc, cc = np.sin(c), np.cos(c)
    with np.errstate(invalid='ignore', divide='ignore'):
        t = np.where(rho > 0, Y * sc * _CP0 / np.where(rho > 0, rho, 1.0), 0.0)
    lat = np.degrees(np.arcsin(np.clip(cc * _SP0 + t, -1.0, 1.0)))
    lon = LON0 + np.degrees(np.arctan2(X * sc, rho * _CP0 * cc - Y * _SP0 * sc))
    lon = (lon + 180.0) % 360.0 - 180.0
    return lon, lat


def distance_angulaire(lon, lat):
    """Distance angulaire (degrés) au centre de la projection."""
    l = np.radians(np.asarray(lon, dtype=np.float64) - LON0)
    p = np.radians(np.asarray(lat, dtype=np.float64))
    c = _SP0 * np.sin(p) + _CP0 * np.cos(p) * np.cos(l)
    return np.degrees(np.arccos(np.clip(c, -1.0, 1.0)))


def constantes():
    """Bloc "proj" de monde.json."""
    return {"type": "laea", "R": R, "lon0": LON0, "lat0": LAT0, "X0": X0, "Y0": Y0}
