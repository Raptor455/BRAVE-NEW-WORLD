'use strict';
// Références du combat naval de campagne : force d'une flotte, manœuvres (canon,
// abordage, prudence), allure de combat, chance de se dérober, issue d'une rencontre.
// Blocs 064 (naval vivant) et 066 (amiraux, expérience). Voir docs/regles/mer_combat.md.
const {ligne, corps, monde, publier, regle} = require('./ancien.cjs');

// Tirages imposés : Math.random rend, dans l'ordre, les valeurs de T.r.
const T = {r: [], se: 'Printemps'};
const M = Object.create(Math);
M.random = () => T.r.length ? T.r.shift() : 0.5;
const S = {day: 0, fleets: [], armies: [], nav: {storms: []}};
const ev = monde({MONDE: true, Math: M, S, T, season: () => T.se}, [
  ligne('019', 'const SHIP=MONDE?{', 8), ligne('019', 'const SHIP_K='), ligne('019', 'const SHIP_CHG='),
  ligne('019', 'const SHIP_ALIAS='), ligne('019', 'const shipSum='), ligne('019', 'const shipsN='), ligne('019', 'const heavyN='),
  ligne('019', 'function fleetShips(ships)'), corps('019', 'function fSpeed(f){'),
  ligne('064', 'const NV='), ligne('064', 'const nvR='), ligne('064', 'const nvV='), ligne('064', 'const bandPow='),
  corps('064', 'function fleetPow(f){'), ligne('064', 'const nvP='), ligne('064', 'const pPow='), ligne('064', 'const pSpeed='),
  corps('064', 'function evadeChance(ev,pu){'), ligne('064', 'const TAC_E='), ligne('064', 'const gunN='), ligne('064', 'const aiTac='),
  corps('064', 'function tacMul(p,t){'),
  // Les pertes et les suites sont jugées à part (règle Godot sans biais d'arrondi) : on garde
  // seulement les fractions que la bataille demande.
  'function losses(p,frac,capF){return {frac,capF}}',
  'function nvAfter(A,B,tA,tB,aWin,LL,LW){return {a_gagne:aWin,vaincu:LL,vainqueur:LW}}',
  corps('064', 'function nvFight(A,B,tA,tB){'),
  ligne('066', 'if(!MONDE)'), ligne('066', 'function windMul(f)'), ligne('066', 'const _fSpeedF='), corps('066', 'fSpeed=function(f){'),
  ligne('066', 'const admTr='), ligne('066', 'const xpMul='), ligne('066', 'const _fleetPowF='), ligne('066', 'const _tacMulF='),
  ligne('066', 'const _evadeF=', 2), ligne('066', 'const _lossesF='),
]);
const SHIP = ev('SHIP');
const json = o => JSON.stringify(o);
// Une flotte de l'ancien jeu : navires, mode, trait d'amiral, expérience, régiments à bord.
function flotte(navires, o = {}) {
  S.armies = [];
  const cargo = [];
  if (o.regiments) { S.armies.push({id: 900, units: Array(o.regiments).fill({men: 1200})}); cargo.push(900); }
  return `({id:1,side:'fra',x:0,y:0,legs:[],ships:fleetShips(${json(navires)}),cargo:${json(cargo)},mode:${json(o.mode || 'large')},` +
    `xp:${o.xp == null ? 15 : o.xp},adm:${o.trait ? `{n:'x',tr:${json(o.trait)}}` : 'null'}${o.vigie ? ',vig:1' : ''}})`;
}
const bande = (n, mode) => `({id:2,k:'x',n:${n},x:0,y:0,mode:${json(mode || 'rove')},legs:[]})`;
const tempete = oui => { S.nav.storms = oui ? [{x: 0, y: 0, r: 50}] : []; };

const FLOTTES = [
  ['une frégate', {fregate: 1}], ['ligne de bataille', {vaisseau: 6, fregate: 4}],
  ['galions et sloops', {galion: 5, sloop: 6}], ['convoi escorté', {flute: 10, fregate: 2}],
  ['flûtes seules', {flute: 8}], ['escadre mixte', {vaisseau: 2, galion: 3, fregate: 3, sloop: 2, flute: 4}],
];

// ---- 1. Force d'une flotte : navires, troupes à bord (plafonnées), expérience ----
const forces = [];
for (const [nom, n] of FLOTTES)
  for (const [regiments, xp] of [[0, 15], [0, 0], [3, 60], [20, 100]])
    forces.push({nom: `${nom}, ${regiments} régiments, xp ${xp}`, entree: {navires: n, regiments, xp},
      attendu: ev(`fleetPow(${flotte(n, {regiments, xp})})`)});
for (const n of [3, 6, 12, 18])
  forces.push({nom: `pirates ${n}`, entree: {pirates: n}, attendu: ev(`bandPow(${bande(n)})`)});

// ---- 2. Manœuvres : multiplicateur de force, tactique de l'ordinateur ----
const manoeuvres = [];
for (const [nom, n] of FLOTTES)
  for (const t of ['canon', 'abord', 'prudent'])
    for (const [trait, regiments] of [[null, 0], ['aud', 2], ['man', 0]]) {
      const f = flotte(n, {trait, regiments});
      manoeuvres.push({nom: `${nom}, ${t}, ${trait || 'sans trait'}${regiments ? ', troupes' : ''}`,
        entree: {navires: n, tactique: t, trait: trait || '', troupes: regiments > 0},
        attendu: {mul: ev(`tacMul(nvP('f',${f}),${json(t)})`), ia: ev(`aiTac(nvP('f',${f}))`)}});
    }
for (const t of ['canon', 'abord', 'prudent'])
  manoeuvres.push({nom: `pirates, ${t}`, entree: {pirates: 8, tactique: t},
    attendu: {mul: ev(`tacMul(nvP('p',${bande(8)}),${json(t)})`), ia: ev(`aiTac(nvP('p',${bande(8)}))`)}});

// ---- 3. Allure de combat (km/j) : le plus lent, la côte, la saison, l'amiral, la tempête ----
const allures = [];
for (const [nom, n] of FLOTTES)
  for (const se of ['Printemps', 'Automne', 'Hiver'])
    for (const [mode, trait, st] of [['large', null, false], ['cote', 'man', false], ['large', 'nav', true], ['large', null, true]]) {
      T.se = se; tempete(st);
      allures.push({nom: `${nom}, ${se}, ${mode}${trait ? ', ' + trait : ''}${st ? ', tempête' : ''}`,
        entree: {navires: n, saison: se, mode, trait: trait || '', tempete: st}, attendu: ev(`fSpeed(${flotte(n, {mode, trait})})`)});
    }
for (const se of ['Été', 'Hiver']) {
  T.se = se;
  allures.push({nom: `pirates, ${se}`, entree: {pirates: true, saison: se}, attendu: ev(`pSpeed(nvP('p',${bande(6)}))`)});
}
T.se = 'Printemps'; tempete(false);

// ---- 4. Se dérober : vitesses, tempête, traits des deux amiraux, vigie ----
const derobades = [];
const PAIRES = [[{sloop: 4}, {vaisseau: 4}], [{vaisseau: 4}, {sloop: 4}], [{fregate: 3}, {fregate: 3}], [{flute: 6}, {fregate: 2}],
  [{galion: 2, flute: 4}, {sloop: 6}]];
for (const [a, b] of PAIRES)
  for (const [ta, tb, st, vig] of [[null, null, false, false], [null, null, true, false], ['man', null, false, false], ['aud', 'man', false, false],
    ['pru', null, true, false], [null, null, false, true]]) {
    tempete(st);
    const A = `nvP('f',${flotte(a, {trait: ta, vigie: vig})})`, B = `nvP('f',${flotte(b, {trait: tb})})`;
    derobades.push({nom: `${json(a)} fuit ${json(b)}${ta ? ', ' + ta : ''}${tb ? ' contre ' + tb : ''}${st ? ', tempête' : ''}${vig ? ', vigie' : ''}`,
      entree: {v_fuyard: ev(`pSpeed(${A})`), v_poursuivant: ev(`pSpeed(${B})`), tempete: st, trait_fuyard: ta || '', trait_poursuivant: tb || '',
        vigie: vig, flotte_fuyard: true, flotte_poursuivant: true},
      attendu: ev(`evadeChance(${A},${B})`)});
  }
for (const st of [false, true]) {
  tempete(st);
  const P = `nvP('p',${bande(8)})`, F = `nvP('f',${flotte({fregate: 4})})`;
  derobades.push({nom: `pirates fuient des frégates${st ? ', tempête' : ''}`, entree: {v_fuyard: ev(`pSpeed(${P})`), v_poursuivant: ev(`pSpeed(${F})`),
    tempete: st, trait_fuyard: '', trait_poursuivant: '', vigie: false, flotte_fuyard: false, flotte_poursuivant: true}, attendu: ev(`evadeChance(${P},${F})`)});
  derobades.push({nom: `frégates fuient des pirates${st ? ', tempête' : ''}`, entree: {v_fuyard: ev(`pSpeed(${F})`), v_poursuivant: ev(`pSpeed(${P})`),
    tempete: st, trait_fuyard: '', trait_poursuivant: '', vigie: false, flotte_fuyard: true, flotte_poursuivant: false}, attendu: ev(`evadeChance(${F},${P})`)});
}
tempete(false);

// ---- 5. Issue d'une rencontre : vainqueur, part perdue par chacun, part des pertes prises ----
const combats = [];
const DUELS = [[{vaisseau: 6, fregate: 4}, {galion: 5, sloop: 6}], [{fregate: 3}, {vaisseau: 3}], [{flute: 10, fregate: 2}, {sloop: 6}],
  [{galion: 4}, {galion: 4}]];
for (const [a, b] of DUELS)
  for (const [ta, tb] of [['canon', 'abord'], ['abord', 'canon'], ['prudent', 'canon'], ['abord', 'abord']])
    for (const [ra, rb, tra, trb] of [[0.5, 0.5, null, null], [0, 1, null, null], [0.9, 0.1, 'pru', null], [0.3, 0.6, null, 'aud']]) {
      const fa = flotte(a, {trait: tra}), fb = flotte(b, {trait: trb});
      const pa = ev(`fleetPow(${fa})`), pb = ev(`fleetPow(${fb})`);
      const ma = ev(`tacMul(nvP('f',${fa}),${json(ta)})`), mb = ev(`tacMul(nvP('f',${fb}),${json(tb)})`);
      T.r = [ra, rb];
      const r = ev(`nvFight(nvP('f',${fa}),nvP('f',${fb}),${json(ta)},${json(tb)})`);
      combats.push({nom: `${json(a)} ${ta} contre ${json(b)} ${tb}, tirages ${ra} ${rb}${tra ? ', A ' + tra : ''}${trb ? ', B ' + trb : ''}`,
        entree: {force_a: pa, force_b: pb, mul_a: ma, mul_b: mb, tactique_a: ta, tactique_b: tb, tirage_a: ra, tirage_b: rb,
          trait_a: tra || '', trait_b: trb || ''},
        attendu: {a_gagne: r.a_gagne, perte_vaincu: r.vaincu.frac, perte_vainqueur: r.vainqueur.frac, prises: r.vaincu.capF,
          prises_vainqueur: r.vainqueur.capF}});
    }
for (const [ra, rb] of [[0.5, 0.5], [1, 0], [0, 1]]) {
  const fa = flotte({fregate: 4}), B = bande(10);
  T.r = [ra, rb];
  const r = ev(`nvFight(nvP('f',${fa}),nvP('p',${B}),'canon','abord')`);
  combats.push({nom: `4 frégates contre 10 pirates, tirages ${ra} ${rb}`,
    entree: {force_a: ev(`fleetPow(${fa})`), force_b: ev(`bandPow(${B})`), mul_a: ev(`tacMul(nvP('f',${fa}),'canon')`), mul_b: 1.15,
      tactique_a: 'canon', tactique_b: 'abord', tirage_a: ra, tirage_b: rb, trait_a: '', trait_b: ''},
    attendu: {a_gagne: r.a_gagne, perte_vaincu: r.vaincu.frac, perte_vainqueur: r.vainqueur.frac, prises: r.vaincu.capF, prises_vainqueur: r.vainqueur.capF}});
}

publier('mer_combat', {
  force: regle(['064-naval-vivant : fleetPow, bandPow', '066-naval-flotte : xpMul'], 'code', 'Vaisseau 7, galion 5, frégate 3, sloop 1,6, flûte 0,4 ; + min(1,5 par navire de guerre, 1,2 par régiment à bord) ; × (0,85 + 0,3 × xp/100). Pirates : 2,42 par navire.', forces),
  manoeuvres: regle(['064-naval-vivant : tacMul, aiTac', '066-naval-flotte : tacMul (audacieux)'], 'code', 'Bordées (canon) : vaisseaux et frégates. Abordage : galions, sloops et troupes à bord. Prudence 0,85. Pirates : abordage 1,15.', manoeuvres),
  allure: regle(['019-flottes : fSpeed', '066-naval-flotte : fSpeed'], 'code', 'Km par jour du navire le plus lent, côte × 0,75, saison, manœuvrier × 1,1, tempête × 0,6 (navigateur × 0,85). Le vent tiré au hasard du bloc 066 est écarté (vents du mois de la mer).', allures),
  derobade: regle(['064-naval-vivant : evadeChance', '066-naval-flotte : evadeChance'], 'code', '0,35 + écart de vitesse / 40, + 0,2 dans une tempête, entre 0,05 et 0,85 ; puis traits et vigie, entre 0,05 et 0,92.', derobades),
  combat: regle(['064-naval-vivant : nvFight', '066-naval-flotte : losses (prudent)'], 'code', 'Deux tirages (force × manœuvre × (0,8 + 0,4 t)). Fractions de navires perdues par le vaincu et le vainqueur, part des pertes prise (canon 0,15, abordage 0,5, sinon 0,2 ; 0,1 pour le vainqueur).', combats),
});
