// Vérifications isolées des transitions rares. Aucune sauvegarde joueur.
'use strict';
const vm=require('node:vm'),fs=require('node:fs'),assert=require('node:assert/strict');
const noop=()=>{},chef={id:2,name:'Les Loups',wound:19},a={id:1,franc:1,gen:2,side:'franc',units:[{men:36}],legs:[]},n={i:0,id:'cadix',port:true,n:'Cadix'},b={i:1,id:'lisbonne',port:true,n:'Lisbonne'};
const o={cle:'quartier',nom:'Mathieu',loyaute:65,paie:1,age4:-360*34};
const S={day:0,compagnie:{id:1,nom:'Les Loups',renom:5,officier:o},gold:{franc:85,por:125},armies:[a],siege:{},com:{cv:[],eu:{},st:{}}};
const C={listeOff:()=>[S.compagnie.officier].filter(Boolean),credit:()=>3,etat:()=>({postes:[]})};
const ctx=vm.createContext({S,cf1607:{actif:()=>true,jour:()=>S.day,armee:()=>a,lieu:()=>n,hommes:t=>t.units.reduce((v,u)=>v+u.men,0),note:noop},
 genOf:()=>chef,yearNow:()=>1607,mkGen:()=>({tr:[]}),woundOf:g=>Math.max(0,g.wound-S.day),
 killGen:g=>{g.dead=true},save:noop,renderAll:noop,computeVis:noop,carriere3:C,
 daily:noop,comSpd:()=>85,comArrive:noop,comTaken:noop,comV:()=>S.com,comAmer:()=>false,comAdd:(d,g,v)=>d[g]=(d[g]||0)+v,
 comNode:id=>[n,b].find(t=>t.id===id),comIce:()=>false,MCH:{manuf:{n:'Produits'}},comDrop:c=>S.com.cv=S.com.cv.filter(x=>x!==c),
 comMk:(side,k,a,b,cargo,opt)=>{const c={side,k,a:a.id,b:b.id,cargo,id:7,an:a.n,bn:b.n,...opt};S.com.cv.push(c);return c},
 comCredit:(s,g,x)=>{S.gold[s]+=x;return x},comLen:()=>469,COM_SPD:{mer:85},atlTrajet:()=>[],ownerN:i=>i===3?'franc':'por',sidesList:()=>['por'],atWar:()=>false,
 powStatic:noop,income:()=>({inc:15,up:10}),uCost:()=>36,genPay:()=>2,NI:{cap:3},setRel:noop,sideName:s=>s});
for(const f of ['191-capitaines','192-flotte-privee','193-pouvoir','195-maisons','198-actions'])vm.runInContext(fs.readFileSync('src/campagne/'+f+'.part','utf8'),ctx,{filename:f});
const [M,H,P]=vm.runInContext('[capitaines,commerce4,politique4]',ctx);
M.creer('Louise',29);M.soigner();M.soigner();assert.equal(chef.wound,11);assert.equal(S.gold.franc,79);
M.designer(o.cle);assert.equal(M.heritier(),null);M.remercier(o.cle);M.remercier(o.cle);assert.equal(o.loyaute,75);assert.equal(S.gold.franc,73);
M.designer(o.cle);assert.equal(M.heritier(),o);M.talent('mer');assert.equal(Math.round(ctx.comSpd({prive4:3})),94);assert.equal(ctx.comSpd({}),85);
const s=H.achat(n,'Espérance'),d=H.depot(n.id);
H.acheter(d);S.siege.lisbonne={};const avant=JSON.stringify(S);
assert.equal(H.expedier(s,b,'manuf'),false);assert.equal(JSON.stringify(S),avant);
delete S.siege.lisbonne;assert.equal(H.expedier(s,b,'manuf'),true);assert.equal(H.expedier(s,b,'manuf'),false);
const c=S.com.cv[0];ctx.comArrive(c);const caisse=S.gold.franc;ctx.comArrive(c);assert.equal(S.gold.franc,caisse);assert.equal(s.trajets,1);assert.equal(H.depot(b.id).ventes,22);
assert.ok(H.expedier(s,n,''));ctx.comTaken(S.com.cv[0],'esp','prise');assert.equal(H.navires().length,0);assert.equal(M.maison().magasins.length,2);
ctx.killGen(chef);assert.equal(M.chef().nom,'Mathieu');assert.equal(M.chef().talents.gestion,1);assert.equal(M.maison().anciens[0].mort,true);assert.equal(M.maison().magasins.length,2);assert.equal(S.compagnie.officier,null);
S.day=360;assert.equal(M.age(M.chef()),35);
M.maison().etat={origine:'por',depuis:0,cap:'cap'};assert.equal(ctx.income('franc').up,5);assert.equal(ctx.income('por').up,10);
ctx.atWar=()=>true;S.gold.franc=75;S.siege.cap={};P.paix();assert.equal(S.gold.franc,75);delete S.siege.cap;P.paix();assert.equal(S.gold.franc,25);assert.equal(S.gold.por,175);
console.log('OK · soins, fidélité, héritage par décès, vieillissement, navigation, siège, double départ, double arrivée, prise en mer, frais nationaux et indemnité.');
