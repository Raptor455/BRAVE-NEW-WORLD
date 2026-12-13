'use strict';
const vm=require('node:vm'),fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const a={i:0,id:'brest',port:true,x:12,y:0,n:'Brest',lon:-4},b={i:1,id:'portroyal',port:true,x:700,y:0,n:'Port-Royal',lon:-65};
const N=[a,b],s='fra',MP={role:null},S={day:0,gold:{fra:200},bnw:1607,com:{cv:[],eu:{fra:{manuf:5}},lost:{}},block:{},ind:{},colo:{v:[]}};
let nation=true,proprietaire=s,rep=50,ice=false;
const magasin={},journal=[];
const g=vm.createContext({S,MP,N,MONDE:true,ME:()=>s,comAmer:n=>n.lon<-25,ownerN:i=>i?proprietaire:s,
  comIce:()=>ice,comBonus:()=>1,trHas:()=>nation,indWarPw:()=>null,indList:()=>['mik'],indLandHas:()=>true,
  etWar:()=>false,etBudget:c=>({demand:8,stock:c.grain,shortage:0}),comJ:m=>journal.push(m),
  comV:()=>S.com,comNode:id=>N.find(n=>n.id===id),comDrop:c=>{S.com.cv=S.com.cv.filter(o=>o!==c)},
  comAdd:(o,k,q)=>o[k]=Math.round(((o[k]||0)+q)*100)/100,comAnch:n=>[n.x,n.y],seaPath:()=>[{x:b.x,y:b.y}],
  comMk:(side,k,A,B,cargo,opt,P)=>{const c={side,k,a:A.id,b:B.id,an:A.n,bn:B.n,cargo,P,...opt};S.com.cv.push(c);return c},
  comSt:()=>magasin,comSea:()=>{},sideName:f=>f,indRepGain:(_,q)=>rep+=q,indRep:()=>rep,coVilOf:r=>({t:1}),vRuined:()=>false});
vm.runInContext(fs.readFileSync(path.join(__dirname,'../../src/campagne/153-conseil-atlantique.part'),'utf8'),g);
const envoyer=(k='secours',f=null)=>g.atlEnvoyer(a,b,k,true,f,g.atlDevis(a,b,k,true,f).or);
MP.role='guest';assert.equal(envoyer(),false);MP.role=null;
S.mpP=true;assert.equal(envoyer(),false);S.mpP=false;
S.block.brest={side:'esp'};assert.equal(envoyer(),false);delete S.block.brest;
ice=true;assert.equal(envoyer(),false);ice=false;
assert.equal(g.atlEnvoyer(a,b,'secours',true,null,1),false);
const c=envoyer();assert.equal(c.esc,3);assert.equal(S.gold.fra,142);assert.equal(S.com.eu.fra.manuf,0);
assert.equal(envoyer(),false);assert.equal(S.com.cv.length,1);
S.colo.v=[{k:'ferme',x:705,y:0,grain:30},{k:'ferme',x:720,y:0,grain:0},{k:'ferme',x:200,y:0,grain:0}];
c.cargo.manuf=7.8;
S.com=JSON.parse(JSON.stringify(S.com));
const reprise=S.com.cv[0];g.atlLivrer(reprise);g.atlLivrer(reprise);
assert.deepEqual(S.colo.v.map(t=>t.grain),[30,31,0]);S.colo.v=[];assert.equal(S.com.cv.length,0);
assert.equal(magasin.manuf,.05);assert.equal(envoyer(),false);
S.day=90;S.gold.fra=700;nation=false;assert.equal(envoyer('foire','mik'),false);
nation=true;const foire=envoyer('foire','mik');nation=false;g.atlLivrer(foire);assert.equal(rep,50);assert.equal(magasin.manuf,12.05);
S.day=180;nation=true;g.atlLivrer(envoyer('foire','mik'));assert.equal(rep,52);
S.day=270;const r={x:702,y:0,k:'ferme'};S.colo.v.push(r);g.atlLivrer(envoyer('atelier'));assert.equal(r.atelier.fin,390);
S.day=360;const bloq=envoyer();S.block.portroyal={side:'esp'};g.atlLivrer(bloq);assert.ok(S.com.cv.includes(bloq));
S.day+=30;g.atlLivrer(bloq);assert.equal(S.com.lost.fra,1);delete S.block.portroyal;
S.day=460;const perdu=envoyer();proprietaire='esp';g.atlLivrer(perdu);assert.equal(S.com.lost.fra,2);
console.log('OK · Prix, escorte, gardes solo, reprise, pénurie, tempête, traité rompu ou respecté, ateliers, blocus et perte de port');
