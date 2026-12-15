// IX · Scénarios de frontière. Aucun accès au profil utilisateur.
'use strict';
const fs=require('fs'),vm=require('vm'),assert=require('node:assert/strict');
const {partie8}=require('./economie8.cjs');
function partie9(){
 const o=partie8(),{ctx:c,S,n,r,b}=o;
 Object.assign(c,{afterLoad(){},territoryDirty:false,foesOf:p=>['esp','hol'].filter(q=>c.atWar(p,q)),plan:()=>({legs:[{x:5}],days:3}),
  order:(a,x,y,i)=>{a.legs=[{x,y}];a.at=null;a.target=i;return true}});
 c.carriere3.fiche=u=>u.cadre??={xp:0};c.carriere3.merite=p=>{const g=c.carriere3.etat().appuis;g[p]=(g[p]||0)+1};
 S.compagnie.officier.nom='Jean';S.compagnie.officier.loyaute=65;
 c.scenArmy=(side,id,spec,name,x)=>{const a={side,id:42,at:c.NI[id],x:0,y:0,units:[{}],name,legs:[],cool:0,...x};S.armies.push(a);return a};
 for(const p of ['214-privileges','215-commandements','216-banquiers','217-institutions'])vm.runInContext(fs.readFileSync('src/campagne/'+p+'.part','utf8'),c,{filename:p});
 const [U,T9,B9,I]=vm.runInContext('[privileges9,commandements9,banquiers9,institutions9]',c);const g=U.G();
 r.reseau8={ports:[n.id],strategie:'Négoce',base:n.id,prochain:300};
 return {...o,U,T9,B9,I,g};
}
{
 const {S,r,n,b,U,g,ctx:c}=partie9();U.acquerir(n,'manuf');U.acquerir(n,'manuf');assert.equal(S.gold.franc,490);
 const t=g.droits[0],v={a:n.id,b:b.id,prive4:12};
 assert.equal(U.vente(v,b,'manuf',10,22),26);assert.equal(t.volume,10);
 U.renforcer(t);U.renforcer(t);assert.equal(t.niveau,2);assert.equal(S.gold.franc,480);
 assert.equal(U.vente({a:n.id,b:b.id,rivale8:r.id},b,'manuf',10,22),17);
 U.conflit(t,r);assert.ok(U.boycott(r,n)&&U.represailles(n,b));
 U.vente(v,b,'manuf',10,22);S.day=30;U.journee(30);U.journee(30);assert.equal(t.fin,240);assert.ok(!t.guerre);
 c.setRel('franc','esp','guerre');S.day=31;U.journee(31);assert.equal(g.droits.length,0);
 console.log('IX · droits uniques, péage concurrent, boycott, prolongation et révocation OK');
}
{
 const {S,T9,n,b,ctx:c,pop,g}=partie9();S.own.rive='esp';const o=S.compagnie.officier;
 const a=T9.lever(o);assert.equal(pop[0],202);assert.equal(a.units[0].men,18);assert.equal(T9.lever(o),undefined);
 const cash=S.gold.esp;T9.lancer(a,b.id);assert.ok(a.charge9);c.order(a,1,2,0);assert.equal(S.gold.esp,cash);assert.ok(!a.charge9);
 a.at=0;a.legs=[];T9.lancer(a,n.id);for(let i=1;i<=7;i++){S.day=i;T9.journee(i);T9.journee(i)}
 assert.equal(S.gold.esp,cash-16);assert.equal(S.gold.franc,491);assert.equal(o.primes9,4);assert.equal(g.mandats.length,2);
 S.day=12;T9.lancer(a,n.id);S.armies=S.armies.filter(x=>x!==a);T9.journee(13);T9.journee(14);assert.equal(S.gold.esp,cash-16);
 console.log('IX · prélèvement régional, rappel, sept journées de garde, décès et remboursement sans doublon OK');
}
{
 const {S,T9,r,ctx:c}=partie9();const o=S.compagnie.officier,a=T9.lever(o);o.loyaute=20;S.day=1;T9.journee(1);
 S.day=5;T9.journee(5);assert.ok(r.defection9);assert.equal(c.rivales5.unite(r).units[0].men,18);assert.ok(!S.armies.includes(a));assert.ok(!S.compagnie.officier);
 console.log('IX · ultimatum, défection et transfert des hommes OK');
}
function banque(){
 const o=partie9(),{J,B9,n}=o;J.installer();J.site(n.id).batis.banque=1;B9.mouvement(20);B9.mouvement(10);return o;
}
{
 const {S,B9,g}=banque();B9.preter('esp',false);B9.preter('esp',false);assert.equal(g.prets.length,1);assert.equal(S.gold.esp,620);
 S.day=30;B9.journee(30);B9.journee(30);assert.equal(B9.compte().caisse,22);S.day=60;B9.journee(60);assert.equal(B9.compte().caisse,34);assert.equal(g.prets.length,0);
 B9.mouvement(-20);assert.equal(S.gold.franc,480);
 console.log('IX · emprunt civil, intérêts, remboursements et retraits OK');
}
{
 const {S,B9,g,r,P,X}=banque();const bilan=()=>S.gold.franc+B9.compte().caisse+S.gold.esp+S.gold[r.side]+P.bourse().liquidites;
 const total=bilan();B9.preter('esp',true,r);assert.equal(bilan(),total);assert.equal(S.gold.esp,648);assert.equal(P.bourse().liquidites,338);
 for(const d of [30,60,90]){S.day=d;B9.journee(d);assert.equal(bilan(),total)}
 assert.equal(g.soldes[0].verse,30);assert.equal(P.bourse().liquidites,353);
 console.log('IX · financement d’une guerre par trois prêteurs, bilan consolidé constant OK');
}
{
 const {S,B9,g,r,P,X}=banque();B9.preter('esp',true,r);S.gold.esp=0;S.gold[r.side]=7;S.day=30;B9.journee(30);B9.ajourner(g.prets[0]);assert.equal(g.prets[0].terme,75);
 S.day=75;B9.journee(75);assert.equal(g.prets.length,0);assert.equal(B9.compte().pertes,24);assert.ok(r.fin);assert.ok(X.bancaire());assert.equal(P.bourse().liquidites,298);
 console.log('IX · impayé, moratoire, défaut, perte du partenaire, panique et gel du crédit OK');
}
for(const k of ['republique','principaute']){
 const {I,S,M,F,V,n,b,pop,g,ctx:c}=partie9();
 M.maison().etat={cap:n.id,origine:'esp',negocie:true};S.own.ville='franc';S.cap.franc=n.id;
 I.pavillon(1,2,1);I.constituer(k,k==='republique'?'residents':'bourgeois','Santa Clara');assert.equal(I.regle().k,k);assert.equal(S.pw.franc.n,'Santa Clara');assert.ok(!I.possible());
 F.choix('partage');assert.equal(F.famille().loi,k==='republique'?'vote':'aine');
 I.reconnaitre('hol');assert.ok(g.ambassades.hol);assert.equal(I.prime({a:n.id,b:b.id},20),k==='republique'?4:2);
 S.day=30;I.journee(30);assert.equal(pop[0],k==='republique'?224:220);assert.equal(V.province(n).loyaute,k==='republique'?72:67);
 c.setRel('franc','hol','guerre');I.journee(31);assert.ok(!g.ambassades.hol);
 console.log('IX · pavillon, '+k+', citoyenneté, succession, reconnaissance puis guerre OK');
}


module.exports={partie9};
