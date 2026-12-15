// Contrôles ciblés des formules de carrière et des refus de charte.
// Lancer depuis la racine du dépôt. Le test navigateur couvre la carte réelle.
'use strict';
const vm=require('node:vm'),assert=require('node:assert/strict'),fs=require('fs');
const a={id:1,franc:1,side:'franc',legs:[],units:[{men:36,cadre:{xp:2,metier:'garde'}}]},
 b={id:2,side:'esp'},n={i:1,id:'lisbonne',port:true},port={i:2,id:'salvador',port:true};
const S={day:0,compagnie:{id:1,renom:0},gold:{franc:85,esp:900,por:450}};
let resultat,jour=0,base=100,bloque=false,frontiere=false,guerre=false;
const j={type:'commission',bonus:18,verse:0,pays:'esp'};
const noop=()=>{};
const ctx=vm.createContext({S,cf1607:{actif:()=>true,jour:()=>jour,armee:()=>a,lieu:()=>n,solde:()=>6,note:noop},
 libres:{emploi:()=>j},daily:noop,save:noop,comTick:noop,comArrive:noop,comTaken:noop,ownerN:()=>'por',
 bFlat:()=>[{aid:1,k:0,men:36}],applyResult:(b,r)=>{resultat=r.A[0]},popGet:()=>base,
 atlBloque:()=>bloque,comIce:()=>false,ET_POSTE:{pop:60},comAmer:()=>false,coAmer:()=>true,coCheck:()=>({ok:!frontiere,ind:{f:'nat'}}),
 indWarPw:()=>guerre?'por':null});
for(const f of ['188-carriere','189-chartes'])vm.runInContext(fs.readFileSync('src/campagne/'+f+'.part','utf8'),ctx,{filename:f});
const C=vm.runInContext('carriere3',ctx),H=vm.runInContext('chartes',ctx);
for(const d of [30,90])for(const mode of ['fixe','avance','victoire']){
 const v=C.termes(a,b,d,d===30?23:28,mode);
 assert.equal(v.prime,v.quinzaine*d/15+v.bonus+v.avance);
 if(d===30)assert.equal(v.prime,({fixe:46,avance:42,victoire:56})[mode]);
}
ctx.applyResult({att:[1],def:[2]},{attWin:false,A:[21],D:[12]});
assert.equal(resultat,24);assert.equal(j.verse,0);assert.equal(S.gold.franc,85);
for(let i=0;i<2;i++)ctx.applyResult({att:[1],def:[2]},{attWin:true,A:[31],D:[0]});
assert.equal(j.verse,18);assert.equal(S.gold.franc,103);
assert.equal(C.credit('esp'),2);assert.equal(C.termes(a,b,90,28,'fixe').prime,192);
assert.equal(C.termes(a,{side:'por'},90,28,'fixe').prime,168);
assert.equal(C.termes(a,b,30,23,'fixe').prime,46);
for(const [renom,cap] of [[0,1],[4,2],[8,3]]){S.compagnie.renom=renom;assert.equal(C.postes(),cap)}
const raison=()=>H.indispo(a,n,port,'por',false);
assert.equal(raison(),'');
for(const cas of ['solde','tresor','blocus','habitants','engagement']){
 S.gold.franc=cas==='solde'?14:85;S.gold.por=cas==='tresor'?139:450;bloque=cas==='blocus';base=cas==='habitants'?59:100;S.compagnie.contrat=cas==='engagement'?j:null;
 const avant=JSON.stringify(S);assert.ok(raison());assert.equal(H.signer(n,port),false);assert.equal(JSON.stringify(S),avant);
}
for(const [front,war,ok] of [[true,false,false],[false,true,false],[false,false,true]]){
 frontiere=front;guerre=war;assert.equal(H.valider(1,1,{pays:'por'}).ok,ok);
}
console.log('OK · six tarifs, garde, défaite, deux victoires et une seule prime, influence par pays, trois seuils, cinq refus sans débit, traité et guerre locale.');
