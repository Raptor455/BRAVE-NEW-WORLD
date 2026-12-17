'use strict';
// Charge sous Node, sans navigateur, les règles de bataille Pike & Shot de l'ancien jeu (src/bataille, gelé).
// Rien n'est recopié : les blocs sont lus tels quels et seuls les morceaux de règle sont gardés (pas de dessin, d'interface,
// de son ni d'IA). Sert à outils/regles/bataille.cjs et bataille-mini.cjs. Cahier : docs/regles/bataille.md.
//
// Ce qui est chargé, dans l'ordre où l'ancien jeu empile ses règles :
//   002 règles de base (types, pertes, mêlée, tir, marche, déroute, pas de simulation)
//   013 carrés (découpage du régiment, séparation, fuite, pertes par carré, ordres tenir, pousser, repli : multiplicateurs)
//   026 contacts (même liste, grille pour les grandes batailles)
//   024 effectifs réels, 025 cohésion et fatigue, 031 mécanique Pike & Shot, 035 équilibrage Pike & Shot
//   et, du bloc 019, la seule ligne qui touche aux règles : chaque projectile connaît son tireur (srcU), ce qui donne
//   aux traits de l'arc le 0,3 de moral « mobilité » du bloc 025 (le reste de 019 est antique ou décoratif).
// Ce qui n'est pas chargé : voir « Hors références » dans docs/regles/bataille.md.
const fs = require('node:fs'), path = require('node:path');
const SRC = path.resolve(__dirname, '..', '..', 'src', 'bataille');
const lire = n => { const f = fs.readdirSync(SRC).find(x => x.startsWith(n)); if (!f) throw new Error('bloc introuvable : ' + n); return fs.readFileSync(path.join(SRC, f), 'utf8'); };
function entre(s, debut, fin, nom) { const i = s.indexOf(debut); if (i < 0) throw new Error(nom + ' : début introuvable'); const j = fin == null ? s.length : s.indexOf(fin, i); if (j < 0) throw new Error(nom + ' : fin introuvable'); return s.slice(i, j); }
// une fonction complète, par comptage des accolades (les blocs lus n'ont pas d'accolade dans une chaîne à ces endroits)
function fonction(s, debut, nom) { const i = s.indexOf(debut); if (i < 0) throw new Error(nom + ' introuvable'); let k = s.indexOf('{', i), n = 0; for (let j = k; j < s.length; j++) { if (s[j] === '{') n++; else if (s[j] === '}' && --n === 0) return s.slice(i, j + 1); } throw new Error(nom + ' : accolades'); }

function source() {
  const b002 = lire('002-regles'), b013 = lire('013-bataille-2d'), b026 = lire('026-performance');
  // 002 : sans les couleurs de tunique ni la liaison d'image avec la carte (dessin)
  const regles = entre(b002, 'const T={', 'const TUNIC=', '002 types') + entre(b002, 'const HILL=', null, '002 règles');
  const bornes = entre(b013, 'const EXT=()=>', 'updateCamera=function', '013 bornes');
  const carres = entre(b013, 'const NSPL=10,SQ=16;', '// renforts : les carrés arrivent', '013 carrés');
  const ordres = entre(b013, 'const ST_ATK=', 'const stOf=', '013 ordres de combat');
  return `
const window=__o.window,console=__o.console,Math=__o.Math;
const SIZE=1,SQ=1,SK=k=>1,G=SQ,W0=3200,H0=2000,RIVER0=-4000,W=W0*G,H=H0*G,RIVER=0;
const CT=__o.terrain,CAMP=null,REVUE=false,REVUE_P=false,decor1607={reset(){}};
const $=()=>({}),PAL=[{n:'A'},{n:'B'}];let rt=0;
function spark(){}function dustAt(){}function puff(){}function updatePauseBtn(){}function makeFx(){}function setup(){}
${fonction(b026, 'function gaContacts(live){', '026 contacts')}
${regles}
checkEnd=function(){if(ended)return;const p=alive(0),r=alive(1);if(p&&r)return;ended=true;__o.fin={vainqueur:p&&!r?0:r&&!p?1:null,temps:time}};
let __split=null,__regOf=null;
{ ${bornes}
  ${carres}
  ${ordres}
  __split=()=>{units._split=false;splitAll()};__regOf=regOf; }
{const _s=shoot;shoot=function(u){const n=projs.length,r=_s.apply(this,arguments);for(let i=n;i<projs.length;i++)if(!projs[i].srcU)projs[i].srcU=u;return r}}
${lire('024-effectifs')}
${lire('025-equilibrage')}
${lire('031-pike-shot-mecanique')}
${lire('035-pike-shot-equilibrage')}
return {T,PEUPLES,RUN,CAS,MOR,FEAR,EFF_K,EFF_PS_T,EQB_DOC,EQB_COH,PS_EQ,vent:PS_WIND,fumee:PS_SMOKE,forts:PS_FORTS,ps:window.__ps,equi:window.__equiB,
  get units(){return units},get projs(){return projs},set projs(v){projs=v},get time(){return time},set time(v){time=v},get ended(){return ended},
  vider(){units=[];projs=[];time=0;paused=false;started=true;selected=new Set();ended=false;aiClock=1e9;uid=1;__o.fin=null;setup()},
  mk,split:__split,regOf:__regOf,effK,frac,angDiff,inContact:(a,b)=>inContact(a,b),flankMult:(d,a)=>flankMult(d,a),onHill,inForest,
  hurt:(e,c)=>hurt(e,c),rout:u=>rout(u),melee:(u,dt)=>melee(u,dt),shoot:(u,dt)=>shoot(u,dt),landProj:p=>landProj(p),step:dt=>step(dt)};`;
}

// hasard à graine (mulberry32) : le même tirage à chaque lancement
function hasard(graine) { let a = graine >>> 0; return () => { a = (a + 0x6D2B79F5) | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }

// terrain : { hills:[{x,y,r}], forests:[{x,y,r}] } en mètres. Colline : rayon utile = 0,8 r.
function charger(terrain) {
  const o = { terrain: Object.assign({ v: 1, hills: [], forests: [] }, terrain || {}), fin: null, tirage: () => 0.5,
    window: { __iaB: { tick: () => true } }, console: { warn: (...a) => { throw new Error('règle en erreur : ' + a.join(' ')); }, log() {} } };
  o.Math = Object.create(Math); o.Math.random = () => o.tirage();
  const M = new Function('__o', source())(o);
  M.vider();
  const api = {
    M, o,
    // tirage constant (0,5 : aucun écart aléatoire) ou suite à graine
    constant(v) { o.tirage = () => v; }, graine(g) { o.tirage = hasard(g); },
    // un régiment entier, découpé en carrés ; rend ses carrés. ang : -PI/2 regarde vers le nord (y décroissant).
    regiment(camp, type, x, y, ang) { const u = M.mk(camp, type, x, y, type); if (ang != null) u.ang = ang; M.units.push(u); M.split(); const g = M.regOf(u); for (const v of g) { v.cd = 0; M.ps.psInit(v); } return g; },
    // un seul carré : le régiment est découpé, on garde le carré voulu (role : 'pike' ou 'shot' pour le tercio) et on retire les autres
    // Les carrés déjà posés ne bougent pas (le découpage écarte les carrés qui se chevauchent : on remet chacun à sa place).
    carre(camp, type, x, y, ang, role) { const places = M.units.map(v => [v, v.x, v.y, v.ang]);
      const g = api.regiment(camp, type, x, y, ang), c = (role ? g.find(v => v.T.mixRole === role) : g[0]);
      for (const v of g) if (v !== c) M.units.splice(M.units.indexOf(v), 1); c.x = x; c.y = y; if (ang != null) c.ang = ang;
      for (const [v, px, py, pa] of places) { v.x = px; v.y = py; v.ang = pa; } return c; },
    contact(a, b) { if (!a.contacts.includes(b)) a.contacts.push(b); if (!b.contacts.includes(a)) b.contacts.push(a); },
    avancer(secondes, dt) { dt = dt || 0.1; const n = Math.round(secondes / dt); for (let i = 0; i < n; i++) M.step(dt); },
  };
  return api;
}
const arrondi = (v, n) => { const k = 10 ** (n == null ? 6 : n); return Math.round(v * k) / k; };
module.exports = { charger, hasard, arrondi };
