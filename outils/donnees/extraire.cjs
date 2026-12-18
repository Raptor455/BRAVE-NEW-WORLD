#!/usr/bin/env node
/* Données 1607 en fichiers lisibles pour la simulation Godot.
   Relit les blocs gelés de l'ancien jeu (src/campagne) et les tables de lieux du projet Godot,
   puis écrit jeu/donnees/1607/*.json. Rien n'est saisi ici : tout vient des sources.

     node outils/donnees/extraire.cjs             écrit les fichiers
     node outils/donnees/extraire.cjs --verifier  échoue si les fichiers ne correspondent plus aux sources

   Schéma des fichiers : jeu/donnees/1607/LISEZMOI.md. */
'use strict';
const fs = require('fs'), path = require('path'), vm = require('vm');
const RACINE = path.resolve(__dirname, '..', '..');
const SORTIE = path.join(RACINE, 'jeu', 'donnees', '1607');
const VERSION = 1;
const SRC = 'src/campagne/';
const B = { regiments: '002-regiments.part', pike: '092-pike-shot-campagne.part', scen: '100-scenario-1607-lieux.part',
  depart: '101-scenario-1607-depart.part', lieux: '110-lieux-1607.part', nations: '111-nations-1607.part',
  cultures: '112-cultures-amerindiennes.part', march: '130-commerce-marchandises.part', reprise: '163-lieux-reprise.part',
  eff: '168-effectifs-1607.part', genie: '075-genie-materiel-ponts-machines-et-defense.part', branche: '113-lieux-1607-branchement.part', couronnes: '222-couronnes.part',
  flottes: '019-flottes.part', buts: '162-buts-et-fin.part' };
const GODOT = ['jeu'];   // le projet Godot (ex-prototypes/campagne31)

const lire = f => fs.readFileSync(path.join(RACINE, f), 'utf8');
const bloc = k => lire(SRC + B[k]);
function godot(f) { for (const d of GODOT) { const p = path.join(RACINE, d, f); if (fs.existsSync(p)) return fs.readFileSync(p, 'utf8'); }
  throw new Error('script Godot introuvable : ' + f); }

/* Valeur littérale (objet, tableau, appel) qui commence à la position i : on suit les parenthèses en sautant
   les chaînes et les commentaires, puis on l'évalue seule, sans rien exécuter d'autre du bloc. */
function litteral(t, i, quoi) {
  const debut = i, ouvre = '([{', ferme = ')]}'; let n = 0;
  for (; i < t.length; i++) {
    const c = t[i];
    if (c === '"' || c === "'" || c === '`') { for (i++; t[i] !== c; i++) if (t[i] === '\\') i++; continue; }
    if (c === '/' && t[i + 1] === '/') { i = t.indexOf('\n', i); continue; }
    if (c === '/' && t[i + 1] === '*') { i = t.indexOf('*/', i) + 1; continue; }
    if (ouvre.includes(c)) n++;
    else if (ferme.includes(c) && --n === 0) return vm.runInNewContext('(' + t.slice(debut, i + 1) + ')');
  }
  throw new Error('valeur non fermée : ' + quoi);
}
function apres(t, motif, quoi) {
  const m = motif.exec(t); if (!m) throw new Error('introuvable dans les sources : ' + quoi);
  return litteral(t, m.index + m[0].length - 1, quoi);
}
const constante = (k, nom) => apres(bloc(k), new RegExp('(^|[\\s;,])(const\\s+)?' + nom + '\\s*=\\s*[\\[{]', 'm'), nom + ' (' + B[k] + ')');
const table = (f, nom) => apres(godot(f).replace(/^\s*#.*$/gm, ''), new RegExp('^(const|var) ' + nom + '\\s*:=\\s*[\\[{]', 'm'), nom + ' (' + f + ')');
const nombre = (k, nom) => { const m = new RegExp('\\b' + nom + '=(-?[\\d.]+)').exec(bloc(k)); if (!m) throw new Error('introuvable : ' + nom); return +m[1]; };

// ---------------------------------------------------------------- lecture des sources
const BNW_P = constante('scen', 'BNW_P'), REGIONS = regions1607();
function regions1607() { const t = bloc('scen'), i = t.indexOf('REGIONS.push('); if (i < 0) throw new Error('introuvable : régions de 1607');
  const j = t.indexOf(')}', i); return vm.runInNewContext('[' + t.slice(i + 13, j) + ']'); }
const GEN = apres(bloc('depart'), /Object\.assign\(GEN,\{/, 'généraux');
const BNW_REL = constante('depart', 'BNW_REL'), BNW_ATT = constante('depart', 'BNW_ATT'), BNW_ARMEES = constante('depart', 'BNW_ARMEES'),
  BNW_FLOTTES = constante('depart', 'BNW_FLOTTES'), BNW_SUB = constante('depart', 'BNW_SUB'), BNW_TXT = constante('depart', 'BNW_TXT');
const LIEUX_NEUTRES = constante('lieux', 'LIEUX_NEUTRES'), LIEUX_1607 = constante('lieux', 'LIEUX_1607'),
  SITES_1607 = constante('lieux', 'SITES_1607'), LIEUX_NOTES = constante('lieux', 'LIEUX_NOTES');
const NATIONS_1607 = constante('nations', 'NATIONS_1607'), NATIONS_SOURCES = constante('nations', 'NATIONS_SOURCES');
const MCH = constante('march', 'MCH'), MCK = constante('march', 'MCK'), MCH_MINES = constante('march', 'MCH_MINES'),
  COM_SZ = constante('march', 'COM_SZ'), COM_MUL = constante('march', 'COM_MUL'), PIRD_ATL = constante('march', 'PIRD_ATL');
const UT = constante('regiments', 'UT'), PS_ARMEE = constante('pike', 'PS_ARMEE');
const EFF_1607 = constante('eff', 'EFF_1607'), EFF_PLAFOND = constante('eff', 'EFF_PLAFOND');
const MERS = apres(bloc('branche'), /for\(const \[a,b\] of \[/, 'liaisons de mer'), GRIS = apres(bloc('branche'), /LIEUX_NEUTRES\[k\]\.n,c:\[/, 'couleur des États neutres');
const STATUTS = constante('couronnes', 'statuts');
const SYL = {}; for (const m of bloc('cultures').matchAll(/^SYL\.(\w+)=/gm)) SYL[m[1]] = litteral(bloc('cultures'), m.index + m[0].length, 'SYL.' + m[1]);
const EXEMPLES = {}; { const m = /Exemples tirés : (.*?) \*\//.exec(bloc('cultures')); if (m) for (const e of m[1].split('; ')) { const [k, v] = e.split(' : '); EXEMPLES[k] = v.split(', '); } }
const LOT2 = JSON.parse(lire('outils/lieux/europe-lot2.json')).sources, NATIONS_JSON = JSON.parse(lire('outils/lieux/nations.json'));

// ---------------------------------------------------------------- mise en forme
const DETROITS = ['calais', 'helsingor'];   // premiers bouts des deux détroits, comme dans le bloc 113
const TAILLES = { 0: 'village ou poste', 1: 'bourg ou fort', 2: 'ville', 3: 'capitale' };
const GENRES = { v: 'ville', f: 'fort', c: 'comptoir', m: 'mission', n: 'village amérindien' };
const ETATS = { paix: 'paix', allie: 'alliance', guerre: 'guerre' };
const KINDS = { inf: 'infanterie', skirm: 'tirailleurs', cav: 'cavalerie', lcav: 'cavalerie légère', art: 'artillerie' };
const vide = o => { for (const k in o) if (o[k] === undefined || o[k] === null && k !== 'fondation') delete o[k]; return o; };

function puissances() {
  const P = {};
  for (const k in BNW_P) { const p = BNW_P[k], t = BNW_TXT[k] || {};
    P[k] = vide({ nom: p.n, couleur: p.c, couleur_css: p.css, capitale: p.cap, tresor: p.gold, jouable: !!p.j, revenu_des_villes: p.eco,
      souverain: BNW_SUB[k], accroche: t.t, situation: t.d, generaux: GEN[k] }); }
  const villes = {}; for (const r of LIEUX_1607) if (LIEUX_NEUTRES[r[4]]) villes[r[4]] = (villes[r[4]] || 0) + 1;
  const neutres = {}; for (const k in LIEUX_NEUTRES) neutres[k] = { nom: LIEUX_NEUTRES[k].n, couleur: GRIS, lieux: villes[k] || 0, reste_neutre: (villes[k] || 0) >= 3 };
  return { version: VERSION,
    sources: [SRC + B.scen + ' (BNW_P)', SRC + B.depart + ' (GEN, BNW_REL, BNW_ARMEES, BNW_FLOTTES, BNW_SUB, BNW_TXT)',
      SRC + B.lieux + ' (LIEUX_NEUTRES)', SRC + B.branche + ' (couleur des États neutres)', SRC + B.reprise + ' (règle des États neutres d\'au moins 3 villes)',
      SRC + B.couronnes + ' (statuts des liens avec une couronne)',
      'Repères cités dans le code : cessez-le-feu Espagne–Provinces-Unies du 24 avril 1607, trêve de Douze Ans (1609), Union ibérique depuis 1580, paix de Vervins (1598) et de Londres (1604).'],
    puissances: P,
    relations: BNW_REL.map(r => ({ a: r[0], b: r[1], etat: ETATS[r[2]] || r[2] })),
    armees: BNW_ARMEES.map(a => vide({ puissance: a[0], lieu: a[1], regiments: a[2], general: a[3], moral: a[4] && a[4].mor,
      composition: a[4] && a[4].spec && Object.fromEntries(a[4].spec) })),
    flottes: BNW_FLOTTES.map(f => ({ puissance: f[0], port: f[1], nom: f[3], navires: f[2] })),
    etats_neutres: neutres,
    liens_de_couronne: STATUTS };
}

function lieux() {
  const L = LIEUX_1607.map(r => vide({ id: r[0], nom: r[1], lon: r[2], lat: r[3], maitre: r[4], taille: r[5], port: r[6].includes('p'),
    fondation: r[7], genre: r[8], note: LIEUX_NOTES[r[0]] }));
  const S = SITES_1607.map(r => vide({ id: r[0], nom: r[1], lon: r[2], lat: r[3], fondateur: r[4], taille: r[5], port: r[6].includes('p'),
    annee: r[7], genre: r[8], pres: r[9], note: LIEUX_NOTES[r[0]] }));
  const ici = new Set(L.map(l => l.id)), mer = MERS.filter(m => ici.has(m[0]) && ici.has(m[1]));   // même filtre que le bloc 113
  return { version: VERSION,
    sources: [SRC + B.lieux + ' (LIEUX_1607, SITES_1607, LIEUX_NOTES), lui-même fabriqué depuis outils/lieux/*.json (listes établies à la main, doutes notés dans ces fichiers)',
      SRC + B.scen + ' (régions de 1607)', SRC + B.branche + ' (liaisons de mer et détroits)', ...Object.values(LOT2)],
    tailles: TAILLES, genres: GENRES,
    lieux: L, sites: S, liaisons_maritimes: mer.filter(m => !DETROITS.includes(m[0])), detroits: mer.filter(m => DETROITS.includes(m[0])), regions: REGIONS.map(r => ({ nom: r[0], lon: r[1], lat: r[2] })) };
}

function localites() {
  const A = table('atlas240.gd', 'LIEUX'), R = table('royaume210.gd', 'LIEUX'), P = table('lieux180.gd', 'LIEUX');
  // Normandie, Picardie, Île-de-France : les places fortes de niveau 1 de l'ancien moteur (controle190.cjs).
  const F180 = new Set(lire('jeu/outils/controle190.cjs').match(/const forts=new Set\('([^']+)'/)[1].split(' '));
  const fr = (r, fort) => vide({ id: r[0], nom: r[1], lon: r[2], lat: r[3], pays: 'fra', region: r[4], province: r[5], genre: r[6], bien: r[7], fort: fort ? r[8] : (F180.has(r[0]) ? 1 : 0) });
  return { version: VERSION,
    sources: ['lieux180.gd et pilote180.gd (Normandie, Picardie, Île-de-France ; repères dans SOURCES180.md ; places fortes de jeu/outils/controle190.cjs)', 'royaume210.gd (reste du royaume ; SOURCES210.md)',
      'atlas240.gd (Europe hors de France ; EUROPE250.md)',
      'Positions approximatives choisies à la main. Les provinces sont des regroupements de jeu, pas des limites historiques exactes.'],
    pays: Object.assign({ fra: 'France' }, table('atlas240.gd', 'PAYS')),
    regions_de_france: Object.assign({}, table('pilote180.gd', 'REGIONS'), table('royaume210.gd', 'REGIONS')),
    genres: table('pilote180.gd', 'TYPES'),
    lieux: [...P.map(r => fr(r, 0)), ...R.map(r => fr(r, 1)),
      ...A.map(r => ({ id: r[0], nom: r[1], lon: r[2], lat: r[3], pays: r[4], province: r[5], genre: r[6], bien: r[7], fort: r[8] }))],
    routes: [...table('lieux180.gd', 'ROUTES'), ...table('royaume210.gd', 'ROUTES'), ...table('atlas240.gd', 'ROUTES')] };
}

function nations() {
  const N = {};
  for (const k in NATIONS_1607) { const n = NATIONS_1607[k], att = Object.keys(n.att || {}).length ? n.att : BNW_ATT[k] || {};
    N[k] = vide({ nom: n.n, nom_propre: n.ethno, exonyme: n.exo, couleur: n.c, culture: n.cul, langue: n.langue, capitale: n.cap, villages: n.vil,
      chef: n.chef, caractere: n.t, desirs: n.w.map(w => vide({ type: w[0], cible: w[1] })), rivaux: n.r, amis: n.a, guerres: n.guerres,
      attitudes: att, population: n.pop, guerriers: n.guerriers, economie: n.eco, territoire: n.terr, note: n.note, sources: n.src }); }
  return { version: VERSION,
    sources: [SRC + B.nations + ' (NATIONS_1607), fabriqué depuis outils/lieux/nations.json', SRC + B.depart + ' (BNW_ATT : attitude quand la nation n\'en donne pas)', ...NATIONS_SOURCES],
    doutes: NATIONS_JSON.doutes, nations: N };
}

function cultures() {
  const C = {}; for (const k in SYL) C[k] = vide({ debuts: SYL[k][0], fins: SYL[k][1], exemples: EXEMPLES[k],
    nations: Object.keys(NATIONS_1607).filter(n => NATIONS_1607[n].cul === k) });
  return { version: VERSION,
    sources: [SRC + B.cultures + ' (SYL), fabriqué depuis outils/lieux/nations.json : fragments de vrais toponymes de chaque famille de langues'],
    regle: 'Nom d\'un village : un ou deux débuts suivis d\'une fin.', cultures: C };
}

function marchandises() {
  const M = {}; for (const k in MCH) { const m = MCH[k];
    M[k] = vide({ nom: m.n, nom_en_phrase: m.l, unite: m.u, prix: m.p, volume_de_saturation: m.K, couleur: m.c, description: m.d, vendue_en_europe: MCK.includes(k), production: COM_MUL[k] }); }
  const P = {}; for (const k in PIRD_ATL) P[k] = { nom: PIRD_ATL[k].n, chefs: PIRD_ATL[k].chefs, repaires: PIRD_ATL[k].sites.map(s => ({ nom: s[2], lon: s[0], lat: s[1] })) };
  return { version: VERSION,
    sources: [SRC + B.march + ' (MCH, MCK, MCH_MINES, COM_SZ, COM_MUL, PIRD_ATL, AMER_LON)',
      'L\'aptitude d\'un lieu à produire (climat de Köppen-Geiger, codes de Beck et al. 2023, et biome) est une règle, pas une donnée : fonction comApt du même bloc, à porter avec le commerce.'],
    marchandises: M, production_par_taille: COM_SZ, longitude_des_ameriques: nombre('march', 'AMER_LON'),
    mines_d_argent: MCH_MINES.map(m => ({ nom: m[2], lon: m[0], lat: m[1] })), pirates: P };
}

function effectifs() {
  const MEN_K = nombre('genie', 'MEN_K');   // échelle générale des effectifs, que le bloc 168 remplace pour les unités de EFF_1607
  const U = {}; for (const k in UT) { const u = UT[k]; if (!EFF_1607[k] && u.k !== 'art') continue;
    U[k] = vide({ nom: u.n, hommes: u.men * (EFF_1607[k] || MEN_K), cout: u.cost, genre: KINDS[u.k] || u.k, garnison: u.gar ? true : undefined }); }
  const A = {}; for (const k in PS_ARMEE) A[k] = { nom: PS_ARMEE[k].n, composition: PS_ARMEE[k].armee };
  return { version: VERSION,
    sources: [SRC + B.regiments + ' (UT : unités Pike & Shot seulement)', SRC + B.genie + ' (MEN_K : échelle des effectifs, gardée par l\'artillerie)', SRC + B.eff + ' (EFF_1607, EFF_POP, EFF_PLAFOND, EFF_GUERRE : effectifs historiques, choix de Baptiste)',
      SRC + B.pike + ' (PS_ARMEE : armées types vers 1640-1700)',
      'Repères du code : régiment de ligne de 1 200 hommes (dix compagnies de 120), tercio de 1 500, compagnie de garnison de 240, milice bourgeoise de 120, compagnie franche de 120 outre-mer.'],
    unites: U, armees_types: A, echelle_des_hommes_mobilisables: nombre('eff', 'EFF_POP'),
    plafond_regiments_ia: EFF_PLAFOND, plafond_en_guerre: nombre('eff', 'EFF_GUERRE') };
}

function navires() {
  const SHIP = apres(bloc('flottes'), /const SHIP=MONDE\?\{/, 'SHIP (navires de 1607)');
  const V = {}; for (const k in SHIP) V[k] = { nom: SHIP[k].n, un: SHIP[k].one, prix: SHIP[k].cost, entretien: SHIP[k].up, chantier: SHIP[k].d };
  return { version: VERSION, sources: [SRC + B.flottes + ' (SHIP, partie MONDE : navires de 1607)'],
    note: 'prix : or par navire à la commande ; entretien : or par mois et par navire, moitié au port ; chantier : jours de construction.',
    navires: V };
}

function buts() {
  const BUTS = constante('buts', 'BUTS'), BUTS_V = constante('buts', 'BUTS_V');
  const P = {}; for (const p in BUTS) P[p] = { fin: BUTS[p].fin, buts: BUTS[p].o.map(o => vide({ id: o.id, nom: o.n, texte: o.d, sorte: o.k,
    zone: o.z, quantite: o.q, part: o.pct, lieux: o.ids, nouveaux: o.neuf ? true : undefined })) };
  return { version: VERSION, sources: [SRC + B.buts + ' (BUTS, BZ, BUTS_V, BUTS_SEUILS, BUTS_FIN)', 'Paix d’Utrecht, 11 avril 1713'],
    note: 'Cinq buts de 20 points par puissance jouable. sorte : etab (établissements dans une zone), lieux (lieux tenus), garder (part des lieux de départ dans une zone), commerce (or par an), premier (premier revenu de commerce hors argent des Indes), traites (nations amérindiennes liées), flotte (vaisseaux, galions et frégates). zones : [ouest, est, sud, nord] en degrés.',
    fin: { date: '1713-04-11', jours_ancien_jeu: nombre('buts', 'BUTS_FIN') },
    seuils: constante('buts', 'BUTS_SEUILS').map(([points, v]) => ({ points, verdict: v, titre: BUTS_V[v][0], texte: BUTS_V[v][1] })),
    zones: constante('buts', 'BZ'), puissances: P };
}

/* JSON lisible : une valeur courte tient sur une ligne, le reste est indenté. */
function ecrit(v, marge = '') {
  const court = JSON.stringify(v);
  if (v === null || typeof v !== 'object' || court.length + marge.length <= 240) return court;
  const m = marge + ' ';
  if (Array.isArray(v)) return '[\n' + v.map(x => m + ecrit(x, m)).join(',\n') + '\n' + marge + ']';
  return '{\n' + Object.keys(v).map(k => m + JSON.stringify(k) + ': ' + ecrit(v[k], m)).join(',\n') + '\n' + marge + '}';
}

// ---------------------------------------------------------------- contrôles de cohérence
// Termes de l'Antiquité interdits. Restent permis car ils existent en 1607 : Rome (ville du pape), Carthagène, le Sénat de Savoie.
const ANTIQUE = /(?<!\p{L})(Carthage|carthaginois\p{L}*|puniques?|consuls?|légions?|légionnaires?|Hannibal|Scipion|éléphants?|vélites|trirèmes?|numides?|gaulois\p{L}*|romaine?s?|libyen\p{L}*|ibères?)(?!\p{L})|"(rom|car)"/iu;
function controles(F) {
  const E = [], ids = new Set(), P = F['puissances.json'], L = F['lieux.json'], N = F['nations.json'].nations;
  for (const l of L.lieux) { if (ids.has(l.id)) E.push('lieu en double : ' + l.id); ids.add(l.id); }
  const maitres = new Set([...Object.keys(P.puissances), ...Object.keys(P.etats_neutres), ...Object.keys(N)]);
  for (const l of L.lieux) if (!maitres.has(l.maitre)) E.push('maître inconnu : ' + l.id + ' → ' + l.maitre);
  for (const s of L.sites) { if (ids.has(s.id)) E.push('site déjà lieu : ' + s.id); if (s.pres && !ids.has(s.pres)) E.push('site ' + s.id + ' : lieu voisin inconnu ' + s.pres); }
  for (const k in P.puissances) if (!ids.has(P.puissances[k].capitale)) E.push('capitale absente des lieux : ' + k);
  for (const a of P.armees) if (!ids.has(a.lieu)) E.push('armée sans lieu : ' + a.general + ' → ' + a.lieu);
  for (const f of P.flottes) if (!ids.has(f.port)) E.push('flotte sans port : ' + f.nom + ' → ' + f.port);
  for (const k in N) { for (const v of [N[k].capitale, ...N[k].villages]) if (!ids.has(v)) E.push('nation ' + k + ' : village inconnu ' + v);
    if (!F['cultures.json'].cultures[N[k].culture]) E.push('nation ' + k + ' : culture inconnue ' + N[k].culture); }
  const camps = new Set([...Object.keys(P.puissances), ...Object.keys(N)]);
  for (const k in N) for (const x of [...N[k].rivaux, ...N[k].amis, ...N[k].guerres, ...Object.keys(N[k].attitudes), ...N[k].desirs.map(d => d.cible).filter(Boolean)])
    if (!camps.has(x)) E.push('nation ' + k + ' : camp inconnu ' + x);
  for (const x of [...P.armees, ...P.flottes]) if (!P.puissances[x.puissance]) E.push('armée ou flotte d\'une puissance inconnue : ' + x.puissance);
  for (const x of [...L.liaisons_maritimes, ...L.detroits]) for (const id of x) if (!ids.has(id)) E.push('liaison de mer vers un lieu inconnu : ' + id);
  const C = F['localites.json'];
  for (const l of C.lieux) { if (!C.pays[l.pays]) E.push('localité ' + l.id + ' : pays inconnu ' + l.pays);
    if (l.pays === 'fra' && !C.regions_de_france[l.region]) E.push('localité ' + l.id + ' : région inconnue ' + l.region);
    if (!C.genres[l.genre]) E.push('localité ' + l.id + ' : genre inconnu ' + l.genre); }
  const loc = new Set(); for (const l of F['localites.json'].lieux) { if (loc.has(l.id)) E.push('localité en double : ' + l.id); loc.add(l.id); }
  for (const l of F['localites.json'].lieux) if ((l.genre === 'chef') !== ids.has(l.id)) E.push('localité et lieu ne se correspondent pas : ' + l.id);
  for (const r of F['localites.json'].routes) for (const id of r) if (!loc.has(id)) E.push('route vers une localité inconnue : ' + id);
  for (const f in F) { const t = F[f].texte, m = ANTIQUE.exec(t); if (m) E.push(f + ' : terme antique « ' + m[0] + ' »');
    if (Buffer.byteLength(t) > 1e6) E.push(f + ' dépasse 1 Mo'); }
  return E;
}

// ---------------------------------------------------------------- écriture ou vérification
const F = { 'puissances.json': puissances(), 'lieux.json': lieux(), 'localites.json': localites(), 'nations.json': nations(),
  'cultures.json': cultures(), 'marchandises.json': marchandises(), 'effectifs.json': effectifs(), 'navires.json': navires(), 'buts.json': buts() };
for (const f in F) Object.defineProperty(F[f], 'texte', { value: ecrit(F[f]) + '\n' });
const erreurs = controles(F), verifier = process.argv.includes('--verifier');
for (const f in F) {
  const p = path.join(SORTIE, f);
  if (verifier) { if (!fs.existsSync(p) || fs.readFileSync(p, 'utf8') !== F[f].texte) erreurs.push(f + ' ne correspond plus aux sources : relancer node outils/donnees/extraire.cjs'); }
  else { fs.mkdirSync(SORTIE, { recursive: true }); fs.writeFileSync(p, F[f].texte); }
}
const L = F['lieux.json'], C = F['localites.json'];
console.log(`${Object.keys(F['puissances.json'].puissances).length} puissances, ${L.lieux.length} lieux, ${L.sites.length} sites, ${L.regions.length} régions, ` +
  `${C.lieux.length} localités, ${C.routes.length} routes, ${Object.keys(F['nations.json'].nations).length} nations, ` +
  `${Object.keys(F['cultures.json'].cultures).length} cultures, ${Object.keys(F['marchandises.json'].marchandises).length} marchandises, ${Object.keys(F['effectifs.json'].unites).length} unités, ${Object.keys(F['navires.json'].navires).length} navires`);
if (erreurs.length) { console.error(erreurs.map(e => 'ÉCHEC  ' + e).join('\n')); process.exit(1); }
console.log(verifier ? 'Conforme aux sources.' : 'Fichiers écrits dans jeu/donnees/1607/.');
