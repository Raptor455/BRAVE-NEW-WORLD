'use strict';
// Valeurs de référence des règles de bataille Pike & Shot, calculées par l'ancien jeu (src/bataille) sous Node, sans navigateur.
//   node outils/regles/bataille.cjs              écrit jeu/tests/references/bataille.json
//   node outils/regles/bataille.cjs --verifier   recalcule et échoue si le fichier ne correspond plus
// Chaque cas pose un ou quelques carrés à la main, applique UNE règle et note le résultat. Le hasard est fixé à 0,5 :
// les formules n'ont alors aucun écart aléatoire (rechargement nominal, visée sans dispersion). Cahier : docs/regles/bataille.md.
const fs = require('node:fs'), path = require('node:path');
const { charger, arrondi: r } = require('./bataille-moteur.cjs');
const SORTIE = path.resolve(__dirname, '..', '..', 'jeu', 'tests', 'references', 'bataille.json');
const NORD = -Math.PI / 2, SUD = Math.PI / 2, EST = 0, OUEST = Math.PI;
const TYPES_1607 = ['piquiers', 'mousquet', 'arquebuse', 'tercio', 'enfants', 'cuirass', 'reitres', 'chevleg', 'dragons', 'canleg', 'canlourd', 'guerriers', 'tireurs', 'cgarn', 'cpresidio', 'milice', 'cfranche'];
const etat = u => ({ hommes: r(u.men), moral: r(u.morale), deroute: !!u.routing, mort: !!u.dead });
const cas = [];
const ajouter = (id, regle, description, f) => { const B = charger(f.terrain); B.constant(0.5); const res = f.jouer(B, B.M); cas.push({ id, regle, description, entrees: res.entrees, attendu: res.attendu }); };

/* ---------- table des types ---------- */
function tableTypes() {
  const B = charger(), M = B.M, t = {};
  for (const k of TYPES_1607) {
    const T = M.T[k], g = B.regiment(0, k, 1000, 1000, NORD), c = g[0], R = T.ranged;
    t[k] = { nom: T.name, genre: T.kind, carres: g.length, hommes_regiment: T.men, hommes_carre: r(c.men), facteur_effectif: r(M.effK(c)),
      vitesse: T.speed, rotation: T.turn, attaque: T.atk, defense: T.def, moral: T.morale, charge: T.charge, robustesse: T.tough,
      piques: !!T.pike, foret: !!T.forest, dragons: !!T.drag, caracole: !!T.caracole, doctrine: ({ gre: 'defense', car: 'mobilite' })[M.EQB_DOC[k]] || null, cohesion: M.EQB_COH[k] || 50,
      tir: R ? { portee: R.range, degats: R.dmg, recharge: R.cd, arme: R.gun || 'arc', rangs: R.rk || 1, boulet: !!R.ball, mitraille: R.can ? { portee: R.can.range, degats: R.can.dmg } : null } : null };
    if (T.mix) t[k].mixte = { piques: g.filter(v => v.T.mixRole === 'pike').length, tireurs: g.filter(v => v.T.mixRole === 'shot').length };
    // place de chaque carré dans le régiment : colonne (vers la droite) et rang (0 = premier rang, -1 = second), pas de 16,64 m et 20 m
    t[k].places = g.map(v => [v._sx, v._sr]);
  }
  return t;
}

/* ---------- pertes et moral : hurt(e, X), X en hommes « d'origine » du régiment ---------- */
function pertes(id, type, X, description, prep, role) {
  ajouter(id, 'pertes', description, { jouer(B, M) {
    const e = B.carre(1, type, 1000, 1000, SUD, role), extra = prep ? prep(B, M, e) || {} : {}, avant = etat(e);
    const voisinsAvant = (extra.voisins || []).map(etat);
    M.hurt(e, X);
    return { entrees: Object.assign({ type, role: role || null, pertes_X: X, avant }, extra.entrees), attendu: Object.assign({ apres: etat(e) }, extra.voisins ? { voisins_avant: voisinsAvant, voisins_apres: extra.voisins.map(etat) } : null) };
  } });
}
pertes('pertes-mousquetaires', 'mousquet', 10, 'Dix hommes d\'origine perdus par un carré de mousquetaires (cohésion 50).');
pertes('pertes-piquiers', 'piquiers', 10, 'Même coup sur des piquiers : la cohésion 66 réduit le moral perdu (×0,84).');
pertes('pertes-tercio-piques', 'tercio', 10, 'Carré de piques d\'un tercio : cohésion 72 (×0,78), moral de départ 115.', null, 'pike');
pertes('pertes-tercio-mousquets', 'tercio', 10, 'Carré d\'angle (mousquetaires) d\'un tercio.', null, 'shot');
pertes('pertes-cuirassiers', 'cuirass', 10, 'Cuirassiers : cohésion 62.');
pertes('pertes-canon-leger', 'canleg', 1, 'Un homme d\'origine perdu par une pièce de canon léger (quatre pièces par batterie, facteur d\'effectif 4) : une batterie compte 12 hommes d\'origine.');
pertes('pertes-compagnie-garnison', 'cgarn', 10, 'Compagnie de garnison : facteur d\'effectif 0,4 (240 hommes en dix carrés).');
pertes('pertes-soutien', 'piquiers', 10, 'Deux carrés amis à moins de 30 m : le moral perdu est encore réduit (×0,9).', (B, M, e) => {
  const v = [B.carre(1, 'piquiers', 1018, 1000, SUD), B.carre(1, 'piquiers', 982, 1000, SUD)]; return { entrees: { amis_proches: 2 } }; });
pertes('deroute-par-effectif', 'mousquet', 520, 'Sous 15 % de l\'effectif, le carré part en déroute ; un carré ami à 50 m perd 0,8 de moral (8, dont 7,2 rendus).', (B, M, e) => {
  const v = B.carre(1, 'mousquet', 1050, 1000, SUD); return { entrees: { ami_a: 50 }, voisins: [v] }; });
pertes('deroute-par-moral', 'milice', 250, 'Le moral tombe à zéro avant l\'effectif : déroute.');
pertes('pertes-en-deroute', 'mousquet', 10, 'Carré déjà en déroute : pertes ×0,6 (réglage « fuite »), sans cohésion ni défense de fatigue.', (B, M, e) => { e.routing = true; e.morale = 0; return { entrees: { en_deroute: true } }; });
pertes('pertes-fatigue', 'mousquet', 10, 'Carré épuisé (fatigue 1) : il encaisse 25 % de plus (défense ×0,8).', (B, M, e) => { e._fa = 1; return { entrees: { fatigue: 1 } }; });

/* ---------- corps à corps : melee(attaquant, 1 s) ---------- */
function melee(id, att, def, description, o) {
  o = o || {};
  ajouter(id, 'melee', description, { terrain: o.terrain, jouer(B, M) {
    const a = B.carre(0, att, 1000, 1000, NORD, o.roleA), e = B.carre(1, def, 1000, 984, o.faceDef == null ? SUD : o.faceDef, o.roleD);
    if (o.charge) { a.chargeT = 4; a.chargeK = a.T.charge; }
    if (o.herisson) { e.wantH = true; e.herisson = o.herisson; }
    if (o.herissonA) { a.wantH = true; a.herisson = o.herissonA; }
    if (o.fort) e.fort = { x: e.x, y: e.y + 13, ang: e.ang, w: 20, side: 1, b: o.fort };
    if (o.deroute) { e.routing = true; e.morale = 0; }
    if (o.ordreA) a._st = o.ordreA; if (o.ordreD) e._st = o.ordreD;
    if (o.fatigueA) a._fa = o.fatigueA;
    if (o.piedATerre) e.mounted = false;
    B.contact(a, e);
    const avant = { attaquant: etat(a), defenseur: etat(e) };
    M.melee(a, 1);
    const ent = { attaquant: att, defenseur: def, duree: 1, cote: o.faceDef == null || o.faceDef === SUD ? 'face' : o.faceDef === NORD ? 'dos' : 'flanc', avant };
    for (const k of ['charge', 'herisson', 'herissonA', 'fort', 'deroute', 'ordreA', 'ordreD', 'fatigueA', 'roleA', 'roleD', 'piedATerre']) if (o[k] != null) ent[k] = o[k];
    if (o.terrain) ent.terrain = o.terrain;
    return { entrees: ent, attendu: { attaquant: etat(a), defenseur: etat(e), elan_restant: r(a.chargeT) } };
  } });
}
melee('melee-piquiers-mousquetaires', 'piquiers', 'mousquet', 'Une seconde de corps à corps de face, sans charge.');
melee('melee-mousquetaires-piquiers', 'mousquet', 'piquiers', 'L\'inverse : le mousquetaire est faible à l\'arme blanche, la pique tient (doctrine « défense », +15 % arrêtée au contact).');
melee('melee-flanc', 'piquiers', 'mousquet', 'Attaque de flanc : pertes ×1,6 et 1,5 de moral par seconde en plus.', { faceDef: EST });
melee('melee-dos', 'piquiers', 'mousquet', 'Attaque de dos : pertes ×2,3 et 3,25 de moral par seconde en plus.', { faceDef: NORD });
melee('melee-cavalerie-face', 'cuirass', 'mousquet', 'Cavalerie contre infanterie de face, sans élan : moitié de pertes.');
melee('melee-cavalerie-charge', 'cuirass', 'mousquet', 'La même en pleine charge (élan ×2) : pertes doublées et 3 de moral par seconde.', { charge: 1 });
melee('melee-cavalerie-flanc', 'cuirass', 'mousquet', 'Charge de flanc : plus de moitié de pertes, ×1,6, ×2 d\'élan.', { charge: 1, faceDef: EST });
melee('melee-cavalerie-piques-face', 'cuirass', 'piquiers', 'Charge sur des piques de face : l\'élan est brisé, la cavalerie ne frappe qu\'à moitié (en plus de la moitié contre l\'infanterie de face) et perd 1,2 de moral par seconde.', { charge: 1 });
melee('melee-cavalerie-piques-flanc', 'cuirass', 'piquiers', 'Charge sur le flanc de piquiers sans hérisson : l\'élan passe.', { charge: 1, faceDef: EST });
melee('melee-cavalerie-herisson', 'cuirass', 'piquiers', 'Charge sur un hérisson formé, par le flanc : pas de flanc, élan brisé, ×0,3, et 4,7 de moral par seconde pour le cavalier.', { charge: 1, faceDef: EST, herisson: 1 });
melee('melee-cavalerie-angle-tercio-herisson', 'chevleg', 'tercio', 'Charge sur un carré de mousquetaires d\'un tercio en hérisson : abrité sous les piques (×0,3).', { charge: 1, herisson: 1, roleD: 'shot' });
melee('melee-piques-cavalerie', 'piquiers', 'cuirass', 'Piquiers contre cavalerie de face : ×1,6.');
melee('melee-herisson-cavalerie', 'piquiers', 'cuirass', 'Piquiers en hérisson contre cavalerie : ×1,6 × 2,4.', { herissonA: 1 });
melee('melee-cavalerie-dragons-a-pied', 'chevleg', 'dragons', 'Cavalerie contre dragons pied à terre, de face : ×0,7.', { piedATerre: 1 });
melee('melee-retranchement', 'piquiers', 'mousquet', 'Défenseur derrière un retranchement achevé, attaqué de face : −30 % de pertes.', { fort: 1 });
melee('melee-charge-retranchement', 'chevleg', 'mousquet', 'Charge sur un retranchement de face : l\'élan est perdu.', { charge: 1, fort: 1 });
melee('melee-colline-attaquant', 'piquiers', 'mousquet', 'Attaquant sur une colline : +10 %.', { terrain: { hills: [{ x: 1000, y: 1040, r: 60 }] } });
melee('melee-colline-defenseur', 'piquiers', 'mousquet', 'Défenseur sur une colline : défense ×1,25.', { terrain: { hills: [{ x: 1000, y: 944, r: 60 }] } });
melee('melee-foret-guerriers', 'guerriers', 'mousquet', 'Guerriers amérindiens en forêt : ×1,35 en attaque.', { terrain: { forests: [{ x: 1000, y: 992, r: 60 }] } });
melee('melee-contre-guerriers-foret', 'piquiers', 'guerriers', 'Contre des guerriers en forêt : ×0,75.', { terrain: { forests: [{ x: 1000, y: 992, r: 60 }] } });
melee('melee-fuyard', 'chevleg', 'mousquet', 'Cible en déroute : ×2,2 pour qui frappe, ×0,6 côté fuyard (réglage « fuite »), plus de demi-pertes contre la cavalerie.', { deroute: 1 });
melee('melee-fatigue', 'piquiers', 'mousquet', 'Attaquant épuisé (fatigue 1) : attaque −30 %.', { fatigueA: 1 });
melee('melee-ordre-pousser', 'piquiers', 'mousquet', 'Attaquant en « pousser » (×1,18) contre un défenseur en « tenir » (×0,7).', { ordreA: 'push', ordreD: 'hold' });
melee('melee-ordre-repli', 'piquiers', 'mousquet', 'Attaquant en « repli » (×0,65) contre un défenseur en « pousser » (×1,15).', { ordreA: 'back', ordreD: 'push' });

/* ---------- tir des armes à feu : shoot(tireur) puis landProj(balle) ---------- */
function tir(id, tireur, cible, dist, description, o) {
  o = o || {};
  ajouter(id, 'tir', description, { terrain: o.terrain, jouer(B, M) {
    const u = B.carre(0, tireur, 1000, 1000, NORD, o.roleT), e = B.carre(1, cible, 1000, 1000 - dist, o.faceCible == null ? SUD : o.faceCible, o.roleC);
    if (o.feu) M.ps.setFire(u, o.feu);
    if (o.piedATerre) u.mounted = false;
    if (o.enMarche) u.moving = true;
    if (o.hommes) u.men = o.hommes;
    if (o.herisson) { e.wantH = true; e.herisson = o.herisson; }
    if (o.fort) e.fort = { x: e.x, y: e.y + 13, ang: e.ang, w: 20, side: 1, b: o.fort };
    if (o.fumee) M.ps.addSmoke(1000, 1000 - dist / 2, o.fumee.r, o.fumee.a, 60);
    if (o.ami) B.carre(0, 'piquiers', 1000, 1000 - o.ami, NORD);
    if (o.melee) { const f = B.carre(0, 'piquiers', 1000, 1000 - dist + 16, NORD); B.contact(f, e); }
    const ent = { tireur, cible, distance: dist, portee_utile: r(dist - e.w / 3), mode: u.fire || null, avant: etat(e) };
    for (const k of ['feu', 'piedATerre', 'enMarche', 'hommes', 'herisson', 'fort', 'fumee', 'ami', 'melee', 'roleT', 'roleC']) if (o[k] != null) ent[k] = o[k];
    if (o.terrain) ent.terrain = o.terrain;
    if (o.faceCible != null) ent.cible_de = o.faceCible === NORD ? 'dos' : 'flanc';
    u.cd = 0; M.shoot(u, 0.1);
    const p = M.projs[M.projs.length - 1];
    if (!p) return { entrees: ent, attendu: { tire: false, prochain_essai: r(u.cd), charge: r(u.load == null ? 0 : u.load) } };
    const att = { tire: true, recharge: r(u.cd) };
    if (p.ps) { att.degats = r(p.ps.dmg); att.choc_moral = r(p.ps.sh); att.salve = !!p.salve; att.vol = r(p.dur); }
    else { att.degats = r(p.dmg); att.vol = r(p.dur); }
    att.fumee_laissee = M.fumee.length - (o.fumee ? 1 : 0);
    M.landProj(p); att.cible = etat(e);
    return { entrees: ent, attendu: att };
  } });
}
tir('tir-contremarche-mi-portee', 'mousquet', 'piquiers', 90, 'Contremarche (un rang sur six) à mi-portée sur des piquiers.');
tir('tir-contremarche-bout-portant', 'mousquet', 'piquiers', 25, 'Contremarche à bout portant : précision proche de 1,3, choc moral ×1,6.');
tir('tir-contremarche-portee-max', 'mousquet', 'piquiers', 174, 'Contremarche à portée maximale : précision 0,25, choc moral ×0,4.');
tir('tir-salve-generale', 'mousquet', 'piquiers', 90, 'Salve générale : tous les rangs, précision ×1,15, choc moral 14, rechargement 1,5 fois plus long.', { feu: 'salve' });
tir('tir-salve-bout-portant', 'mousquet', 'mousquet', 25, 'Salve générale à bout portant sur des mousquetaires.', { feu: 'salve' });
tir('tir-feu-retenu', 'mousquet', 'piquiers', 90, 'Feu retenu : le carré reste chargé et ne tire pas.', { feu: 'hold' });
tir('tir-en-marche', 'mousquet', 'piquiers', 90, 'L\'infanterie ne tire pas en marchant.', { enMarche: 1 });
tir('tir-hors-portee', 'mousquet', 'piquiers', 200, 'Cible hors de portée : nouvel essai une demi-seconde plus tard.');
tir('tir-ami-sur-la-ligne', 'mousquet', 'piquiers', 120, 'Un carré ami sur la ligne de tir : on ne tire pas à travers ses propres troupes.', { ami: 60 });
tir('tir-melee-amie', 'mousquet', 'piquiers', 120, 'La cible se bat contre un carré ami : on ne tire pas dans la mêlée.', { melee: 1 });
tir('tir-fumee', 'mousquet', 'piquiers', 90, 'Fumée épaisse sur la ligne de tir : précision réduite jusqu\'à −55 %, choc moral jusqu\'à −40 %.', { fumee: { r: 40, a: 0.9 } });
tir('tir-effectif-reduit', 'mousquet', 'piquiers', 90, 'Carré réduit à 30 hommes sur 120 : dégâts et choc × racine de 0,25.', { hommes: 30 });
tir('tir-arquebuse', 'arquebuse', 'piquiers', 60, 'Arquebusiers en contremarche (cinq rangs).');
tir('tir-enfants-perdus', 'enfants', 'mousquet', 75, 'Enfants perdus : un seul rang, chaque tir est une salve (choc 14).');
tir('tir-enfants-perdus-en-marche', 'enfants', 'mousquet', 75, 'Les tirailleurs tirent en marchant, précision ×0,6.', { enMarche: 1 });
tir('tir-pistolets', 'cuirass', 'piquiers', 30, 'Pistolets des cuirassiers : tout le carré tire, choc moral 2,5.');
tir('tir-dragons-a-pied', 'dragons', 'mousquet', 70, 'Dragons pied à terre : dégâts ×0,75 (un homme sur quatre tient les chevaux).', { piedATerre: 1 });
tir('tir-dragons-a-cheval', 'dragons', 'mousquet', 70, 'Dragons à cheval : pas de tir.');
tir('tir-tercio-angle', 'tercio', 'mousquet', 90, 'Carré d\'angle d\'un tercio : il tire comme des mousquetaires.', { roleT: 'shot' });
tir('tir-fusil-de-traite', 'tireurs', 'mousquet', 80, 'Tireurs amérindiens au fusil de traite : un seul rang, chaque tir est une salve.');
tir('tir-arc', 'guerriers', 'mousquet', 70, 'Arc des guerriers amérindiens : règle des traits (pas une arme à feu), plus 0,3 de moral (doctrine « mobilité », traits seulement).');
tir('tir-sur-tirailleurs', 'mousquet', 'enfants', 90, 'Cible en ordre lâche : précision ×0,65.');
tir('tir-sur-cavalerie', 'mousquet', 'cuirass', 90, 'Cible montée : précision ×1,1, choc moral ×1,15.');
tir('tir-sur-canon', 'mousquet', 'canleg', 90, 'Sur une pièce d\'artillerie (robustesse 3).');
tir('tir-sur-herisson', 'mousquet', 'piquiers', 90, 'Sur un hérisson formé : 30 % de pertes en plus.', { herisson: 1 });
tir('tir-sur-colline', 'mousquet', 'piquiers', 90, 'Cible sur une colline : −15 % de pertes.', { terrain: { hills: [{ x: 1000, y: 900, r: 40 }] } });
tir('tir-sur-retranchement', 'mousquet', 'mousquet', 90, 'Cible retranchée, tirée de face : −55 % de pertes, −40 % de choc moral.', { fort: 1 });
tir('tir-sur-retranchement-de-dos', 'mousquet', 'mousquet', 90, 'Retranchement pris à revers : aucun abri.', { fort: 1, faceCible: NORD });
tir('tir-sur-guerriers-en-foret', 'mousquet', 'guerriers', 60, 'Guerriers amérindiens en forêt, à moins de 90 m : pertes ×0,55, choc ×0,6.', { terrain: { forests: [{ x: 1000, y: 940, r: 30 }] } });
tir('tir-guerriers-caches', 'mousquet', 'guerriers', 130, 'Guerriers en forêt au-delà de 90 m, qui ne tirent pas : invisibles, pas de tir.', { terrain: { forests: [{ x: 1000, y: 870, r: 30 }] } });

/* ---------- artillerie ---------- */
ajouter('canon-boulet-enfilade', 'canon', 'Boulet d\'un canon léger sur trois carrés alignés : il garde 72 % de son énergie après chaque carré, frappe plus fort les piques (×1,35) et le hérisson.', { jouer(B, M) {
  const u = B.carre(0, 'canleg', 1000, 1000, NORD), c = [B.carre(1, 'mousquet', 1000, 700, SUD), B.carre(1, 'piquiers', 1000, 682, SUD), B.carre(1, 'piquiers', 1000, 630, SUD)];
  c[2].wantH = true; c[2].herisson = 1; const avant = c.map(etat);
  u.cd = 0; M.shoot(u, 0.1); const p = M.projs[0]; M.landProj(p);
  return { entrees: { tireur: 'canleg', cibles: [{ type: 'mousquet', distance: 300 }, { type: 'piquiers', distance: 318 }, { type: 'piquiers', distance: 370, herisson: 1 }], avant },
    attendu: { genre: p.k, recharge: r(u.cd), point_de_chute: r(p.graze), course: r(p.len), rebonds: p.bounces.length, vol: r(p.dur), touches: p.hits.length, apres: c.map(etat) } };
} });
ajouter('canon-boulet-entre-deux-rebonds', 'canon', 'Un carré placé entre le point de chute et le premier rebond : le boulet passe au-dessus.', { jouer(B, M) {
  const u = B.carre(0, 'canleg', 1000, 1000, NORD), c = [B.carre(1, 'mousquet', 1000, 700, SUD), B.carre(1, 'mousquet', 1000, 665, SUD)], avant = c.map(etat);
  u.cd = 0; M.shoot(u, 0.1); const p = M.projs[0]; M.landProj(p);
  return { entrees: { tireur: 'canleg', cibles: [{ type: 'mousquet', distance: 300 }, { type: 'mousquet', distance: 335 }], avant }, attendu: { touches: p.hits.length, apres: c.map(etat) } };
} });
ajouter('canon-lourd-boulet', 'canon', 'Boulet de canon lourd à 600 m sur des piquiers.', { jouer(B, M) {
  const u = B.carre(0, 'canlourd', 1000, 1000, NORD), e = B.carre(1, 'piquiers', 1000, 400, SUD), avant = etat(e);
  u.cd = 0; M.shoot(u, 0.1); const p = M.projs[0]; M.landProj(p);
  return { entrees: { tireur: 'canlourd', cible: 'piquiers', distance: 600, avant }, attendu: { genre: p.k, recharge: r(u.cd), course: r(p.len), apres: etat(e) } };
} });
ajouter('canon-mitraille', 'canon', 'Mitraille d\'un canon léger sous 190 m : un cône de ±0,12 rad ; pertes selon la distance (×1 au canon, ×0,35 en bout de portée).', { jouer(B, M) {
  const u = B.carre(0, 'canleg', 1000, 1000, NORD), c = [B.carre(1, 'mousquet', 1000, 900, SUD), B.carre(1, 'cuirass', 1012, 850, SUD), B.carre(1, 'mousquet', 1060, 900, SUD)], avant = c.map(etat);
  u.cd = 0; M.shoot(u, 0.1); const p = M.projs[0]; M.landProj(p);
  return { entrees: { tireur: 'canleg', cibles: [{ type: 'mousquet', distance: 100, ecart: 0 }, { type: 'cuirass', distance: 150, ecart: 12 }, { type: 'mousquet', distance: 100, ecart: 60 }], avant },
    attendu: { genre: p.k, recharge: r(u.cd), portee: r(p.range), touches: p.hits.length, apres: c.map(etat) } };
} });
ajouter('canon-en-batterie', 'canon', 'Une pièce qui vient de bouger ne tire pas avant 3 s (remise en batterie).', { jouer(B, M) {
  const u = B.carre(0, 'canleg', 1000, 1000, NORD); B.carre(1, 'mousquet', 1000, 700, SUD);
  M.time = 10; u._movT = 8; u.cd = 0; M.shoot(u, 0.1); const a = M.projs.length; M.time = 11.1; M.shoot(u, 0.1);
  return { entrees: { dernier_mouvement: 8, essais: [10, 11.1] }, attendu: { tirs: [a, M.projs.length] } };
} });

/* ---------- règles dans le temps : pas fixes de 0,1 s ---------- */
ajouter('herisson-formation', 'herisson', 'Ordre de hérisson à des piquiers et à un carré de tercio, à l\'arrêt : 4 s pour les piquiers, 5 s pour le tercio ; il se défait en 2 s.', { jouer(B, M) {
  const p = B.carre(0, 'piquiers', 1000, 1000, NORD), t = B.carre(0, 'tercio', 1100, 1000, NORD, 'pike'); M.ps.setHerisson([p, t], true);
  const S = []; for (const s of [2, 4, 5]) { B.avancer(s - M.time); S.push({ t: s, piquiers: r(p.herisson), tercio: r(t.herisson) }); }
  M.ps.setHerisson([p, t], false); B.avancer(1); S.push({ t: 6, piquiers: r(p.herisson), tercio: r(t.herisson), ordre: 'rompre' });
  return { entrees: { pas: 0.1 }, attendu: { etapes: S } };
} });
ajouter('retranchement-creuser', 'retranchement', 'Un carré de mousquetaires creuse à l\'arrêt : achevé en 38 s à plein effectif ; il l\'occupe dès 25 %.', { jouer(B, M) {
  const u = B.carre(0, 'mousquet', 1000, 1000, NORD); M.ps.entrench(u); const S = [];
  for (const s of [9, 19, 38.1]) { B.avancer(s - M.time); S.push({ t: s, avancement: r(u.dig, 4), occupe: !!u.fort }); }
  return { entrees: { pas: 0.1 }, attendu: { etapes: S, ouvrage: { devant: r(1000 - M.forts[0].y), largeur: r(M.forts[0].w) } } };
} });
ajouter('dragons-pied-a-terre', 'dragons', 'Dragons : pied à terre après 3 s d\'arrêt.', { jouer(B, M) {
  const u = B.carre(0, 'dragons', 1000, 1000, NORD), S = []; for (const s of [2.9, 3.2]) { B.avancer(s - M.time); S.push({ t: s, a_cheval: !!u.mounted }); }
  return { entrees: { pas: 0.1 }, attendu: { etapes: S } };
} });
ajouter('moral-recuperation', 'moral', 'Hors du contact et hors du feu, le moral remonte de 0,8 par seconde jusqu\'à son maximum.', { jouer(B, M) {
  const u = B.carre(0, 'mousquet', 1000, 1000, NORD); u.morale = 50; B.avancer(10); const a = r(u.morale); u.morale = 89; B.avancer(5);
  return { entrees: { moral: 50, duree: 10 }, attendu: { moral: a, plafond: r(u.morale) } };
} });
function choc(id, description, herisson) {
  ajouter(id, 'choc', description, { jouer(B, M) {
    const c = B.carre(0, 'cuirass', 1000, 1060, NORD), p = B.carre(1, 'piquiers', 1000, 1000, SUD);
    if (herisson) { p.wantH = true; p.herisson = 1; }
    c.order = { type: 'attack', target: p, run: true }; const avant = { cavalier: etat(c), piquiers: etat(p) };
    let n = 0; while (!c.contacts.length && n++ < 200) M.step(0.1);
    const auChoc = { t: r(M.time, 3), cavalier: etat(c), piquiers: etat(p), elan: r(c.chargeT) };
    B.avancer(5);
    return { entrees: { cavalier: 'cuirass', distance: 60, herisson: herisson ? 1 : 0, pas: 0.1, avant }, attendu: { au_choc: auChoc, cinq_secondes_apres: { cavalier: etat(c), piquiers: etat(p), fatigue_cavalier: r(c._fa || 0) } } };
  } });
}
choc('choc-cavalerie-piques', 'Des cuirassiers chargent des piquiers de face : au premier contact ils perdent 4 hommes d\'origine et 4 de moral, et leur élan.', false);
choc('choc-cavalerie-herisson', 'Les mêmes sur un hérisson formé : 14 hommes d\'origine et 12 de moral au choc.', true);
ajouter('charge-elan', 'choc', 'Élan de charge : un carré qui arrive au contact en courant frappe 4 s avec son bonus de charge entier ; au pas, 2 s avec 40 % du bonus.', { jouer(B, M) {
  const S = [];
  for (const run of [true, false]) { const B2 = charger(); B2.constant(0.5); const M2 = B2.M, c = B2.carre(0, 'chevleg', 1000, 1060, NORD), e = B2.carre(1, 'mousquet', 1000, 1000, SUD);
    c.order = { type: 'attack', target: e, run }; let n = 0, k = null, d = null; while (n++ < 300) { M2.step(0.1); if (c.contacts.length && k == null) { k = r(c.chargeK); d = r(c.chargeT); break; } }
    S.push({ course: run, t: r(M2.time, 3), bonus: k, duree: d }); }
  return { entrees: { cavalier: 'chevleg', cible: 'mousquet', distance: 60 }, attendu: { arrivees: S } };
} });
ajouter('melee-dix-secondes', 'melee', 'Dix secondes de mêlée entre un carré de piquiers et un carré de mousquetaires, face à face : pertes, moral (usure de 0,12 par seconde au contact) et fatigue.', { jouer(B, M) {
  const a = B.carre(0, 'piquiers', 1000, 1000, NORD), e = B.carre(1, 'mousquet', 1000, 985, SUD), avant = { piquiers: etat(a), mousquetaires: etat(e) };
  B.avancer(10);
  return { entrees: { ecart: 15, duree: 10, pas: 0.1, avant }, attendu: { piquiers: Object.assign(etat(a), { fatigue: r(a._fa || 0) }), mousquetaires: Object.assign(etat(e), { fatigue: r(e._fa || 0) }) } };
} });
ajouter('fuite-et-ralliement', 'moral', 'Un carré en déroute fuit vers son bord ; après 14 s, à plus de 420 m de l\'ennemi et avec plus de 30 % d\'effectif, il se rallie une seule fois à 40 % de son moral.', { jouer(B, M) {
  const u = B.carre(0, 'mousquet', 1000, 1000, NORD), e = B.carre(1, 'piquiers', 1000, 500, SUD); M.rout(u);
  let n = 0; while (u.routing && !u.dead && n++ < 600) M.step(0.1);
  return { entrees: { ennemi_a: 500, pas: 0.1 }, attendu: { rallie: !!u.rallied, t: r(M.time, 3), moral: r(u.morale), recul: r(u.y - 1000, 3) } };
} });
ajouter('caracole', 'caracole', 'Reîtres en caracole contre des piquiers à 200 m, 60 s : approche, tir au pistolet, demi-tour, rechargement, et on recommence. Ils ne viennent jamais au contact.', { jouer(B, M) {
  const u = B.carre(0, 'reitres', 1000, 1200, NORD), e = B.carre(1, 'piquiers', 1000, 1000, SUD); u.order = { type: 'attack', target: e }; const avant = etat(e);
  let tirs = 0, dernier = null, contact = false, dmin = 1e9;
  for (let i = 0; i < 600; i++) { M.step(0.1); if (u._psT != null && u._psT !== dernier) { dernier = u._psT; tirs++; } if (u.contacts.length) contact = true; dmin = Math.min(dmin, Math.hypot(u.x - e.x, u.y - e.y)); }
  return { entrees: { distance: 200, duree: 60, pas: 0.1, avant }, attendu: { tirs, contact, distance_minimale: r(dmin, 3), cible: etat(e) } };
} });

/* ---------- écriture ou vérification ---------- */
const doc = { version: 1,
  sources: ['src/bataille/002-regles.part', 'src/bataille/013-bataille-2d.part (carrés, fuite, ordres de combat)', 'src/bataille/024-effectifs-reels', 'src/bataille/025-equilibrage-bataille', 'src/bataille/026-performance (contacts)', 'src/bataille/031-pike-shot-mecanique.part', 'src/bataille/035-pike-shot-equilibrage.part'],
  cahier: 'docs/regles/bataille.md', outil: 'node outils/regles/bataille.cjs',
  conventions: { unites: 'mètres, secondes, radians ; x vers l\'est, y vers le sud ; angle 0 = est, -PI/2 = nord', camps: '0 regarde le nord, 1 regarde le sud', hasard: 'fixé à 0,5 : aucun écart aléatoire', pas: 0.1, arrondi: '6 décimales',
    constantes: { RUN: 1.55, CAS: 0.42, MOR: 0.9, fuite: 0.6, feu: 1, choc: 1 } },
  types: tableTypes(), cas };
const texte = JSON.stringify(doc, null, 1) + '\n';
if (process.argv.includes('--verifier')) {
  const actuel = fs.existsSync(SORTIE) ? fs.readFileSync(SORTIE, 'utf8') : '';
  if (actuel !== texte) { console.error('bataille.json ne correspond plus aux règles de src/bataille : relancer node outils/regles/bataille.cjs'); process.exit(1); }
  console.log('bataille.json conforme (' + cas.length + ' cas, ' + Object.keys(doc.types).length + ' types)');
} else { fs.mkdirSync(path.dirname(SORTIE), { recursive: true }); fs.writeFileSync(SORTIE, texte); console.log(SORTIE + ' : ' + cas.length + ' cas, ' + Object.keys(doc.types).length + ' types'); }
