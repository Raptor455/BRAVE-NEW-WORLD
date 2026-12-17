'use strict';
// Références des troupes : effectifs et levées, moral de chaque jour, désertion,
// mutinerie, suites d'une bataille, solde impayée, plafond de l'ordinateur.
// Voir docs/regles/troupes.md.
const {ligne, corps, monde, publier, regle} = require('./ancien.cjs');

// Le hasard de l'ancien jeu est remplacé par une file de tirages fournie en entrée.
const E = {tirages: [], chez_soi: false, guerre: false, ordinateur: true, journal: []};
const MathTire = Object.create(Math);
MathTire.random = () => { if (!E.tirages.length) throw Error('Tirage manquant'); return E.tirages.shift(); };

const ev = monde({
  E, Math: MathTire,
  S: {day: 0, armies: [], gens: [], gold: {fra: 100, esp: 100}},
  FAC: {fra: {}, esp: {}},
  ownerAt: () => (E.chez_soi ? E.a.side : 'autre'),
  ME: () => 'fra', isHuman: s => s === 'fra', aiRun: () => E.ordinateur,
  sidesList: () => ['fra', 'esp', 'hol'], atWar: () => E.guerre,
  log: m => E.journal.push(m), armyLabel: a => a.name, sel: null, genOf: () => null,
}, [
  corps('002', 'const UT={'), ligne('002', 'const KSPEED='), ligne('002', 'const TRAIN='),
  // Effectifs réels : ×4 (bloc 075), puis l'échelle historique de 1607 (bloc 168).
  ligne('075', 'const MEN_K='), ligne('075', 'function menScale()'), 'menScale()',
  ligne('168', 'const EFF_1607='), ligne('168', 'function effScale()'), 'effScale()',
  ligne('031', 'const XP_STAR='), ligne('031', 'const MOR0='), ligne('031', 'const stars='),
  ligne('031', 'const hasTr='), ligne('031', 'const armyMen='), ligne('031', 'const mercenary='),
  corps('020', 'function cleanArmy(a){'),
  // Moral et désertion du jour : la boucle par armée de daily (bloc 031), telle quelle.
  'function moralJour(a,g,lost,se){' + ligne('031', '    const home=ownerAt(a.x,a.y)', 5) + '}',
  'function desertion(a,g,d){' + ligne('031', '    if(a.mor<35&&!a.ship){', 3) + '}',
  // Mutinerie du jour (bloc 053), et ses deux remèdes.
  'function mutinerie(a){const m=a.mor==null?MOR0:a.mor;' + ligne('053', '    const unpaid=', 4) + '}',
  ligne('053', 'function donativum(a)'), ligne('053', 'function decimate(a)', 2),
  // Suites d'une bataille (bloc 031) et repli du vaincu (blocs 023 et 031).
  'function apresBataille(win,lose){' + ligne('031', '  for(const a of win){if(a.dead)continue;a.mor=', 5) + '}',
  // Un général prudent ramène la perte à 3 % (031).
  'function repli(a,g){const before=new Map(a.units.map(u=>[u,u.men]));' + ligne('023', '  a.units.forEach(u=>u.men*=.92);cleanArmy(a)') +
    ligne('031', "  if(hasTr(g,'prud'))") + ligne('031', '  a.mor=Math.max(0,(a.mor==null?MOR0:a.mor)-8);', 2) + '}',
  // Armée type d'une puissance (092) : n régiments répartis selon les poids.
  corps('092', 'const PS_ARMEE={'), corps('092', 'function psSpec(pk,n){'),
  // Moral d'une armée qui reçoit un régiment (bloc 031, moveUnit).
  'function fusion(from,to,u){' + ligne('031', '  const m0=armyMen(to),mu=u.men;to.mor=') + '}',
  // Solde impayée à la clôture du mois (bloc 031).
  'function impayee(side){' + ligne('031', '    let gone=0;for(const a of S.armies)') + '}',
  ligne('168', 'const EFF_PLAFOND='), ligne('168', 'function effPlafond(side)'),
]);
const S = ev('S');
const TYPES = ['piquiers', 'mousquet', 'arquebuse', 'tercio', 'enfants', 'cuirass', 'reitres', 'chevleg', 'dragons',
  'canleg', 'canlourd', 'guerriers', 'tireurs', 'cgarn', 'cpresidio', 'milice', 'cfranche'];
const armee = (plus = {}) => ({id: 1, side: 'fra', name: 'Armée', x: 0, y: 0, legs: [], units: [], mor: 65, ...plus});
const regiments = (n, t = 'piquiers', men = 1200) => Array.from({length: n}, () => ({t, men}));
const hommes = a => a.units.map(u => u.men);
const general = g => (g ? {xp: [0, 3, 7, 12, 18, 25][g.etoiles || 0], tr: g.traits || []} : null);

// ---- 1. Types de troupe : effectif plein, prix, jours de levée ----
const types = TYPES.map(t => ({nom: t, entree: {type: t},
  attendu: ev(`({hommes: UT.${t}.men, prix: UT.${t}.cost, jours_de_levee: TRAIN[UT.${t}.k], garnison: !!UT.${t}.gar})`)}));

// ---- 2. Levée en ville : la file avance d'un jour par jour ----
const levee = [];
for (const [t, jours, proprietaire] of [['piquiers', 20, true], ['piquiers', 1, true], ['piquiers', 1, false],
  ['cuirass', 25, true], ['dragons', 2, true], ['canlourd', 45, true], ['enfants', 15, true]]) {
  let jour = 0;
  E.recu = null;
  ev(`var addRecruit=(i,side,t)=>{E.recu={side,t}}`);
  S.q = {v: {t, d: jours, side: 'fra'}}; ev(`var NI={v:0},ownerN=()=>${proprietaire ? "'fra'" : "'esp'"}`);
  while (S.q.v && jour < 100) { jour++; ev(ligne('020', '  for(const id in S.q){const q=S.q[id];q.d--;')); }
  levee.push({nom: `${t}, ${jours} jour${jours > 1 ? 's' : ''} restant${jours > 1 ? 's' : ''}${proprietaire ? '' : ', ville perdue'}`, entree: {type: t, jours_restants: jours, ville_tenue: proprietaire},
    attendu: {jours_ecoules: jour, levee: !!E.recu}});
}

// ---- 3. Moral du jour : cible, puis pas d'au plus 2 points ----
const moral = [];
function m(nom, e) {
  const entree = {moral: 65, etoiles: null, traits: [], fatigue: 0, camp: false, chez_soi: false, garnison: false,
    affamee: false, solde_impayee: false, saison: 'Printemps', col: false, pertes_du_jour: 0, regiments: 10, armee_de_place: false, ...e};
  const g = entree.etoiles == null ? null : general(entree);
  E.chez_soi = entree.chez_soi;
  E.a = armee({mor: entree.moral, fat: entree.fatigue, camp: entree.camp ? {ok: true} : null, inG: entree.garnison, g: entree.armee_de_place,
    food: entree.affamee ? 0 : 50, legs: entree.col ? [{type: 'col'}] : [], units: regiments(entree.regiments)});
  S.gold.fra = entree.solde_impayee ? 0 : 100;
  E.g = g; E.se = entree.saison; E.lost = entree.pertes_du_jour;
  ev('moralJour(E.a,E.g,E.lost,E.se)');
  moral.push({nom, entree, attendu: {moral: E.a.mor}});
}
m('au repos, sans général', {});
m('général 2 étoiles', {etoiles: 2});
m('général 5 étoiles, aimé', {etoiles: 5, traits: ['aime']});
m('général impopulaire', {etoiles: 1, traits: ['impop']});
m('général 0 étoile', {etoiles: 0});
m('fatigue 61', {etoiles: 1, fatigue: 61});
m('fatigue 60 (pas encore)', {etoiles: 1, fatigue: 60});
m('camp fortifié', {etoiles: 1, camp: true});
m('chez soi', {etoiles: 1, chez_soi: true});
m('en garnison chez soi', {garnison: true, chez_soi: true, moral: 40});
m('en garnison, affamée', {etoiles: 1, garnison: true, affamee: true});
m('armée de place : plancher 55', {armee_de_place: true, garnison: true, moral: 30, affamee: true, solde_impayee: true});
m('armée de place affamée : pas de −25', {armee_de_place: true, moral: 70, affamee: true});
m('traits sans général', {traits: ['aime']});
m('affamée', {etoiles: 1, affamee: true});
m('solde impayée', {etoiles: 1, solde_impayee: true});
m('hiver hors de ses terres', {etoiles: 1, saison: 'Hiver'});
m('hiver chez soi', {etoiles: 1, saison: 'Hiver', chez_soi: true});
m('dans un col', {etoiles: 1, col: true});
m('pertes du jour 1 % (pas encore)', {etoiles: 1, pertes_du_jour: 120});
m('pertes du jour au-dessus de 1 %', {etoiles: 1, pertes_du_jour: 121});
m('tout va mal : plancher 5', {moral: 10, affamee: true, solde_impayee: true, saison: 'Hiver', col: true, fatigue: 80, traits: ['impop'], etoiles: 0, pertes_du_jour: 500});
m('tout va bien : plafond 95', {moral: 94, etoiles: 5, traits: ['aime'], camp: true, chez_soi: true, garnison: true, armee_de_place: true});
m('remonte de 2 au plus', {moral: 30, etoiles: 3});
m('remonte de moins de 2', {moral: 67, etoiles: 1});
m('descend de 2 au plus', {moral: 90});
m('moral fractionnaire', {moral: 47.35, etoiles: 2});
m('moral au-dessus de la cible de 1,5', {moral: 69.5, etoiles: 1});

// ---- 4. Désertion sous 35 de moral ----
const deser = [];
function ds(nom, e) {
  const entree = {moral: 30, aime: false, regiments: [1200, 1200], type: 'piquiers', jour: 1, ...e};
  E.journal = [];
  E.a = armee({mor: entree.moral, units: entree.regiments.map(men => ({t: entree.type, men}))});
  S.armies = [E.a];
  E.g = entree.aime ? {xp: 0, tr: ['aime']} : null;
  ev(`desertion(E.a,E.g,${entree.jour})`);
  deser.push({nom, entree, attendu: {hommes: hommes(E.a), dissoute: !!E.a.dead, message: E.journal.length > 0}});
}
ds('moral 35 : personne ne part', {moral: 35});
ds('moral 34', {moral: 34});
ds('moral 30', {});
ds('moral 10', {moral: 10});
ds('moral 0', {moral: 0});
ds('moral 0, général aimé', {moral: 0, aime: true});
ds('moral 20, cuirassiers', {moral: 20, type: 'cuirass', regiments: [500, 480]});
ds('moral 0, régiment presque vide', {moral: 0, regiments: [1200, 121]});
ds('moral 0, dernier régiment presque vide', {moral: 0, regiments: [121]});
ds('message tous les dix jours', {moral: 0, regiments: regiments(10).map(u => u.men), jour: 30});
ds('pas de message les autres jours', {moral: 0, regiments: regiments(10).map(u => u.men), jour: 31});

// ---- 5. Mutinerie ----
const mut = [];
function mu(nom, e) {
  const entree = {moral: 15, joueur: true, ordinateur: false, mutinee: false, affamee: false, solde_impayee: true, tirages: [0.05], regiments: 4, ...e};
  E.tirages = entree.tirages.slice(); E.journal = []; E.ordinateur = entree.ordinateur;
  E.a = armee({side: entree.joueur ? 'fra' : 'esp', mor: entree.moral, mut: entree.mutinee ? {t0: 0} : null,
    food: entree.affamee ? 0 : 50, legs: [{type: 'piste'}], units: regiments(entree.regiments)});
  S.gold.fra = S.gold.esp = entree.solde_impayee ? 0 : 100; S.paused = false;
  ev('mutinerie(E.a)');
  mut.push({nom, entree, attendu: {moral: E.a.mor, mutinee: !!E.a.mut, arretee: E.a.legs.length === 0, hommes: hommes(E.a),
    pause: !!S.paused, tirages_restants: E.tirages.length}});
}
mu('éclate : moral 15, solde impayée, tirage 0,05', {});
mu('n’éclate pas : tirage 0,08', {tirages: [0.08]});
mu('n’éclate pas : moral 20', {moral: 20, tirages: []});
mu('n’éclate pas : payée et nourrie', {solde_impayee: false, tirages: []});
mu('éclate : affamée mais payée', {solde_impayee: false, affamee: true});
mu('ordinateur : éclate puis décime (tirage 0,3)', {joueur: false, ordinateur: true, tirages: [0.05, 0.3]});
mu('ordinateur : éclate et reste mutinée (tirage 0,6)', {joueur: false, ordinateur: true, tirages: [0.05, 0.6]});
mu('autre joueur humain : éclate, pas de décimation', {joueur: false, tirages: [0.05]});
mu('mutinée, moral 15 : s’use', {mutinee: true, tirages: []});
mu('mutinée, moral 40 : s’use encore', {mutinee: true, moral: 40, tirages: []});
mu('mutinée, moral 41 : s’éteint', {mutinee: true, moral: 41, tirages: []});
mu('mutinée, moral 0,2', {mutinee: true, moral: 0.2, tirages: []});

const remede = [];
for (const [fn, regs, or, mor, aime] of [['donativum', [1200, 1200, 1200, 1200], 100, 15], ['donativum', regiments(8).map(u => u.men), 100, 15],
  ['donativum', regiments(8).map(u => u.men), 31, 15], ['donativum', [1200, 1200], 100, 90],
  ['decimate', [1200, 1200, 1200, 1200], 0, 15], ['decimate', [1200, 1200, 1200], 0, 95], ['decimate', [1200, 130], 0, 15, true]]) {
  E.journal = [];
  E.a = armee({mor: mor, mut: {t0: 0}, units: regs.map(men => ({t: 'piquiers', men}))}); S.armies = [E.a]; S.gold.fra = or;
  E.g = {name: 'Le général', tr: aime ? ['aime'] : []};
  ev(`genOf=()=>E.g;${fn}(E.a)`);
  remede.push({nom: `${fn === 'donativum' ? 'donativum' : 'décimation'}, ${regs.length} régiments, ${or} or, moral ${mor}${aime ? ', général aimé' : ''}`,
    entree: {remede: fn === 'donativum' ? 'donativum' : 'decimation', regiments: regs, or, moral: mor, general_aime: !!aime},
    attendu: {or: S.gold.fra, moral: E.a.mor, mutinee: !!E.a.mut, hommes: hommes(E.a), general_aime: E.g.tr.includes('aime')}});
}
ev('genOf=()=>null');

// ---- 6. Après une bataille, et repli du vaincu ----
const bataille = [];
for (const [nom, mv, mp, mav, mpv] of [['vainqueur 65, vaincu 65, voisins 65', 65, 65, 65, 65], ['vainqueur 90, vaincu 20', 90, 20, 50, 50],
  ['vainqueur 50,5, vaincu 24,5', 50.5, 24.5, 99, 2]]) {
  const v = armee({id: 1, mor: mv}), p = armee({id: 2, side: 'esp', mor: mp}), av = armee({id: 3, mor: mav}), apv = armee({id: 4, side: 'esp', mor: mpv}),
    tiers = armee({id: 5, side: 'hol', mor: 65});
  S.armies = [v, p, av, apv, tiers]; E.v = v; E.p = p;
  ev('apresBataille([E.v],[E.p])');
  bataille.push({nom, entree: {vainqueur: mv, vaincu: mp, autre_armee_du_vainqueur: mav, autre_armee_du_vaincu: mpv, armee_d_un_tiers: 65},
    attendu: {vainqueur: v.mor, vaincu: p.mor, autre_armee_du_vainqueur: av.mor, autre_armee_du_vaincu: apv.mor, armee_d_un_tiers: tiers.mor}});
}
const repli = [];
for (const [mor, regs, prudent] of [[65, [1200, 1200]], [37.9, [1200, 600]], [38, [1200, 600]], [20, [1200, 140, 131]], [5, [500]],
  [65, [1200, 1200], true], [20, [1200, 140, 128], true]]) {
  E.a = armee({mor, units: regs.map(men => ({t: 'piquiers', men}))}); S.armies = [E.a];
  E.g = prudent ? {tr: ['prud']} : null;
  ev('repli(E.a,E.g)');
  repli.push({nom: `moral ${mor}, ${regs.length} régiment${regs.length > 1 ? 's' : ''}${prudent ? ', général prudent' : ''}`, entree: {moral: mor, regiments: regs, prudent: !!prudent},
    attendu: {moral: E.a.mor, hommes: hommes(E.a), dissoute: !!E.a.dead}});
}

// ---- 7. Un régiment rejoint une armée : moral moyen pondéré par les hommes ----
const fusionner = [];
for (const [ma, ha, mb, hb] of [[65, 6000, 65, 1200], [80, 6000, 30, 1200], [40, 1200, 90, 1500], [70, 0, 30, 1200], [50, 3000, 50, 0]]) {
  const from = armee({id: 2, mor: mb, units: [{t: 'piquiers', men: hb}]}), to = armee({id: 1, mor: ma, units: ha ? [{t: 'piquiers', men: ha}] : []});
  E.from = from; E.to = to;
  ev('fusion(E.from,E.to,E.from.units[0])');
  fusionner.push({nom: `armée ${ha} h à ${ma}, régiment ${hb} h à ${mb}`, entree: {moral_armee: ma, hommes_armee: ha, moral_regiment: mb, hommes_regiment: hb},
    attendu: {moral: to.mor}});
}

// ---- 8. Solde impayée à la clôture : moral −10 dans toutes les armées du camp ----
const impaye = [];
for (const mors of [[65, 40], [8, 100]]) {
  S.armies = mors.map((mor, i) => armee({id: i + 1, mor, units: regiments(2)}));
  S.armies.push(armee({id: 9, side: 'esp', mor: 65, units: regiments(1)}));
  E.journal = [];
  ev("impayee('fra')");
  impaye.push({nom: `armées à ${mors.join(' et ')}`, entree: {moraux: mors}, attendu: {moraux: S.armies.filter(a => a.side === 'fra').map(a => a.mor),
    autre_camp: S.armies.find(a => a.side === 'esp').mor, hommes: S.armies.filter(a => a.side === 'fra').map(hommes)}});
}

// ---- 9. Plafond de régiments de l'ordinateur ----
const plafond = [];
for (const side of ['esp', 'fra', 'hol', 'ang', 'por', 'sue', 'dan', 'pol'])
  for (const guerre of [false, true]) {
    E.guerre = guerre;
    const p = ev(`effPlafond('${side}')`);
    plafond.push({nom: `${side}${guerre ? ', en guerre' : ''}`, entree: {puissance: side, en_guerre: guerre}, attendu: {plafond: p === Infinity ? null : p}});
  }

// ---- 10. Dissolution des régiments trop faibles (sous 10 % de leur effectif plein) ----
const dissolution = [];
for (const [t, men] of [['piquiers', 120], ['piquiers', 119.99], ['tercio', 149], ['tercio', 150], ['canleg', 4.81], ['canleg', 4.8], ['milice', 11]]) {
  E.a = armee({units: [{t, men}, {t: 'mousquet', men: 1200}]}); S.armies = [E.a];
  ev('cleanArmy(E.a)');
  dissolution.push({nom: `${t} à ${men} hommes`, entree: {type: t, hommes: men}, attendu: {garde: E.a.units.length === 2}});
}

// ---- 11. Armée type : n régiments répartis selon les poids de la puissance ----
const composition = [];
for (const pk of ['esp', 'fra', 'ang', 'hol', 'por', 'sue', 'dan', 'ind', 'pol'])
  for (const n of [1, 3, 7, 12, 17, 40]) {
    if (pk === 'pol' && n > 1) continue;
    composition.push({nom: `${pk}, ${n} régiment${n > 1 ? 's' : ''}`, entree: {puissance: pk, regiments: n},
      attendu: Object.fromEntries(ev(`psSpec('${pk}',${n})`))});
  }

// ---- 12. Congés (règle V167 du jeu Godot, jeu/outils/commandement150.cjs) ----
const conges = [];
for (const [fat, mor, or, deja] of [[30, 60, 100, false], [5, 98, 100, false], [0, 70, 100, false], [0, 64, 100, false], [30, 60, 19, false], [30, 60, 100, true]]) {
  const possible = !deja && (fat > 0 || mor < 65) && or >= 20;
  conges.push({nom: `fatigue ${fat}, moral ${mor}, ${or} or${deja ? ', déjà ce mois' : ''}`, entree: {fatigue: fat, moral: mor, or, deja_ce_mois: deja},
    attendu: possible ? {accorde: true, fatigue: Math.max(0, fat - 12), moral: Math.min(100, mor + 5), or: or - 20} : {accorde: false, fatigue: fat, moral: mor, or}});
}

publier('troupes', {
  types: regle(['002 : UT, TRAIN', '075 : menScale', '168 : effScale'], 'code',
    'Effectif plein d’un régiment en 1607 (hommes), prix de levée (or), jours de levée selon le genre, compagnie de place (garnison).', types),
  levee: regle(['020 : daily, file S.q'], 'code',
    'Une ville lève un régiment à la fois. Chaque jour la file perd un jour ; à zéro, le régiment paraît si la ville est encore tenue, sinon la levée est perdue.', levee),
  moral_du_jour: regle(['031 : daily, moral'], 'code',
    'Cible = 65 − 10 si fatigue > 60 + 4 au camp fortifié + 3 par étoile du général (−5 sans général) ± 12 aimé/impopulaire + 5 chez soi + 5 en garnison − 25 affamée (sauf armée de place) − 15 solde impayée − 10 l’hiver hors de ses terres − 8 dans un col − 8 si les pertes du jour dépassent 1 % des hommes ; armée de place au moins 55 ; bornée entre 5 et 95. garnison = armée de campagne à l’abri en ville ; armee_de_place = garnison permanente d’une ville. Traits sans général : sans effet. Le moral va vers la cible d’au plus 2 points par jour. pertes_du_jour et regiments (de 1 200 hommes) donnent la part des pertes.', moral),
  desertion: regle(['031 : daily, désertions'], 'code',
    'Sous 35 de moral, chaque régiment perd (35 − moral) × 0,04 % de ses hommes par jour (moitié avec un général aimé). Un régiment sous 10 % de son effectif plein est dissous. Message au joueur tous les dix jours si au moins 20 hommes sont partis.', deser),
  mutinerie: regle(['053 : daily, mutineries'], 'code',
    'Sous 20 de moral, sans solde ou sans vivres, 8 % de risque par jour. L’armée mutinée s’arrête, perd 0,3 de moral et 0,3 % des hommes par jour, jusqu’à ce que le moral dépasse 40. L’ordinateur décime une fois sur deux (−10 % d’hommes, +15 de moral), pas un autre joueur humain. Les armées de place et les flottes ne se mutinent pas (elles ne sont pas évaluées). tirages = valeurs successives du hasard.', mut),
  remedes: regle(['053 : donativum, decimate'], 'code',
    'Donativum : max(20, 4 × régiments) or, +20 de moral (plafond 100), fin de la mutinerie ; refusé si le trésor ne suffit pas. Décimation : −10 % d’hommes (régiments sous 10 % dissous), +15 de moral, fin de la mutinerie, le général perd le trait « aimé ».', remede),
  apres_bataille: regle(['031 : applyResult'], 'code',
    'Vainqueur +18, vaincu −25 ; les autres armées du camp vainqueur +3, du camp vaincu −4 ; borné entre 0 et 100.', bataille),
  repli: regle(['023 : retreat', '031 : retreat'], 'code',
    'Le vaincu qui se replie perd 8 % de ses hommes (dissolution comptée à ce moment), ramenés à 3 % avec un général prudent, et 8 de moral ; sous 30 de moral, encore 5 % des hommes.', repli),
  renfort: regle(['031 : moveUnit'], 'code',
    'Un régiment qui rejoint une armée apporte son moral : moyenne pondérée par les hommes.', fusionner),
  solde_impayee: regle(['031 : daily, solde impayée'], 'code',
    'À la clôture du mois, si la solde est impayée (voir economie.json, cloture_tresor), toutes les armées du camp perdent 10 de moral (plancher 0). Les mercenaires de l’Antiquité ne concernent pas 1607.', impaye),
  plafond_ordinateur: regle(['168 : EFF_PLAFOND, effPlafond'], 'code',
    'Régiments de campagne que l’ordinateur peut avoir (compagnies de place et franches non comptées) ; moitié en plus en guerre ; null = sans plafond.', plafond),
  dissolution: regle(['020 : cleanArmy'], 'code',
    'Un régiment est dissous quand il tombe sous 10 % de son effectif plein. Pour les canons légers, 48 × 0,1 vaut un peu plus de 4,8 en double précision : 4,8 hommes ne suffisent pas.', dissolution),
  composition: regle(['092 : PS_ARMEE, psSpec'], 'code',
    'Armée type d’une puissance (poids de jeu/donnees/1607/effectifs.json, armees_types) : n régiments répartis au prorata, les restes les plus forts d’abord (à égalité, dans l’ordre de la table) ; {} pour une puissance sans armée type.', composition),
  conges: regle(['jeu/outils/commandement150.cjs : congés (V167)'], 'formule',
    'Dans une ville amie, une fois par mois, si fatigue > 0 ou moral < 65 : 20 or, −12 de fatigue, +5 de moral (plafond 100).', conges),
});
