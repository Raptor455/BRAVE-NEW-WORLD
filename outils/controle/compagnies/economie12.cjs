// XII · Économie vérifiée sans sauvegarde utilisateur et sans rendu.
'use strict';
const fs=require('fs'),vm=require('vm'),assert=require('node:assert/strict');
const {monde11}=require('./economie11.cjs');
function monde12(){
 const o=monde11(),{ctx:c,S,n,J}=o;
 c.carriere3.etat().postes=[];c.carriere3.etat().appuis.esp=0;
 n.lon=-9;n.lat=39;S.com.st={};c.MCH.sucre={n:'Sucre'};c.comSt=id=>S.com.st[id]??={};
 for(const id of ['salvador','olinda','porto','lisbonne']){
  const i=c.N.length,sud=['salvador','olinda'].includes(id);
  c.N.push({i,id,n:id,x:10,y:0,lon:sud?-38:-9,lat:sud?-12:39,size:1,port:true,anch:[10,0]});c.NI[id]=i;S.own[id]='esp';
 }
 c.ownerN=i=>S.own[c.N[i].id];c.comNode=id=>c.N[c.NI[id]];c.comAmer=n=>n.lon< -20;c.comLen=()=>5000;
 for(const p of ['229-administrations','230-traites'])vm.runInContext(fs.readFileSync('src/campagne/'+p+'.part','utf8'),c,{filename:p});
 const [E,P]=vm.runInContext('[administrations12,traites12]',c);
 const tick=d=>{S.day=d;E.journee(d);E.journee(d)};
 const euro=()=>{J.installer();E.fonder('s:ville');E.financer('europe');P.signer('esp')};
 const pousser=(nb=2)=>{euro();P.garantir('esp','s:ville');E.envoyer('europe','salvador');if(nb>1)E.envoyer('europe','olinda');tick(25);E.fonder('s:salvador');E.financer('sud')};
 return {...o,E,Et:P,tick,euro,pousser};
}
{
 const {E,S,tick}=monde12();tick(5);assert.equal(E.lecture(),undefined);
 assert.equal(S.gold.franc,500);
 console.log('XII · neutralité sur une ancienne partie sans réseau OK');
}
{
 const {E,Et:P,S,euro,tick,J}=monde12();euro();const base=S.gold.franc,g=E.G();P.signer('esp');assert.equal(S.gold.franc,base);
 E.envoyer('europe','salvador');E.envoyer('europe','salvador');assert.equal(g.envois.length,1);
 assert.equal(S.gold.franc,base-16);S.block={salvador:true};tick(25);assert.ok(!J.site('salvador'));tick(40);assert.equal(g.envois.length,0);
 assert.equal(S.gold.franc,base+5.4);assert.equal(S.gold.esp,604);
 console.log('XII · double ordre refusé, blocus, remboursement et paiement unique OK');
}
for(const mode of [0,1,2]){
 const {E,Et:P,S,pousser,tick}=monde12();pousser();const r=E.bureau('sud');E.nommer('sud',3);
 E.politique('sud',mode);assert.equal(E.etat(r).gerees.length,2);
 const total=()=>S.gold.franc+S.gold.esp+r.caisse+E.bureau('europe').caisse;const avant=total();tick(55);
 assert.equal(r.bilan.brut,16);assert.equal(r.bilan.verse,[14.4,9.6,4.8][mode]);
 assert.equal(r.bilan.paye,4);assert.ok(Math.abs(total()-avant+6)<1e-6);
 console.log('XII · ventilation '+E.regime(r).part+' %, 16 or bruts, charges 4, absence de double crédit OK');
}
{
 const {E,Et:P,S,pousser,tick,F,ctx:c,D,z}=monde12();pousser();
 E.nommer('sud',3);E.nommer('europe',3);assert.ok(!E.bureau('europe').chef);
 c.carriere3.etat().postes.push(z);D.nommer(z,3);assert.notEqual(z.service.gestion,3);
 E.politique('sud',2);E.politique('sud',1);assert.equal(E.bureau('sud').mode,2);
 F.pers(3).sorti=true;tick(26);assert.equal(E.bureau('sud').mode,0);assert.equal(E.bureau('sud').chef,null);
 console.log('XII · incompatibilité des offices, délai de révision et succession OK');
}
{
 const {E,Et:P,S,pousser,tick}=monde12();pousser(1);
 tick(30);const x=P.cour('esp');assert.ok(x.avis);assert.equal(x.avis.id,null);
 E.nommer('sud',3);E.politique('sud',2);assert.ok(!x.avis);assert.ok(P.partenaire('esp'));
 console.log('XII · la délégation fait retirer un ultimatum OK');
}
{
 const {E,Et:P,S,euro,tick}=monde12();euro();P.garantir('esp','s:ville');
 S.siege.ville={side:'hol'};const base=S.gold.franc;tick(1);tick(2);assert.equal(S.gold.franc,base+16);
 assert.ok(P.protege('esp','s:ville'));tick(120);assert.ok(!P.protege('esp','s:ville'));
 console.log('XII · garantie territoriale, secours unique et terme OK');
}
for(const choix of ['inspection','retrait','decret']){
 const {E,Et:P,S,ctx:c,J,H,pousser,tick,U,D}=monde12();pousser();
 const stock=H.creerDepot('salvador').stock;stock.sucre=22;Object.assign(J.site('salvador'),{placement:20,cout:41,batis:{banque:15}});
 U.acquerir(c.comNode('salvador'),'sucre');assert.equal(U.G().droits.length,1);
 D.societe().charte={p:'esp',fin:240};
 tick(30);const x=P.cour('esp'),or=S.gold.franc;assert.equal(x.avis.id,'s:salvador');
 P.repondre('esp',choix);P.repondre('esp',choix);tick(45);
 if(choix==='inspection'){assert.equal(S.gold.franc,or-18);assert.equal(x.revue,120);assert.ok(P.partenaire('esp'))}
 else{
  assert.ok(!P.partenaire('esp'));assert.equal(D.societe().charte,null);assert.equal(U.G().droits.length,0);U.acquerir(c.comNode('ville'),'manuf');assert.equal(U.G().droits.length,0);
  assert.ok(P.sanction('esp'));assert.ok(J.site('ville'));
  if(choix==='decret'){assert.ok(!J.site('salvador'));assert.equal(E.bureau('sud').siege,'s:olinda');assert.equal(c.comSt('salvador').sucre,22);assert.equal(E.G().pertes[0].or,20);assert.equal(H.volume(H.depot('salvador')),0)}
  else assert.ok(J.site('salvador'));
  tick(136);assert.ok(!P.sanction('esp'));
 }
 console.log('XII · crise diplomatique · '+choix+' OK');
}
{
 const {E,Et:P,S,euro,ctx:c,tick}=monde12();euro();E.envoyer('europe','salvador');
 const avant=S.gold.franc;c.setRel('franc','esp','guerre');tick(1);assert.ok(!P.partenaire('esp'));tick(25);
 assert.equal(S.gold.franc,avant+16);assert.equal(E.G().envois.length,0);
 console.log('XII · guerre déclarée, rupture et récupération des fonds en transit OK');
}
{
 const {E,Et:P,S,euro,ctx:c,tick}=monde12();euro();E.financer('europe');const r=E.bureau('europe'),avant=S.gold.franc;
 E.rapatrier('europe');E.rapatrier('europe');assert.equal(r.caisse,10);S.block={ville:true};tick(7);assert.equal(avant,S.gold.franc);
 delete S.block;tick(8);tick(9);assert.equal(S.gold.franc,avant+8);
 console.log('XII · rapatriement différé bloqué à quai puis payé une fois OK');
}

{
 const {E,Et:P,S,euro}=monde12();euro();
 const c={a:'porto',b:'ville'},r=E.bureau('europe'),or=S.gold.franc,p=S.gold.esp;
 S.gold.franc+=100;
 const bonus=P.prime(c,100);assert.equal(bonus,15);E.fret(c,100+bonus);
 assert.equal(S.gold.franc-or,103.5);assert.equal(p-S.gold.esp,15);assert.equal(r.caisse,21.5);
 assert.equal(P.prime({...c,detour:true},100),0);E.fret({...c,detour:true},100);
 assert.equal(r.brut,11500);assert.equal(r.verse,10350);
 S.gold.esp=22;assert.equal(P.prime(c,100),2);assert.equal(S.gold.esp,20);
 console.log('XII · fret, prime de la cour, escale détournée et trésor minimum OK');
}
{
 const {E,S,euro,tick}=monde12();euro();const r=E.bureau('europe');
 r.loyaute=24;S.gold.franc+=10;E.recette('s:ville',10);
 tick(30);assert.equal(r.bilan.verse,0);assert.equal(r.bilan.contrats,0);
 E.travaux('europe');assert.equal(E.etat(r).gerees.length,1);
 tick(60);assert.equal(r.bilan.contrats,6);assert.equal(r.bilan.verse,5.4);
 console.log('XII · recettes locales bloquées sous 25, réouverture après travaux OK');
}
{
 const {E,Et:P,S,ctx:c,pousser,tick,z,A}=monde12();pousser();
 const postes=c.carriere3.etat().postes;postes.push(z);A.province(z).caisse=31;
 tick(30);const x=P.cour('esp');assert.equal(x.avis.id,'c:'+z.id);
 const avant=S.gold.esp;tick(45);assert.equal(postes.length,0);assert.equal(S.gold.esp-avant,31);
 assert.equal(E.G().pertes.length,1);assert.equal(S.own.ville,'esp');
 console.log('XII · transfert du fief annoncé et de sa caisse à la cour OK');
}
{
 const {E,Et:P,S,ctx:c,J,euro,tick,z}=monde12();euro();c.carriere3.etat().postes.push(z);
 tick(10);E.fonder('c:'+z.id);assert.equal(E.bureau('europe').siege,'c:'+z.id);
 E.envoyer('europe','salvador');assert.equal(E.G().envois[0].source,'c:'+z.id);
 tick(35);assert.ok(J.site('salvador'));
 console.log('XII · lettres expédiées depuis un fief OK');
}

for(const type of ['charte','service']){
 const {E,Et:P,S,ctx:c,pousser,tick,D,g}=monde12();pousser();
 delete E.G().cours.esp;
 if(type==='charte')D.societe().charte={p:'esp',fin:240};
 else g.lien={p:'esp',k:'service',guerres:[]};
 tick(26);const x=P.cour('esp');assert.ok(x.tutelle);assert.equal(x.revue,56);
 assert.equal(P.prime({b:'ville'},100),0);
 tick(56);assert.ok(x.avis);assert.equal(E.bureau('sud').bilan.contrats,0);
 P.signer('esp');assert.ok(!P.partenaire('esp'));tick(71);assert.ok(P.sanction('esp'));
 if(type==='charte')assert.equal(D.societe().charte,null);else assert.equal(g.lien.p,'esp');
 console.log('XII · examen de la cour de tutelle sans partenariat · '+type+' OK');
}

{
 const {E,Et:P,S,ctx:c,pousser,tick,J}=monde12();pousser();
 S.own.porto='hol';c.carriere3.etat().appuis.hol=1;
 J.G().sites.push({ville:'porto',pays:'hol',batis:{},cout:16,echeance:55,produit:0});
 P.signer('hol');P.garantir('hol','s:porto');assert.ok(P.partenaire('hol'));
 tick(30);tick(45);
 assert.ok(P.sanction('esp'));assert.ok(P.partenaire('hol'));assert.ok(P.protege('hol','s:porto'));
 assert.ok(J.site('porto'));assert.equal(P.prime({b:'porto'},100),15);
 console.log('XII · partage d’une direction entre deux États, sanction et garantie indépendantes OK');
}
{
 const {E,Et:P,S,pousser,tick,J}=monde12();pousser();J.site('ville').batis.banque=15;tick(30);
 const x=P.cour('esp');assert.ok(x.avis.id);E.nommer('sud',3);E.politique('sud',2);
 const score=P.calcul('esp').total;assert.ok(score>=60&&score<85);tick(45);
 assert.ok(P.sanction('esp'));assert.equal(E.G().pertes.length,0);assert.equal(J.G().sites.length,3);
 console.log('XII · sous 85 après ultimatum, retrait sans saisie OK');
}
{
 const {E,Et:P,S,pousser,tick,J}=monde12();pousser();J.site('ville').batis.banque=15;tick(30);
 const x=P.cour('esp'),cible=E.retrouver(x.avis.id);S.own[cible.n.id]='hol';tick(45);
 assert.equal(J.G().sites.length,3);assert.equal(E.G().pertes.length,0);assert.ok(P.sanction('esp'));
 console.log('XII · titre passé sous une autre couronne avant le décret, aucune saisie de substitution OK');
}
