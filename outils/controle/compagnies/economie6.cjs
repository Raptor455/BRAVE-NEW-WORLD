// Tests de règles isolés, sans chargement d'une sauvegarde.
'use strict';
const fs=require('fs'),vm=require('vm'),assert=require('node:assert/strict');
function partie(){
 const a={id:1,side:'franc',franc:1,at:0,x:0,legs:[],units:[{men:36}],mor:78,food:1};
 const n={i:0,n:'Ville',id:'ville',size:2,port:true,x:0},b={i:1,n:'Rivage',id:'rive',size:2,x:32};
 const S={day:0,compagnie:{id:1,nom:'Essai',renom:3},gold:{franc:100,esp:600,hol:600},cap:{},pw:{franc:{c:[]}},armies:[a],siege:{},own:{ville:'esp',rive:'hol'}};
 const noop=()=>{},off=[{paie:1,cle:'quartier',nom:'Rémi',loyaute:80}];
 const guerre=new Set(['esp|hol']),cle=(a,b)=>[a,b].sort().join('|'),c={postes:[],appuis:{esp:3}},journaux=[];
 const ctx=vm.createContext({S,N:[n,b],NI:{ville:0,rive:1},FAC:{franc:{}},cf1607:{hommes:t=>t.units[0].men,actif:()=>true,armee:()=>a,jour:()=>S.day,lieu:t=>[n,b][t.at],distance:(x,y)=>Math.abs(x.x-y.x),note:s=>journaux.push(s)},
 carriere3:{etat:()=>c,fiche:()=>({}),credit:s=>c.appuis[s]||0,merite:noop,listeOff:()=>off},libres:{rapports:noop},applyResult:noop,
 genOf:()=>null,daily:noop,killGen:noop,computeVis:noop,renderAll:noop,save:noop,genPay:()=>0,ownerN:i=>S.own[[n,b][i].id],sidesList:()=>['esp','hol'],
 capOf:()=>99,comNode:s=>s==='ville'?n:b,atWar:(a,b)=>guerre.has(cle(a,b)),setRel:(a,b,r)=>r==='guerre'?guerre.add(cle(a,b)):guerre.delete(cle(a,b)),
 aFood:t=>t.food,armyFoodMax:()=>30,deLe:s=>s,sideName:s=>s,deCeder:(id,p)=>S.own[id]=p,addPower:(p,o)=>S.cap[p]=o.cap,commerce4:{ouvert:()=>true}});
 for(const f of ['191-capitaines','195-maisons','197-mandats','198-actions'])vm.runInContext(fs.readFileSync('src/campagne/'+f+'.part','utf8'),ctx,{filename:f});
 const [M,F,T,D]=vm.runInContext('[capitaines,maisons5,mandats5,direction5]',ctx);
 M.creer('Test',49);F.creer({famille:true,origine:2});
 const jour=d=>{S.day=d;T.journee(d);D.journee(d);F.journee(d)};
 return {S,M,F,T,D,a,n,b,ctx,jour};
}
// Vérifications déterministes des quatre volets, indépendantes du rendu.
function monde(){
 const o=partie(),{S,ctx,a,b,n,F,T,D}=o;
 const z={id:31,pays:'esp',depuis:0,service:{k:'port',gestion:3},revenu:0};
 const v={pop:110,n:'Anse',x:0,y:0};
 const r={id:9,nom:'Les Rives',side:'riv',chef:'Pierre',relations:10,marches:2},y={id:10,nom:'Les Dunes',side:'dun',chef:'Jean',relations:0,marches:0};
 const riv=[r,y];a.y=0;
 for(const x of riv){S.gold[x.side]=75;S.armies.push({id:x.id,side:x.side,at:0,x:0,y:0,bande:{renom:0},units:[{men:30}],mor:70,legs:[]})}
 S.compagnie.maison.famille.loi='aine';S.compagnie.officier=ctx.carriere3.listeOff()[0];S.compagnie.officier.loyaute=62;
 ctx.carriere3.listeOff=()=>[S.compagnie.officier].filter(Boolean);
 Object.assign(ctx.cf1607,{hommes:t=>t.units[0].men});
 Object.assign(ctx,{rivales5:{registre:()=>({maisons:riv}),unite:x=>S.armies.find(t=>t.id===x.id&&!t.dead)},
  chartes:{village:()=>v},politique4:{titulaire:()=>true},etWar:()=>false,isHuman:()=>false,isMajor:()=>true,
  deJuge:(a,b,t)=>({score:t.or/10}),deSigner:(a,b,t)=>{ctx.setRel(a,b,'paix');S.gold[a]-=t.or;S.gold[b]+=t.or;return 'Paix'},
  relKey:(x,y)=>[x,y].sort().join('|')});
 ctx.libres.emploi=()=>null;
 ctx.carriere3.etat().postes.push(z);
 for(const f of ['200-affaires','201-ambassades','202-place'])vm.runInContext(fs.readFileSync('src/campagne/'+f+'.part','utf8'),ctx,{filename:f});
 const [A,B,P]=vm.runInContext('[affaires6,ambassades6,place6]',ctx);A.registre();P.bourse();
 return {...o,A,B,P,z,v,r,y};
}
{
 const {A,D,S,F}=monde();F.choix('choix',3);A.veiller();assert.equal(A.registre().affaire.id,2);
 S.day=15;A.journee(15);assert.ok(!D.autorise('emprunt'));assert.equal(D.societe().tutelle,75);
 S.day=75;A.journee(75);assert.equal(D.societe().tutelle,undefined);
}
{
 const {A,S,r}=monde();const x=S.gold.riv;A.veiller();assert.equal(S.gold.riv,x-10);
 A.trancher('saisie');A.trancher('saisie');assert.equal(S.gold.franc,106);
 assert.equal(S.compagnie.officier.loyaute,38);assert.equal(r.relations,-30);
}
{
 const {A,S,r}=monde();A.veiller();S.day=10;A.journee(10);assert.equal(S.compagnie.officier,null);assert.equal(r.conseiller,'Rémi');
}
{
 const {A,S,z,v}=monde();A.deliberer(z,'fort');assert.equal(A.impot(z,20),20);
 S.day=30;A.journee(30);assert.ok(z.conseil.demande);A.deliberer(z,'assemblee');A.deliberer(z,'fort');assert.equal(z.conseil.taux,1);
 assert.equal(A.impot(z,20),13);assert.equal(z.conseil.caisse,7);
 A.deliberer(z,'subvention');A.deliberer(z,'ecole');A.deliberer(z,'ecole');assert.equal(v.pop,113);
 S.day=90;A.journee(90);A.deliberer(z,'assemblee');assert.equal(z.conseil.autonomie,2);assert.equal(A.impot(z,20),5);
}
{
 const {A,B,T,S,r,y}=monde();const avant=S.gold.esp;B.soutenir(9);assert.equal(S.gold.esp,avant-32);
 T.terminerLitige(y,true);assert.equal(r.ferme.ville,'ville');assert.equal(S.gold.franc,145);assert.equal(S.gold.riv,87);
 S.day=30;B.journee(30);B.journee(30);assert.equal(S.gold.riv,92);assert.equal(S.gold.esp,avant-37);
}
{
 const {B,S,ctx}=monde();B.negocier('esp','hol',-60);assert.ok(ctx.atWar('esp','hol'));assert.equal(S.gold.franc,96);
 B.negocier('esp','hol',0);assert.equal(S.gold.franc,96);
 S.day=30;B.negocier('esp','hol',60);assert.ok(!ctx.atWar('esp','hol'));assert.equal(S.gold.hol,660);assert.equal(S.gold.esp,540);
}
{
 const {P,A,S,r}=monde();let q=P.prix(r);for(let i=0;i<4;i++)P.ordre(9,true);
 assert.equal(P.part(r),3);assert.equal(S.gold.franc,100-3*(q+1));
 P.controle(9);P.controle(9);assert.equal(P.titre(r).div,7);
 P.ordre(9,false);assert.equal(P.part(r),2);assert.equal(P.titre(r).gain,-2);
 const a=P.titre(r).cout;P.sortir(r);P.sortir(r);assert.equal(P.titre(r).gain,-2-a);assert.equal(P.part(r),0);
}
{
 const {P,A,D,S,r}=monde();P.credit(1);P.credit(0);P.ordre(9,true);assert.equal(S.gold.franc,180-P.prix(r)-1);
 S.gold.franc=0;S.day=180;D.journee(180);assert.equal(D.societe().pret.retard,1);
 S.day=210;D.journee(210);assert.ok(!D.societe().pret);assert.equal(P.part(r),0);assert.ok(D.gele());
 P.credit(0);assert.equal(S.gold.franc,0);S.day=330;P.journee(330);assert.ok(!D.gele());
}
console.log('VI · cabale, tutelle, saisie, défection, fiscalité, assemblées, succession, paix, droits de vote, liquidation et faillite OK.');
{
 const {S,n,b,ctx,B,T,A}=monde();
 Object.assign(ctx,{deN:t=>'de '+t,deDe:s=>s,dePerdues:()=>[],deVilles:()=>[{id:'rive'}]});
 assert.equal(B.causes().length,1);
 B.intervenir('rive','esp');assert.equal(S.gold.esp,600-T.enCours().prime-30);
 assert.equal(T.enCours().heritier.nom,'Adrien de Rivage');
 S.own.rive='franc';ctx.cf1607.armee().at=1;
 for(let i=1;i<=30;i++){S.day=i;T.journee(i)}
 T.fin(true,'Protection','gerer');assert.ok(T.enCours());
 T.fin(true,'Protection');assert.equal(S.own.rive,'esp');assert.equal(A.registre().proteges[0].dot,30);
 const base=S.gold.franc;
 for(let i=1;i<=7;i++){S.day+=30;B.journee(S.day);B.journee(S.day)}
 assert.equal(S.gold.franc,base+30);assert.equal(A.registre().proteges[0].dot,0);
}
{
 const {S,B,T,A,ctx}=monde();
 Object.assign(ctx,{deN:t=>'de '+t,deDe:s=>s,dePerdues:()=>[],deVilles:()=>[{id:'ville'}]});
 B.intervenir('ville','esp');assert.equal(T.enCours().garde,15);
 const avance=T.enCours().avance;T.fin(false,'Renoncé');assert.equal(S.gold.esp,600-avance);assert.ok(!ctx.atWar('franc','hol'));
 A.registre().exclusif={p:'hol',fin:60};assert.equal(T.offres().length,0);
 B.rompre();assert.ok(!B.exclusif());assert.equal(S.gold.hol,624);
}
console.log('VI · arbitrage de fief, intervention, abandon, six rentes et exclusivité OK.');

module.exports={monde};
