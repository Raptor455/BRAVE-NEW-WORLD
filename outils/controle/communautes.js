// Règles du bloc 160 (un seul système d'établissements, ticket #15), isolées dans un contexte node.
// Lancer avec node outils/controle/communautes.js, sans navigateur. Le contrôle en jeu est etablissements.js.
// Le nom du fichier est gardé : AGENTS.md et la CI le citent. Les communautés du bloc 148 sont devenues des villages (S.colo.v).
'use strict';
const assert = require('node:assert/strict');
const vm = require('node:vm');
const fs = require('node:fs');
const path = require('node:path');
const source = path.resolve(__dirname, '../../src/campagne/160-etablissements.part');
const FK = { blockhaus: { g: 60, food: 60 }, palissade: { g: 150, food: 150 }, bastion: { g: 400, food: 400 } };
const town = { i: 0, id: 'portroyal', n: 'Port-Royal', x: 0, y: 0 };
const S = { day: 0, gold: { fra: 500, ang: 500 }, armies: [], fac: { mik: { st: 'neutre' } }, ind: {}, colo: { v: [], f: [], fN: 0, vN: 0 } };
const MP = { role: null };
let war = false, trade = false, cede = false, terrain = 'foret', saison = 'Été', sol = true, refus = '', humains = ['fra'];
const journal = [], contacts = [];
const game = vm.createContext({
  S, MP, FK, N: [town], MONDE: true, TGEN: 0, IND_SD: 0, coIncDirty: false, CO_BASE: { vil: 0 }, CO_PROMO: 2000, sel: null, view: { s: 1 },
  COLO_ON: () => true, ME: () => 'fra', ownerN: () => town.side || 'fra', isMajor: s => s === 'fra' || s === 'ang', isHuman: s => humains.includes(s),
  sidesList: () => ['fra', 'ang'], coState: () => S.colo, coVilOf: r => S.colo.v.includes(r) ? { t: 0, rec: r } : null, coGrowK() {},
  coFortNear: (x, y, d, f) => { let b = null, bd = d; for (const t of S.colo.f) { if (f && !f(t)) continue; const q = Math.hypot(t.x - x, t.y - y); if (q < bd) { bd = q; b = t; } } return b; },
  indLandAt: () => 'mik', indWarPw: () => war ? 'fra' : null, indCeded: () => cede, indPtrOf: () => [], trHas: () => trade,
  indCanSettle: () => ({ ok: true, f: 'mik' }), indOnFound: (...a) => contacts.push(a),
  terrainAt: () => terrain, seasonAt: () => saison, season: () => saison, log: t => journal.push(t), sideName: s => s, deN: n => 'de ' + n, esc: t => t,
  coHome: (x, y, side) => side === 'fra' ? town : null, coKOf: pop => pop >= 1000 ? 'bourg' : pop >= 400 ? 'village' : 'ferme', cityStyle: () => 'gau', hash: () => .5,
  coName: () => 'Beauport', ftName: () => 'Fort Saint-Louis', coAmer: () => true, isLand: () => sol, ncArmy: () => false, visAt: () => 0,
  coCheck: () => refus ? { ok: false, why: refus } : { ok: true, t: 0, site: null, ind: { ok: true, f: 'mik' } },
  coCreate: (side, x, y, ck, pop) => { const r = { id: 'cv' + (++S.colo.vN), x, y, k: 'ferme', t: 'portroyal', side, n: 'Beauport', pop, d: S.day }; S.colo.v.push(r); return r; },
  daily() {}, renderSide() {}, drawCom() {}, document: { createElement: () => ({}) }, $: () => ({ prepend() {}, hidden: true })
});
vm.runInContext(fs.readFileSync(source, 'utf8'), game, { filename: source });
const V = (n, x, pop, plus = {}) => { const r = { id: 'cv' + (++S.colo.vN), x, y: 0, k: 'ferme', t: 'portroyal', side: 'fra', n, pop, d: 0, ...plus }; S.colo.v.push(r); return r; };

// ---------- grenier
const a = V('Alpha', 100, 200);
let b = game.etBudget(a);
assert.deepEqual([b.demand, b.stock, b.cap, b.harvest, b.imports, b.shortage, b.reserve], [8, 16, 40, 9, 0, 0, 17], 'forêt en été : deux mois de réserve au départ, récolte 9 pour 8');
saison = 'Hiver'; terrain = 'montagne'; a.grain = 0;
b = game.etBudget(a);
assert.deepEqual([b.harvest, b.shortage, b.departs], [3, 5, 10], 'montagne en hiver, grenier vide : il manque 5 unités, 10 habitants partiront');
trade = true;
assert.equal(game.etBudget(a).shortage, 2, 'le traité de commerce apporte 3 unités');
trade = false;
const voisin = V('Voisin', 180, 120, { grain: 99 });
assert.equal(game.etBudget(a).shortage, 4, 'un village voisin de 100 habitants à moins de 90 km apporte 1 unité');
S.colo.v.pop();
game.etMonth();
assert.deepEqual([a.pop, a.grain, a.famine], [190, 0, true], 'bilan du mois : 10 départs, disette');
assert.equal(journal.length, 1);
game.etMonth();
assert.equal(journal.length, 1, 'la disette n\'est annoncée qu\'une fois');
// ---------- secours
S.gold.fra = 34; assert.equal(game.etRelief(a), false, 'pas de secours sans or');
S.gold.fra = 500;
assert.equal(game.etRelief(a), true);
assert.deepEqual([S.gold.fra, a.grain, a.famine], [465, 16, false], 'secours : 35 or, deux mois de vivres, disette levée');
assert.equal(JSON.parse(JSON.stringify(a)).grain, 16, 'le grenier passe par la sauvegarde');
a.grain = 40; assert.equal(game.etRelief(a), false, 'grenier plein');
const gros = V('Gros', 900, 1500, { grain: 0 });
assert.equal(vm.runInContext('etReliefCost(S.colo.v[S.colo.v.length-1])', game), 132, 'le prix suit la taille au-delà de 400 habitants');
S.colo.v.pop();
town.side = 'ang'; assert.equal(game.etRelief(a), false, 'village d\'une autre puissance'); delete town.side;
console.log('OK · Grenier : récolte, hiver, commerce, voisin, disette, secours, sérialisation');

// ---------- accueil, palissade
saison = 'Été'; terrain = 'foret'; a.grain = 16; a.pop = 60;
assert.ok(game.etPalissadeWhy(a).includes('100 habitants'));
assert.equal(game.etInvite(a), true);
assert.deepEqual([a.pop, S.gold.fra], [100, 385]);
a.famine = true; assert.equal(game.etInvite(a), false, 'pas d\'accueil en disette'); a.famine = false;
const fort = game.etPalissade(a);
assert.deepEqual([fort.k, fort.side, fort.g, S.gold.fra, S.colo.f.length], ['palissade', 'fra', 150, 205, 1]);
assert.equal(game.etPalissade(a), null, 'une seule palissade');
assert.equal(game.etFort(a), fort);
console.log('OK · Accueil de 40 habitants, palissade payée une fois');

// ---------- guerre et refuges
const pres = V('Près', 145, 300), loin = V('Loin', 146, 20), ailleurs = V('Ailleurs', 400, 300);
assert.equal(game.etRefuge(pres), a, 'refuge à 45 km');
assert.equal(game.etRefuge(loin), null, 'pas de refuge à 46 km');
war = true;
assert.equal(game.etRelief(pres), false); assert.equal(game.etInvite(pres), false); assert.equal(game.etPalissade(pres), null);
a.pop = 100; S.gold.fra = 205;
game.etMonth();
assert.deepEqual([a.pop, pres.pop, loin.pop, ailleurs.pop], [112, 288, 20, 288], 'le village gardé tient et accueille ; les autres perdent 4 % ou 12 habitants ; sous 50 habitants, plus personne ne part');
assert.equal(S.gold.fra, 205);
fort.g = 0; assert.equal(game.etRefuge(pres), null, 'un fort sans garnison ne garde rien'); fort.g = 150;
pres.pop = 5000; a.acc = null; game.etMonth();
assert.equal(a.pop, 112 + 150, 'places de refuge du mois : la garnison prévue du fort (150)');
assert.equal(game.etRefuge(pres), null, 'refuge plein pour ce mois');
war = false;
console.log('OK · Guerre : village gardé, refuge à 45 km, capacité du fort, plancher de 50 habitants');

// ---------- poste fondé par une armée
const armee = { side: 'fra', units: [{}], legs: [], x: 700, y: 0, name: 'Champlain' };
S.armies.push(armee); S.gold.fra = 500;
const bloque = () => { const avant = JSON.stringify(S); assert.equal(game.etFound(armee), null); assert.equal(JSON.stringify(S), avant); };
S.gold.fra = 119; bloque(); S.gold.fra = 500;
armee.legs.push({}); bloque(); armee.legs.pop();
armee.ship = 1; bloque(); delete armee.ship;
sol = false; bloque(); sol = true;
refus = 'à 9 km de Port-Royal (15 km au moins)'; bloque(); refus = '';
war = true; bloque(); war = false;
const poste = game.etFound(armee);
assert.deepEqual([poste.pop, poste.side, S.gold.fra, contacts.length], [60, 'fra', 380, 1], 'poste de 60 habitants pour 120 or, la nation est prévenue');
console.log('OK · Poste fondé par une armée : or, marche, mer, règles des villages, guerre');

// ---------- ordinateur
humains = [];
poste.grain = 0; poste.famine = true; S.gold.fra = 234;
game.etAi('fra'); assert.equal(poste.famine, true, 'l\'ordinateur garde 200 or de côté');
S.gold.fra = 235; game.etAi('fra');
assert.deepEqual([poste.famine, S.gold.fra, poste.grain], [false, 200, 6], 'l\'ordinateur secourt son village affamé');
humains = ['fra'];
console.log('OK · L\'ordinateur secourt ses villages');

// ---------- reprise d'une ancienne sauvegarde (S.communautes du bloc 148)
S.colo = { v: [], f: [], fN: 0, vN: 0 };
S.communautes = [
  { side: 'fra', x: 10, y: 20, f: 'mik', name: 'Établissement 1', pop: 352, fort: true, day: 3, grain: 44, famine: false },
  { side: 'fra', x: 60, y: 20, f: null, name: 'Établissement 2', pop: 60, fort: false, day: 9 },
  { side: 'sue', x: 90, y: 20, f: null, name: 'Établissement 3', pop: 80, fort: false, day: 9 }];
const total = 352 + 60;
assert.equal(game.etMigrate(), 2);
assert.deepEqual(S.colo.v.map(r => [r.n, r.pop, r.grain, r.nation, r.d, r.side, r.t, r.anc]),
  [['Établissement 1', 352, 44, 'mik', 3, 'fra', 'portroyal', 1], ['Établissement 2', 60, undefined, null, 9, 'fra', 'portroyal', 1]]);
assert.equal(S.colo.v.reduce((n, r) => n + r.pop, 0), total, 'aucun habitant perdu');
assert.deepEqual(S.colo.f.map(f => [f.k, f.x, f.y, f.side, f.d]), [['palissade', 10, 20, 'fra', 3]], 'le fort devient un fort à palissade');
assert.equal(S.communautes.map(c => c.name).join(), 'Établissement 3', 'une communauté sans ville de rattachement est gardée telle quelle');
assert.equal(game.etMigrate(), 0); assert.equal(S.colo.v.length, 2, 'aucun doublon');
S.communautes = []; game.etMigrate(); assert.equal('communautes' in S, false);
assert.equal(game.etMigrate(), 0);
console.log('OK · Reprise : communautés devenues villages, fort, grenier, date, aucun doublon');
