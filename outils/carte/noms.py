"""Noms français des grands fleuves et lacs (avec article), pour cotes.json et fleuves.json.

Les clés sont comparées après normalisation (minuscules, sans accents, sans les mots
« river », « rio », « lake »…), si bien que « St. Lawrence », « Saint Lawrence River »
ou « Fleuve Saint-Laurent » tombent sur la même entrée.
"""
import re
import unicodedata

_MOTS_VIDES = {'river', 'rio', 'rivier', 'riviere', 'fleuve', 'r', 'rivers', 'lake', 'lac', 'lago',
               'lagoa', 'laguna', 'loch', 'lough', 'see', 'sjon', 'ozero', 'of', 'the', 'de', 'du',
               'des', 'la', 'le', 'l', 'el', 'del', 'do', 'da', 'canal', 'fl', 'reka'}


def cle(nom):
    """Forme normalisée d'un nom pour la recherche dans les dictionnaires."""
    if not nom:
        return ''
    s = unicodedata.normalize('NFKD', str(nom)).encode('ascii', 'ignore').decode().lower()
    s = s.replace('st.', 'saint ').replace('ste.', 'sainte ')
    mots = [m for m in re.split(r'[^a-z0-9]+', s) if m and m not in _MOTS_VIDES]
    s = ' '.join(mots)
    return re.sub(r'\bst\b', 'saint', s)


_FLEUVES = {
    # Amérique du Nord
    'le Saint-Laurent': ['saint lawrence', 'saint laurent'],
    'le Mississippi': ['mississippi'],
    'le Missouri': ['missouri'],
    "l'Ohio": ['ohio'],
    "l'Hudson": ['hudson'],
    'la Delaware': ['delaware'],
    'le Potomac': ['potomac'],
    'la Susquehanna': ['susquehanna'],
    'le Connecticut': ['connecticut'],
    'la James': ['james'],
    'la Savannah': ['savannah'],
    "l'Alabama": ['alabama'],
    'le Tennessee': ['tennessee'],
    "l'Arkansas": ['arkansas'],
    'la rivière Rouge': ['red'],
    'le Rio Grande': ['grande', 'bravo', 'bravo norte', 'grande bravo'],
    'le Colorado': ['colorado'],
    'la Columbia': ['columbia'],
    'le Yukon': ['yukon'],
    'le Mackenzie': ['mackenzie'],
    'le Nelson': ['nelson'],
    'la Saskatchewan': ['saskatchewan'],
    "l'Outaouais": ['ottawa', 'outaouais'],
    'le Saguenay': ['saguenay'],
    'le Richelieu': ['richelieu'],
    'la Churchill': ['churchill'],
    # Amérique du Sud
    "l'Amazone": ['amazon', 'amazonas', 'amazone', 'solimoes'],
    "l'Orénoque": ['orinoco', 'orenoque'],
    'le Paraná': ['parana'],
    'le Río de la Plata': ['plata'],
    "l'Uruguay": ['uruguay'],
    'le Paraguay': ['paraguay'],
    'le Magdalena': ['magdalena'],
    'le São Francisco': ['sao francisco'],
    'le Tocantins': ['tocantins'],
    'la Madeira': ['madeira'],
    'le rio Negro': ['negro'],
    "l'Essequibo": ['essequibo'],
    # Afrique de l'Ouest
    'le Niger': ['niger'],
    'le Sénégal': ['senegal'],
    'la Gambie': ['gambia', 'gambie'],
    'la Volta': ['volta'],
    # Europe
    'le Tage': ['tagus', 'tajo', 'tejo'],
    'le Douro': ['douro', 'duero'],
    "l'Èbre": ['ebro'],
    'le Guadalquivir': ['guadalquivir'],
    'le Guadiana': ['guadiana'],
    'la Loire': ['loire'],
    'la Seine': ['seine'],
    'la Garonne': ['garonne'],
    'la Gironde': ['gironde'],
    'le Rhône': ['rhone'],
    'la Saône': ['saone'],
    'le Rhin': ['rhine', 'rhein', 'rhin', 'rijn'],
    'la Meuse': ['meuse', 'maas'],
    "l'Escaut": ['scheldt', 'escaut', 'schelde'],
    'la Tamise': ['thames'],
    'la Severn': ['severn'],
    'le Shannon': ['shannon'],
    "l'Elbe": ['elbe', 'labe'],
    'la Weser': ['weser'],
    "l'Oder": ['oder', 'odra'],
    'la Vistule': ['vistula', 'wisla'],
    'le Niémen': ['neman', 'nemunas', 'niemen'],
    'la Dvina': ['daugava', 'western dvina', 'zapadnaya dvina'],
    'le Danube': ['danube', 'donau', 'duna', 'dunarea', 'dunav'],
    'le Pô': ['po'],
    'le Tibre': ['tiber', 'tevere'],
    "l'Arno": ['arno'],
    'le Dniepr': ['dnieper', 'dnepr', 'dnipro'],
    'le Dniestr': ['dniester', 'dnister', 'nistru'],
    'le Don': ['don'],
    'la Volga': ['volga'],
    'la Dvina du Nord': ['northern dvina', 'severnaya dvina'],
}

_LACS = {
    'lac Supérieur': ['superior'],
    'lac Michigan': ['michigan'],
    'lac Huron': ['huron'],
    'lac Érié': ['erie'],
    'lac Ontario': ['ontario'],
    'lac Champlain': ['champlain'],
    'lac Saint-Jean': ['saint jean'],
    'lac Winnipeg': ['winnipeg'],
    'lac Manitoba': ['manitoba'],
    'lac des Bois': ['woods'],
    'lac Mistassini': ['mistassini'],
    "Grand lac de l'Ours": ['great bear'],
    'Grand lac des Esclaves': ['great slave'],
    'lac Athabasca': ['athabasca'],
    'Grand Lac Salé': ['great salt'],
    'lac Okeechobee': ['okeechobee'],
    'lac Nicaragua': ['nicaragua', 'cocibolca'],
    'lac Maracaibo': ['maracaibo'],
    'lac Titicaca': ['titicaca'],
    'lagune des Patos': ['patos'],
    'lac Ladoga': ['ladoga', 'ladozhskoye'],
    'lac Onega': ['onega', 'onezhskoye'],
    'lac Peïpous': ['peipus', 'chudskoye'],
    'lac Vänern': ['vanern'],
    'lac Vättern': ['vattern'],
    'lac Mälar': ['malaren'],
    'lac Léman': ['geneva', 'leman'],
    'lac de Constance': ['constance', 'bodensee'],
    'lac Balaton': ['balaton'],
    'lac Majeur': ['maggiore'],
    'lac de Garde': ['garda'],
    'lac Tchad': ['chad'],
}


def _inverser(d):
    r = {}
    for fr, alias in d.items():
        for a in alias + [fr]:
            r.setdefault(cle(a), fr)
    return r


FLEUVES_FR = _inverser(_FLEUVES)
LACS_FR = _inverser(_LACS)


def nom_fleuve(nom, nom_fr=None):
    """Nom français d'un fleuve : dictionnaire, sinon name_fr de Natural Earth, sinon le nom tel quel."""
    for n in (nom, nom_fr):
        k = cle(n)
        if k in FLEUVES_FR:
            return FLEUVES_FR[k]
    return (nom_fr or nom or None) or None


def nom_lac(nom, nom_fr=None):
    """Nom français d'un lac : dictionnaire, sinon « lac X » à partir de « Lake X » ou « X Lake »."""
    for n in (nom, nom_fr):
        k = cle(n)
        if k in LACS_FR:
            return LACS_FR[k]
    if nom_fr:
        return nom_fr
    if not nom:
        return None
    m = re.match(r'^(?:Lake|Lago|Lac|Loch|Lough)\s+(?:of\s+the\s+)?(.+)$', nom, re.I) \
        or re.match(r'^(.+?)\s+Lake$', nom, re.I)
    return f'lac {m.group(1)}' if m else nom
