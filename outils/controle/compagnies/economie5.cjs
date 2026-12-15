// Tests de règles isolés, sans chargement d'une sauvegarde.
'use strict';
const fs=require('fs'),vm=require('vm'),assert=require('node:assert/strict');
function partie(){
 const a={id:1,side:'franc',franc:1,at:0,x:0,legs:[],units:[{men:36}],mor:78,food:1};
 const n={i:0,n:'Ville',id:'ville',size:2,port:true,x:0},b={i:1,n:'Rivage',id:'rive',size:2,x:32};
 const S={day:0,compagnie:{id:1,nom:'Essai',renom:3},gold:{franc:100,esp:600,hol:600},cap:{},pw:{franc:{c:[]}},armies:[a],siege:{},own:{ville:'esp',rive:'hol'}};
 const noop=()=>{},off=[{paie:1,cle:'quartier',nom:'Rémi',loyaute:80}];
 const guerre=new Set(['esp|hol']),cle=(a,b)=>[a,b].sort().join('|'),c={postes:[],appuis:{esp:3}},journaux=[];
 const ctx=vm.createContext({S,N:[n,b],NI:{ville:0,rive:1},FAC:{franc:{}},cf1607:{actif:()=>true,armee:()=>a,jour:()=>S.day,lieu:t=>[n,b][t.at],distance:(x,y)=>Math.abs(x.x-y.x),note:s=>journaux.push(s)},
 carriere3:{etat:()=>c,fiche:()=>({}),credit:s=>c.appuis[s]||0,merite:noop,listeOff:()=>off},libres:{rapports:noop},applyResult:noop,
 genOf:()=>null,daily:noop,killGen:noop,computeVis:noop,renderAll:noop,save:noop,genPay:()=>0,ownerN:i=>S.own[[n,b][i].id],sidesList:()=>['esp','hol'],
 capOf:()=>99,comNode:s=>s==='ville'?n:b,atWar:(a,b)=>guerre.has(cle(a,b)),setRel:(a,b,r)=>r==='guerre'?guerre.add(cle(a,b)):guerre.delete(cle(a,b)),
 aFood:t=>t.food,armyFoodMax:()=>30,sideName:s=>s,deCeder:(id,p)=>S.own[id]=p,addPower:(p,o)=>S.cap[p]=o.cap,commerce4:{ouvert:()=>true}});
 for(const f of ['191-capitaines','195-maisons','197-mandats','198-actions'])vm.runInContext(fs.readFileSync('src/campagne/'+f+'.part','utf8'),ctx,{filename:f});
 const [M,F,T,D]=vm.runInContext('[capitaines,maisons5,mandats5,direction5]',ctx);
 M.creer('Test',49);F.creer({famille:true,origine:2});
 const jour=d=>{S.day=d;T.journee(d);D.journee(d);F.journee(d)};
 return {S,M,F,T,D,a,n,b,ctx,jour};
}
{
 const {S,M,F,T,a,ctx,jour}=partie();
 const offre=T.offres().find(t=>t.ville==='rive');assert.equal(offre.ennemi,'hol');
 const prime=T.clauses(offre,'terre');T.signer('rive','terre');T.signer('rive','terre');
 assert.equal(S.gold.esp,600-prime.prime);assert.ok(ctx.atWar('franc','hol'));
 a.at=1;assert.ok(T.siege(a));jour(1);assert.equal(T.enCours().tenu,0);
 // Le moteur de campagne est représenté par un changement de propriétaire.
 S.own.rive='franc';jour(2);assert.equal(T.enCours().tenu,1);
 a.at=0;jour(3);assert.equal(T.enCours().tenu,0);a.at=1;
 for(let d=4;d<34;d++){jour(d);jour(d)}
 assert.ok(T.enCours().pret);T.fin(true,'Fief','fief');T.fin(true,'Fief','fief');
 assert.equal(S.gold.franc,100+prime.prime);assert.equal(S.own.rive,'esp');assert.ok(!ctx.atWar('franc','hol'));
 const f=T.registre().fiefs[0];assert.ok(f.hereditaire);M.transmettre();assert.equal(F.tete().id,2);assert.ok(T.registre().fiefs.includes(f));
 T.revendiquer(f,'État libre');assert.ok(ctx.atWar('franc','esp'));assert.equal(S.own.rive,'franc');assert.equal(S.cap.franc,'rive');
}
{
 const {S,T,ctx,jour}=partie();T.signer('rive','avance');const v=T.enCours().avance;
 ctx.setRel('esp','hol','paix');jour(1);assert.equal(T.enCours(),null);assert.equal(S.gold.esp,600-v);assert.equal(S.gold.franc,100+v);
 T.signer('ville','fixe');for(let d=2;d<=16;d++)jour(d);
 T.fin(true,'Charge','gerer');S.gold.esp=0;jour(46);assert.equal(T.registre().fiefs[0].recettes,12);jour(76);assert.equal(T.registre().fiefs[0].recettes,20);
}
{
 const {S,M,F,D,jour}=partie();for(const i of [0,1,2])D.ouvrir(i);
 const d=D.societe();assert.equal(d.parts,40);F.choix('vote');assert.equal(F.elire().id,3);
 D.signer('exclusif');assert.ok(D.exclu({id:'ville'}));jour(90);assert.ok(!D.autorise('rupture'));jour(180);assert.ok(d.regence);assert.ok(!D.autorise('monopole'));
 D.dividend();D.dividend();assert.equal(d.distribue,20);jour(210);D.dividend();assert.ok(!d.regence);D.rachat(d.associes[1]);assert.equal(d.parts,60);
 F.choix('partage');const f=F.famille(),avant=f.fortune;M.transmettre();assert.equal(f.fortune+F.pers(3).capital,avant);assert.ok(!f.crise);assert.equal(f.tete,2);
 S.gold.franc=0;jour(240);assert.equal(d.charte,null);
}
{
 const {F,M,jour}=partie();F.marier(0);F.etudier(F.pers(4),'cour');jour(300);assert.equal(F.enfants(F.tete()).length,4);
 jour(720);assert.ok(F.candidats().some(p=>p.id===4));F.choix('choix',4);M.transmettre();
 assert.equal(M.chef().talents.cour,1);assert.equal(M.chef().points,2);assert.equal(F.famille().crise.id,2);F.arbitrer(true);assert.equal(F.pers(2).loyaute,95);
}
console.log('OK · mandat, arrivée, garde, rupture de garde, restitution, fief, paix, scission territoriale, réserves, conseil, révocation, héritage, formation et arbitrage.');
