#!/usr/bin/env python3
"""Fabrique les blocs de données des lieux de 1607 et des nations amérindiennes (src/campagne/110 à 112).

Sources (tri à la main, voir LISEZMOI.md) :
  europe.json     lieux d'Europe et des côtes atlantiques de l'Ancien Monde au printemps 1607, + sites fondés après 1607
  ameriques.json  lieux européens des Amériques au printemps 1607, + sites fondés de 1608 à 1713
  nations.json    nations amérindiennes vers 1607-1650 : territoire, villages, chef, caractère, désirs, cultures (SYL)

Le script :
  - applique les corrections de CORR (doublons, anachronismes) ;
  - vérifie chaque point sur la carte du monde (carte/monde : masque terre/mer à 500 m sur les côtes) :
    hors carte → retiré, en mer → poussé à terre (8 km au plus, sinon erreur) ;
  - repère les sites (fondés après 1607) qui tombent à moins de 15 km d'un lieu existant (champ « pres ») ;
  - écrit 110-lieux-1607.part, 111-nations-1607.part, 112-cultures-amerindiennes.part.
Puis : python3 outils/assembler.py && node outils/controle/controle.js seul=lieux

  python3 outils/lieux/fabriquer_lieux.py [--verifier]   (--verifier : n'écrit rien, échoue si les blocs diffèrent)
"""
import json, math, os, sys
ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ICI)
from terre import proj, land, near  # noqa: E402

SRC = os.path.join(ICI, '..', '..', 'src', 'campagne')
PUISSANCES = ['esp', 'por', 'fra', 'ang', 'hol', 'sue', 'dan']
NEUTRES = {'emp': 'Saint-Empire', 'pol': 'Pologne-Lituanie', 'sav': 'Savoie', 'vni': 'Venise', 'sui': 'Cantons suisses', 'mar': 'Maroc saadien',
           # lot 2 (europe-lot2.json)
           'pap': 'États pontificaux', 'tos': 'Toscane', 'gen': 'Gênes', 'man': 'Mantoue', 'par': 'Parme', 'mod': 'Modène', 'luc': 'Lucques',
           'urb': 'Urbin', 'lor': 'Lorraine'}

# ---------------------------------------------------------------- corrections du tri à la main
RENOMME = {('ameriques', 'valladolid'): 'valladolidmx', ('ameriques', 'carthagene'): 'carthageneind', ('ameriques', 'santacruz'): 'santacruzsi'}
RETIRE_LIEUX = {'ulua'}                          # San Juan de Ulúa : îlot devant Veracruz (dans la note de Veracruz)
RETIRE_SITES = {'mauritsstad', 'willemstad'}     # même havre que Recife / Santa Ana de Curaçao : prise, pas fondation
RETIRE_VILLAGES = {'tadoussac_innu', 'talimali', 'sanignacioguazu', 'yorkfactory', 'ohkayowingeh'}
VILLAGE_MAJ = {
    'loreto': {'id': 'pirapo', 'nom': 'Pirapó', 'note': 'teko\'a guarani du Pirapó (réduction de Loreto en 1610)'},
    'itapua': {'capitale': True, 'taille': 1},
    'sanmartin': {'id': 'ayacutu', 'nom': 'Ayacutu', 'note': 'chefferie utina (mission San Martín en 1608)'},
    'sanjuanpuerto': {'nom': 'San Juan del Puerto', 'note': 'chefferie mocama, mission franciscaine depuis 1587'},
    'halona': {'capitale': True},
}
# Tadoussac : lieu de rassemblement des Innus, poste de traite français saisonnier depuis 1600 (Chauvin) : un seul lieu, innu
LIEU_MAJ = {'tadoussac': {'maitre': 'inn', 'taille': 1, 'type': 'village', 'note': 'rassemblement innu, traite française saisonnière depuis 1600'}}
CAPITALE = {'inn': 'tadoussac', 'gua': 'itapua', 'pue': 'halona', 'apl': 'anhaica', 'cri': 'waskaganish'}
# guerres déjà ouvertes au printemps 1607 (entre nations ; contre une puissance : attitude très négative)
GUERRES = {'iro': ['hur', 'alg', 'inn'], 'hur': ['iro'], 'alg': ['iro'], 'inn': ['iro'], 'mik': ['abe'], 'abe': ['mik']}
# attitude de départ envers les puissances au printemps 1607 (−100 … 100) ; absent = 0 (pas encore de contact suivi)
ATT = {
    'hur': {'fra': 25}, 'alg': {'fra': 30}, 'inn': {'fra': 35}, 'mik': {'fra': 35},
    'abe': {'fra': 5, 'ang': -10}, 'pow': {'ang': -15}, 'tup': {'fra': 30, 'por': -40}, 'tim': {'esp': 15}, 'apl': {'esp': 5},
    'gua': {'esp': 10, 'por': -30}, 'cal': {'esp': -40}, 'pue': {'esp': -35}, 'apa': {'esp': -30}, 'itz': {'esp': -50},
    'chm': {'esp': -15}, 'map': {'esp': -80}, 'kal': {'esp': -50, 'fra': 5, 'ang': 0}, 'mus': {'esp': -10},
}


def charger():
    E = json.load(open(os.path.join(ICI, 'europe.json')))
    A = json.load(open(os.path.join(ICI, 'ameriques.json')))
    N = json.load(open(os.path.join(ICI, 'nations.json')))
    lieux, sites = [], []
    # lot 2 : lieux ajoutés après coup ; ils sont écrits à la fin de LIEUX_1607 pour ne pas décaler les numéros des anciens lieux
    for x in json.load(open(os.path.join(ICI, 'europe-lot2.json')))['lieux']:
        x['z'] = 'europe'; x['lot'] = 2; lieux.append(x)
    for nom, D in (('europe', E), ('ameriques', A)):
        for x in D['lieux']:
            x['id'] = RENOMME.get((nom, x['id']), x['id'])
            if x['id'] in RETIRE_LIEUX: continue
            x.update(LIEU_MAJ.get(x['id'], {}))
            x['z'] = nom; lieux.append(x)
        for x in D['sites']:
            x['id'] = RENOMME.get((nom, x['id']), x['id'])
            if x['id'] in RETIRE_SITES: continue
            x['z'] = nom; sites.append(x)
    for n in N['nations']:
        V = []
        for v in n['villages']:
            if v['id'] in RETIRE_VILLAGES: continue
            v.update(VILLAGE_MAJ.get(v['id'], {}))
            V.append(v)
        for x in lieux:  # lieu des listes européennes rendu à une nation (Tadoussac)
            if x['maitre'] == n['id']: V.append({'id': x['id'], 'nom': x['nom'], 'lon': x['lon'], 'lat': x['lat'], 'taille': x['taille'], 'note': x.get('note', ''), 'deja': True})
        if n['id'] in CAPITALE:
            for v in V: v['capitale'] = v['id'] == CAPITALE[n['id']]
        n['villages'] = V
        for v in V:
            if v.get('deja'): continue
            lieux.append({'id': v['id'], 'nom': v['nom'], 'lon': v['lon'], 'lat': v['lat'], 'maitre': n['id'], 'taille': v.get('taille', 0),
                          'port': False, 'type': 'village', 'fondation': None, 'note': v.get('note', ''), 'z': 'nations'})
    return lieux, sites, N


def placer(L, err, msg):
    """vérifie le point sur la carte ; le pousse à terre s'il tombe en mer (côte à 500 m)"""
    out = []
    for x in L:
        X, Y = proj(x['lon'], x['lat']); t = land(X, Y)
        if t is None: msg.append('hors carte, retiré : %s (%s)' % (x['nom'], x['id'])); continue
        if not t:
            r = near(X, Y, True, 8)
            if not r: err.append('en mer, aucune terre à 8 km : %s (%s)' % (x['nom'], x['id'])); continue
            X, Y = r[0], r[1]; msg.append('poussé à terre de %.1f km : %s' % (r[2], x['nom']))
        x['x'], x['y'] = X, Y; out.append(x)
    return out


def js(v):
    return json.dumps(v, ensure_ascii=False, separators=(',', ':'))


def r2(v):
    return round(v, 2)


def fabriquer():
    lieux, sites, N = charger()
    err, msg = [], []
    ids = {}
    for x in lieux + sites:
        if x['id'] in ids: err.append('id en double : ' + x['id'])
        ids[x['id']] = x
    nat = {n['id']: n for n in N['nations']}
    for x in lieux:
        if x['maitre'] not in PUISSANCES and x['maitre'] not in NEUTRES and x['maitre'] not in nat: err.append('maître inconnu %s : %s' % (x['maitre'], x['id']))
    for x in sites:
        if x['fondateur'] not in PUISSANCES: err.append('fondateur inconnu %s : %s' % (x['fondateur'], x['id']))
    lieux = placer(lieux, err, msg); sites = placer(sites, err, msg)
    # une capitale (taille 3) par puissance en Europe ; outre-mer, taille 3 = capitale de vice-royauté ou de colonie
    for p in PUISSANCES:
        c = [x['id'] for x in lieux if x['maitre'] == p and x['taille'] == 3 and x['z'] == 'europe']
        if len(c) > 1: err.append('plusieurs capitales pour %s : %s' % (p, c))
    # sites à moins de 15 km d'un lieu existant
    for s in sites:
        pres = [(math.hypot(x['x'] - s['x'], x['y'] - s['y']), x['id']) for x in lieux]
        pres = sorted(p for p in pres if p[0] < 15)
        s['pres'] = pres[0][1] if pres else None
    for n in N['nations']:
        for k in ('rivaux', 'allies'):
            for r in n[k]:
                if r not in nat and r not in PUISSANCES: err.append('%s de %s inconnu : %s' % (k, n['id'], r))
        if not any(v.get('capitale') for v in n['villages']): err.append('nation sans capitale : ' + n['id'])
        if n['trait'] not in ('fier', 'cupide', 'prudent', 'belliqueux', 'ambitieux', 'fidele'): err.append('trait inconnu : ' + n['id'])
    garde = {x['id'] for x in lieux}
    for n in N['nations']:
        n['villages'] = [v for v in n['villages'] if v['id'] in garde]

    # ---------------------------------------------------------------- 110 : lieux et sites
    TYPES = {'ville': 'v', 'port': 'v', 'fort': 'f', 'comptoir': 'c', 'mission': 'm', 'village': 'n', 'presidio': 'f'}
    L = ['/* ================= LIEUX DE 1607 (Brave New World, données) =================',
         '   Fabriqué par outils/lieux/fabriquer_lieux.py à partir de outils/lieux/*.json : ne pas modifier à la main.',
         '   LIEUX_1607 : lieux existant au printemps 1607, au format de PL (bloc 006) suivi de trois champs :',
         '     id, nom, longitude, latitude, maître, taille (0 village/poste, 1 bourg/fort, 2 ville, 3 capitale), options (p = port),',
         '     fondation (année, null si inconnue), genre (v ville, f fort, c comptoir, m mission, n village amérindien).',
         '     Maîtres : puissances (esp por fra ang hol sue dan), neutres d\'Europe (LIEUX_NEUTRES), nations amérindiennes (NATIONS_1607, bloc 111).',
         '   SITES_1607 : lieux fondés de 1608 à 1713, « sites favorables » à fonder (pas des villes de départ) :',
         '     id, nom, longitude, latitude, fondateur historique, taille visée, options (p = port), année de fondation, genre,',
         '     pres (id du lieu existant à moins de 15 km, sinon null : il faut alors l\'accord de son maître ou le prendre).',
         '   LIEUX_NOTES : une phrase par lieu ou site (id → texte), pour les infobulles et le journal.',
         '   Les points tombés en mer sur la carte du monde (côtes à 500 m) ont été poussés à terre de quelques km. */',
         'const LIEUX_NEUTRES=' + js({k: {'n': v} for k, v in NEUTRES.items()}) + ';',
         'const LIEUX_1607=[']
    ordre = {p: i for i, p in enumerate(PUISSANCES + list(NEUTRES) + list(nat))}
    lieux.sort(key=lambda x: (x.get('lot', 1), ordre[x['maitre']], -x['taille'], x['nom']))
    cur = None
    for x in lieux:
        if (x.get('lot', 1), x['maitre']) != cur:
            if x.get('lot', 1) > 1 and (cur is None or cur[0] != x['lot']):
                L.append(' // ======== lot %d : ajouts en fin de table, les numéros des lieux précédents ne changent pas ========' % x['lot'])
            cur = (x.get('lot', 1), x['maitre']); L.append(' // ' + ({'esp': 'Espagne', 'por': 'Portugal', 'fra': 'France', 'ang': 'Angleterre, Écosse, Irlande', 'hol': 'Provinces-Unies', 'sue': 'Suède', 'dan': 'Danemark-Norvège'}.get(cur[1]) or NEUTRES.get(cur[1]) or nat[cur[1]]['n']))
        fond = x.get('fondation')
        L.append(' ' + js([x['id'], x['nom'], r2(x['lon']), r2(x['lat']), x['maitre'], x['taille'], 'p' if x.get('port') else '', fond, TYPES.get(x['type'], 'v')]) + ',')
    L[-1] = L[-1].rstrip(',')
    L.append('];')
    L.append('const SITES_1607=[')
    sites.sort(key=lambda x: (x['fondation'], x['nom']))
    for x in sites:
        L.append(' ' + js([x['id'], x['nom'], r2(x['lon']), r2(x['lat']), x['fondateur'], x.get('taille_cible', 1), 'p' if x.get('port') else '', x['fondation'], TYPES.get(x['type'], 'v'), x['pres']]) + ',')
    L[-1] = L[-1].rstrip(',')
    L.append('];')
    notes = {x['id']: x['note'] for x in lieux + sites if x.get('note')}
    L.append('const LIEUX_NOTES=' + js(notes).replace('","', '",\n "') + ';')
    b110 = '\n'.join(L) + '\n'

    # ---------------------------------------------------------------- 111 : nations
    L = ['/* ================= NATIONS AMÉRINDIENNES VERS 1607 (Brave New World, données) =================',
         '   Fabriqué par outils/lieux/fabriquer_lieux.py à partir de outils/lieux/nations.json : ne pas modifier à la main.',
         '   Contrat convenu avec le fil « diplomatie amérindienne et traités » (blocs 140-149) :',
         '   id → {n nom, c couleur, cul culture (SYL, bloc 112), cap id du lieu capitale, vil ids des villages (LIEUX_1607),',
         '         chef, t caractère (DV_TR, bloc 077), w désirs (format DV_P + nouveaux types terres, armes, mission),',
         '         r rivaux, a amis (nations ou puissances), guerres (guerres ouvertes au printemps 1607),',
         '         att attitude de départ par puissance (−100…100, absente = 0), pop population, guerriers combattants,',
         '         terr territoire approximatif [[lon,lat],…] dessiné à la main (aucune donnée libre fiable pour 1607), src sources,',
         '         ethno nom propre, exo exonyme colonial, langue, eco économie, note}.',
         '   Les frontières sont floues et se chevauchent parfois (zones de chasse partagées, guerres) : c\'est voulu. */',
         'const NATIONS_1607={']
    for n in N['nations']:
        cap = next((v['id'] for v in n['villages'] if v.get('capitale')), None)
        if not cap: err.append('capitale hors carte : ' + n['id'])
        o = {'n': n['n'], 'c': n['couleur'], 'cul': n['cul'], 'cap': cap, 'vil': [v['id'] for v in n['villages']], 'chef': n['chef'], 't': n['trait'],
             'w': n['desirs'], 'r': n['rivaux'], 'a': n['allies'], 'guerres': GUERRES.get(n['id'], []), 'att': ATT.get(n['id'], {}),
             'pop': n['pop'], 'guerriers': n.get('guerriers'), 'terr': [[r2(a), r2(b)] for a, b in n['territoire']], 'src': '; '.join(n['sources']),
             'ethno': n.get('ethno'), 'exo': n.get('exo'), 'langue': n.get('langue'), 'eco': n.get('economie', []), 'note': n.get('note', '')}
        L.append(' ' + n['id'] + ':' + js(o) + ',')
    L[-1] = L[-1].rstrip(',')
    L.append('};')
    L.append('const NATIONS_SOURCES=' + js(N.get('sources_generales', [])) + ';')
    b111 = '\n'.join(L) + '\n'

    # ---------------------------------------------------------------- 112 : cultures
    L = ['/* ================= CULTURES AMÉRINDIENNES : NOMS DE VILLAGES (Brave New World, données) =================',
         '   Fabriqué par outils/lieux/fabriquer_lieux.py à partir de outils/lieux/nations.json : ne pas modifier à la main.',
         '   Syllabes tirées de fragments de vrais toponymes de chaque famille de langues, pour vName (bloc 012) : 1 ou 2 débuts + 1 fin.',
         '   Exemples tirés : ' + '; '.join('%s : %s' % (k, ', '.join(v[:3])) for k, v in N.get('syl_exemples', {}).items()) + ' */']
    for k, v in N['syl'].items():
        L.append('SYL.' + k + '=' + js(v) + ';')
    L.append('for(const k of ' + js(list(N['syl'])) + ')VPRE[k]=VPRE[k]||[\'\'];')
    b112 = '\n'.join(L) + '\n'
    return {'110-lieux-1607.part': b110, '111-nations-1607.part': b111, '112-cultures-amerindiennes.part': b112}, err, msg, lieux, sites, N


if __name__ == '__main__':
    B, err, msg, lieux, sites, N = fabriquer()
    for m in msg: print('  ' + m)
    from collections import Counter
    print('lieux de 1607 : %d (%s)' % (len(lieux), ', '.join('%s %d' % kv for kv in Counter(x['maitre'] for x in lieux if x['maitre'] in PUISSANCES).most_common())))
    print('villages amérindiens : %d, nations : %d, sites à fonder : %d (dont %d près d\'un lieu existant)' % (
        sum(1 for x in lieux if x['z'] == 'nations'), len(N['nations']), len(sites), sum(1 for s in sites if s['pres'])))
    if err:
        for e in err: print('ERREUR ' + e)
        sys.exit(1)
    diff = []
    for f, t in B.items():
        p = os.path.join(SRC, f)
        old = open(p, encoding='utf-8').read() if os.path.exists(p) else None
        if old != t:
            diff.append(f)
            if '--verifier' not in sys.argv: open(p, 'w', encoding='utf-8').write(t)
    print(('différents : ' if '--verifier' in sys.argv else 'écrits : ') + (', '.join(diff) or 'aucun'))
    if '--verifier' in sys.argv and diff: sys.exit(1)
