// Essai des suites de la vague 1 côté campagne (bloc src/campagne/093) : couvert dans la résolution automatique
// et artillerie de siège. Ni bataille 3D ni réseau : une partie de test, deux armées Pike & Shot posées à la main.
//   node outils/banc/essai-suites.js            (hors ligne : CONTROLE_LIB comme pour outils/controle)
const { lancer } = require('../mesure/partie.js');
(async () => {
  const P = await lancer('Carthage'); let ok = true;
  const r = JSON.parse(await P.ev(`JSON.stringify((()=>{const out={};
    const A=S.armies.find(a=>a.side===ME()&&!a.dead&&!a.ship),E=S.armies.find(a=>a.side!==ME()&&!a.dead&&!a.ship);
    A.units=psSpec('ang',12).flatMap(([t,k])=>Array.from({length:k},()=>({t,men:UT[t].men})));
    E.units=psSpec('fra',12).flatMap(([t,k])=>Array.from({length:k},()=>({t,men:UT[t].men})));
    // un point de forêt et un point de plaine
    let pf=null,pp=null;for(let k=0;k<20000&&(!pf||!pp);k++){const n=N[k%N.length],x=n.x+(Math.random()-.5)*40,y=n.y+(Math.random()-.5)*40;let t;try{t=terrainAt(x,y)}catch(e){continue}if(t==='foret'&&!pf)pf=[x,y];if(t==='plaine'&&!pp)pp=[x,y]}
    const mk=([x,y])=>({att:[A.id],def:[E.id],x,y,node:nearestNode(x,y).i});
    out.plaine=odds(mk(pp));out.foret=odds(mk(pf));out.kAng=__batSuites.couvertK([A.id],'foret');out.kFra=__batSuites.couvertK([E.id],'foret');
    // les deux camps sans cavalerie ni canons : le couvert ne change rien
    const sv=[A.units,E.units];A.units=[{t:'mousquet',men:600}];E.units=[{t:'mousquet',men:600}];out.neutre=[__batSuites.couvertK([A.id],'foret'),__batSuites.couvertK([E.id],'foret')];A.units=sv[0];E.units=sv[1];
    // résolution automatique en forêt : le vaincu perd moins
    let lp=0,lf=0;for(let k=0;k<200;k++){const a=autoResolve(mk(pp)),b=autoResolve(mk(pf));const L=(res,bb)=>{const l=bFlat(res.attWin?bb.def:bb.att),m=res.attWin?res.D:res.A;return l.reduce((s,u,j)=>s+u.men-m[j],0)/l.reduce((s,u)=>s+u.men,0)};lp+=L(a,mk(pp));lf+=L(b,mk(pf))}
    out.perteVaincu=[lp/200,lf/200];
    // siège : batterie lourde devant une ville ennemie de taille 2
    const n=N.find(n=>n.size===2&&ownerN(n.i)&&ownerN(n.i)!==ME()&&!n.col);A.x=n.x;A.y=n.y;A.at=n.i;A.legs=[];
    A.units=['canlourd','canlourd','mousquet','piquiers'].map(t=>({t,men:UT[t].men}));
    S.siege[n.id]={side:ME(),a:A.id,d:0,need:30};const w0=engW(n.i);
    for(let d=1;d<=8;d++)daily(Math.floor(S.day)+d);
    const sg=S.siege[n.id];out.siege={ville:n.n,d:sg&&sg.d,breche:!!(sg&&sg.breach),gun:sg&&sg.gun,engW:w0,eng:ENG.cat.n};
    return out})())`));
  console.log(JSON.stringify(r, null, 1));
  const chk = (c, m) => { console.log((c ? 'OK    ' : 'ÉCHEC ') + m); ok = ok && c; };
  chk(Math.abs(r.neutre[0] - r.neutre[1]) < 1e-9, 'mousquetaires contre mousquetaires : le couvert gêne les deux camps autant (' + r.neutre.map(x => x.toFixed(2)).join(' / ') + ')');
  chk(r.foret < r.plaine, 'Angleterre (cavalerie, canons) attaquant en forêt : cote plus basse qu\'en plaine (' + r.plaine.toFixed(2) + ' → ' + r.foret.toFixed(2) + ')');
  chk(r.kAng < 1 && r.kFra < 1, 'en forêt, armées européennes à cavalerie et canons affaiblies (' + r.kAng.toFixed(2) + ', ' + r.kFra.toFixed(2) + ')');
  chk(r.perteVaincu[1] < r.perteVaincu[0], 'le vaincu perd moins en forêt (' + r.perteVaincu.map(x => (x * 100).toFixed(0) + ' %').join(' / ') + ')');
  chk(r.siege.d > 4 && r.siege.breche, 'deux batteries lourdes : siège avancé (+' + r.siege.d.toFixed(1) + ' jours sur 30, en plus du blocus) et brèche en 8 jours');
  chk(r.siege.engW < 1, 'à l\'assaut, les murs comptent moins (' + r.siege.engW.toFixed(2) + ')');
  chk(!P.errs.length, 'aucune erreur JavaScript' + (P.errs.length ? ' : ' + P.errs.slice(0, 3).join(' | ') : ''));
  await P.fermer(); process.exit(ok ? 0 : 1);
})();
