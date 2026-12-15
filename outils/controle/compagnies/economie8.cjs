// Contrôles déterministes. Données fictives et horloge isolée des sauvegardes.
'use strict';
const fs=require('fs'),vm=require('vm'),assert=require('node:assert/strict');
const {partie7}=require('./economie7.cjs');
function partie8(){
 const o=partie7(({ctx:c,S,r})=>{const noop=()=>{};
 const src=t=>fs.readFileSync('src/campagne/'+t+'.part','utf8');
 const H=c.commerce4;
 Object.assign(c,{comV:()=>S.com,comSpd:()=>1,comIce:()=>false,comAmer:()=>false,foodDays:a=>a.food,
  comAdd:(s,g,q)=>s[g]=(s[g]||0)+q,comLen:()=>450,comCargoTxt:()=>'',atlTrajet:()=>[[0,0],[450,0]],MAXW:24,
  MCH:{manuf:{n:'Fret'}},MCK:[],COM_SPD:{mer:100},sel:null,comCredit:(s,k,v)=>{S.gold[s]+=v;return v},
  comMk:(side,k,a,b,cargo,x)=>{const t={side,id:++S.com.uid,k,a:a.id,b:b.id,an:a.n,bn:b.n,cargo,...x};S.com.cv.push(t);return t},
  comDrop:t=>{S.com.cv=S.com.cv.filter(u=>u!==t)},order:noop});
 c.cf1607.grain=()=>true;c.rivales5.naissance=(n,nom,chef,unite,or)=>{
  const x=c.rivales5.unite(r);x.units=[unite];x.food=7;S.gold[r.side]=or;return r
 };c.rivales5.sortir=t=>t.fin=1;
 Object.assign(S.com,{uid:0,eu:{esp:{manuf:100},hol:{}}});
 Object.assign(H,vm.runInContext('(()=>{'+src('192-flotte-privee')+';return commerce4})()',c));
 });const {ctx:c,S}=o,H=c.commerce4;const src=t=>fs.readFileSync('src/campagne/'+t+'.part','utf8');
 for(const p of ['209-etablissements','210-lignes','211-guerres','212-empires'])vm.runInContext(src(p),c,{filename:p});
 const [J,L,W,O]=vm.runInContext('[etablissements8,lignes8,guerres8,empires8]',c);
 const g8=J.G();S.gold.franc=500;
 return {...o,J,L,W,O,H,g8};
}
{
 const {J,H,S,n,E,a}=partie8();
 J.installer();J.installer();assert.equal(S.gold.franc,490);
 const t=J.site(n.id),gerer=d=>{S.day=d;J.journee(d);J.journee(d)};
 J.batir(t,'atelier');J.batir(t,'caserne');assert.equal(S.gold.franc,470);
 S.siege.ville=1;gerer(1);assert.equal(t.chantier.fin,9);delete S.siege.ville;
 gerer(8);assert.equal(t.produit,0);gerer(9);assert.equal(H.depot(n.id).stock.manuf,10);assert.equal(S.gold.franc,464);
 J.batir(t,'depot');gerer(13);assert.equal(J.capacite(n.id),120);
 J.batir(t,'arsenal');gerer(22);const q=S.gold.franc;E.acheter(0);assert.equal(S.gold.franc,q-12);
 J.batir(t,'caserne');gerer(27);assert.equal(a.food,8);
 J.batir(t,'banque');gerer(37);J.placer(t);const cash=S.gold.franc;gerer(67);assert.equal(t.recettes,3);
 J.placer(t);assert.equal(S.gold.franc,cash+23-6);
 J.batir(t,'palais');const renom=S.compagnie.renom;gerer(81);gerer(97);assert.equal(S.compagnie.renom,renom+1);
 S.own.ville='hol';assert.equal(J.capacite(n.id),60);J.renouveler(t);assert.equal(J.capacite(n.id),120);
 console.log('VIII · six bâtiments, délais, siège, renouvellement, intérêts, solde et production unique OK');
}
{
 const {L,S,H,n,b,E,ctx:c,g8}=partie8();
 H.creerDepot(b.id);const s=H.achat(n,'Atlas'),f=E.acheter(0);S.gold.franc=20;
 const t=L.creer(s,b,'auto','vide',f.id,1,10);assert.equal(t.voyage,undefined);assert.equal(S.gold.franc,20);
 S.gold.franc=60;S.day=3;L.journee(3);const v=H.convoi(s);assert.equal(t.frais,2);assert.equal(t.achats,15);assert.equal(t.voyage,v.id);
 c.comArrive(v);c.comArrive(v);assert.equal(t.ventes,22);assert.equal(t.primes,3);assert.equal(L.net(t),8);
 assert.ok(H.devis(s,n,null).raison);assert.equal(L.navires().length,0);
 S.siege.ville=1;S.day=4;L.journee(4);assert.match(t.attente,/fermé/);delete S.siege.ville;
 S.day=7;L.journee(7);assert.ok(t.voyage);L.ordre(t,'fin');c.comArrive(H.convoi(s));
 assert.equal(g8.finies[0].rotations,1);assert.equal(L.navires()[0],s);assert.equal(L.net(t),6);
 console.log('VIII · réserve, prime unique, rotation sur lest, fermeture, reprise et clôture OK');
}
{
 const {W,S,r,g8,n,ctx:c}=partie8();
 assert.ok(W.lancer('famille',null,n));const x=W.actuel();W.demander('esp');const q=S.gold.franc;
 W.demander('esp');assert.equal(S.gold.franc,q);S.day=6;W.journee(6);assert.ok(c.atWar('franc',r.side));
 c.applyResult({att:[1],def:[r.id]},{attWin:true});assert.equal(g8.issue[0].sort,'victoire');assert.ok(!c.atWar('franc',r.side));assert.ok(!W.actuel());
 console.log('VIII · intervention, trêve, victoire et paix OK');
}

{
 const {W,S,n,g8,ctx:c,D}=partie8();
 assert.ok(W.lancer('famille',null,n));const x=W.actuel();S.day=3;W.journee(3);assert.equal(x.soutien,'esp');
 const cash=S.gold.esp;W.journee(4);assert.equal(S.gold.esp,cash);W.journee(60);assert.equal(g8.issue[0].sort,'defaite');assert.equal(D.societe().tutelle,93);
 console.log('VIII · soutien adverse unique, défaite par expiration et tutelle OK');
}
{
 const {J,O,S,n,r,y,ctx:c}=partie8();
 S.day=30;O.journee(30);assert.equal(O.lien(r),y);O.investir(r);O.investir(r);assert.equal(S.gold.franc,485);
 S.gold[y.side]=4;S.day=31;O.journee(31);assert.equal(S.gold[y.side],16);assert.equal(r.reseau8.caisse,0);
 O.retirer(r);assert.equal(O.lien(y),undefined);assert.ok(!r.reseau8.commandite);assert.equal(S.gold.franc,485);
 console.log('VIII · mariage, solidarité, avance unique, dissolution, capital à risque OK');
}

{
 const {W,S,n,b,ctx:c,X,F,g8}=partie8(),p=c.carriere3.etat().postes[0];
 p.port=n.id;p.conseil={loyaute:25,taux:2,revolte:true,caisse:8};
 const gouv=F.pers(p.service.gestion);assert.ok(gouv);
 assert.ok(W.soulever({k:'colonie',id:p.id}));assert.equal(gouv.sorti,true);
 assert.equal(W.actuel().nom,gouv.nom);assert.equal(p.service.gestion,null);
 const cash=S.gold.franc;W.fin(W.actuel(),'paix');assert.equal(S.gold.franc,cash-18);assert.ok(!p.conseil.revolte);assert.equal(gouv.loyaute,90);
 console.log('VIII · gouverneur insurgé, gel, amnistie et retour dans la famille OK');
}
{
 const {S,O,ctx:c,n,b,r,y,pop}=partie8(),dest=[];
 r.profil='Indépendante';y.profil='Loyaliste';S.gold[r.side]=155;pop[b.i]=170;
 Object.assign(c,{comAmer:t=>t===b,comSt:id=>S.com.st[id]??={},coAmer:()=>true,coCheck:()=>({ok:true}),coCreate:(p,x,y,ck,q,name)=>{const v={id:14,n:name,pop:q};dest.push(v);return v},indOnFound:()=>{},coIncDirty:false,TGEN:0,IND_SD:0});
 S.com.st={};S.com.sup={};S.day=1;O.journee(1);S.day=2;O.journee(2);const convoi=O.convoi(r);
 assert.ok(convoi);const f=O.flotte(r);assert.equal(f.at,null);O.investir(r);c.comArrive(convoi);c.comArrive(convoi);
 assert.equal(f.at,1);assert.equal(dest.length,1);assert.equal(r.poste,14);assert.equal(dest[0].pop,100);assert.equal(pop[b.i],70);assert.equal(S.com.st.rive.manuf,10);assert.equal(S.gold.franc,495);assert.equal(r.reseau8.commandite.du,11);
 console.log('VIII · arrivée outre-mer, escadre à quai, fret livré une fois, commandite, concession et 100 habitants prélevés OK');
}

module.exports={partie8};
