// X · Le moteur réduit expose les mêmes objets que les neuf premières séries.
'use strict';
const fs=require('fs'),vm=require('vm'),assert=require('node:assert/strict');
const {partie9}=require('./economie9.cjs');
function monde10(){
 const o=partie9(),{S,n,b,y,ctx:c}=o;
 c.atlBloque=()=>false;c.chartes.ports={esp:['rive']};c.chartes.retour={esp:'ville'};
 c.arrive=t=>{S.siege.rive={a:t.id,side:t.side}};
 c.isMajor=p=>p==='esp'||p==='hol';
 for(const p of ['219-campagnes','220-coalitions','221-partis','222-couronnes'])vm.runInContext(fs.readFileSync('src/campagne/'+p+'.part','utf8'),c,{filename:p});
 const [T,Q,P,L]=vm.runInContext('[campagnes10,coalitions10,partis10,couronnes10]',c);
 const g=T.G();y.reseau8={ports:[b.id],base:b.id};S.gold.dun=80;
 const passer=d=>{S.day=d;L.journee(d);L.journee(d)};
 return {...o,T,Q,P,L,g,passer};
}
{
 const {S,T,T9,g,b,passer,ctx}=monde10();S.own.rive='esp';
 const t=T9.lever(S.compagnie.officier),or=S.gold.franc;
 T.lancer(t,'frontiere',b.id,32);T.lancer(t,'frontiere',b.id,32);
 assert.equal(S.gold.franc,or-32);assert.equal(S.gold.esp,576);assert.ok(!T9.options(t).length);
 ctx.order(t,1,1,1);assert.equal(S.gold.esp,600);assert.equal(S.gold.franc,or-4);assert.ok(!t.camp10);
 t.at=0;t.legs=[];passer(6);T.lancer(t,'frontiere',b.id,16);t.at=1;t.legs=[];
 for(let j=7;j<=18;j++)passer(j);
 assert.equal(g.rapports[0].ok,true);assert.equal(S.gold.franc,or+16);assert.equal(g.missions.length,0);
 console.log('X · rappel, conservation de la prime, défense de douze jours et restitution unique OK');
}
for(const perte of [false,true]){
 const {S,T,T9,g,b,passer,ctx:c}=monde10();S.own.rive='esp';c.comAmer=t=>t===b;
 const t=T9.lever(S.compagnie.officier);
 T.lancer(t,'mer',b.id,32);assert.ok(t.ship);
 const nav=S.com.cv[0];nav.x=12;c.comTick(1);assert.equal(t.x,12);
 if(perte)c.comTaken(nav);else c.comArrive(nav);
 assert.equal(t.ship,null);assert.equal(t.at,perte?0:1);
 for(let d=1;d<=7;d++)passer(d);
 assert.equal(g.rapports[0].ok,!perte);assert.equal(S.gold.esp,perte?600:554);assert.equal(S.com.cv.length,0);
 console.log('X · traversée, '+(perte?'perte et rapatriement':'débarquement et occupation')+' OK');
}
{
 const {S,T,T9,g,b,L,passer,ctx:c}=monde10();
 const t=T9.lever(S.compagnie.officier);L.signer('esp','service');assert.ok(c.atWar('franc','hol'));
 T.lancer(t,'conquete',b.id,32);t.at=1;t.legs=[];passer(1);assert.equal(S.siege.rive.a,t.id);
 delete S.siege.rive;S.own.rive='franc';for(let d=2;d<=8;d++)passer(d);
 assert.equal(g.rapports[0].ok,true);assert.equal(S.own.rive,'esp');
 L.rompre();assert.ok(!c.atWar('franc','hol'));
 console.log('X · guerre héritée, siège, remise de la ville et fin du lien OK');
}
{
 const {S,Q,g,J,r,y,D,passer}=monde10();J.installer();r.depot='rive';
 passer(5);assert.equal(g.alliances.length,1);
 const t=g.alliances[0];assert.equal(t.fonds,24);
 const total=()=>S.gold.riv+S.gold.dun+t.fonds+S.gold.franc+(g.offre?.q||0);
 const avant=total();passer(23);assert.ok(g.offre);assert.equal(total(),avant);Q.repondre('non');assert.equal(total(),avant);
 Q.racheter(r);assert.ok(J.present('rive','depot'));assert.equal(total(),avant);
 passer(70);assert.ok(g.offre);Q.repondre('oui');Q.repondre('oui');assert.equal(D.societe().parts,80);assert.equal(total(),avant);
 D.societe().confiance=20;passer(120);assert.ok(g.offre);passer(135);assert.equal(D.societe().parts,60);
 passer(180);assert.ok(g.offre);Q.repondre('oui');assert.ok(Q.controle());assert.ok(!D.autorise('rupture'));assert.equal(total(),avant);
 console.log('X · dépôt opérationnel, offre séquestrée, refus, défaut de réponse et majorité hostile OK');
}
for(const issue of ['ceder','pacte','resister']){
 const {S,P,D,g,W,passer}=monde10();P.nommer(0,true);P.nommer(0,true);assert.equal(g.cour.abus,32);
 passer(15);P.nommer(0,true);assert.ok(g.cour.crise);
 if(issue==='ceder'){passer(27);assert.equal(D.societe().tutelle,117)}
 else if(issue==='pacte'){P.decider(issue);assert.equal(g.cour.abus,10)}
 else {P.decider(issue);assert.equal(W.actuel().cause,'cour');W.fin(W.actuel(),'defaite');assert.ok(D.gele())}
 assert.ok(!g.cour.crise);
 console.log('X · coup de force, '+issue+' OK');
}
{
 const {S,L,g,F,D,passer}=monde10();const avant=F.famille().fortune;
 L.signer('esp','service');L.ceder(false);assert.ok(!g.lien.royal);passer(30);L.ceder(false);L.rompre();
 assert.equal(D.societe().parts,40);assert.equal(L.titre(g.lien),60);
 D.ouvrir(0);assert.equal(D.societe().parts,40);passer(60);L.ceder(true);
 assert.equal(L.titre(g.lien),100);assert.equal(D.societe().parts,0);assert.equal(g.lien.k,'regiment');assert.equal(F.famille().fortune,avant+200);
 console.log('X · nationalisation, indemnisation et absorption irrévocable OK');
}
{
 const {S,M,L,g,passer,ctx:c}=monde10();L.signer('esp','protection');assert.equal(g.lien.net,-6);
 assert.ok(!c.atWar('franc','hol'));passer(30);assert.equal(g.lien.net,-12);L.rompre();
 M.maison().etat={origine:'esp',cap:'ville'};S.own.ville='franc';S.compagnie.maison.livre9.ambassades.esp={depuis:0};
 L.signer('esp','vassal');assert.ok(c.atWar('franc','hol'));passer(60);assert.equal(g.lien.net,46);
 console.log('X · protectorat, vassalité, tribut et secours OK');
}


{
 const {S,Q,r,y,b,n,g,passer,ctx}=monde10();
 passer(5);const t=g.alliances[0];r.depot='ville';
 const z={id:18,nom:'Comptoirs du Sud',side:'sud',depot:'rive',reseau8:{ports:['rive']}};
 S.gold.sud=18;S.armies.push({id:z.id,side:z.side,bande:{},units:[{men:22}]});
 ctx.rivales5.registre().maisons.push(z);
 const or=S.gold.dun;passer(23);assert.equal(y.depot,'rive');assert.equal(t.achats,1);assert.equal(S.gold.dun,or-28);assert.equal(S.gold.sud,46);
 const sequestre=g.offre.apport;const compte=S.gold.franc+t.fonds;assert.equal(Q.vente(null,b,20),17);assert.equal(S.gold.franc+t.fonds,compte);
 Q.accorder(t);assert.equal(Q.vente(null,b,20),20);assert.ok(!g.offre);assert.equal(S.gold.franc+t.fonds,compte+sequestre);
 y.fin=26;passer(26);assert.equal(g.alliances.length,0);assert.equal(t.fonds,0);
 console.log('X · rachat entre deux IA, prélèvement, accord et disparition d’un membre OK');
}
{
 const {S,T,T9,g,L,passer,ctx,b}=monde10();const t=T9.lever(S.compagnie.officier);
 L.signer('esp','service');T.lancer(t,'conquete',b.id,32);t.at=1;t.legs=[];passer(1);
 S.own.rive='franc';delete S.siege.rive;ctx.order(t,0,0,0);assert.equal(S.own.rive,'esp');assert.equal(g.missions.length,0);assert.equal(g.rapports[0].ok,false);
 console.log('X · abandon après capture, restitution de la prise au souverain OK');
}
{
 const {S,g,r,passer,ctx}=monde10();r.faillite=8;S.gold[r.side]=0;
 const sold=ctx.rivales5.unite(r).units;
 ctx.rivales5.sortir=t=>{t.fin=1;S.armies=S.armies.filter(u=>u.id!==t.id)};
 passer(10);assert.equal(r.absorbe10.p,'esp');assert.equal(S.armies.filter(b=>b.units===sold&&b.side==='esp').length,1);
 console.log('X · reprise d’une rivale insolvable, soldats transférés une seule fois OK');
}

module.exports={monde10};
