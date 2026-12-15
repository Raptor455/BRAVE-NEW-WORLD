// XI · Monde réduit et sauvegardes en mémoire, sans compte de joueur.
'use strict';
const fs=require('fs'),vm=require('vm'),assert=require('node:assert/strict');
const {monde10}=require('./economie10.cjs');
function monde11(){
 const o=monde10(),{ctx:c,S,n,b,z,r,y}=o;
 S.gi={};S.fac={};S.colo={nd:[]};
 Object.assign(c,{powStatic:()=>{for(const s in S.pw)c.FAC[s]??={...S.pw[s]}},coVilOf:()=>null,coIncDirty:false});
 c.comNode=id=>[n,b].find(t=>t.id===id);c.comPrice=()=>4;
 z.domaine=n.id;z.service.gestion=2;
 for(const p of ['224-traditions','225-conflits','226-gouverneurs','227-ambitions'])vm.runInContext(fs.readFileSync('src/campagne/'+p+'.part','utf8'),c,{filename:p});
 const [R,B,V,H,M]=vm.runInContext('[traditions11,conflits11,gouverneurs11,ambitions11,mandats5]',c);
 const tick=d=>{S.day=d;M.journee(d);H.journee(d);H.journee(d)};
 return {...o,R,B,gov:V,amb:H,md:M,tick,rv:c.rivales5.unite(r),yv:c.rivales5.unite(y)};
}
{
 const {S,R,a,n,b,tick,ctx:c}=monde11(),{x,u}=R.liste()[0];
 R.nommer(x.id,'Les Oiseaux');R.choisir(x.id,2);R.choisir(x.id,1);
 assert.equal(S.gold.franc,492);assert.equal(x.region,'port');
 R.fait(a,'Dépêche',0);R.fait(a,'Dépêche',0);assert.equal(u.cadre.xp,4);
 R.decorer(x.id);R.decorer(x.id);assert.equal(x.citations.length,1);assert.equal(S.gold.franc,486);
 const av=x.anciens;u.men=18;tick(1);assert.equal(x.pertes,18);assert.equal(x.anciens,Math.floor(av/2));
 const det={...a,name:'Détachés',id:19,franc:false,det4:'quartier',ship:true};a.units=[];S.armies.push(det);
 tick(2);assert.equal(R.liste()[0].x.nom,'Les Oiseaux');det.ship=false;tick(3);assert.equal(det.mor,89);
 c.applyResult({att:[19],def:[10]},{attWin:true});assert.equal(x.victoires,1);
 det.dead=true;tick(4);assert.equal(x.disparu,4);
 console.log('XI · identité en détachement, pertes, vétérans, traversée, honneurs et archives OK');
}
for(const fin of ['saisir','imposer','accord','ceder','nul','bataille','delai']){
 const {S,B,r,rv,n,J,tick,ctx:c,md,R}=monde11();
 r.depot=n.id;rv.at=1;
 const total=()=>S.gold.franc+S.gold.esp+S.gold.riv,avant=total();
 B.ouvrir(r,'depot');B.ouvrir(r,'depot');assert.equal(S.gold.franc,492);
 B.regler('saisir');assert.equal(r.depot,n.id);
 if(fin==='accord')B.regler('accord');
 else if(fin==='ceder'){J.installer();J.site(n.id).batis.depot=1;B.regler('ceder');assert.ok(!J.site(n.id).batis.depot)}
 else if(fin==='nul')tick(60);
 else if(fin==='bataille'){
  tick(5);assert.ok(c.atWar('franc',r.side));c.applyResult({att:[1],def:[9]},{attWin:true});assert.ok(B.actuel().victoire);B.regler('imposer');
 }else{
  B.bloquer();assert.ok(B.entrave(r,n));
  for(let i=1;i<=4;i++)tick(i);
  assert.ok(B.actuel().victoire);assert.ok(!B.entrave(r,n));
  if(fin==='delai')tick(14);else B.regler(fin);
  if(fin==='saisir'){assert.equal(r.depot,undefined);assert.ok(J.present(n.id,'depot'));assert.equal(J.capacite(n.id),120)}
 }
 assert.equal(B.actuel(),null);assert.equal(B.objectifs().includes(r),false);
 assert.ok(!c.atWar('franc',r.side));assert.equal(R.G().guerres.length,1);
 if(fin!=='ceder')assert.equal(total(),avant-(fin==='saisir'||fin==='imposer'||fin==='delai'?10:0));
 if(['imposer','bataille','delai'].includes(fin))assert.equal(R.G().guerres[0].q,36);
 console.log('XI · conflit · '+fin+' OK');
}
for(const fin of ['charte','liberer','secession']){
 const {S,gov:V,z,v,pop,n,A,F,R,tick}=monde11(),t=V.dossier(z),h=A.gouverneur(z),c=A.province(z);
 c.caisse=36;V.agir(z,'mandat');const b=V.milice(z);
 assert.equal(b.units[0].men,18);assert.equal(v.pop,92);assert.equal(pop[0],202);assert.equal(c.caisse,26);assert.equal(b.side,t.side);
 V.agir(z,'impot');V.agir(z,'impot');assert.equal(c.caisse,16);assert.equal(t.date,15);assert.equal(S.gold.franc,510);
 if(fin==='charte'){V.agir(z,fin);tick(16);assert.equal(S.own[n.id],'esp');assert.equal(c.autonomie,2);assert.equal(c.caisse,32);assert.equal(S.gold.franc,494)}
 else{
  if(fin==='liberer')V.agir(z,fin);else tick(15);
  assert.equal(V.postes().length,0);assert.equal(S.own[n.id],b.side);assert.equal(S.cap[b.side],n.id);
  assert.equal(S.gold[b.side],16);assert.equal(c.caisse,0);assert.equal(R.G().affranchis[0].corps,b.id);assert.ok(h.sorti);
 }
 console.log('XI · gouvernement · '+fin+' OK');
}
{
 const {S,amb:H,ctx:c,r,rv,b,n,tick}=monde11(),x=H.projet(r);
 H.aider(r);H.aider(r);assert.equal(S.gold.franc,488);assert.equal(r.relations,25);
 c.comAmer=t=>t===b;S.com.st={rive:{sucre:18}};
 assert.equal(H.lot(r,b).q,10);H.livraison(r,b,{cargo:{sucre:8}});assert.equal(x.score,0);
 for(let i=1;i<=2;i++){H.livraison(r,n,{cargo:{sucre:10}});tick(i)}
 assert.equal(x.fin,2);assert.equal(S.gold.franc,508);assert.equal(S.gold.riv,67);assert.equal(rv.bande.renom,4);
 console.log('XI · sucre, financement et retour unique OK');
}
{
 const {amb:H,ctx:c,S,r,y,tick,rv,yv,n}=monde11();r.profil='Ambitieuse';y.depot=n.id;yv.at=1;
 tick(30);assert.equal(H.duel().a,r.id);assert.ok(c.atWar(r.side,y.side));
 for(let i=31;i<=37;i++)tick(i);
 assert.ok(!H.duel());assert.equal(r.depot,n.id);assert.equal(y.depot,undefined);
 assert.equal(S.gold.dun,62);assert.ok(!c.atWar(r.side,y.side));assert.equal(r.projet11.victoires,1);
 console.log('XI · guerre entre maisons, occupation et transfert du dépôt OK');
}
{
 const {amb:H,ctx:c,r,y,rv,yv,tick}=monde11();r.profil='Dynastique';r.reseau8.union=y.id;y.profil='Loyaliste';c.libres.emploi=b=>b===yv?{pays:'hol'}:null;
 for(let i=1;i<=90;i++)tick(i);
 assert.equal(r.projet11.fin,90);assert.equal(y.projet11.fin,60);
 console.log('XI · service royal et continuité dynastique OK');
}


{
 const {S,ctx:c,n,r,y,amb:H,tick,rv}=monde11();rv.bande.index=17;
 y.profil='Indépendante';y.poste=31;
 const x=H.projet(r);
 for(const id of H.ports){const p={id};assert.ok(H.priorite(r,p)<0);H.livraison(r,p,{cargo:{}});assert.ok(!x.ports.includes(id));H.livraison(r,p,{cargo:{manuf:6}});H.livraison(r,p,{cargo:{manuf:6}});assert.equal(H.priorite(r,p),0)}
 tick(1);assert.equal(x.score,3);assert.equal(x.fin,1);assert.equal(y.projet11.score,1);
 y.etat=n.id;tick(2);assert.equal(y.projet11.fin,2);
 console.log('XI · trois ports distincts avec fret, concession et autonomie OK');
}
{
 const {S,ctx:c,r,y,amb:H,tick,n}=monde11();
 r.profil='Ambitieuse';y.depot=n.id;tick(30);assert.ok(H.duel());
 c.applyResult({att:[y.id],def:[r.id]},{attWin:true});
 assert.equal(y.projet11.victoires,1);assert.equal(S.gold.dun,98);
 assert.ok(!r.litige&&!y.litige&&!c.atWar('franc',y.side)&&!c.atWar('franc',r.side));
 tick(60);assert.ok(!H.duel());
 console.log('XI · bataille entre rivales sans intervention de la compagnie, trêve OK');
}
{
 const {S,ctx:c,r,n,a,rv,B,J,tick}=monde11();r.depot=n.id;
 B.ouvrir(r,'dette');a.at=1;
 for(let i=1;i<=6;i++)tick(i);
 assert.equal(B.actuel(),null);assert.equal(S.gold.franc,468);assert.equal(S.gold.riv,99);
 console.log('XI · retrait et capitulation automatique OK');
}
{
 const {S,ctx:c,z,v,A,gov:V,tick}=monde11();
 const l=A.province(z);l.caisse=10;V.agir(z,'mandat');const a=V.milice(z);
 assert.equal(l.caisse,0);assert.equal(v.pop,92);assert.ok(!c.atWar(a.side,'franc'));
 tick(30);assert.equal(a.mor,66);assert.equal(l.loyaute,65);
 console.log('XI · neutralité et entretien impayé de la milice OK');
}

module.exports={monde11};
