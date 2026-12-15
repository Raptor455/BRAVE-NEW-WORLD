// Contrôles économiques de VII. Le monde réduit et ses données appartiennent au test.
'use strict';
const fs=require('fs'),vm=require('vm'),assert=require('node:assert/strict');
const {monde}=require('./economie6.cjs');
function partie7(avant){
 const o=monde(),{ctx:c,S,r,y,n,b,v}=o,noop=()=>{};
 S.fleets=[];S.com={cv:[]};b.port=true;n.anch=[0,0];b.anch=[32,0];r.origine='ville';y.origine='rive';r.profil=y.profil='Marchande';
 c.rivales5.bulletin=noop;const pop=[220,50];v.id=31;
 Object.assign(c,{comSea:noop,comTick:noop,comArrive:noop,comTaken:x=>{S.com.cv=S.com.cv.filter(t=>x!==t)},comVal:t=>t.manuf*4,
  comCredit:(s,k,x)=>S.gold[s]+=x,comEsc:()=>0,drawCom:noop,orderFleet:()=>true,comNode:id=>id===n.id?n:b,shipsN:f=>f.ships.sloop,warN:f=>f.ships.sloop,
  fleetUpkeep:()=>1,newFleet:(side,at,ships,name)=>{const f={side,at,ships,name,legs:[],cargo:[],x:0,id:S.fleets.length+1};S.fleets.push(f);return f},
  townIncome:()=>6,popGet:t=>pop[t.i],popAdd:(t,q)=>pop[t.i]+=q,popTake:(s,i,q)=>{pop[i]-=q;return q},
  scenArmy:(side,id,u,name,o)=>{const a={side,id:31,name,units:[{}],...o};S.armies.push(a);return a},syncGens:noop});
 if(avant)avant(o);
 for(const f of ['204-escadres','205-gouvernement','206-ligues','207-crises'])vm.runInContext(fs.readFileSync('src/campagne/'+f+'.part','utf8'),c,{filename:f});
 const [E,V,L,X]=vm.runInContext('[escadres7,gouvernement7,ligues7,crises7]',c);
 const g=E.registre(),jour=d=>{S.day=d;X.journee(d)};
 return {...o,E,V,L,X,g,jour,pop};
}
{
 const {S,E,ctx:c,g,jour}=partie7();
 const f=E.acheter(0);assert.equal(S.gold.franc,82);E.lettre('hol');assert.equal(g.lettre.p,'esp');
 assert.equal(S.gold.franc,76);f.at=null;vm.runInContext('Math.random=()=>0',c);
 const ennemi={side:'hol',k:'mer',cargo:{manuf:10},x:8,an:'A',bn:'B'},ami={...ennemi,side:'esp'};
 S.com.cv=[ennemi,ami];c.comSea(ami);assert.equal(g.prises,0);
 c.comSea(ennemi);assert.equal(g.prises,1);assert.equal(S.gold.franc,94);assert.equal(S.gold.esp,612);assert.equal(S.com.cv.length,1);
 c.setRel('esp','hol','paix');jour(1);assert.ok(!g.lettre);
 f.suit7={id:9,p:'esp',prime:4};const convoi={id:9,escadre7:f.id};S.com.cv=[convoi];c.orderFleet(f);assert.equal(S.gold.esp,616);assert.ok(!f.suit7);E.finir(f,convoi,true);assert.equal(S.gold.franc,94);
 console.log('OK · lettre, neutralité, partage de la prise, paix, annulation sans double versement');
}
{
 const {S,F,r,y,L,X,g,jour}=partie7();
 L.inviter(r);L.inviter(r);L.inviter(y);assert.equal(L.membres().length,2);assert.equal(S.gold.franc,84);
 L.unir(r,F.pers(2));L.unir(y,F.pers(2));assert.equal(F.famille().fortune,30);assert.ok(!y.union);
 L.ouvrir(r,'famille');L.ouvrir(r,'allie');assert.equal(g.actes.length,1);
 L.secours(r);L.secours(r);assert.equal(S.gold.franc,88);F.succession({id5:2});L.transmettre();assert.equal(g.actes[0].transmis,'famille');
 jour(30);assert.equal(g.actes[0].revenu,8);assert.equal(g.fret,8);
 const t=S.gold.franc;jour(30);assert.equal(S.gold.franc,t);r.fin=32;jour(32);assert.equal(L.membres().length,1);
 console.log('OK · invitations, mariage, secours, héritage, transfert de la recette et dissolution');
}
{
 const {S,X,g,P,D,r,jour}=partie7();
 P.bourse().liquidites=98;jour(30);const t=g.crises[0];assert.equal(t.k,'banque');
 P.credit(1);assert.ok(!D.societe().pret);const avant=S.gold.riv;jour(50);assert.equal(g.banque,140);assert.equal(P.bourse().liquidites,8);assert.equal(S.gold.riv,avant-8);
 X.decider(t,true);assert.equal(S.gold.franc,100);jour(140);P.credit(1);assert.equal(D.societe().pret.due,96);
 console.log('OK · panique, faillite, contagion, blocage puis réouverture du crédit');
}
{
 const {A,z,g,S,X,ctx}=partie7();
 const t=A.province(z);t.loyaute=46;t.demande=15;t.caisse=12;A.deliberer(z,'refus');
 assert.equal(g.crises[0].k,'colonie');assert.equal(A.impot(z,20),0);X.decider(g.crises[0],false);
 assert.equal(ctx.carriere3.etat().postes.length,0);assert.equal(S.gold.esp,612);assert.equal(S.compagnie.renom,0);
 console.log('OK · révolte, gel des recettes, reprise du comptoir');
}
{
 const {V,g,X,S,M,ctx,n,b,jour,pop,v,z}=partie7();
 S.own.rive=S.own.ville='franc';S.cap.franc='ville';M.maison().etat={cap:'ville',origine:'esp',depuis:0};z.domaine='ville';v.pop=100;
 V.taxer(n,2);assert.equal(ctx.townIncome(n),9);V.lever(n);V.lever(n);assert.equal(V.effectif().length,1);assert.equal(pop[0],184);assert.equal(v.pop,64);assert.equal(V.mobilisables(n),24);
 V.capitale(b);assert.equal(S.cap.franc,'rive');V.province(n).loyaute=25;jour(30);
 assert.equal(ctx.townIncome(n),0);X.decider(g.crises.find(t=>t.k==='cour'),false);assert.ok(ctx.atWar('franc','esp'));
 X.decider(g.crises.find(t=>t.k==='ville'),false);assert.equal(S.own.ville,'esp');assert.equal(V.villes().length,1);
 console.log('OK · deux provinces, garde, plafond de population, capitale transférée, intervention, sécession');
}
{
 const {X,S,g,D,jour}=partie7();
 D.societe().charte={k:'exclusif'};jour(30);assert.equal(g.crises[0].k,'douane');const r=g.crises[0];X.decider(r,false);assert.ok(X.embargo({id:r.id},null));jour(120);assert.ok(!X.embargo({id:r.id},null));
 console.log('OK · guerre commerciale et expiration du boycott');
}


module.exports={partie7};
