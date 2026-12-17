'use strict';
// Mini-batailles complètes de référence, jouées par les règles de l'ancien jeu (src/bataille) sous Node, sans navigateur ni IA.
//   node outils/regles/bataille-mini.cjs              écrit jeu/tests/references/bataille-mini.json
//   node outils/regles/bataille-mini.cjs --verifier   rejoue et échoue si le fichier ne correspond plus
// Pas fixes de 0,1 s, hasard à graine (mulberry32). Les ordres sont donnés par un plan fixe, écrit ici, redonné chaque seconde.
// Chaque bataille est jouée sur 20 graines : le portage Godot se compare aux fourchettes (voir docs/regles/bataille.md).
const fs = require('node:fs'), path = require('node:path');
const { charger, arrondi: r } = require('./bataille-moteur.cjs');
const SORTIE = path.resolve(__dirname, '..', '..', 'jeu', 'tests', 'references', 'bataille-mini.json');
const NORD = -Math.PI / 2, SUD = Math.PI / 2, PAS = 0.1, DUREE_MAX = 900, GRAINES = Array.from({ length: 20 }, (_, i) => i + 1);

// Plans (un par camp). « attaquer » : chaque carré libre marche sur l'ennemi en état de combattre le plus proche ; la cavalerie
// (sauf dragons) court ; les piquiers courent sous 120 m ; les tireurs à pied s'arrêtent d'eux-mêmes à 60 % de leur portée et tirent.
// « tenir » : personne ne bouge, les piquiers et le tercio forment le hérisson dès le début, les tireurs tirent à volonté.
// L'artillerie ne reçoit jamais d'ordre : elle tire sur ce qui passe à portée.
function ordres(M, camp, plan, debut) {
  const foes = M.units.filter(e => e.side !== camp && !e.dead && !e.routing);
  for (const u of M.units) {
    if (u.side !== camp || u.dead || u.routing || u.T.kind === 'art') continue;
    if (plan === 'tenir') { if (debut && (u.T.pike || u.T.mixOf)) M.ps.setHerisson(u, true); continue; }
    if (u.contacts.length || !foes.length) continue;
    let n = null, d = 1e9; for (const e of foes) { const q = Math.hypot(e.x - u.x, e.y - u.y); if (q < d) { d = q; n = e; } }
    const k = u.T.kind, cav = (k === 'cav' || k === 'lcav') && !u.T.drag;
    u.order = { type: 'attack', target: n, run: cav || (!!u.T.pike && d < 120) };
  }
}
function jouer(def, graine) {
  const B = charger(def.terrain), M = B.M; B.graine(graine); M.vider();
  def.armees.forEach((L, camp) => { for (const [type, x, y] of L) for (const v of B.regiment(camp, type, x, y, camp === 0 ? NORD : SUD)) v.cd = B.o.tirage() * 1.5; });
  const depart = [0, 1].map(s => M.units.filter(u => u.side === s).reduce((a, u) => a + u.men, 0));
  let n = 0; const parSeconde = Math.round(1 / PAS);
  while (!M.ended && M.time < DUREE_MAX) { if (n % parSeconde === 0) for (const s of [0, 1]) ordres(M, s, def.plans[s], n === 0); M.step(PAS); n++; }
  const camps = [0, 1].map(s => { const U = M.units.filter(u => u.side === s);
    return { depart: r(depart[s], 3), pertes: r(depart[s] - U.reduce((a, u) => a + u.men, 0), 3), carres: U.length,
      en_ligne: U.filter(u => !u.dead && !u.routing).length, en_fuite: U.filter(u => u.routing && !u.dead || u.fled).length, detruits: U.filter(u => u.dead && !u.fled).length }; });
  return { graine, vainqueur: B.o.fin ? B.o.fin.vainqueur : null, duree: r(M.time, 1), camps };
}
const stat = L => ({ min: r(Math.min(...L), 1), moyenne: r(L.reduce((a, b) => a + b, 0) / L.length, 1), max: r(Math.max(...L), 1) });

const BATAILLES = [
  { id: 'feu-de-ligne', description: 'Deux lignes égales (deux régiments de mousquetaires, un de piquiers au centre) marchent l\'une sur l\'autre en plaine. Camps symétriques : chacun doit gagner à peu près une fois sur deux.',
    armees: [[['mousquet', 1600, 1250], ['piquiers', 1700, 1250], ['mousquet', 1800, 1250]], [['mousquet', 1600, 750], ['piquiers', 1700, 750], ['mousquet', 1800, 750]]], plans: ['attaquer', 'attaquer'] },
  { id: 'cavalerie-contre-tercio', description: 'Deux régiments de cuirassiers et un de chevau-légers chargent un tercio formé en hérisson, appuyé par un régiment de mousquetaires. Le camp 0 tient, le camp 1 attaque.',
    armees: [[['tercio', 1700, 1250], ['mousquet', 1820, 1250]], [['cuirass', 1640, 750], ['cuirass', 1760, 750], ['chevleg', 1880, 750]]], plans: ['tenir', 'attaquer'] },
  { id: 'armes-combinees', description: 'France (camp 0 : deux mousquetaires, un piquiers, cuirassiers, canons légers) contre Espagne (camp 1 : deux tercios, arquebusiers, chevau-légers, canons légers), avec une colline derrière la gauche espagnole et un bois à l\'est.',
    terrain: { hills: [{ x: 1500, y: 700, r: 120 }], forests: [{ x: 2100, y: 1000, r: 100 }] },
    armees: [[['mousquet', 1600, 1300], ['piquiers', 1700, 1300], ['mousquet', 1800, 1300], ['cuirass', 1940, 1320], ['canleg', 1700, 1250]],
      [['tercio', 1640, 700], ['tercio', 1780, 700], ['arquebuse', 1520, 700], ['chevleg', 1920, 680], ['canleg', 1710, 750]]], plans: ['attaquer', 'attaquer'] },
];

const batailles = BATAILLES.map(def => {
  const R = GRAINES.map(g => jouer(def, g));
  return { id: def.id, description: def.description, terrain: def.terrain || { hills: [], forests: [] },
    armees: def.armees.map((L, s) => L.map(([type, x, y]) => ({ type, x, y, face: s === 0 ? 'nord' : 'sud' }))), plans: def.plans,
    exemple: R[0],
    sur_20_graines: { victoires: { camp0: R.filter(x => x.vainqueur === 0).length, camp1: R.filter(x => x.vainqueur === 1).length, sans_vainqueur: R.filter(x => x.vainqueur == null).length },
      duree: stat(R.map(x => x.duree)), pertes_camp0: stat(R.map(x => x.camps[0].pertes)), pertes_camp1: stat(R.map(x => x.camps[1].pertes)) },
    // [graine, vainqueur, durée, pertes du camp 0, pertes du camp 1]
    par_graine: R.map(x => [x.graine, x.vainqueur, x.duree, r(x.camps[0].pertes, 1), r(x.camps[1].pertes, 1)]) };
});
const doc = { version: 1, cahier: 'docs/regles/bataille.md', outil: 'node outils/regles/bataille-mini.cjs',
  conventions: { unites: 'mètres, secondes ; x vers l\'est, y vers le sud ; le camp 0 regarde le nord, le camp 1 le sud', pas: PAS, duree_max: DUREE_MAX, hasard: 'mulberry32, graines 1 à 20',
    fin: 'un camp n\'a plus aucun carré en état de combattre (ni mort ni en déroute), ou durée maximale atteinte (sans vainqueur)',
    pertes: 'hommes perdus par les carrés du camp, fuyards non comptés', comparaison: 'le portage doit tomber dans les fourchettes de sur_20_graines ; le résultat exact par graine ne vaut que pour l\'ancien moteur' },
  batailles };
const texte = JSON.stringify(doc, null, 1) + '\n';
if (process.argv.includes('--verifier')) {
  const actuel = fs.existsSync(SORTIE) ? fs.readFileSync(SORTIE, 'utf8') : '';
  if (actuel !== texte) { console.error('bataille-mini.json ne correspond plus aux règles de src/bataille : relancer node outils/regles/bataille-mini.cjs'); process.exit(1); }
  console.log('bataille-mini.json conforme (' + batailles.length + ' batailles, ' + GRAINES.length + ' graines chacune)');
} else { fs.mkdirSync(path.dirname(SORTIE), { recursive: true }); fs.writeFileSync(SORTIE, texte);
  for (const b of batailles) console.log(b.id, JSON.stringify(b.sur_20_graines)); }
