// Lancer avec node outils/controle/communautes.js, sans navigateur.
'use strict';
const assert = require('node:assert/strict');
const vm = require('node:vm');
const fs = require('node:fs');
const path = require('node:path');
const source = path.resolve(__dirname, '../../src/campagne/148-communautes.part');
const army = { side: 'fra', units: [{}], legs: [], x: 0, y: 0 };
const S = { gold: { fra: 500 }, armies: [army], day: 10 };
const MP = { role: null };
const N = [];
const contacts = [];
let war = false, border = false, trade = false;
const game = vm.createContext({
  S, MP, N, MONDE: true, IND_SD: 10, AMER_LON: -25,
  ME: () => 'fra', lonOf: () => -72, isLand: () => true,
  indCanSettle: () => ({ ok: !border, why: 'Frontière', f: 'nation' }),
  indWarPw: () => war ? 'fra' : null, comNatRel: () => trade ? 1 : 0,
  indOnFound: (...args) => contacts.push(args), sideName: s => s, log() {},
  document: { createElement: () => ({}) }, $: () => ({ prepend() {} })
});
vm.runInContext(fs.readFileSync(source, 'utf8'), game, { filename: source });

function blocked() {
  const before = JSON.stringify(S);
  assert.equal(game.communityFound(army), false);
  assert.equal(JSON.stringify(S), before);
}
MP.role = 'guest'; blocked(); MP.role = null;
S.gold.fra = 119; blocked(); S.gold.fra = 500;
N.push({ x: 34, y: 0 }); blocked(); N.pop();
army.legs.push({}); blocked(); army.legs.pop();
border = true; blocked(); border = false;
war = true; blocked(); war = false;
const site = game.communityFound(army);
blocked();
assert.deepEqual(contacts, [['fra', 0, 0]]);
assert.equal(S.gold.fra, 380);
assert.equal(site.pop, 60);
assert.equal(game.communityInvest(site, true), false);
assert.equal(game.communitySupply(army), false);
assert.equal(game.communityInvest(site, false), true);
assert.equal(site.pop, 100);
assert.equal(S.gold.fra, 300);
assert.equal(game.communityInvest(site, true), true);
assert.equal(game.communityInvest(site, true), false);
assert.equal(S.gold.fra, 120);
assert.equal(game.communitySupply({ ...army, x: 45 }), true);
assert.equal(game.communitySupply({ ...army, x: 46 }), false);
assert.equal(game.communitySupply({ ...army, side: 'ang' }), false);

game.communityMonth();
assert.equal(site.pop, 106);
trade = true;
game.communityMonth();
assert.equal(site.pop, 118);
assert.equal(S.gold.fra, 124);
army.x = 100;
const village = game.communityFound(army);
assert.equal(game.communityInvest(site, false), false);
S.gold.fra = 200;
war = true;
assert.equal(game.communityInvest(site, false), false);
for (let i = 0; i < 5; ++i) game.communityMonth();
assert.equal(village.pop, 0);
assert.equal(site.pop, 118);
assert.equal(S.communautes.length, 1);
assert.equal(S.communautes[0], site);
assert.equal(S.gold.fra, 200);
console.log('OK · Fondation, diplomatie simulée, dépenses, croissance, fort, ravitaillement et abandon');

// Croissance sous traité, puis exode vers le fort à la limite de portée.
war = false;
S.ind = {};
game.indCeded = () => true;
assert.equal(game.communityGrowth(site), 14);
war = true;
site.pop = 595;
const hamlet = { ...site, x: site.x + 46, fort: false, pop: 20 };
S.communautes.push(hamlet);
assert.equal(game.communityRefuge(hamlet), null);
hamlet.x--;
assert.equal(game.communityRefuge(hamlet), site);
game.communityMonth();
assert.equal(site.pop, 600);
assert.equal(hamlet.pop, 8);
assert.equal(game.communityRefuge(hamlet), null);
console.log('OK · Cession, distance de refuge et capacité du fort');

S.bnw=1607;
war=trade=false;
S.communautes=[site];
Object.assign(game,{terrainAt:()=>'montagne',season:()=>'Hiver',seasonAt:(x,y,s)=>s,trHas:()=>trade});
site.pop=200;
delete site.grain;
assert.equal(game.communityBudget(site).stock,16);
site.grain=0;
assert.equal(game.communityBudget(site).shortage,5);
trade=true;
assert.equal(game.communityBudget(site).shortage,2);
trade=false;
game.communityMonth();
assert.equal(site.pop,190);
MP.role='guest';
assert.equal(game.communityRelief(site),false);
MP.role=null;
const treasury=S.gold.fra;
assert.equal(game.communityRelief(site),true);
assert.equal(S.gold.fra,treasury-35);
assert.equal(JSON.parse(JSON.stringify(site)).grain,16);
assert.equal(game.communityBudget(site).shortage,0);
console.log('OK · Hiver, commerce, pénurie, secours, sérialisation et verrou multijoueur');
